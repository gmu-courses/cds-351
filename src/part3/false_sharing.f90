program false_sharing
    use omp_lib
    implicit none

    integer, parameter :: N = 1024        ! Small array to keep data in L1/L2 cache
    integer, parameter :: REPS = 2000000  ! Repeated writes to amplify cache invalidations
    real(8) :: a(N)
    real(8) :: t_start, t_end
    integer :: i, r

    ! Warmup
    a = 1.0d0

    ! Severe False Sharing: chunk_size = 1
    ! Adjacent 8-byte elements sit on the same 64-byte cache line
    ! but are written by different threads simultaneously.
    t_start = omp_get_wtime()
    !$omp parallel private(r, i)
    do r = 1, REPS
        !$omp do schedule(static, 1)
        do i = 1, N
            a(i) = a(i) + 1.0d0
        end do
        !$omp end do nowait
    end do
    !$omp end parallel
    t_end = omp_get_wtime()
    print '(A, F8.4, A)', 'schedule(static, 1)  [False sharing]: ', t_end - t_start, ' s'

    ! Cache-Line Aligned: chunk_size = 8
    ! 8 elements * 8 bytes = 64 bytes (1 full cache line per thread)
    t_start = omp_get_wtime()
    !$omp parallel private(r, i)
    do r = 1, REPS
        !$omp do schedule(static, 8)
        do i = 1, N
            a(i) = a(i) + 1.0d0
        end do
        !$omp end do nowait
    end do
    !$omp end parallel
    t_end = omp_get_wtime()
    print '(A, F8.4, A)', 'schedule(static, 8)  [Line aligned] : ', t_end - t_start, ' s'

    ! Contiguous Blocks: default static
    ! Each thread gets N / num_threads contiguous elements
    t_start = omp_get_wtime()
    !$omp parallel private(r, i)
    do r = 1, REPS
        !$omp do schedule(static)
        do i = 1, N
            a(i) = a(i) + 1.0d0
        end do
        !$omp end do nowait
    end do
    !$omp end parallel
    t_end = omp_get_wtime()
    print '(A, F8.4, A)', 'schedule(static)     [Contiguous]   : ', t_end - t_start, ' s'

end program false_sharing
