Functional testbenches (one per cell and view). Run from this folder:  ngspice -b tb_<CELL>_sch.sp
Inputs step through every vector (20 ns per step); .meas FIND lines sample each output 1 ns before
the end of a step. ngspice_results.json holds the build-time results.
