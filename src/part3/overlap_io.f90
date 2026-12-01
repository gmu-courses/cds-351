program overlap_io_compute
  use iso_fortran_env, only: real64, int64
  use omp_lib
  implicit none

  integer, parameter :: chunk_size = 5000000   ! ~40 MB per chunk
  integer, parameter :: num_chunks = 6
  real(real64), allocatable :: buf(:, :)       ! Double buffer: (chunk_size, 0:1)
  integer :: i, cur, prev, in_unit, out_unit
  real(real64) :: t_start, t_end

  allocate(buf(chunk_size, 0:1))

  ! Setup: Generate a dummy binary input file
  open(newunit=in_unit, file='input.bin', form='unformatted', access='stream', status='replace')
  buf(:, 0) = 1.5_real64
  do i = 1, num_chunks
    write(in_unit) buf(:, 0)
  end do
  close(in_unit)

  ! Pipeline: Overlap Read, Compute, and Write using OpenMP Tasks
  open(newunit=in_unit,  file='input.bin',  form='unformatted', access='stream', status='old')
  open(newunit=out_unit, file='output.bin', form='unformatted', access='stream', status='replace')

  t_start = omp_get_wtime()

  !$omp parallel
  !$omp single
  do i = 1, num_chunks
    cur = mod(i, 2) ! Alternates between buffer 0 and buffer 1

    ! TASK 1: Read chunk 'i' into buf(:, cur)
    ! 'inout' ensures any previous write from buf(:, cur) finishes before overwriting it
    !$omp task firstprivate(i, cur) depend(inout: buf(:, cur))
      read(in_unit) buf(:, cur)
      print '(A, I0, A, I0)', 'Read    chunk ', i, ' on thread ', omp_get_thread_num()
    !$omp end task

    ! TASK 2: Compute on buf(:, cur) (runs concurrently with Read of chunk i+1)
    !$omp task firstprivate(i, cur) depend(inout: buf(:, cur))
      call heavy_compute(buf(:, cur), chunk_size)
      print '(A, I0, A, I0)', 'Compute chunk ', i, ' on thread ', omp_get_thread_num()
    !$omp end task

    ! TASK 3: Write buf(:, cur) to disk (runs concurrently with Compute of chunk i+1)
    ! Note: Fortran stream I/O on a single unit must stay ordered, so we depend on 'prev' too
    if (i == 1) then
      !$omp task firstprivate(i, cur) depend(in: buf(:, cur)) depend(out: out_unit)
        write(out_unit) buf(:, cur)
        print '(A, I0, A, I0)', 'Write   chunk ', i, ' on thread ', omp_get_thread_num()
      !$omp end task
    else
      prev = mod(i - 1, 2)
      !$omp task firstprivate(i, cur) depend(in: buf(:, cur)) depend(inout: out_unit)
        write(out_unit) buf(:, cur)
        print '(A, I0, A, I0)', 'Write   chunk ', i, ' on thread ', omp_get_thread_num()
      !$omp end task
    end if

  end do
  !$omp end single
  !$omp end parallel

  t_end = omp_get_wtime()
  print '(A, F6.3, A)', 'Total pipeline time: ', t_end - t_start, ' seconds'

  close(in_unit, status='delete')
  close(out_unit, status='delete')
  deallocate(buf)

contains

  subroutine heavy_compute(arr, n)
    integer, intent(in) :: n
    real(real64), intent(inout) :: arr(n)
    integer :: j, iter
    ! Simulate CPU-intensive math
    do iter = 1, 25
      do j = 1, n
        arr(j) = sin(arr(j)) * cos(arr(j)) + sqrt(abs(arr(j)))
      end do
    end do
  end subroutine heavy_compute

end program overlap_io_compute

