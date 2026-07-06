function cfg = get_sec35_exec_config()
%GET_SEC35_EXEC_CONFIG Settings for the reference-trajectory interface check.

cfg = struct();

% Preferred representative maps for low / medium / high. The main script
% will automatically try other map IDs if the preferred one fails in the
% planning-to-execution chain.
cfg.representativeMapIds = [1 1 1];
cfg.maxRepresentativeTrials = 8;   % try at most this many map IDs per density
cfg.seedBase = 1000;
cfg.runMode = 'full';

% Continuous reference generation.
% The speed cap is deliberately set to an inspection-compatible range.
% The interface check is not a high-speed flight claim.
cfg.referenceDt = 0.25;            % s
cfg.segmentMinTime = 0.50;         % s
cfg.vMax = 8.0;                    % m/s, capped to match inspection-style missions
cfg.aMax = 8.0;                    % m/s^2
cfg.vzMax = 4.0;                   % m/s
cfg.maxTimeScaleIter = 6;
cfg.timeScaleGrow = 1.25;
cfg.minClearanceMeters = 0.0;      % extra sampling clearance requirement
cfg.turnKeepDeg = 5.0;             % keep nodes if turn angle exceeds this value
cfg.keepSpacingMeters = 80.0;      % also keep nodes if spacing since last key exceeds this value
cfg.minKeyNodeCount = 4;           % ensure low-curvature scenes still keep enough nodes

% Simple tracking controller.
cfg.trackDt = 0.05;                % 20 Hz
cfg.trackKp = [1.4 1.4 1.2];
cfg.trackKd = [2.2 2.2 1.8];
cfg.trackAMax = 10.0;              % m/s^2
cfg.trackVMax = 8.5;               % m/s, keep tracker close to the reference speed cap
cfg.trackVzMax = 4.5;              % m/s
cfg.goalTolMeters = 12.0;
end
