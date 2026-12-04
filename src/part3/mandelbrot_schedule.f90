!
! Build:  gfortran -O3 -fopenmp mandelbrot_schedule.f90 -o mandelbrot_schedule.x
! Run:    OMP_NUM_THREADS=4 ./mandelbrot_schedule.x
!
program mandelbrot_schedule
    use, intrinsic :: iso_fortran_env, only: real64, int64
    use omp_lib
    implicit none

    integer, parameter :: nx = 4000, ny = 4000
    integer, parameter :: max_iter = 2000
    real(real64), parameter :: x_min = -2.0_real64, x_max = 1.0_real64
    real(real64), parameter :: y_min = -1.5_real64, y_max = 1.5_real64
    integer :: num_threads

    !$omp parallel
    !$omp single
    num_threads = omp_get_num_threads()
    !$omp end single
    !$omp end parallel

    print '(A, I0, A, I0, A, I0, A, I0, A)', &
           "Running Mandelbrot (", nx, "x", ny, &
          ", max_iter=", max_iter, ") on ", num_threads, " threads"
    print '(A)', repeat("-", 72)
    print '(A16, 2X, A12, 2X, A18, 2X, A18)', &
          "Schedule", "Time (s)", "Points Inside", "Total Iterations"
    print '(A)', repeat("-", 72)

    call run_benchmark("static",     omp_sched_static,  0)
    call run_benchmark("guided",     omp_sched_guided,  0)
    call run_benchmark("dynamic,10", omp_sched_dynamic, 10)
    call run_benchmark("dynamic,1",  omp_sched_dynamic, 1)

    print '(A)', repeat("-", 72)

contains

    subroutine run_benchmark(label, kind, chunk_size)
        character(len=*), intent(in) :: label
        integer(omp_sched_kind), intent(in) :: kind
        integer, intent(in) :: chunk_size

        integer :: ix, iy, iter
        integer(int64) :: inside_count, total_iters
        real(real64) :: cx, cy, zx, zy, zx2, zy2
        real(real64) :: dx, dy, t_start, t_end

        dx = (x_max - x_min) / real(nx - 1, real64)
        dy = (y_max - y_min) / real(ny - 1, real64)

        call omp_set_schedule(kind, chunk_size)

        inside_count = 0_int64
        total_iters  = 0_int64
        t_start = omp_get_wtime()

        !$omp parallel do default(none) &
        !$omp& shared(dx, dy) &
        !$omp& private(ix, iy, cx, cy, zx, zy, zx2, zy2, iter) &
        !$omp& reduction(+:inside_count, total_iters) &
        !$omp& schedule(runtime)
        do iy = 0, ny - 1
            cy = y_min + real(iy, real64) * dy
            do ix = 0, nx - 1
                cx = x_min + real(ix, real64) * dx
                zx = 0.0_real64
                zy = 0.0_real64
                iter = 0

                do while (iter < max_iter)
                    zx2 = zx * zx
                    zy2 = zy * zy
                    if (zx2 + zy2 > 4.0_real64) exit
                    zy = 2.0_real64 * zx * zy + cy
                    zx = zx2 - zy2 + cx
                    iter = iter + 1
                end do

                total_iters = total_iters + iter
                if (iter == max_iter) inside_count = inside_count + 1
            end do
        end do
        !$omp end parallel do

        t_end = omp_get_wtime()

        print '(A16, 2X, F12.5, 2X, I18, 2X, I18)', &
              label, (t_end - t_start), inside_count, total_iters
    end subroutine run_benchmark

end program mandelbrot_schedule

