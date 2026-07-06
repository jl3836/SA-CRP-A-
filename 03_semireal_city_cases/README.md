# 03_semireal_city_cases - Semi-real OSM City Cases

This module contains the semi-real city scenario workflow for manuscript Table
7, Fig. 8, and Figs. 9-11. The cleanup does not require rerunning the
path-planning experiments; final summaries are regenerated from retained
run-level CSV files. CSV/XLSX values must not be edited manually.

## Protocol

```text
SA-CRP-A*: 1 run per scene
ARA*: 1 run per scene
CHOMP: 1 run per scene
ACO: 10 runs per scene
GWO: 10 runs per scene
Expected source rows per scene: 23
Expected final run-level rows: 69
Expected summary_by_scene_method rows: 15
Expected across-scene summary rows: 5
```

The retained scene-level source CSV files use `ara_astar` as a legacy/source
method ID for ARA*. Final summaries normalize that source ID to the canonical
method ID `ara_star`; both IDs correspond to the display name `ARA*`.

Scenes:

- Lujiazui
- Shenzhen OCT
- Suzhou Jinji Lake West

The source scene metrics are stored under `cases/*/results/*_metrics.csv`.
Each scene-level metrics file must contain 23 run-level rows before the final
package can be rebuilt.

## Active Final Package

The active final package should contain:

- `semireal_final/results/semireal_case_metrics.csv`
- `semireal_final/results/semireal_summary_by_scene_method.csv`
- `semireal_final/results/semireal_summary_across_scenes.csv`

The active final package currently exists and matches the cleaned protocol:

- `semireal_case_metrics.csv`: 69 rows
- `semireal_summary_by_scene_method.csv`: 15 rows
- `semireal_summary_across_scenes.csv`: 5 rows

Old 42-row protocol outputs are excluded from the submission package and must
not be used for manuscript Table 7.

## Manual Rebuild Order

If authors intentionally need to rebuild the final package from scene-level
source metrics, run `run_finalize_semireal_results.m`. If the scene-level
source metrics need to be regenerated first, authors should run the case
experiments through `run_semireal_all_cases.m` before finalizing. The cleanup
did not perform those experiment steps.
