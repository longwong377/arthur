// The same answer as sweepVoxels, found faster: whole rows of voxels that cannot touch the blade are never looked at.
// Every voxel that might be touched still goes through the exact test, so fights come out bit for bit the same.
#include "world.h"
#include <algorithm>
#include <cmath>
namespace lamp {
void sweepFast(const Volume &V, const SkinPose &pose, const Sweep &s, int obj, std::vector<Hit> &out) {
  Vec3 T[2][3] = {{s.a0, s.b0, s.b1}, {s.a0, s.b1, s.a1}}; Vec3 lo = Vec3::sMin(Vec3::sMin(s.a0, s.b0), Vec3::sMin(s.a1, s.b1)), hi = Vec3::sMax(Vec3::sMax(s.a0, s.b0), Vec3::sMax(s.a1, s.b1));
  struct Tri { Vec3 a, n, e0, e1; float d00, d01, d11, inv; bool ok; } t[2];
  for (int k = 0; k < 2; ++k) { Tri &q = t[k]; q.a = T[k][0]; q.e0 = T[k][1] - T[k][0]; q.e1 = T[k][2] - T[k][0]; q.n = q.e0.Cross(q.e1); float l = q.n.Length(); q.ok = l > 1e-8f; if (!q.ok) continue; q.n /= l; q.d00 = q.e0.Dot(q.e0); q.d01 = q.e0.Dot(q.e1); q.d11 = q.e1.Dot(q.e1); q.inv = 1 / std::max(1e-12f, q.d00 * q.d11 - q.d01 * q.d01); }
  Vec3 mv = ((s.a1 - s.a0) + (s.b1 - s.b0)) * .5f; if (mv.Length() < 1e-6f || (!t[0].ok && !t[1].ok)) return;
  Vec3 bl = s.b0 - s.a0; float bll = bl.LengthSq(); Vec3 C = (lo + hi) * .5f; float R = (hi - lo).Length() * .5f; Vec3 cs[16]; for (int b = 0; b < 16; ++b) cs[b] = pose.m[b].InversedRotationTranslation() * C;
  for (int pi = 0; pi < (int)V.parts.size(); ++pi) { const Part &P = V.parts[pi]; float half = std::max(s.half, P.v * .62f), rad = P.v * 8 * 1.74f + half, far2 = (R + rad * 1.15f + 1e-3f) * (R + rad * 1.15f + 1e-3f), h = half + 1e-4f;
    float k0[16][2], kx[16][2], ky[16][2], kz[16][2]; bool made[16] = {false}; // how far a voxel is from each triangle's plane, as a line through its row
    auto plane = [&](int b) { made[b] = true; Vec3 o = pose.m[b] * P.pos(0, 0, 0), x = pose.m[b].GetColumn3(0) * P.v, y = pose.m[b].GetColumn3(1) * P.v, z = pose.m[b].GetColumn3(2) * P.v; for (int j = 0; j < 2; ++j) if (t[j].ok) { k0[b][j] = (o - t[j].a).Dot(t[j].n); kx[b][j] = x.Dot(t[j].n); ky[b][j] = y.Dot(t[j].n); kz[b][j] = z.Dot(t[j].n); } };
    for (int cz = 0; cz < P.c[2]; ++cz) for (int cy = 0; cy < P.c[1]; ++cy) for (int cx = 0; cx < P.c[0]; ++cx) { const Chunk *k = P.ch[P.ci(cx, cy, cz)].get(); if (!k || !k->count) continue;
      Vec3 cb = P.pos(cx * 16 + 8, cy * 16 + 8, cz * 16 + 8); bool near = false;
      for (int b = 0; b < 16 && !near; ++b) if (k->bones >> b & 1 && (cb - cs[b]).LengthSq() < far2) { Vec3 c = pose.m[b] * cb; Vec3 q = Vec3::sMax(lo, Vec3::sMin(c, hi)); if ((q - c).LengthSq() < rad * rad * 1.3f) for (int j = 0; j < 2; ++j) if (!t[j].ok || std::abs((c - t[j].a).Dot(t[j].n)) < rad * 1.15f) near = true; }
      if (!near) continue; int bs[16], nb = 0; for (int b = 0; b < 16; ++b) if (k->bones >> b & 1) { bs[nb++] = b; if (!made[b]) plane(b); }
      for (int iz = 0; iz < 16; ++iz) for (int iy = 0; iy < 16; ++iy) { int y = cy * 16 + iy, z = cz * 16 + iz, x0 = cx * 16; float row[16][2]; int a = 16, e_ = -1;
        for (int j = 0; j < 2; ++j) { if (!t[j].ok) continue; float mn = 1e9f, mx = -1e9f; for (int i = 0; i < nb; ++i) { int b = bs[i]; float r = k0[b][j] + kx[b][j] * x0 + ky[b][j] * y + kz[b][j] * z, r1 = r + kx[b][j] * 15; row[b][j] = r; mn = std::min(mn, std::min(r, r1)); mx = std::max(mx, std::max(r, r1)); }
          if (mn > h || mx < -h) continue; int p = 0, q = 15; if (nb == 1 && std::abs(kx[bs[0]][j]) > 1e-7f) { float iv = 1 / kx[bs[0]][j], u = (-h - row[bs[0]][j]) * iv, v = (h - row[bs[0]][j]) * iv; if (u > v) std::swap(u, v); p = std::max(0, (int)std::floor(u)); q = std::min(15, (int)std::ceil(v)); } a = std::min(a, p); e_ = std::max(e_, q); }
        for (int ix = a; ix <= e_; ++ix) { int i = ix | iy << 4 | iz << 8; if (!k->pal[i]) continue;
          if (nb > 1) { int b = k->bn[i] & 15, c = k->bn[i] >> 4; float w = k->w[i] / 127.f; bool may = false; for (int j = 0; j < 2 && !may; ++j) if (t[j].ok) { if (!made[b]) plane(b), row[b][0] = k0[b][0] + kx[b][0] * x0 + ky[b][0] * y + kz[b][0] * z, row[b][1] = k0[b][1] + kx[b][1] * x0 + ky[b][1] * y + kz[b][1] * z; float d = row[b][j] + kx[b][j] * ix; if (k->w[i]) d = d * (1 - w) + (row[c][j] + kx[c][j] * ix) * w; may = std::abs(d) <= h; } if (!may) continue; }
          Vec3 w = skinPos(pose, k->bn[i], k->w[i], P.pos(x0 + ix, y, z));
          for (int j = 0; j < 2; ++j) { const Tri &q = t[j]; if (!q.ok) continue; Vec3 d = w - q.a; float ds = d.Dot(q.n); if (std::abs(ds) > half) continue; float u = d.Dot(q.e0), v = d.Dot(q.e1); float b1 = (q.d11 * u - q.d01 * v) * q.inv, b2 = (q.d00 * v - q.d01 * u) * q.inv; const float e = -.02f; if (b1 < e || b2 < e || b1 + b2 > 1 - e) continue;
            float al = bll > 1e-9f ? std::min(1.f, std::max(0.f, (w - s.a0).Dot(bl) / bll)) : 0; Vec3 p0 = s.a0 + bl * al, p1 = s.a1 + (s.b1 - s.a1) * al; Vec3 m = p1 - p0; float L = m.LengthSq(); float ss = L > 1e-10f ? (w - p0).Dot(m) / L : 0;
            out.push_back({ss, obj, pi, (uint32_t)(P.ci(cx, cy, cz) * CV + i), k->pal[i], w}); break; } } } } }
}
} // namespace lamp
