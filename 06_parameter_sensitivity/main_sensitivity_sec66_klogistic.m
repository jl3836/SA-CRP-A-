clc; clear; close all;
% Auxiliary/debug script. This script is not the manuscript-facing entry point
% for the archived tables. Manuscript-facing results are provided by the
% finalized result CSV files and the documented reproduction scripts.
runMode = 'quick';
density = 'medium';
run_sensitivity_group_sec66('klogistic', runMode, density);
