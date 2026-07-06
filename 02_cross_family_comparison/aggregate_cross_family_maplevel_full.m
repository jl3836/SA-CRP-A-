% Rebuild final cross-family map-level outputs and statistical tables.
% This wrapper reads retained run-level/map-level CSV files only.

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    scriptDir = pwd;
end
run(fullfile(scriptDir, 'run_finalize_cross_family_results.m'));
