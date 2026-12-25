#include "vox.h"
#include <algorithm>
#include <cmath>
#include <numeric>
namespace lamp {
uint32_t hash(uint32_t x) { x ^= x >> 16; x *= 0x7feb352dU; x ^= x >> 15; x *= 0x846ca68bU; return x ^ (x >> 16); }

int Materials::find(const std::string &n) const { for (size_t i = 0; i < m.size(); ++i) if (m[i].name == n) return (int)i; return 0; }
void Materials::load(const Json &j) {
  m.clear(); m.push_back({}); m[0].name = "air";
  for (auto &p : j.o) { Material q; const Json &s = p.second; q.name = p.first; q.cut = s["cut"].f(5000); q.blunt = s["blunt"].f(1e4f); q.density = s["density"].f(1000);
    q.soft = s["soft"].i(); q.flesh = s["flesh"].i(); q.bone = s["bone"].i(); q.organ = s["organ"].i(); q.vital = s["vital"].i(); q.vessel = s["vessel"].i(); q.sound = s["sound"].i(); m.push_back(q); }
}

Chunk *Part::edit(int i) { if (!ch[i]) { ch[i] = std::make_shared<Chunk>(); memset(ch[i].get(), 0, sizeof(Chunk)); } else if (ch[i].use_count() > 1) ch[i] = std::make_shared<Chunk>(*ch[i]); ch[i]->labOk = false; return ch[i].get(); }
void Part::set(int x, int y, int z, uint8_t p, uint8_t b, uint8_t w) {
  if (x < 0 || y < 0 || z < 0 || x >= c[0] * 16 || y >= c[1] * 16 || z >= c[2] * 16) return;
  int i = ci(x >> 4, y >> 4, z >> 4); if (!p && !ch[i]) return;
  Chunk *k = edit(i); int q = vi(x, y, z); k->count += (p != 0) - (k->pal[q] != 0); k->pal[q] = p; k->bn[q] = b; k->w[q] = w; k->bones |= 1 << (b & 15) | 1 << (b >> 4);
}
void Part::alloc(int ox, int oy, int oz, int nx, int ny, int nz, float vs) { v = vs; o[0] = ox; o[1] = oy; o[2] = oz; c[0] = (nx + 15) / 16; c[1] = (ny + 15) / 16; c[2] = (nz + 15) / 16; ch.assign(c[0] * c[1] * c[2], nullptr); }

void Volume::touch(int part, int x, int y, int z) {
  // normals and shading reach a few voxels, so a change near a border dirties the neighbour too
  int lo[3] = {(x - 4) / BN, (y - 4) / BN, (z - 4) / BN}, hi[3] = {(x + 4) / BN, (y + 4) / BN, (z + 4) / BN};
  for (int a = std::max(0, lo[0]); a <= hi[0]; ++a) for (int b = std::max(0, lo[1]); b <= hi[1]; ++b) for (int c = std::max(0, lo[2]); c <= hi[2]; ++c) {
    uint64_t k = (uint64_t)part << 48 | (uint64_t)a << 32 | (uint64_t)b << 16 | (uint64_t)c; if (std::find(dirty.begin(), dirty.end(), k) == dirty.end()) dirty.push_back(k); }
}
long Volume::count() const { long n = 0; for (auto &p : parts) for (auto &c : p.ch) if (c) n += c->count; return n; }

bool Model::load(const uint8_t *d, size_t n, const Materials &mats) {
  if (n < 8 || memcmp(d, "LVX1", 4)) return false;
  uint32_t hl; memcpy(&hl, d + 4, 4); if (8 + hl > n) return false;
  Json h = Json::parse((const char *)d + 8, hl); const uint8_t *q = d + 8 + hl, *end = d + n;
  pal.clear(); for (auto &e : h["palette"].a) pal.push_back({(uint8_t)e["c"][0].i(), (uint8_t)e["c"][1].i(), (uint8_t)e["c"][2].i(), (uint8_t)mats.find(e["m"].str()), e["g"].f(), e["n"].str()});
  auto v3 = [](const Json &j) { return Vec3(j[0].f(), j[1].f(), j[2].f()); };
  bones.clear(); for (auto &b : h["bones"].a) { Bone k; k.name = b["name"].str(); k.parent = b["parent"].i(-1); k.head = v3(b["head"]); k.tail = v3(b["tail"]); k.radius = b["radius"].f(.05f); k.lo = v3(b["lo"]); k.hi = v3(b["hi"]); bones.push_back(k); }
  meta = h["meta"]; vol.parts.clear();
  for (auto &p : h["parts"].a) {
    Part P; const Json &dm = p["dims"]; int nx = dm[0].i(), ny = dm[1].i(), nz = dm[2].i(); P.alloc(p["origin"][0].i(), p["origin"][1].i(), p["origin"][2].i(), nx, ny, nz, p["voxel"].f()); P.name = p["name"].str();
    std::vector<uint8_t> pl[3]; size_t N = (size_t)nx * ny * nz;
    for (int k = 0; k < 3; ++k) { pl[k].reserve(N); const uint8_t *e = q + p["sizes"][k].i(); if (e > end) return false; while (q < e) { uint32_t l = 0; int sh = 0; while (*q & 128) { l |= (*q++ & 127u) << sh; sh += 7; } l |= (uint32_t)*q++ << sh; pl[k].insert(pl[k].end(), l, *q++); } if (pl[k].size() != N) return false; }
    size_t i = 0; for (int z = 0; z < nz; ++z) for (int y = 0; y < ny; ++y) for (int x = 0; x < nx; ++x, ++i) if (pl[0][i]) P.set(x, y, z, pl[0][i], pl[1][i], pl[2][i]);
    vol.parts.push_back(std::move(P));
  }
  findSeams(); for (auto &p : vol.parts) relabel(p, pal, mats.m); stitch(mats.m); return true;
}
void Model::stitch(const std::vector<Material> &mats) {
  Split S = connect(vol, seams, pal, mats); if (S.comps.size() < 2) return; size_t main = 0; for (size_t i = 0; i < S.comps.size(); ++i) if (S.comps[i].solid > S.comps[main].solid) main = i;
  struct At { Vec3 p; int part, x, y, z; }; std::vector<At> body; std::vector<std::vector<At>> bit(S.comps.size()), frill(S.comps.size()); uint32_t k = 0;
  for (size_t pi = 0; pi < vol.parts.size(); ++pi) { Part &P = vol.parts[pi]; for (int z = 0; z < P.c[2]; ++z) for (int y = 0; y < P.c[1]; ++y) for (int x = 0; x < P.c[0]; ++x) { int ci = P.ci(x, y, z); const Chunk *c = P.ch[ci].get(); if (!c || !c->count) continue;
      for (int i = 0; i < CV; ++i) if (c->pal[i]) { int l = c->lab[i], id = S.of[pi][ci * 64 + l]; if (id < 0) continue; bool soft = c->softLab[l]; if (id == (int)main) { if (soft || (k++ * 2654435761u) >> 29) continue; } int X = x * 16 + (i & 15), Y = y * 16 + (i >> 4 & 15), Z = z * 16 + (i >> 8); (id == (int)main ? body : soft ? frill[id] : bit[id]).push_back({P.pos(X, Y, Z), (int)pi, X, Y, Z}); } } }
  if (body.empty()) return; for (size_t i = 0; i < S.comps.size(); ++i) { if (i == main) continue; auto &v = bit[i].empty() ? frill[i] : bit[i]; const int n = std::min<int>(8, (int)v.size()); for (int j = 0; j < n; ++j) { const At &a = v[v.size() * j / n]; const At *b = &body[0]; float bd = 1e9; for (auto &q : body) { float d = (q.p - a.p).LengthSq(); if (d < bd) { bd = d; b = &q; } } seams.push_back({a.part, a.x, a.y, a.z, b->part, b->x, b->y, b->z}); } }
}
void Model::findSeams() {
  seams.clear();
  for (size_t f = 1; f < vol.parts.size(); ++f) { const Part &F = vol.parts[f]; const Part &C = vol.parts[0]; int r = (int)std::lround(C.v / F.v);
    auto fl = [](int a, int b) { return a >= 0 ? a / b : -((-a + b - 1) / b); };
    for (int cz = 0; cz < F.c[2]; ++cz) for (int cy = 0; cy < F.c[1]; ++cy) for (int cx = 0; cx < F.c[0]; ++cx) { const Chunk *k = F.chunk(cx, cy, cz); if (!k || !k->count) continue;
      for (int i = 0; i < CV; ++i) if (k->pal[i]) { int x = cx * 16 + (i & 15), y = cy * 16 + (i >> 4 & 15), z = cz * 16 + (i >> 8);
        static const int D[6][3] = {{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}};
        for (auto &e : D) { int a = x + e[0], b = y + e[1], c = z + e[2]; if (F.get(a, b, c)) continue; int X = fl(a + F.o[0], r) - C.o[0], Y = fl(b + F.o[1], r) - C.o[1], Z = fl(c + F.o[2], r) - C.o[2]; if (C.get(X, Y, Z)) seams.push_back({(int)f, x, y, z, 0, X, Y, Z}); } } } }
}

// ------------------------------------------------------------------ meshing
Part halve(const Part &p) {
  Part q; int lo[3], hi[3]; for (int a = 0; a < 3; ++a) { lo[a] = (int)std::floor(p.o[a] / 2.f); hi[a] = (int)std::ceil((p.o[a] + p.c[a] * CN) / 2.f); } q.alloc(lo[0], lo[1], lo[2], hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], p.v * 2); q.name = p.name;
  for (int z = 0; z < hi[2] - lo[2]; ++z) for (int y = 0; y < hi[1] - lo[1]; ++y) for (int x = 0; x < hi[0] - lo[0]; ++x) { int X = (x + lo[0]) * 2 - p.o[0], Y = (y + lo[1]) * 2 - p.o[1], Z = (z + lo[2]) * 2 - p.o[2]; if (!(x & 7)) { bool any = false; for (int k = 0; k < 2 && !any; ++k) { auto *c = X + k * 15 < 0 || Y + 1 < 0 || Z + 1 < 0 ? nullptr : p.chunk((X + k * 15) >> 4, std::max(0, Y) >> 4, std::max(0, Z) >> 4); any = c && c->count; } for (int k = 0; k < 2 && !any; ++k) { auto *c = X + k * 15 < 0 ? nullptr : p.chunk((X + k * 15) >> 4, (Y + 1) >> 4, (Z + 1) >> 4); any = c && c->count; } if (!any) { x += 7; continue; } }
    int n = 0, best = -1; uint8_t bv = 0; for (int t = 0; t < 8; ++t) { int a = X + (t & 1), b = Y + (t >> 1 & 1), c = Z + (t >> 2); uint8_t v = p.get(a, b, c); if (!v) continue; ++n; int sc = 1 + 2 * (!p.get(a + 1, b, c) || !p.get(a - 1, b, c) || !p.get(a, b, c + 1) || !p.get(a, b, c - 1)) + (!p.get(a, b + 1, c) || !p.get(a, b - 1, c)); if (sc > best) { best = sc; bv = v; } }
    if (n < 3) continue; int bn = 0, w = 0; for (int t = 0; t < 8; ++t) { int a = X + (t & 1), b = Y + (t >> 1 & 1), c = Z + (t >> 2); if (p.get(a, b, c) == bv) { const Chunk *k = p.chunk(a >> 4, b >> 4, c >> 4); bn = k->bn[Part::vi(a, b, c)]; w = k->w[Part::vi(a, b, c)]; break; } } q.set(x, y, z, bv, (uint8_t)bn, (uint8_t)w); }
  return q; }

void meshBlock(const Part &p, const std::vector<PalEntry> &pal, const std::vector<Material> &mats, int bx, int by, int bz, MeshOut &out, bool skinned, bool greedy, int shade) {
  const int R = 3, N = BN + 2 * R; int x0 = bx * BN - R, y0 = by * BN - R, z0 = bz * BN - R;
  bool any = false; for (int z = bz * 3; z < bz * 3 + 3 && !any; ++z) for (int y = by * 3; y < by * 3 + 3 && !any; ++y) for (int x = bx * 3; x < bx * 3 + 3; ++x) { auto *k = p.chunk(x, y, z); if (k && k->count) { any = true; break; } }
  if (!any) return;
  static thread_local std::vector<uint8_t> s; static thread_local std::vector<float> f, g; s.assign(N * N * N, 0); f.assign(N * N * N, 0); g.assign(N * N * N, 0);
  auto I = [&](int x, int y, int z) { return x + N * (y + N * z); };
  for (int cz = z0 >> 4; cz <= (z0 + N - 1) >> 4; ++cz) for (int cy = y0 >> 4; cy <= (y0 + N - 1) >> 4; ++cy) for (int cx = x0 >> 4; cx <= (x0 + N - 1) >> 4; ++cx) {
    const Chunk *k = cx < 0 || cy < 0 || cz < 0 ? nullptr : p.chunk(cx, cy, cz); if (!k || !k->count) continue;
    int ax = std::max(cx * 16, x0), ex = std::min(cx * 16 + 16, x0 + N), ay = std::max(cy * 16, y0), ey = std::min(cy * 16 + 16, y0 + N), az = std::max(cz * 16, z0), ez = std::min(cz * 16 + 16, z0 + N);
    for (int z = az; z < ez; ++z) for (int y = ay; y < ey; ++y) memcpy(&s[I(ax - x0, y - y0, z - z0)], &k->pal[Part::vi(ax, y, z)], ex - ax); }
  if (!greedy) { // blurred solidity gives smooth normals and contact shade
    for (int i = 0; i < N * N * N; ++i) f[i] = s[i] ? 1.f : 0.f;
    int st[3] = {1, N, N * N};
    for (int a = 0; a < 3; ++a) { int d = st[a]; for (int i = 2 * d; i < N * N * N - 2 * d; ++i) g[i] = (f[i - 2 * d] + f[i + 2 * d]) * .12f + (f[i - d] + f[i + d]) * .23f + f[i] * .30f; std::swap(f, g); }
  }
  static const int D[6][3] = {{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}};
  // corners wound so the outside is the front in Godot (clockwise)
  static const int Q[6][4][3] = {{{1,0,0},{1,0,1},{1,1,1},{1,1,0}},{{0,0,1},{0,0,0},{0,1,0},{0,1,1}},{{0,1,0},{1,1,0},{1,1,1},{0,1,1}},{{0,0,1},{1,0,1},{1,0,0},{0,0,0}},{{1,0,1},{0,0,1},{0,1,1},{1,1,1}},{{0,0,0},{1,0,0},{1,1,0},{0,1,0}}};
  auto quad = [&](int fc, const float c[4][3], Vec3 n, const PalEntry &e, float ao, float stain, const uint16_t *skin) {
    int b = (int)out.pos.size() / 3; for (int k = 0; k < 4; ++k) { for (int a = 0; a < 3; ++a) out.pos.push_back(c[k][a]); out.nrm.push_back(n.GetX()); out.nrm.push_back(n.GetY()); out.nrm.push_back(n.GetZ());
      out.uv.push_back(e.mat + e.gloss * .9f); out.uv.push_back(stain * .99f + e.axis * 2); out.col.push_back(e.r | e.g << 8 | e.b << 16 | (uint32_t)(ao * 255) << 24);
      if (skinned) { int bn = skin[k] & 255; float t = (skin[k] >> 8) / 255.f; out.bones.push_back(bn & 15); out.bones.push_back(bn >> 4); out.bones.push_back(0); out.bones.push_back(0); out.wts.push_back(1 - t); out.wts.push_back(t); out.wts.push_back(0); out.wts.push_back(0); } }
    int q[6] = {0, 1, 2, 0, 2, 3}; for (int k : q) out.idx.push_back(b + k); };
  if (!greedy) {
    // every corner takes the average of the voxels around it, so bent joints stay closed
    static thread_local std::vector<int32_t> sk; if (skinned) sk.assign((N + 1) * (N + 1) * (N + 1), -1);
    auto corner = [&](int x, int y, int z) -> uint16_t { int32_t &r = sk[x + (N + 1) * (y + (N + 1) * z)]; if (r >= 0) return (uint16_t)r; float bw[16] = {}; for (int t = 0; t < 8; ++t) { int a = x - (t & 1), b = y - (t >> 1 & 1), c = z - (t >> 2); if (!s[I(a, b, c)]) continue; int gx = a + x0, gy = b + y0, gz = c + z0; const Chunk *k = p.chunk(gx >> 4, gy >> 4, gz >> 4); int q = Part::vi(gx, gy, gz); float w = k->w[q] / 127.f; bw[k->bn[q] & 15] += 1 - w; bw[k->bn[q] >> 4] += w; }
      int i = 0; for (int t = 1; t < 16; ++t) if (bw[t] > bw[i]) i = t; int j = i ? 0 : 1; for (int t = 0; t < 16; ++t) if (t != i && bw[t] > bw[j]) j = t; if (bw[j] <= 0) j = i; float tot = bw[i] + (j != i ? bw[j] : 0); int lo = std::min(i, j), hi = std::max(i, j); r = lo | hi << 4 | (int)std::lround(lo == hi ? 0 : bw[hi] / tot * 255) << 8; return (uint16_t)r; };
    for (int z = R; z < R + BN; ++z) for (int y = R; y < R + BN; ++y) for (int x = R; x < R + BN; ++x) { int i = I(x, y, z); uint8_t v = s[i]; if (!v) continue;
      bool ex = false; for (auto &d : D) if (!s[I(x + d[0], y + d[1], z + d[2])]) { ex = true; break; } if (!ex) continue;
      Vec3 G(f[i - 1] - f[i + 1], f[i - N] - f[i + N], f[i - N * N] - f[i + N * N]); float gl = G.Length(); G = gl > 1e-4f ? G / gl : Vec3(0, 1, 0);
      int gx = x + x0, gy = y + y0, gz = z + z0; const Chunk *k = p.chunk(gx >> 4, gy >> 4, gz >> 4); int q = Part::vi(gx, gy, gz); const PalEntry &e = pal[v]; float stain = k->stain[q] / 255.f;
      for (int fc = 0; fc < 6; ++fc) { int a = x + D[fc][0], b = y + D[fc][1], c = z + D[fc][2]; if (s[I(a, b, c)]) continue;
        Vec3 fn((float)D[fc][0], (float)D[fc][1], (float)D[fc][2]); Vec3 n = (G + fn * .22f).NormalizedOr(fn);
        float occ = f[I(a, b, c)]; float ao = std::min(1.f, std::max(0.f, 1.55f - occ * 2.1f)); float cr[4][3]; for (int t = 0; t < 4; ++t) { cr[t][0] = (gx + Q[fc][t][0] + p.o[0]) * p.v; cr[t][1] = (gy + Q[fc][t][1] + p.o[1]) * p.v; cr[t][2] = (gz + Q[fc][t][2] + p.o[2]) * p.v; }
        uint16_t sw[4]; if (skinned) for (int t = 0; t < 4; ++t) sw[t] = corner(x + Q[fc][t][0], y + Q[fc][t][1], z + Q[fc][t][2]);
        quad(fc, cr, n, e, ao, stain, sw); } }
    return;
  }
  // greedy: merge coplanar faces of one colour
  static thread_local std::vector<uint16_t> m; m.assign(BN * BN, 0);
  for (int fc = 0; fc < 6; ++fc) { int ax = fc / 2, ua = ax == 0 ? 1 : 0, va = ax == 2 ? 1 : 2; Vec3 fn((float)D[fc][0], (float)D[fc][1], (float)D[fc][2]);
    for (int l = 0; l < BN; ++l) { bool some = false;
      for (int b = 0; b < BN; ++b) for (int a = 0; a < BN; ++a) { int c[3]; c[ax] = l + R; c[ua] = a + R; c[va] = b + R; uint16_t v = s[I(c[0], c[1], c[2])]; if (v && s[I(c[0] + D[fc][0], c[1] + D[fc][1], c[2] + D[fc][2])]) v = 0; if (v && shade == 2 && (c[1] + y0 + p.o[1]) * p.v < .09f) v = 0; if (v && shade) v = 1; else if (v) { int gx = c[0] + x0, gy = c[1] + y0, gz = c[2] + z0; const Chunk *k = p.chunk(gx >> 4, gy >> 4, gz >> 4); v |= (k->stain[Part::vi(gx, gy, gz)] >> 5) << 8; } m[a + BN * b] = v; some |= v != 0; }
      if (!some) continue;
      for (int b = 0; b < BN; ++b) for (int a = 0; a < BN;) { uint16_t v = m[a + BN * b]; if (!v) { ++a; continue; } int w = 1; while (a + w < BN && m[a + w + BN * b] == v) ++w; int h = 1; for (; b + h < BN; ++h) { bool ok = true; for (int k = 0; k < w; ++k) if (m[a + k + BN * (b + h)] != v) { ok = false; break; } if (!ok) break; }
        for (int t = 0; t < h; ++t) memset(&m[a + BN * (b + t)], 0, w * 2);
        float cr[4][3]; int base[3]; base[ax] = l; base[ua] = a; base[va] = b; int ext[3] = {1, 1, 1}; ext[ua] = w; ext[va] = h; int bo[3] = {bx * BN, by * BN, bz * BN};
        for (int t = 0; t < 4; ++t) for (int k = 0; k < 3; ++k) cr[t][k] = (bo[k] + base[k] + Q[fc][t][k] * ext[k] + p.o[k]) * p.v;
        quad(fc, cr, fn, pal[v & 255], 1.f, (v >> 8) / 7.f, nullptr); a += w; } } }
}

// ------------------------------------------------------------------ cutting
Vec3 skinPos(const SkinPose &p, uint8_t bn, uint8_t w, Vec3 b) { Vec3 a = p.m[bn & 15] * b; if (!w) return a; float t = w / 127.f; return a * (1 - t) + (p.m[bn >> 4] * b) * t; }

void sweepVoxels(const Volume &V, const SkinPose &pose, const Sweep &s, int obj, std::vector<Hit> &out) {
  // The strip swept by an edge between two moments, as two triangles with a little thickness.
  Vec3 T[2][3] = {{s.a0, s.b0, s.b1}, {s.a0, s.b1, s.a1}}; Vec3 lo = Vec3::sMin(Vec3::sMin(s.a0, s.b0), Vec3::sMin(s.a1, s.b1)), hi = Vec3::sMax(Vec3::sMax(s.a0, s.b0), Vec3::sMax(s.a1, s.b1));
  struct Tri { Vec3 a, n, e0, e1; float d00, d01, d11, inv; bool ok; } t[2];
  for (int k = 0; k < 2; ++k) { Tri &q = t[k]; q.a = T[k][0]; q.e0 = T[k][1] - T[k][0]; q.e1 = T[k][2] - T[k][0]; q.n = q.e0.Cross(q.e1); float l = q.n.Length(); q.ok = l > 1e-8f; if (!q.ok) continue; q.n /= l; q.d00 = q.e0.Dot(q.e0); q.d01 = q.e0.Dot(q.e1); q.d11 = q.e1.Dot(q.e1); q.inv = 1 / std::max(1e-12f, q.d00 * q.d11 - q.d01 * q.d01); }
  Vec3 mv = ((s.a1 - s.a0) + (s.b1 - s.b0)) * .5f; float ml = mv.Length(); if (ml < 1e-6f) return; mv /= ml; Vec3 mid0 = (s.a0 + s.b0) * .5f; Vec3 bl = (s.b0 - s.a0); float bll = bl.LengthSq();
  for (int pi = 0; pi < (int)V.parts.size(); ++pi) { const Part &P = V.parts[pi]; float half = std::max(s.half, P.v * .62f), rad = P.v * 8 * 1.74f + half;
    for (int cz = 0; cz < P.c[2]; ++cz) for (int cy = 0; cy < P.c[1]; ++cy) for (int cx = 0; cx < P.c[0]; ++cx) { const Chunk *k = P.ch[P.ci(cx, cy, cz)].get(); if (!k || !k->count) continue;
      Vec3 cb = P.pos(cx * 16 + 8, cy * 16 + 8, cz * 16 + 8); bool near = false;
      for (int b = 0; b < 16 && !near; ++b) if (k->bones >> b & 1) { Vec3 c = pose.m[b] * cb; Vec3 q = Vec3::sMax(lo, Vec3::sMin(c, hi)); if ((q - c).LengthSq() < rad * rad * 1.3f) for (int j = 0; j < 2; ++j) if (!t[j].ok || std::abs((c - t[j].a).Dot(t[j].n)) < rad * 1.15f) near = true; }
      if (!near) continue;
      for (int i = 0; i < CV; ++i) { if (!k->pal[i]) continue; int x = cx * 16 + (i & 15), y = cy * 16 + (i >> 4 & 15), z = cz * 16 + (i >> 8); Vec3 w = skinPos(pose, k->bn[i], k->w[i], P.pos(x, y, z));
        for (int j = 0; j < 2; ++j) { const Tri &q = t[j]; if (!q.ok) continue; Vec3 d = w - q.a; float ds = d.Dot(q.n); if (std::abs(ds) > half) continue; float u = d.Dot(q.e0), v = d.Dot(q.e1); float b1 = (q.d11 * u - q.d01 * v) * q.inv, b2 = (q.d00 * v - q.d01 * u) * q.inv; const float e = -.02f; if (b1 < e || b2 < e || b1 + b2 > 1 - e) continue;
          float al = bll > 1e-9f ? std::min(1.f, std::max(0.f, (w - s.a0).Dot(bl) / bll)) : 0; Vec3 p0 = s.a0 + bl * al, p1 = s.a1 + (s.b1 - s.a1) * al; Vec3 m = p1 - p0; float L = m.LengthSq(); float ss = L > 1e-10f ? (w - p0).Dot(m) / L : 0;
          out.push_back({ss, obj, pi, (uint32_t)(P.ci(cx, cy, cz) * CV + i), k->pal[i], w}); break; } } } }
  (void)mid0;
}

// ------------------------------------------------------------------ connectivity
void relabel(Part &p, const std::vector<PalEntry> &pal, const std::vector<Material> &mats) {
  static thread_local std::vector<uint16_t> st;
  for (size_t ci = 0; ci < p.ch.size(); ++ci) { auto &cp = p.ch[ci]; if (!cp || cp->labOk) continue; Chunk &c = *cp; memset(c.lab, 255, CV); c.nlab = 0; c.bones = 0; c.count = 0;
    for (int i = 0; i < CV; ++i) if (c.pal[i]) { ++c.count; c.bones |= 1 << (c.bn[i] & 15); if (c.w[i]) c.bones |= 1 << (c.bn[i] >> 4); }
    for (int i = 0; i < CV; ++i) { if (!c.pal[i] || c.lab[i] != 255) continue; bool soft = mats[pal[c.pal[i]].mat].soft; uint8_t L = c.nlab < 62 ? c.nlab++ : 62; c.softLab[L] = soft; st.clear(); st.push_back((uint16_t)i); c.lab[i] = L;
      while (!st.empty()) { int q = st.back(); st.pop_back(); int x = q & 15, y = q >> 4 & 15, z = q >> 8; int nb[6] = {x < 15 ? q + 1 : -1, x > 0 ? q - 1 : -1, y < 15 ? q + 16 : -1, y > 0 ? q - 16 : -1, z < 15 ? q + 256 : -1, z > 0 ? q - 256 : -1};
        for (int n : nb) if (n >= 0 && c.pal[n] && c.lab[n] == 255 && mats[pal[c.pal[n]].mat].soft == soft) { c.lab[n] = L; st.push_back((uint16_t)n); } } }
    if (c.nlab == 62) c.nlab = 63; c.labOk = true; }
}

Split connect(Volume &V, const std::vector<Seam> &seams, const std::vector<PalEntry> &pal, const std::vector<Material> &mats, const std::function<bool(Vec3)> &anchored) {
  Split S; std::vector<int> base; int tot = 0; for (auto &p : V.parts) { relabel(p, pal, mats); base.push_back(tot); tot += (int)p.ch.size() * 64; }
  std::vector<int> up(tot); std::iota(up.begin(), up.end(), 0); std::function<int(int)> fd = [&](int a) { while (up[a] != a) a = up[a] = up[up[a]]; return a; };
  std::vector<std::pair<int, int>> ss, sf; // soft-soft and soft-solid contacts
  auto link = [&](int a, bool as, int b, bool bs) { if (!as && !bs) { a = fd(a); b = fd(b); if (a != b) up[b] = a; } else if (as && bs) ss.emplace_back(a, b); else sf.emplace_back(as ? a : b, as ? b : a); };
  for (size_t pi = 0; pi < V.parts.size(); ++pi) { Part &p = V.parts[pi]; int B = base[pi];
    for (int z = 0; z < p.c[2]; ++z) for (int y = 0; y < p.c[1]; ++y) for (int x = 0; x < p.c[0]; ++x) { int i0 = p.ci(x, y, z); const Chunk *c = p.ch[i0].get(); if (!c || !c->count) continue; int id = B + i0 * 64;
      if (c->nlab > 1) for (int i = 0; i < CV; ++i) if (c->pal[i]) { int a = c->lab[i]; if ((i & 15) < 15 && c->pal[i + 1] && c->lab[i + 1] != a) link(id + a, c->softLab[a], id + c->lab[i + 1], c->softLab[c->lab[i + 1]]); if ((i >> 4 & 15) < 15 && c->pal[i + 16] && c->lab[i + 16] != a) link(id + a, c->softLab[a], id + c->lab[i + 16], c->softLab[c->lab[i + 16]]); if ((i >> 8) < 15 && c->pal[i + 256] && c->lab[i + 256] != a) link(id + a, c->softLab[a], id + c->lab[i + 256], c->softLab[c->lab[i + 256]]); }
      static const int E[3][3] = {{1,0,0},{0,1,0},{0,0,1}};
      for (int e = 0; e < 3; ++e) { const Chunk *d = p.chunk(x + E[e][0], y + E[e][1], z + E[e][2]); if (!d || !d->count) continue; int id2 = B + p.ci(x + E[e][0], y + E[e][1], z + E[e][2]) * 64; int la = -1, lb = -1;
        for (int b = 0; b < 16; ++b) for (int a = 0; a < 16; ++a) { int i = e == 0 ? 15 | a << 4 | b << 8 : e == 1 ? a | 15 << 4 | b << 8 : a | b << 4 | 15 << 8, j = e == 0 ? a << 4 | b << 8 : e == 1 ? a | b << 8 : a | b << 4; if (!c->pal[i] || !d->pal[j]) continue; int u = c->lab[i], v = d->lab[j]; if (u == la && v == lb) continue; la = u; lb = v; link(id + u, c->softLab[u], id2 + v, d->softLab[v]); } } } }
  for (auto &s : seams) { Part &F = V.parts[s.fp], &C = V.parts[s.cp]; int a = F.ci(s.fx >> 4, s.fy >> 4, s.fz >> 4), b = C.ci(s.cx >> 4, s.cy >> 4, s.cz >> 4); const Chunk *f = F.ch[a].get(), *c = C.ch[b].get(); if (!f || !c) continue; int i = Part::vi(s.fx, s.fy, s.fz), j = Part::vi(s.cx, s.cy, s.cz); if (!f->pal[i] || !c->pal[j]) continue; int u = f->lab[i], v = c->lab[j]; link(base[s.fp] + a * 64 + u, f->softLab[u], base[s.cp] + b * 64 + v, c->softLab[v]); }
  // cloth and armour go with whatever flesh or frame they touch most, spreading outward
  std::vector<int> own(tot, -1); for (auto &q : sf) if (own[q.first] < 0) own[q.first] = fd(q.second);
  for (int it = 0; it < 64; ++it) { bool ch = false; for (auto &q : ss) { if (own[q.first] >= 0 && own[q.second] < 0) { own[q.second] = own[q.first]; ch = true; } else if (own[q.second] >= 0 && own[q.first] < 0) { own[q.first] = own[q.second]; ch = true; } } if (!ch) break; }
  for (auto &q : ss) if (own[q.first] < 0 && own[q.second] < 0) { int a = fd(q.first), b = fd(q.second); if (a != b) up[b] = a; }
  std::vector<int> cid(tot, -1); S.of.resize(V.parts.size());
  for (size_t pi = 0; pi < V.parts.size(); ++pi) { Part &p = V.parts[pi]; S.of[pi].assign(p.ch.size() * 64, -1);
    for (size_t i = 0; i < p.ch.size(); ++i) { const Chunk *c = p.ch[i].get(); if (!c || !c->count) continue;
      for (int l = 0; l < c->nlab; ++l) { int id = base[pi] + (int)i * 64 + l; int r = own[id] >= 0 ? fd(own[id]) : fd(id); if (cid[r] < 0) { cid[r] = (int)S.comps.size(); S.comps.emplace_back(); for (int b = 0; b < 16; ++b) { S.comps.back().bmin[b] = Vec3::sReplicate(1e9f); S.comps.back().bmax[b] = Vec3::sReplicate(-1e9f); S.comps.back().sum[b] = Vec3::sZero(); } } S.of[pi][i * 64 + l] = (int16_t)cid[r]; } } }
  for (size_t pi = 0; pi < V.parts.size(); ++pi) { Part &p = V.parts[pi]; int wgt = pi == 0 ? 8 : 1; if (V.parts.size() == 1) wgt = 1;
    for (int z = 0; z < p.c[2]; ++z) for (int y = 0; y < p.c[1]; ++y) for (int x = 0; x < p.c[0]; ++x) { int ci = p.ci(x, y, z); const Chunk *c = p.ch[ci].get(); if (!c || !c->count) continue;
      for (int i = 0; i < CV; ++i) if (c->pal[i]) { int l = c->lab[i]; Comp &C = S.comps[S.of[pi][ci * 64 + l]]; C.voxels += wgt; if (!c->softLab[l]) C.solid += wgt; int b = c->bn[i] & 15; C.boneCount[b] += wgt; Vec3 q = p.pos(x * 16 + (i & 15), y * 16 + (i >> 4 & 15), z * 16 + (i >> 8)); C.bmin[b] = Vec3::sMin(C.bmin[b], q); C.bmax[b] = Vec3::sMax(C.bmax[b], q); C.sum[b] += q * (float)wgt; } } }
  (void)anchored; return S;
}

Volume extract(Volume &V, const Split &S, int comp) {
  Volume out; for (size_t pi = 0; pi < V.parts.size(); ++pi) { Part &p = V.parts[pi]; Part q; q.v = p.v; q.name = p.name; for (int k = 0; k < 3; ++k) { q.o[k] = p.o[k]; q.c[k] = p.c[k]; } q.ch.assign(p.ch.size(), nullptr);
    for (int z = 0; z < p.c[2]; ++z) for (int y = 0; y < p.c[1]; ++y) for (int x = 0; x < p.c[0]; ++x) { int i = p.ci(x, y, z); const Chunk *c0 = p.ch[i].get(); if (!c0 || !c0->count) continue; int hit = 0, all = 0; for (int l = 0; l < c0->nlab; ++l) { ++all; hit += S.of[pi][i * 64 + l] == comp; }
      if (!hit) continue;
      if (hit == all) { q.ch[i] = p.ch[i]; p.ch[i] = nullptr; }
      else { uint8_t lab[CV]; memcpy(lab, c0->lab, CV); bool mine[64]; for (int l = 0; l < 64; ++l) mine[l] = l < c0->nlab && S.of[pi][i * 64 + l] == comp; Chunk *a = p.edit(i); q.ch[i] = std::make_shared<Chunk>(*a); Chunk *b = q.ch[i].get(); for (int v = 0; v < CV; ++v) { if (!a->pal[v]) continue; if (mine[lab[v]]) a->pal[v] = 0; else b->pal[v] = 0; } a->labOk = b->labOk = false; a->count = b->count = 0; for (int v = 0; v < CV; ++v) { a->count += a->pal[v] != 0; b->count += b->pal[v] != 0; } }
      V.touch((int)pi, x * 16 + 4, y * 16 + 4, z * 16 + 4); V.touch((int)pi, x * 16 + 12, y * 16 + 12, z * 16 + 12); }
    out.parts.push_back(std::move(q)); }
  return out;
}
} // namespace lamp
