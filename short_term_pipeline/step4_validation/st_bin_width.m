%ST_BIN_WIDTH  Sensitivity of the short-term model to the bin width (bin_min).
% Same design as st_validate.m: leave-one-sensor-out over the Foshan static
% sensors, a forecast every 3 h, development half = first half of the origins,
% test half = second half. tau stays at 2 min.
% Run from the repo root:  run('short_term_pipeline/step4_validation/st_bin_width.m')
if exist('st_paths', 'file') ~= 2
    addpath(fileparts(fileparts(mfilename('fullpath'))));
end
P = st_paths();
NOISE = [0 0.5 1.0];
BINS = [5 10 20 30];
S = load(fullfile(P.processed, 'devices_foshan.mat'));
dev = S.dev; is_static = logical(S.is_static); st = find(is_static);
tStart = floor(min(cellfun(@(D) D(1,1), dev)));
tEnd   = floor(max(cellfun(@(D) D(end,1), dev)));
starts = (tStart + 3):(1/8):(tEnd - 0.2);
isDev = starts < starts(1) + (starts(end) - starts(1)) / 2;
nB = numel(BINS); nO = numel(starts);
R = struct('dev', nan(nB, numel(NOISE)), 'test', nan(nB, numel(NOISE)));
for q = 1:numel(NOISE)
    SE = nan(nB, nO); SS = nan(1, nO);
    for i = 1:nO
        t0 = starts(i); se = zeros(nB, 1); ss = 0; got = false;
        for h = st
            [tr, te, y] = make_task(dev, is_static, 1, t0, h, NOISE(q), round(t0*100) + h);
            if any(~isfinite(y)) || isempty(tr), continue; end
            for b = 1:nB
                p = pm_short_term(tr, te, struct('tau_min', 2, 'bin_min', BINS(b)));
                se(b) = se(b) + sum((p - y).^2);
            end
            ss = ss + sum(y.^2); got = true;
        end
        if got, SE(:, i) = se; SS(i) = ss; end
    end
    d = isDev & isfinite(SS); t = ~isDev & isfinite(SS);
    R.dev(:, q)  = sqrt(sum(SE(:, d), 2) / sum(SS(d)));
    R.test(:, q) = sqrt(sum(SE(:, t), 2) / sum(SS(t)));
    fprintf('noise %.1f done\n', NOISE(q));
end
fprintf('\nBin width sensitivity (tau = 2 min), NRMSE at noise 0 / 0.5 / 1.0 sigma\n');
fprintf('%-8s %-24s %-24s\n', 'bin', 'development half', 'test half');
for b = 1:nB
    fprintf('%-8s %.4f %.4f %.4f    %.4f %.4f %.4f\n', sprintf('%d min', BINS(b)), R.dev(b, :), R.test(b, :));
end
save(fullfile(P.results, 'bin_width.mat'), 'R', 'BINS', 'NOISE');
