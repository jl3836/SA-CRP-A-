# Result File Index

This index lists active result files or result locations in the cleaned
package. Old protocol archives are excluded from the submission package.
Some manuscript figures are generated directly by the manuscript-facing
plotting scripts or are included only in the manuscript file; this index lists
retained data tables, scripts, and result files available in the supplementary
package.

## General Notes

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

| Manuscript item | Active result files or locations |
| --- | --- |
| Table 1 | `01_main_astar_family/results/sec63_summary_low_medium_highonly_full.csv`; `01_main_astar_family/results/sec63_results_low_medium_highonly_full.csv` |
| Table 2 | `01_main_astar_family/results/sec63_vs_proposed_low_medium_highonly_full.csv` |
| Table 3 | `01_main_astar_family/results/sec63_summary_raw_low_medium_highonly_full.csv`; `01_main_astar_family/results/sec63_summary_post_low_medium_highonly_full.csv`; `01_main_astar_family/results/sec63_results_raw_low_medium_highonly_full.csv`; `01_main_astar_family/results/sec63_results_post_low_medium_highonly_full.csv` |
| Table 4 | `02_cross_family_comparison/results_cross_family_final/map_level_cross_family.csv`; `02_cross_family_comparison/results_cross_family_final/cross_summary_low_medium_highonly_full.csv`; `02_cross_family_comparison/results_cross_family_final/cross_results_low_medium_highonly_full.csv`; `02_cross_family_comparison/results_cross_family_final/rrt_star_runlevel.csv` |
| Table 5 | `02_cross_family_comparison/results_cross_family_final/friedman_penalizedCost_overall.csv`; `02_cross_family_comparison/results_cross_family_final/friedman_penalizedCost_by_density.csv` |
| Table 6 | `02_cross_family_comparison/results_cross_family_final/holm_posthoc_penalizedCost_overall.csv`; `02_cross_family_comparison/results_cross_family_final/holm_posthoc_penalizedCost_by_density.csv`; `02_cross_family_comparison/results_cross_family_final/proposed_vs_best_stochastic_penalizedCost.csv`; `02_cross_family_comparison/results_cross_family_final/win_tie_loss_penalizedCost.csv` |
| Table 7 | `03_semireal_city_cases/semireal_final/results/semireal_case_metrics.csv` (69 rows); `03_semireal_city_cases/semireal_final/results/semireal_summary_by_scene_method.csv` (15 rows); `03_semireal_city_cases/semireal_final/results/semireal_summary_across_scenes.csv` (5 rows). |
| Fig. 8 | `03_semireal_city_cases/cases/*/figures/semireal_path_comparison_ab.png`; `03_semireal_city_cases/cases/*/figures/semireal_path_comparison_ab.pdf` |
| Fig. 9 | `03_semireal_city_cases/cases/lujiazui/figures/semireal_adaptation_diagnostics_abc.png`; `03_semireal_city_cases/cases/lujiazui/figures/semireal_adaptation_diagnostics_abc.pdf` |
| Fig. 10 | `03_semireal_city_cases/cases/shenzhen_oct/figures/semireal_adaptation_diagnostics_abc.png`; `03_semireal_city_cases/cases/shenzhen_oct/figures/semireal_adaptation_diagnostics_abc.pdf` |
| Fig. 11 | `03_semireal_city_cases/cases/suzhou_jinji_west/figures/semireal_adaptation_diagnostics_abc.png`; `03_semireal_city_cases/cases/suzhou_jinji_west/figures/semireal_adaptation_diagnostics_abc.pdf` |
| Table 8 | `04_ablation_study/results_ablation/sec64_ablation_summary_medium_full.csv`; `04_ablation_study/results_ablation/sec64_ablation_paper_tables_medium_full.xlsx` |
| Table 9 | `05_state_augmentation_diagnostic/state_augmentation_diagnostic_summary.csv` |
| Fig. 13 | `05_state_augmentation_diagnostic/Fig13_state_augmentation_ab_comparison.png`; `05_state_augmentation_diagnostic/Fig13_state_augmentation_ab_comparison.pdf` |
| Table A.1 | Controlled voxelized urban-like scene generation parameters are documented in the module source/configuration files. |
| Table B.1 | Main-comparison algorithm parameters are documented in `01_main_astar_family/get_compare_params_sec63.m` and related module configuration files. |
| Table B.2 | Cross-paradigm baseline parameters are documented in `02_cross_family_comparison/get_compare_params_cross_family.m` and method-specific scripts. |
| Table B.3 | PSO/DE/GWO baseline parameters are documented in the cross-family baseline scripts. |
| Tables C.1-C.3 | `06_parameter_sensitivity/results/sec66_sensitivity_*_mediumonly_full.csv` |
| Table D.1 | `06_parameter_sensitivity/results/failure_penalty_sensitivity_tableD1.csv` (overall Friedman average ranks under different failure-penalty constants). |
| Table E.1 | `07_continuous_reference_interface/results/sec35_planning_execution_validation.csv` |
| Fig. E.1 | `07_continuous_reference_interface/figs/sec35_ref_vs_tracked_*.pdf` |

Regenerate missing or stale results only through the module scripts. Do not
edit CSV/XLSX rows manually.
