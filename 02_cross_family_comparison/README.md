# 02_cross_family_comparison - Cross-family Comparison

Purpose: Cross-family comparison of `SA-CRP-A*`, `CHOMP`, `RRT*`, `ACO`,
`PSO`, `DE`, and `GWO`.

Entry scripts:

- `main_benchmark_cross_family_full.m`
- `run_finalize_cross_family_results.m`
- `scripts/stat_cross_family_tests.m`

Output directory:

- `results_cross_family_final/`

Paper table/figure:

- Cross-family comparison tables and statistical tests, including Table 4 style
  map-level reporting.

Rerun requirement:

- Rerun only when authors intentionally refresh cross-family numerical results.

Notes:

- RRT*, ACO, PSO, DE, and GWO were evaluated with 10 independent runs per map.
- SA-CRP-A* and CHOMP were evaluated once per map.
- The cleanup does not rerun this module.
