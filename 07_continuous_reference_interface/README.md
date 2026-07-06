# 07_continuous_reference_interface - Continuous Reference Trajectory Interface Check

Purpose: Build and check a continuous reference trajectory interface for the
planned route.

Entry script:

- `main_sec35_continuous_validation.m`

Output directory:

- `results/`

Paper table/figure:

- Continuous reference trajectory interface output.
- Table E.1: Representative interface-checking results for selected low-,
  medium-, and high-density maps. Each row corresponds to one representative
  map that passed final-path verification, continuous reference generation,
  and simplified tracking checks. The results are not averages over all maps
  in each density scenario.
- Suggested Fig. E.1 caption: Representative interface-checking results from
  selected low-, medium-, and high-density maps. The left panels compare the
  discrete final path, the generated continuous reference trajectory, and the
  simplified tracked trajectory. The right panels show the corresponding
  position-error norm over time. These results are representative
  compatibility checks and do not constitute full dynamic simulation or
  closed-loop flight validation.

Rerun requirement:

- Rerun only when authors intentionally refresh trajectory-interface outputs.

Notes:

- The cleanup does not rerun this module.
