# Environment

## MATLAB

The package is written for MATLAB with table, graphics, MAT-file, and spreadsheet
I/O support. Use a recent MATLAB release with `readtable`, `writetable`,
`writecell`, `writematrix`, `containers.Map`, and recursive `dir` support.
MATLAB R2022b or later is recommended for rerunning the scripts, whereas the
reported manuscript experiments were executed in MATLAB R2025a.

The reported experiments in the manuscript were executed in MATLAB R2025a on a
workstation equipped with an Intel(R) Core(TM) Ultra 9 275HX CPU, 32 GB RAM, and
64-bit Microsoft Windows 11. No explicit MATLAB parallel-computing constructs,
including `parfor`, `parpool`, `spmd`, or `batch`, and no `gpuArray`-based GPU
execution were used in the reported experiments.

Image Processing Toolbox is recommended for distance-transform and
connected-component operations. Some source files may use functions such as
`bwdist`, `bwconncomp`, and `labelmatrix`, which are normally provided by Image
Processing Toolbox. Some fallback routines may be provided in selected modules,
but the reported experiments were prepared and verified under an environment
with Image Processing Toolbox available.

For a quick, read-only environment and retained-file sanity check, run this from
the package root:

```matlab
check_submission_package
```

This check reports whether Image Processing Toolbox appears available, but a
missing toolbox is reported as a warning rather than an immediate package
failure.

## Operating System

The package uses relative paths through `get_project_root.m` and
`add_project_paths.m`. It should run on Windows, macOS, or Linux when MATLAB has
write access to the package directory for regenerated outputs.

## Expected Inputs

The active package already includes retained CSV, MAT, PNG, PDF, and XLSX result
artifacts needed for inspection. Full reruns create or overwrite module-local
result folders.

## Randomness

Benchmark scripts use fixed map IDs and seeds encoded in the module scripts and
retained result files. When rerunning experiments, keep the same scripts and
seed schedule unless intentionally producing a new experimental run.
