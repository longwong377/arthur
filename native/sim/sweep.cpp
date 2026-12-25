// The same answer as sweepVoxels, found faster: whole rows of voxels that cannot touch the blade are never looked at.
// Every voxel that might be touched still goes through the exact test, so fights come out bit for bit the same.
#include "world.h"
#include <algorithm>
#include <cmath>
namespace lamp {
// Which chunks of a model hold anything, and where each bone's chunks lie. Things only ever lose voxels, so this stays true for good.
SweepIndex::SweepIndex(const Volume &V) { parts.resize(V.parts.size()); for (size_t pi = 0; pi < V.parts.size(); ++pi) { const Part &P = V.parts[pi]; for (int b = 0; b < 16; ++b) { parts[pi].lo[b] = Vec3::sReplicate(1e9f); parts[pi].hi[b] = Vec3::sReplicate(-1e9f); }
  for (int z = 0; z < P.c[2]; ++z) for (int y = 0; y < P.c[1]; ++y) for (int x = 0; x < P.c[0]; ++x) { const Chunk *k = P.ch[P.ci(x, y, z)].get(); if (!k || !k->count) continue; Vec3 c = P.pos(x * 16 + 8, y * 16 + 8, z * 16 + 8); int bones = k->bones; parts[pi].list.push_back({x, y, z, bones, c}); for (int b = 0; b < 16; ++b) if (bones >> b & 1) { parts[pi].lo[b] = Vec3::sMin(parts[pi].lo[b], c); parts[pi].hi[b] = Vec3::sMax(parts[pi].hi[b], c); } } } }

void sweepFast(const SweepIndex &X, const Volume &V, const SkinPose &pose, const Sweep &s, int obj, std::vector<Hit> &out) {
  Vec3 T[2][3] = {{s.a0, s.b0, s.b1}, {s.a0, s.b1, s.a1}}; Vec3 lo = Vec3::sMin(Vec3::sMin(s.a0, s.b0), Vec3::sMin(s.a1, s.b1)), hi = Vec3::sMax(Vec3::sMax(s.a0, s.b0), Vec3::sMax(s.a1, s.b1));
  struct Tri { Vec3 a, n, e0, e1; float d00, d01, d11, inv; bool ok; } t[2];
  for (int k = 0; k < 2; ++k) { Tri &q = t[k]; q.a = T[k][0]; q.e0 = T[k][1] - T[k][0]; q.e1 = T[k][2] - T[k][0]; q.n = q.e0.Cross(q.e1); float l = q.n.Length(); q.ok = l > 1e-8f; if (!q.ok) continue; q.n /= l; q.d00 = q.e0.Dot(q.e0); q.d01 = q.e0.Dot(q.e1); q.d11 = q.e1.Dot(q.e1); q.inv = 1 / std::max(1e-12f, q.d00 * q.d11 - q.d01 * q.d01); }
  Vec3 mv = ((s.a1 - s.a0) + (s.b1 - s.b0)) * .5f; if (mv.Length() < 1e-6f || (!t[0].ok && !t[1].ok)) return;
  Vec3 bl = s.b0 - s.a0; float bll = bl.LengthSq(); Vec3 C = (lo + hi) * .5f; float R = (hi - lo).Length() * .5f; Vec3 ax[4]; float lim[4][2]; for (int j = 0; j < 2; ++j) ax[j] = t[j].ok ? t[j].n : Vec3::sZero(); ax[3] = bll > 1e-9f ? bl / std::sqrt(bll) : mv.Normalized(); ax[2] = (mv - ax[3] * mv.Dot(ax[3])).NormalizedOr(ax[3]);
  for (int m = 2; m < 4; ++m) { lim[m][0] = 1e9f; lim[m][1] = -1e9f; for (auto &q : t) if (q.ok) for (int c = 0; c < 3; ++c) { float u = c == 1 ? 1.045f : -.025f, v = c == 2 ? 1.045f : -.025f, d = (q.a + q.e0 * u + q.e1 * v).Dot(ax[m]); lim[m][0] = std::min(lim[m][0], d); lim[m][1] = std::max(lim[m][1], d); } } // where the strip lies: across it, and along the blade
  Vec3 cs[16]; for (int b = 0; b < 16; ++b) cs[b] = pose.m[b].InversedRotationTranslation() * C;
  for (int pi = 0; pi < (int)V.parts.size(); ++pi) { const Part &P = V.parts[pi]; float half = std::max(s.half, P.v * .62f), rad = P.v * 8 * 1.74f + half, far2 = (R + rad * 1.15f + 1e-3f) * (R + rad * 1.15f + 1e-3f), h = half + 1e-4f;
    int reach = 0; for (int b = 0; b < 16; ++b) { Vec3 q = Vec3::sMax(X.parts[pi].lo[b], Vec3::sMin(cs[b], X.parts[pi].hi[b])); if ((q - cs[b]).LengthSq() < far2) reach |= 1 << b; } if (!reach) continue;
    float k0[16][4], kx[16][4], ky[16][4], kz[16][4], L[4][2]; bool made[16] = {false}; // how far a voxel lies along each of these directions: a straight line through its row
    for (int j = 0; j < 2; ++j) { L[j][0] = -h; L[j][1] = h; L[j + 2][0] = lim[j + 2][0] - h; L[j + 2][1] = lim[j + 2][1] + h; }
    auto plane = [&](int b) { made[b] = true; Vec3 o = pose.m[b] * P.pos(0, 0, 0), x = pose.m[b].GetColumn3(0) * P.v, y = pose.m[b].GetColumn3(1) * P.v, z = pose.m[b].GetColumn3(2) * P.v; for (int j = 0; j < 4; ++j) { k0[b][j] = (j < 2 ? o - t[j].a : o).Dot(ax[j]); kx[b][j] = x.Dot(ax[j]); ky[b][j] = y.Dot(ax[j]); kz[b][j] = z.Dot(ax[j]); } };
    for (auto &K : X.parts[pi].list) { if (!(K.bones & reach)) continue; const int cx = K.x, cy = K.y, cz = K.z; const Chunk *k = P.ch[P.ci(cx, cy, cz)].get(); if (!k || !k->count) continue;
      Vec3 cb = K.c; bool near = false;
      for (int b = 0; b < 16 && !near; ++b) if (k->bones >> b & 1 && (cb - cs[b]).LengthSq() < far2) { Vec3 c = pose.m[b] * cb; Vec3 q = Vec3::sMax(lo, Vec3::sMin(c, hi)); if ((q - c).LengthSq() < rad * rad * 1.3f) for (int j = 0; j < 2; ++j) if (!t[j].ok || std::abs((c - t[j].a).Dot(t[j].n)) < rad * 1.15f) near = true; }
      if (!near) continue; int bs[16], nb = 0; for (int b = 0; b < 16; ++b) if (k->bones >> b & 1) { bs[nb++] = b; if (!made[b]) plane(b); }
      auto slab = [&](int z) { for (int j = 2; j < 4; ++j) { float mn = 1e9f, mx = -1e9f; for (int i = 0; i < nb; ++i) { int b = bs[i]; float r = k0[b][j] + kx[b][j] * (cx * 16) + ky[b][j] * (cy * 16) + kz[b][j] * z, u = kx[b][j] * 15, v = ky[b][j] * 15; mn = std::min(mn, r + std::min(0.f, u) + std::min(0.f, v)); mx = std::max(mx, r + std::max(0.f, u) + std::max(0.f, v)); } if (mn > L[j][1] || mx < L[j][0]) return false; } return true; };
      for (int iz = 0; iz < 16; ++iz) if (slab(cz * 16 + iz)) for (int iy = 0; iy < 16; ++iy) { int y = cy * 16 + iy, z = cz * 16 + iz, x0 = cx * 16; float row[16][4];
        auto span = [&](int j, int &p, int &q) { float mn = 1e9f, mx = -1e9f; for (int i = 0; i < nb; ++i) { int b = bs[i]; float r = k0[b][j] + kx[b][j] * x0 + ky[b][j] * y + kz[b][j] * z, r1 = r + kx[b][j] * 15; row[b][j] = r; mn = std::min(mn, std::min(r, r1)); mx = std::max(mx, std::max(r, r1)); }
          p = 0; q = 15; if (mn > L[j][1] || mx < L[j][0]) return false; if (nb == 1 && std::abs(kx[bs[0]][j]) > 1e-7f) { float iv = 1 / kx[bs[0]][j], u = (L[j][0] - row[bs[0]][j]) * iv, v = (L[j][1] - row[bs[0]][j]) * iv; if (u > v) std::swap(u, v); p = std::max(0, (int)std::floor(std::max(u, -1.f))); q = std::min(15, (int)std::ceil(std::min(v, 16.f))); } return p <= q; };
        int p2, q2, p3, q3; if (!span(2, p2, q2) || !span(3, p3, q3)) continue; int a = 16, e_ = -1; for (int j = 0; j < 2; ++j) { int p, q; if (t[j].ok && span(j, p, q)) { a = std::min(a, p); e_ = std::max(e_, q); } } a = std::max(a, std::max(p2, p3)); e_ = std::min(e_, std::min(q2, q3));
        for (int ix = a; ix <= e_; ++ix) { int i = ix | iy << 4 | iz << 8; if (!k->pal[i]) continue;
          if (nb > 1) { int b = k->bn[i] & 15, c = k->bn[i] >> 4; float w = k->w[i] / 127.f; auto at = [&](int j) { float d = row[b][j] + kx[b][j] * ix; return k->w[i] ? d * (1 - w) + (row[c][j] + kx[c][j] * ix) * w : d; }; float d = at(2); if (d < L[2][0] || d > L[2][1]) continue; if (!((t[0].ok && std::abs(at(0)) <= h) || (t[1].ok && std::abs(at(1)) <= h))) continue; }
          Vec3 w = skinPos(pose, k->bn[i], k->w[i], P.pos(x0 + ix, y, z));
          for (int j = 0; j < 2; ++j) { const Tri &q = t[j]; if (!q.ok) continue; Vec3 d = w - q.a; float ds = d.Dot(q.n); if (std::abs(ds) > half) continue; float u = d.Dot(q.e0), v = d.Dot(q.e1); float b1 = (q.d11 * u - q.d01 * v) * q.inv, b2 = (q.d00 * v - q.d01 * u) * q.inv; const float e = -.02f; if (b1 < e || b2 < e || b1 + b2 > 1 - e) continue;
            float al = bll > 1e-9f ? std::min(1.f, std::max(0.f, (w - s.a0).Dot(bl) / bll)) : 0; Vec3 p0 = s.a0 + bl * al, p1 = s.a1 + (s.b1 - s.a1) * al; Vec3 m = p1 - p0; float L = m.LengthSq(); float ss = L > 1e-10f ? (w - p0).Dot(m) / L : 0;
            out.push_back({ss, obj, pi, (uint32_t)(P.ci(cx, cy, cz) * CV + i), k->pal[i], w}); break; } } } } }
}
} // namespace lamp
