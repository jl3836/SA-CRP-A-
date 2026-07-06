function ref = build_continuous_reference_sec35(finalPath, occ, params, cfg)
%BUILD_CONTINUOUS_REFERENCE_SEC35 Continuous reference generation from final path.

ref = struct('success', false, 'message', '', 'keyPathVoxel', [], 'keyPathMeters', [], ...
    'tNodes', [], 't', [], 'pos', [], 'vel', [], 'acc', [], 'T', NaN, 'dt', cfg.referenceDt, ...
    'pathLength', NaN, 'minClearance', NaN, 'avgClearance', NaN, 'maxSpeed', NaN, 'maxAccel', NaN, 'maxVz', NaN, ...
    'generationTime', NaN, 'mode', '');

if isempty(finalPath) || size(finalPath,1) < 2
    ref.message = 'Empty final path.';
    return;
end

finalPath = remove_duplicate_rows_local(finalPath);
tStart = tic;
keyPathVoxel = extract_key_nodes_sec35(finalPath, cfg, params.resolution);
keyPathMeters = keyPathVoxel * params.resolution;

if size(keyPathMeters,1) < 2
    ref.message = 'Not enough key nodes.';
    return;
end

seg = diff(keyPathMeters, 1, 1);
L = sqrt(sum(seg.^2, 2));
dz = abs(seg(:,3));
baseDt = max([L / cfg.vMax, sqrt(2*L / max(cfg.aMax, eps)), dz / max(cfg.vzMax, eps)], [], 2);
baseDt = max(baseDt, cfg.segmentMinTime);

success = false;
modeUsed = '';
for modeId = 1:2
    % 1) smooth pchip reference; 2) piecewise-linear fallback
    if modeId == 1 && size(keyPathMeters,1) < 3
        continue;
    end
    scale = 1.0;
    for it = 1:cfg.maxTimeScaleIter
        segDt = baseDt * scale;
        tNodes = [0; cumsum(segDt)];
        T = tNodes(end);
        if T <= 0
            scale = scale * cfg.timeScaleGrow;
            continue;
        end
        t = (0:cfg.referenceDt:T)';
        if t(end) < T
            t = [t; T]; %#ok<AGROW>
        end

        try
            if modeId == 1
                pos = generate_pchip_reference(keyPathMeters, tNodes, t);
                modeUsed = 'pchip';
            else
                pos = generate_piecewise_linear_reference(keyPathMeters, tNodes, t);
                modeUsed = 'piecewise_linear';
            end
        catch ME
            if modeId == 1
                % fall through to linear fallback after the loop
                pos = [];
            else
                ref.message = sprintf('Reference generation failed: %s', ME.message);
                ref.generationTime = toc(tStart);
                return;
            end
        end

        if isempty(pos) || size(pos,1) ~= numel(t) || size(pos,2) ~= 3
            scale = scale * cfg.timeScaleGrow;
            continue;
        end

        vel = local_gradient(pos, t);
        acc = local_gradient(vel, t);

        [isOk, minClr, avgClr] = validate_continuous_reference(pos, occ, params, cfg);
        speed = sqrt(sum(vel.^2, 2));
        accel = sqrt(sum(acc.^2, 2));
        maxSpeed = max(speed);
        maxAccel = max(accel);
        maxVz = max(abs(vel(:,3)));

        if isOk && maxSpeed <= 1.02*cfg.vMax && maxAccel <= 1.05*cfg.aMax && maxVz <= 1.02*cfg.vzMax
            success = true;
            break;
        end
        scale = scale * cfg.timeScaleGrow;
    end
    if success
        break;
    end
end

if ~success
    ref.message = 'Failed to generate a valid continuous reference within the time-scaling budget.';
    ref.generationTime = toc(tStart);
    return;
end

ref.success = true;
ref.message = 'ok';
ref.mode = modeUsed;
ref.keyPathVoxel = keyPathVoxel;
ref.keyPathMeters = keyPathMeters;
ref.tNodes = tNodes;
ref.t = t;
ref.pos = pos;
ref.vel = vel;
ref.acc = acc;
ref.T = T;
ref.pathLength = sum(sqrt(sum(diff(pos,1,1).^2,2)));
ref.minClearance = minClr;
ref.avgClearance = avgClr;
ref.maxSpeed = maxSpeed;
ref.maxAccel = maxAccel;
ref.maxVz = maxVz;
ref.generationTime = toc(tStart);
end

function pos = generate_pchip_reference(keyPathMeters, tNodes, t)
px = pchip(tNodes, keyPathMeters(:,1)');
py = pchip(tNodes, keyPathMeters(:,2)');
pz = pchip(tNodes, keyPathMeters(:,3)');
xRef = ppval(px, t); xRef = xRef(:);
yRef = ppval(py, t); yRef = yRef(:);
zRef = ppval(pz, t); zRef = zRef(:);
pos = [xRef, yRef, zRef];
end

function pos = generate_piecewise_linear_reference(keyPathMeters, tNodes, t)
N = numel(t);
pos = zeros(N,3);
for j = 1:3
    pos(:,j) = interp1(tNodes, keyPathMeters(:,j), t, 'linear', 'extrap');
end
end

function G = local_gradient(Y, t)
G = zeros(size(Y));
if size(Y,1) < 2
    return;
end
for j = 1:size(Y,2)
    G(:,j) = gradient(Y(:,j), t);
end
end

function [ok, minClr, avgClr] = validate_continuous_reference(posMeters, occ, params, cfg)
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
    if clr < cfg.minClearanceMeters - 1e-9
        ok = false;
        return;
    end
end
for i = 2:size(ptsVoxel,1)
    if ~line_is_free_cmp(occ, ptsVoxel(i-1,:), ptsVoxel(i,:), params)
        ok = false;
        return;
    end
end
avgClr = mean(allClr);
end

function A = remove_duplicate_rows_local(A)
if isempty(A) || size(A,1) < 2
    return;
end
mask = [true; any(diff(A,1,1) ~= 0, 2)];
A = A(mask,:);
end
