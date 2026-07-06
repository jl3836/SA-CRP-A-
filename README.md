# Complexity-aware adaptive risk-preference UAV path planning

This directory is the ESWA supplementary-material reproducibility package for
the manuscript experiments. It contains the active MATLAB source code, retained
result files, and documentation needed to inspect or rerun the reported
experiments.

## Quick verification

From the package root in MATLAB, run:

```matlab
check_submission_package
```

This command performs a read-only sanity check of the retained supplementary
package. It verifies the expected directory structure, documentation files,
selected result-file row counts, cross-family method run counts,
semi-realistic case metadata, official cost-column notes, and module-local
MATLAB source files. It does not rerun the full experiments, does not
regenerate paths, and does not modify retained result files.

A successful run should complete without assertion errors. The check is
intended for quick reviewer-side verification before optional table
finalization or full experiment reruns.

## Result Metric and Method-ID Notes

Manuscript-reported total evaluation cost uses `totalEvalCost_55`,
corresponding to the unified external evaluation with equal risk/motion weights
(`w_r^eval = 0.50`, `w_e^eval = 0.50`). The generic `totalEvalCost` column,
when present, is the official/default counterpart of `totalEvalCost_55`. The
`totalEvalCost_37` and `totalEvalCost_73` columns are retained only for
sensitivity/diagnostic checking and are not the official manuscript cost unless
explicitly stated.

For semi-realistic urban cases, `ara_astar` is a legacy/source method ID
normalized to the canonical method ID `ara_star`; both correspond to the
display name `ARA*`.

## Package Layout

| Directory | Scope |
| --- | --- |
| `01_main_astar_family/` | Main A-star-family comparison |
| `02_cross_family_comparison/` | Cross-family comparison and statistical tests |
| `03_semireal_city_cases/` | Semi-real city cases |
| `04_ablation_study/` | Structural ablation study |
| `05_state_augmentation_diagnostic/` | State-augmentation diagnostic |
| `06_parameter_sensitivity/` | Parameter-sensitivity analysis |
| `07_continuous_reference_interface/` | Continuous-reference interface validation |
| `docs/` | Result index and module index |

Old protocol archives, temporary workspaces, generated zip files, checkpoint
artifacts, local absolute paths, and non-English or encoded filenames are not
part of the active package.

## Active Results

- Main A-star-family run-level result:
  `01_main_astar_family/results/sec63_results_low_medium_highonly_full.csv`
  with 630 rows.
- Cross-family run-level result:
  `02_cross_family_comparison/results_cross_family_final/cross_results_low_medium_highonly_full.csv`
  with 4680 rows. The cross-family comparison includes seven methods:
  SA-CRP-A*, CHOMP, RRT*, ACO, PSO, DE, and GWO.
- Semi-real city run-level result:
  `03_semireal_city_cases/semireal_final/results/semireal_case_metrics.csv`
  with 69 rows.
- Ablation run-level result:
  `04_ablation_study/results_ablation/sec64_ablation_results_medium_full.csv`
  with 150 rows.
- Ablation summary:
  `04_ablation_study/results_ablation/sec64_ablation_summary_medium_full.csv`
  with 5 rows.

The active ablation summary has been regenerated from the retained run-level
CSV. The main ablation protocol is the five-method protocol, and
`wo_normalization` is excluded from that main protocol.

## Setup

For a quick retained-package sanity check, see **Quick verification** above.

For package-level helper setup from the package root:

```matlab
add_project_paths();
```

For module-specific setup before running an entry script from another directory:

```matlab
add_project_paths('04_ablation_study');
```

Path management note: For full experiment reruns, users should run each
manuscript-facing entry script from its own module directory, or call
`add_project_paths('module_folder_name')` before running the corresponding
script. The helper `add_project_paths` no longer adds all experiment modules
recursively by default, because several modules retain local helper functions
with similar names. This module-specific path setup avoids accidental function
shadowing across experiments.

## Reproduction

See `REPRODUCIBILITY.md` for recommended finalize and rerun commands. Use
module scripts to regenerate results. Do not manually edit CSV/XLSX rows.
Distinguish the following workflows:

- Sanity check only: run `check_submission_package` from the package root. This
  does not rerun experiments.
- Reproduce tables from retained result files: run the relevant finalize or
  aggregation script from that module directory.
- Rerun full experiments: run the relevant module script from its own module
  directory. Full reruns may take substantially longer and may overwrite
  module-local result folders.

The ablation paper tables can be regenerated from the existing run-level CSV
without rerunning maps:

```matlab
cd 04_ablation_study
run('finalize_ablation_results_sec64.m')
```

If the ablation run-level CSV is missing or invalid, rerun
`04_ablation_study/main_ablation_structural_sec64.m` before finalizing.

## Result Index

`docs/RESULT_FILE_INDEX.md` maps manuscript tables and figures to the active
files retained in this package.
