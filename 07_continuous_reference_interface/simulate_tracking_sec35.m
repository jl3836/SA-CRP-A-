function trk = simulate_tracking_sec35(ref, occ, params, cfg)
%SIMULATE_TRACKING_SEC35 Simple position/velocity tracking check.

trk = struct('success', false, 'message', '', 't', [], 'pos', [], 'vel', [], 'accCmd', [], ...
    'refPos', [], 'errNorm', [], 'pathLength', NaN, 'minClearance', NaN, 'avgClearance', NaN, ...
    'meanTrackingError', NaN, 'maxTrackingError', NaN, 'finalPositionError', NaN, ...
    'completionTime', NaN, 'simTime', NaN);

if ~ref.success
    trk.message = 'Reference trajectory is invalid.';
    return;
end

tStart = tic;
refT = ref.t(:);
refPos = ensure_n_by_3(ref.pos, numel(refT), 'ref.pos');
refVel = ensure_n_by_3(ref.vel, numel(refT), 'ref.vel');
refAcc = ensure_n_by_3(ref.acc, numel(refT), 'ref.acc');
T = refT(end);
t = (0:cfg.trackDt:T)';
if t(end) < T
    t = [t; T]; %#ok<AGROW>
end

pref = interp1(refT, refPos, t, 'linear', 'extrap');
vref = interp1(refT, refVel, t, 'linear', 'extrap');
aref = interp1(refT, refAcc, t, 'linear', 'extrap');

N = numel(t);
pos = zeros(N,3);
vel = zeros(N,3);
accCmd = zeros(N,3);
errNorm = zeros(N,1);

pos(1,:) = pref(1,:);
vel(1,:) = vref(1,:);

for k = 1:N-1
    e = pref(k,:) - pos(k,:);
    ed = vref(k,:) - vel(k,:);
    a = aref(k,:) + cfg.trackKp .* e + cfg.trackKd .* ed;
    an = norm(a);
    if an > cfg.trackAMax
        a = a * (cfg.trackAMax / an);
    end
    accCmd(k,:) = a;

    dt = t(k+1) - t(k);
    vel(k+1,:) = vel(k,:) + a * dt;
    vmag = norm(vel(k+1,:));
    if vmag > cfg.trackVMax
        vel(k+1,:) = vel(k+1,:) * (cfg.trackVMax / vmag);
    end
    vel(k+1,3) = max(-cfg.trackVzMax, min(cfg.trackVzMax, vel(k+1,3)));
    pos(k+1,:) = pos(k,:) + vel(k+1,:) * dt;

    errNorm(k) = norm(e);
end
errNorm(end) = norm(pref(end,:) - pos(end,:));
accCmd(end,:) = accCmd(end-1,:);

[isFeasible, minClr, avgClr] = validate_tracked_trajectory(pos, occ, params);
finalErr = norm(pos(end,:) - pref(end,:));

trk.success = isFeasible && (finalErr <= cfg.goalTolMeters);
trk.message = ternary(trk.success, 'ok', 'tracking failed feasibility or terminal tolerance');
trk.t = t;
trk.pos = pos;
trk.vel = vel;
trk.accCmd = accCmd;
trk.refPos = pref;
trk.errNorm = errNorm;
trk.pathLength = sum(sqrt(sum(diff(pos,1,1).^2,2)));
trk.minClearance = minClr;
trk.avgClearance = avgClr;
trk.meanTrackingError = mean(errNorm);
trk.maxTrackingError = max(errNorm);
trk.finalPositionError = finalErr;
trk.completionTime = T;
trk.simTime = toc(tStart);
end

function [ok, minClr, avgClr] = validate_tracked_trajectory(posMeters, occ, params)
ok = true;
minClr = inf;
avgClr = NaN;
allClr = zeros(size(posMeters,1),1);
ptsVoxel = round(posMeters / params.resolution);
ptsVoxel = max(ptsVoxel, 1);
ptsVoxel(:,1) = min(ptsVoxel(:,1), size(occ,1));
ptsVoxel(:,2) = min(ptsVoxel(:,2), size(occ,2));
ptsVoxel(:,3) = min(ptsVoxel(:,3), size(occ,3));
for i = 1:size(ptsVoxel,1)
    if ~point_is_feasible_cmp(occ, ptsVoxel(i,:), params)
        ok = false;
        return;
    end
    clr = get_point_clearance_cmp(occ, ptsVoxel(i,:), params);
    allClr(i) = clr;
    minClr = min(minClr, clr);
end
for i = 2:size(ptsVoxel,1)
    if ~line_is_free_cmp(occ, ptsVoxel(i-1,:), ptsVoxel(i,:), params)
        ok = false;
        return;
    end
end
avgClr = mean(allClr);
end


function A = ensure_n_by_3(A, n, name)
if isempty(A)
    error('%s is empty.', name);
end
if size(A,1) == n && size(A,2) == 3
    return;
end
if size(A,2) == n && size(A,1) == 3
    A = A.';
    return;
end
error('%s must be of size N-by-3 or 3-by-N with N = numel(ref.t).', name);
end

function y = ternary(cond, a, b)
if cond, y = a; else, y = b; end
end
