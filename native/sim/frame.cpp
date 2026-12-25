#include "frame.h"
#include <algorithm>
#include <cmath>
namespace lamp {
int Shop::tie(const std::string &n) const { for (size_t i = 0; i < ties.size(); ++i) if (ties[i].name == n) return (int)i; return -1; }
int Shop::part(const std::string &n) const { for (size_t i = 0; i < parts.size(); ++i) if (parts[i].name == n) return (int)i; return -1; }
void Shop::load(const Json &j) {
  ties.clear(); parts.clear();
  for (auto &q : j["joints"].a) { TieKind k; k.name = q["name"].str(); k.kn = q["kn"].f(5e6f); k.ks = q["ks"].f(5e6f); k.kr = q["kr"].f(2e3f); k.pull = q["pull"].f(0); k.shear = q["shear"].f(0); k.turn = q["turn"].f(0); k.rest = q["rest"].f(0) > 0; k.mu = q["mu"].f(.45f); k.work = q["work"].f(6); ties.push_back(k); }
  for (auto &q : j["parts"].a) { PartKind k; k.name = q["name"].str(); k.shape = q["shape"].str(); k.ramp = q["ramp"].str(); k.mat = q["mat"].str(); k.w = q["w"].f(.2f); k.h = q["h"].f(.2f); k.min = q["min"].f(.5f); k.max = q["max"].f(5); k.density = q["density"].f(750); k.bend = q["bend"].f(38) * 1e6f; k.work = q["work"].f(4); k.laid = q["laid"].f(0) > 0; parts.push_back(k); }
}
namespace {
struct D3 { double x, y, z; }; inline D3 d3(Vec3 v) { return {v.GetX(), v.GetY(), v.GetZ()}; } inline Vec3 v3(D3 v) { return Vec3((float)v.x, (float)v.y, (float)v.z); }
inline D3 operator+(D3 a, D3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; } inline D3 operator-(D3 a, D3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; } inline D3 operator*(D3 a, double s) { return {a.x * s, a.y * s, a.z * s}; }
inline double dot(D3 a, D3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; } inline D3 cross(D3 a, D3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; } inline double len(D3 a) { return std::sqrt(dot(a, a)); }
constexpr double SOFT = 60, SOFTR = 20;      // a breath of stiffness to nowhere, so that a thing with no support moves far instead of dividing by zero
}
std::vector<int> Frame::loose() const {
  std::vector<char> ok(t.size(), 0); std::vector<int> q; for (auto &e : j) if (e.on && e.b < 0 && t[e.a].on && !ok[e.a]) { ok[e.a] = 1; q.push_back(e.a); }
  for (size_t i = 0; i < q.size(); ++i) for (auto &e : j) if (e.on && e.b >= 0) { int o = e.a == q[i] ? e.b : e.b == q[i] ? e.a : -1; if (o >= 0 && t[o].on && !ok[o]) { ok[o] = 1; q.push_back(o); } }
  std::vector<int> r; for (size_t i = 0; i < t.size(); ++i) if (t[i].on && !ok[i]) r.push_back((int)i); return r;
}
void Frame::solve() {
  int N = (int)t.size(); its = 0; if (!N) return; u.assign(N * 6, 0); std::vector<D3> c(N); for (int i = 0; i < N; ++i) c[i] = d3(t[i].mid()); for (auto &e : j) e.open = e.slide = e.tip = false;
  std::vector<double> f(N * 6, 0), r(N * 6), z(N * 6), p(N * 6), q(N * 6); std::vector<double> inv(N * 36);
  for (int i = 0; i < N; ++i) if (t[i].on) { f[i * 6 + 1] = -t[i].mass() * 9.81; for (auto &l : t[i].loads) { D3 F = d3(l.f), M = cross(d3(l.at) - c[i], F); double v[6] = {F.x, F.y, F.z, M.x, M.y, M.z}; for (int k = 0; k < 6; ++k) f[i * 6 + k] += v[k]; } }
  auto spring = [&](const Tie &e, double &kn, double &ks, double &kr) { const TieKind &k = shop->ties[e.kind]; kn = e.open ? 0 : k.kn; ks = e.open ? 0 : e.slide ? k.ks * 1e-4 : k.ks; kr = e.open ? 0 : k.rest ? k.kn * e.half * e.half * (e.tip ? 1e-5 : 1) : k.kr; };
  auto apply = [&](const std::vector<double> &x, std::vector<double> &y) {
    for (int i = 0; i < N; ++i) for (int k = 0; k < 6; ++k) y[i * 6 + k] = x[i * 6 + k] * (t[i].on ? (k < 3 ? SOFT : SOFTR) : 1);
    for (auto &e : j) { if (!e.on || e.open || !t[e.a].on || (e.b >= 0 && !t[e.b].on)) continue; double kn, ks, kr; spring(e, kn, ks, kr); D3 P = d3(e.at), n = d3(e.n), ra = P - c[e.a]; const double *A = &x[e.a * 6]; D3 ta{A[3], A[4], A[5]}, d = D3{A[0], A[1], A[2]} + cross(ta, ra), w = ta, rb{0, 0, 0};
      if (e.b >= 0) { const double *B = &x[e.b * 6]; rb = P - c[e.b]; D3 tb{B[3], B[4], B[5]}; d = d - (D3{B[0], B[1], B[2]} + cross(tb, rb)); w = w - tb; }
      double dn = dot(d, n); D3 F = n * (kn * dn) + (d - n * dn) * ks, M = w * kr, Ma = cross(ra, F) + M; double *Y = &y[e.a * 6]; Y[0] += F.x; Y[1] += F.y; Y[2] += F.z; Y[3] += Ma.x; Y[4] += Ma.y; Y[5] += Ma.z;
      if (e.b >= 0) { D3 Mb = cross(rb, F) + M; double *Z = &y[e.b * 6]; Z[0] -= F.x; Z[1] -= F.y; Z[2] -= F.z; Z[3] -= Mb.x; Z[4] -= Mb.y; Z[5] -= Mb.z; } } };
  auto blocks = [&] { // each timber held against its own joints alone: a good first guess for the whole
    std::vector<double> K(N * 36, 0); for (int i = 0; i < N; ++i) for (int k = 0; k < 6; ++k) K[i * 36 + k * 7] = t[i].on ? (k < 3 ? SOFT : SOFTR) : 1;
    for (auto &e : j) { if (!e.on || e.open || !t[e.a].on || (e.b >= 0 && !t[e.b].on)) continue; double kn, ks, kr; spring(e, kn, ks, kr); D3 n = d3(e.n); for (int s = 0; s < 2; ++s) { int i = s ? e.b : e.a; if (i < 0) continue; D3 ra = d3(e.at) - c[i]; for (int col = 0; col < 6; ++col) { double x[6] = {0}; x[col] = 1; D3 w{x[3], x[4], x[5]}, d = D3{x[0], x[1], x[2]} + cross(w, ra); double dn = dot(d, n); D3 F = n * (kn * dn) + (d - n * dn) * ks, M = cross(ra, F) + w * kr; double v[6] = {F.x, F.y, F.z, M.x, M.y, M.z}; for (int row = 0; row < 6; ++row) K[i * 36 + row * 6 + col] += v[row]; } } }
    for (int i = 0; i < N; ++i) { double a[6][12]; for (int y = 0; y < 6; ++y) for (int x = 0; x < 12; ++x) a[y][x] = x < 6 ? K[i * 36 + y * 6 + x] : x - 6 == y; for (int k = 0; k < 6; ++k) { double d = a[k][k]; if (std::abs(d) < 1e-12) d = 1e-12; for (int x = 0; x < 12; ++x) a[k][x] /= d; for (int y = 0; y < 6; ++y) if (y != k) { double m = a[y][k]; if (m != 0) for (int x = 0; x < 12; ++x) a[y][x] -= a[k][x] * m; } } for (int y = 0; y < 6; ++y) for (int x = 0; x < 6; ++x) inv[i * 36 + y * 6 + x] = a[y][x + 6]; } };
  auto pre = [&](const std::vector<double> &x, std::vector<double> &y) { for (int i = 0; i < N; ++i) for (int a = 0; a < 6; ++a) { double s = 0; for (int b = 0; b < 6; ++b) s += inv[i * 36 + a * 6 + b] * x[i * 6 + b]; y[i * 6 + a] = s; } };
  for (int round = 0; round < 12; ++round) {
    blocks(); apply(u, r); double ff = 0; for (int i = 0; i < N * 6; ++i) { r[i] = (t[i / 6].on ? f[i] : 0) - r[i]; ff += f[i] * f[i]; } pre(r, z); p = z; double rz = 0; for (int i = 0; i < N * 6; ++i) rz += r[i] * z[i];
    for (int k = 0; k < 400 + 30 * N && rz > 0; ++k) { apply(p, q); double pq = 0; for (int i = 0; i < N * 6; ++i) pq += p[i] * q[i]; if (pq <= 0) break; double al = rz / pq, rr = 0; for (int i = 0; i < N * 6; ++i) { u[i] += al * p[i]; r[i] -= al * q[i]; rr += r[i] * r[i]; } ++its; if (rr < ff * 1e-8) break; pre(r, z); double nz = 0; for (int i = 0; i < N * 6; ++i) nz += r[i] * z[i]; double be = nz / rz; rz = nz; for (int i = 0; i < N * 6; ++i) p[i] = z[i] + be * p[i]; }
    bool changed = false; for (auto &e : j) { const TieKind &k = shop->ties[e.kind]; if (!e.on || !k.rest || !t[e.a].on || (e.b >= 0 && !t[e.b].on)) continue; auto at = [&](int i) { const double *A = &u[i * 6]; return D3{A[0], A[1], A[2]} + cross(D3{A[3], A[4], A[5]}, d3(e.at) - c[i]); }; D3 d = at(e.a); if (e.b >= 0) d = d - at(e.b); double dn = dot(d, d3(e.n)); // lying on something only pushes, and slips when pushed sideways harder than it is pressed
      if (!e.open && dn > 1e-7) { e.open = true; changed = true; } else if (e.open && dn < -1e-7 && round < 8) { e.open = false; changed = true; } else if (!e.open && !e.slide) { D3 s = d - d3(e.n) * dn; if (len(s) * k.ks > k.mu * -dn * k.kn + 2) { e.slide = true; changed = true; } }
      if (!e.open && !e.tip) { D3 w{u[e.a * 6 + 3], u[e.a * 6 + 4], u[e.a * 6 + 5]}; if (e.b >= 0) w = w - D3{u[e.b * 6 + 3], u[e.b * 6 + 4], u[e.b * 6 + 5]}; if (len(w) * k.kn * e.half * e.half > -dn * k.kn * e.half + 2) { e.tip = true; changed = true; } } } // and rocks over its edge
    if (!changed) break; }
  forces();
}
float Frame::give(int n, Vec3 at, Vec3 dir) const { Frame g = *this; for (auto &q : g.t) { q.loads.clear(); } g.t[n].loads.push_back({at, dir * 3000.f}); g.solve(); D3 c0 = d3(g.t[n].mid()); auto move = [&](const Frame &f) { const double *A = &f.u[n * 6]; return dot(D3{A[0], A[1], A[2]} + cross(D3{A[3], A[4], A[5]}, d3(at) - c0), d3(dir)); }; double with = move(g); g.t[n].loads.clear(); g.solve(); return (float)std::clamp((with - move(g)) / 3000, 1e-7, 1e-3); }
void Frame::forces() { // what each joint and each timber is carrying, against what it can
  int N = (int)t.size(); std::vector<D3> c(N); for (int i = 0; i < N; ++i) c[i] = d3(t[i].mid()); gone.assign(N, 0); struct FM { D3 at, f, m; }; std::vector<std::vector<FM>> on(N);
  for (int i = 0; i < N; ++i) { t[i].use = 0; if (!t[i].on) continue; const double *A = &u[i * 6]; double mv = std::sqrt(A[0] * A[0] + A[1] * A[1] + A[2] * A[2]), tu = std::sqrt(A[3] * A[3] + A[4] * A[4] + A[5] * A[5]); gone[i] = mv > .12 || tu > .15 || !std::isfinite(mv + tu); for (auto &l : t[i].loads) on[i].push_back({d3(l.at), d3(l.f), {0, 0, 0}}); }
  for (auto &e : j) { e.use = 0; e.why = ' '; e.f = Vec3::sZero(); if (!e.on || e.open || !t[e.a].on || (e.b >= 0 && !t[e.b].on)) continue; const TieKind &k = shop->ties[e.kind]; auto at = [&](int i) { const double *A = &u[i * 6]; return D3{A[0], A[1], A[2]} + cross(D3{A[3], A[4], A[5]}, d3(e.at) - c[i]); }; D3 d = at(e.a), w{u[e.a * 6 + 3], u[e.a * 6 + 4], u[e.a * 6 + 5]}; if (e.b >= 0) { d = d - at(e.b); w = w - D3{u[e.b * 6 + 3], u[e.b * 6 + 4], u[e.b * 6 + 5]}; }
    D3 n = d3(e.n); double dn = dot(d, n), kr = k.rest ? k.kn * e.half * e.half * (e.tip ? 1e-5 : 1) : k.kr, ks = e.slide ? k.ks * 1e-4 : k.ks; D3 s = (d - n * dn) * ks, F = n * (k.kn * dn) + s, M = w * kr; e.f = v3(F * -1); on[e.a].push_back({d3(e.at), F * -1, M * -1}); if (e.b >= 0) on[e.b].push_back({d3(e.at), F, M});
    double made = e.made; if (k.rest) { double press = -k.kn * dn; e.use = press > 1 ? (float)std::min(9., len(M) / (press * e.half * 1.3 + 1)) * .8f : 0; if (e.use > 1) e.why = 't'; } else { double P = dn > 0 ? k.kn * dn / (k.pull * made + 1) : 0, S = len(s) / (k.shear * made + 1), T = len(M) / (k.turn * made + 1); e.use = (float)std::max(P, std::max(S, T * .9)); e.why = P >= S && P >= T * .9 ? 'p' : S >= T * .9 ? 's' : 't'; } }
  for (int i = 0; i < N; ++i) if (t[i].on) { Timber &q = t[i]; double L = q.length(); if (L < .05) continue; D3 A = d3(q.a), ax = (d3(q.b) - A) * (1 / L); double lm = q.mass() / L * 9.81; // bending, cut by cut
      for (int s = 0; s < ST; ++s) { double x = L * (s + .5) / ST; D3 P = A + ax * x, M{0, 0, 0}, F{0, 0, 0}; for (auto &l : on[i]) if (dot(l.at - A, ax) < x) { M = M + cross(l.at - P, l.f) + l.m; F = F + l.f; } M = M + cross(ax * (-x / 2), D3{0, -lm * x, 0}); D3 bm = M - ax * dot(M, ax); double wh = std::max(.02f, q.whole[s]); // what is left of the section carries it
        Vec3 bl = q.rot.Conjugated() * v3(bm); double Zw = q.h * q.w * q.w / 6, Zh = q.w * q.h * q.h / 6; double sig = std::abs(bl.GetZ()) / Zw + std::abs(bl.GetX()) / Zh; sig /= (wh * wh) * q.bend * q.made; double ax_ = std::abs(dot(F, ax)) / (q.w * q.h * wh * q.bend * .8 * q.made); float us = (float)(sig + ax_); if (us > q.use) { q.use = us; q.worst = s; } } }
}
Collapse Frame::settle() {
  Collapse r; std::vector<char> down(t.size(), 0); auto drop = [&](int i) { if (!down[i] && t[i].on) { down[i] = 1; t[i].on = false; r.fallen.push_back(i); } };
  for (r.rounds = 0; r.rounds < 60; ++r.rounds) {
    for (int i : loose()) drop(i); bool left = false; for (auto &q : t) left |= q.on; if (!left) break; solve(); bool changed = false; float top = 1; for (auto &e : j) if (e.on && !shop->ties[e.kind].rest) top = std::max(top, e.use); for (auto &q : t) if (q.on) top = std::max(top, q.use); // the worst goes first; the rest may be saved by it
    if (top > 1) { for (size_t i = 0; i < j.size(); ++i) if (j[i].on && !shop->ties[j[i].kind].rest && j[i].use >= top * .97f) { j[i].on = false; r.parted.push_back((int)i); changed = true; } for (size_t i = 0; i < t.size(); ++i) if (t[i].on && t[i].use >= top * .97f) { t[i].on = false; r.snapped.push_back((int)i); changed = true; } }
    else { double far = 0; int who = -1; for (size_t i = 0; i < t.size(); ++i) if (t[i].on && gone[i]) { double m = std::abs(u[i * 6]) + std::abs(u[i * 6 + 1]) + std::abs(u[i * 6 + 2]); if (!(m <= far)) { far = m; who = (int)i; } } if (who >= 0) { drop(who); changed = true; } }
    if (!changed) break; }
  return r;
}
} // namespace lamp
