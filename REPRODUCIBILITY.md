# Reproducibility Guide

This guide describes how to inspect, finalize, and rerun the supplementary
material package.

## 1. Configure MATLAB Paths

Run from the package root:

```matlab
add_project_paths();
```

For a module-specific rerun from another working directory, call
`add_project_paths('module_folder_name')` before running that module's entry
script. For full experiment reruns, prefer changing into the target module
directory first so module-local helper functions cannot shadow one another.

## 2. Regenerate Derived Tables Without Rerunning Large Experiments

Use finalize scripts when the run-level CSV files already exist:

```matlab
cd 02_cross_family_comparison
run('run_finalize_cross_family_results.m')

cd ../03_semireal_city_cases
run('run_finalize_semireal_results.m')

cd ../04_ablation_study
run('finalize_ablation_results_sec64.m')
```

These finalize scripts rebuild summaries, derived comparisons, and paper-table
workbooks from retained run-level files. They are not the large map-generation
or path-planning experiment loops.

The cross-family comparison includes seven methods: SA-CRP-A*, CHOMP, RRT*,
ACO, PSO, DE, and GWO. RRT*, ACO, PSO, DE, and GWO were evaluated with 10
independent runs per map; SA-CRP-A* and CHOMP were evaluated once per map.

## 3. Rerun Full Experiments Only When Needed

Run full experiment entry points only if the retained run-level results are
missing or intentionally being regenerated:

```matlab
cd 01_main_astar_family
run('main_benchmark_sec63_split_main.m')

cd ../02_cross_family_comparison
run('main_benchmark_cross_family_full.m')

cd ../03_semireal_city_cases
run('run_semireal_all_cases.m')

cd ../04_ablation_study
run('main_ablation_structural_sec64.m')

cd ../06_parameter_sensitivity
run('main_sensitivity_sec66_all.m')

cd ../07_continuous_reference_interface
run('main_sec35_continuous_validation.m')
```

## 4. Reproducibility Rules

- Do not manually edit numerical CSV/XLSX values.
- Do not fabricate missing metrics or result columns.
- Regenerate summaries and paper tables only from run-level outputs.
- Keep local absolute paths out of code, documentation, metadata, and result
  index files.
- Keep active package filenames and text in English.
