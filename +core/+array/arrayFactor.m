function AF = arrayFactor(g, k, U, w)
%ARRAYFACTOR Complex array factor AF(u) = sum_n w_n exp(j k r_n . u).
%   AF = core.array.arrayFactor(g, k, U, w), U is M x 3 unit vectors.
%   All elements sit in the y-z plane (x = 0), so only u_y and u_z matter.
%   For lattice arrays the sum is done over the unique y and z coordinates:
%       AF = sum_i sum_j Ey(:,i) W(i,j) Ez(:,j),  W(i,j) = weight at (yU(i), zU(j))
%   which costs M*Ny*Nz instead of M*N exponentials; ring arrays (no shared
%   coordinates) use the direct sum.
B = core.array.basis(g, k, U);
AF = core.array.afFromBasis(B, g, w);
end
