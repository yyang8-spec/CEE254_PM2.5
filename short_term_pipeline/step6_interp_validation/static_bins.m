function p = static_bins(tr, tq, step, loc, how)
% value of each static site in the same 5-min interval, then nearest or 1/d^2
[u, ~, g] = unique(round(tr(:, 6:7) * 1e4), 'rows');
nS = rows(u); vals = nan(numel(tq), nS); ll = zeros(nS, 2);
for s = 1:nS
    k = g == s; T = tr(k, 1); X = tr(k, 5); ll(s, :) = median(tr(k, 6:7), 1);
    for j = 1:numel(tq)
        m = T > tq(j) - step & T <= tq(j); if any(m), vals(j, s) = mean(X(m)); end
    end
end
d = sqrt(((ll(:,1) - loc(1)) * 110.57).^2 + ((ll(:,2) - loc(2)) * 111.32 * cosd(loc(1))).^2)';
p = nan(numel(tq), 1);
for j = 1:numel(tq)
    a = isfinite(vals(j, :)); if ~any(a), continue, end
    if strcmp(how, 'nearest')
        [~, k] = min(d + 1e9 * ~a); p(j) = vals(j, k);
    else
        w = 1 ./ max(d(a), 0.2).^2; p(j) = sum(w .* vals(j, a)) / sum(w);
    end
end
end
