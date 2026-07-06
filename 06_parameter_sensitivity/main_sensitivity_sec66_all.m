clc; clear; close all;
runMode = 'full';
density = 'medium';
run_sensitivity_group_sec66('width', runMode, density);
run_sensitivity_group_sec66('klogistic', runMode, density);
run_sensitivity_group_sec66('cmid', runMode, density);
