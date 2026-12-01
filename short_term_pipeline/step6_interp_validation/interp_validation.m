%INTERP_VALIDATION  Leave-one-sensor-out check of the interpolation model (task 3).
%
% Mirrors the competition files: 3 days of Tianjin data, the test site removed
% completely, 12 five-minute values on day 2 at 22:40-23:35 (time stamps mark
% interval ends). The other sensors KEEP their data inside the window, as in
% the real competition training file.
%   Held-out sites: static 1, 2, 5. Static 3 and 4 sit at the same spot as 1,
%   so they are removed too when 1 is held out. Static 6 drifts; it stays in
%   the training data (the model's site filter should catch it) but is never a
%   test site.
%   Noise: 0, 0.5, 1.0 x std of the training PM2.5, added to the training data.
% Run from the repo root:  run('short_term_pipeline/step6_interp_validation/interp_validation.m')

if ~exist('NWIN', 'var'), NWIN = Inf; end
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root, 'team_submission')); addpath(fileparts(mfilename('fullpath')));
S = load(fullfile(root, 'data', 'processed', 'devices_tianjin.mat'));
dev = S.dev; isSt = logical(S.is_static(:))';
holdouts = [1 2 5];
coloc = {[3 4], [], []};
noise = [0 0.5 1.0];
step = 5 / 1440;
t0s = floor(min(cellfun(@(D) D(1,1), dev))):floor(max(cellfun(@(D) D(end,1), dev))) - 3;
t0s = t0s(1:min(end, NWIN));

V = {'Kernel model (proposed)', struct()
     'Ablation: no drifting-site filter', struct('siteFilter', false)
     'Ablation: static sensors only', 'static_only'
     'Sensitivity: hs = 0.5 km', struct('hs', 0.5)
     'Sensitivity: hs = 3 km', struct('hs', 3)
     'Sensitivity: ht = 10 min', struct('ht', 10)
     'Sensitivity: ht = 60 min', struct('ht', 60)
     'Baseline: training mean', 'mean'
     'Baseline: nearest static sensor, same 5 min', 'nearest'
     'Baseline: IDW of static sensors, same 5 min', 'idw'};
nV = size(V, 1);
se = zeros(nV, numel(noise)); ss = zeros(1, numel(noise)); nOK = zeros(1, numel(noise));
perWin = [];   % [t0 holdout noise nrmse_proposed nrmse_nearest]

stLoc = zeros(numel(dev), 2);
for i = 1:numel(dev), stLoc(i, :) = median(dev{i}(:, 6:7), 1); end

tic
for t0 = t0s
    tq = t0 + 1 + (22*60 + 40) / 1440 + (0:11)' * step;      % interval ends
    win = cell(numel(dev), 1);
    for i = 1:numel(dev)
        D = dev{i}; win{i} = D(D(:,1) >= t0 & D(:,1) < t0 + 3, :);
    end
    for hi = 1:numel(holdouts)
        h = holdouts(hi);
        H = win{h}; y = nan(12, 1);
        for j = 1:12
            m = H(:,1) > tq(j) - step & H(:,1) <= tq(j); y(j) = mean(H(m, 5));
        end
        if any(~isfinite(y)), continue, end
        use = setdiff(1:numel(dev), [h coloc{hi}]);
        tr0 = vertcat(win{use});
        srcStatic = cell2mat(arrayfun(@(i) repmat(isSt(i), rows(win{i}), 1), use(:), 'UniformOutput', false));
        te = [tq, nan(12, 3), repmat(stLoc(h, :), 12, 1)];
        for q = 1:numel(noise)
            tr = tr0;
            if noise(q) > 0
                randn('seed', round(t0) * 10 + h); %#ok<RAND>
                tr(:, 5) = tr(:, 5) + noise(q) * std(tr0(:, 5)) * randn(rows(tr), 1);
            end
            P = nan(12, nV);
            for v = 1:nV
                o = V{v, 2};
                if isstruct(o)
                    P(:, v) = pm2d5_interp_model(tr, te, o);
                elseif strcmp(o, 'static_only')
                    P(:, v) = pm2d5_interp_model(tr(srcStatic, :), te, struct());
                elseif strcmp(o, 'mean')
                    P(:, v) = mean(tr(:, 5));
                else
                    P(:, v) = static_bins(tr(srcStatic, :), tq, step, stLoc(h, :), o);
                end
            end
            ok = all(isfinite(P), 2);
            se(:, q) = se(:, q) + sum((P(ok, :) - y(ok)).^2, 1)';
            ss(q) = ss(q) + sum(y(ok).^2); nOK(q) = nOK(q) + sum(ok);
            perWin(end+1, :) = [t0 h noise(q) sqrt(mean((P(:,1)-y).^2)/mean(y.^2)) sqrt(mean((P(:,9)-y).^2)/mean(y.^2))]; %#ok<AGROW>
        end
    end
    printf('%s done (%.0f s)\n', datestr(t0, 'dd-mmm'), toc); fflush(stdout);
end

nr = sqrt(se ./ ss);
printf('\nInterpolation, Tianjin, leave-one-sensor-out: %d windows x 3 held-out sites, %d values per noise level\n', numel(t0s), nOK(1));
printf('%-46s %8s %8s %8s\n', 'NRMSE', '0', '0.5s', '1.0s');
for v = 1:nV, printf('%-46s %8.3f %8.3f %8.3f\n', V{v, 1}, nr(v, :)); end
save(fullfile(root, 'short_term_pipeline', 'results', 'interp_validation.mat'), 'nr', 'V', 'noise', 'nOK', 'perWin', 't0s');

