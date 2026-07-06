# Position-only Hysteresis Structural Ablation

`position_only_hysteresis` is part of the five-method ablation study in the
manuscript.

It keeps the same local complexity descriptor, logistic mapping, and
dual-threshold hysteresis used by the full planner. The intentional difference
is the search-state representation:

- Full: state key is `(voxel, mode)`
- Position-only hysteresis: state key is `voxel`

This variant tests whether a position-only state representation remains
sufficient when transition cost depends on hysteresis memory. It is not framed
as an efficiency-improvement test.

## Manuscript-facing Protocol

The active ablation protocol uses:

- `full`
- `position_only_hysteresis`
- `single_threshold`
- `no_hysteresis`
- `fixed_weight`

`wo_normalization` belongs to an old six-method protocol and is excluded from
submission.

## Manual Rebuild Order

Run these commands manually in MATLAB from the project root:

```matlab
cd 04_ablation_study
run('main_ablation_structural_sec64.m')
```

The obsolete development export scripts are not part of this package and are
not required for the manuscript-facing ablation workflow.
