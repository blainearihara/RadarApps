function AF = afFromBasis(B, g, w)
%AFFROMBASIS Array factor from a precomputed basis (see core.array.basis).
if strcmp(B.mode, 'separable')
    W = accumarray([g.iy(:) g.iz(:)], w(:), [numel(g.yU) numel(g.zU)]);
    AF = sum((B.Ey * W) .* B.Ez, 2);
else
    AF = B.E * w(:);
end
end
