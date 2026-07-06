# 04_ablation_study - Ablation Study

This module contains the structural ablation workflow for manuscript Table 8.
Ablation PNG export is disabled by default for the cleaned
reproducibility package. This cleanup did not run MATLAB experiments, generate
new numeric results, or edit CSV/XLSX values.

## Main Five-method Protocol

The manuscript-facing ablation protocol contains exactly five methods:

```text
full
position_only_hysteresis
single_threshold
no_hysteresis
fixed_weight
```

`get_compare_params_ablation_sec64.m` must keep the main `methodList` to these
five methods only.

## Active Result Expectations

- Run-level rows: 150
- Summary rows: 5
- Excluded method: `wo_normalization` must not appear
- Each method should cover 30 maps
- Success rate should be 100% when the `success` field is present
- Full and position-only hysteresis final path metrics should match within
  `1e-9`

The active run-level CSV currently exists at:

```text
results_ablation/sec64_ablation_results_medium_full.csv
```

The active ablation summary has been regenerated from the retained run-level CSV.
Active run-level rows = 150.
Active summary rows = 5.
`wo_normalization` is excluded from the main ablation protocol.

## Manual Rebuild Order

Run these commands manually in MATLAB from the project root:

```matlab
cd 04_ablation_study
run('finalize_ablation_results_sec64.m')
```

The main ablation run does not export PNG files by default. To intentionally
create optional ablation figures, call the function form with `saveFigures`
enabled:

```matlab
main_ablation_structural_sec64('full', false, true)
```

If the 150-row run-level CSV already exists and only the summary, paired table,
or paper workbook needs to be regenerated, use:

```matlab
cd 04_ablation_study
run('finalize_ablation_results_sec64.m')
```

This finalize script does not rerun path planning.

If the run-level CSV itself is missing or has an unexpected row count, run
`main_ablation_structural_sec64.m` first, then finalize.
