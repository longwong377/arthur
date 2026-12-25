// What was ordered on the slate stands in the yard (7.1: "walls behind walls, killing lanes, blocked streets"; 7.6). The drawings are in
// game/data/builds.json under "stand", each timber in the frame of its place: x along, y up, z away from the gate or the wall.
static float hash3(int a, int b, int c) { uint32_t h = (uint32_t)a * 374761393u + (uint32_t)b * 668265263u + (uint32_t)c * 2147483647u; h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 0xffff) / 65535.f; }
bool Night::frameOf_(const std::string &place, Vec3 &o, Vec3 &x, Vec3 &z, float &along) const {
  const Json &M = plan["meta"]; along = 0; auto gate = [&](int i, float in) { const Json &g = M["gates"][i]; float s = g["inward"].f(-1); o = Vec3(g["x"].f(), 0, g["z"].f() + s * in); x = Vec3(-s, 0, 0); z = Vec3(0, 0, s); };
  if (home) return false; if (place == "gate_n" || place == "yard") { gate(0, 0); return true; } if (place == "gate_s") { gate(1, 0); return true; }
  if (place == "hq") { o = Vec3(G.hq.GetX(), 0, G.hq.GetZ() + G.hz); x = Vec3(1, 0, 0); z = Vec3(0, 0, 1); return true; }
  if (place == "wall_n") { o = Vec3(0, 0, G.n); x = Vec3(1, 0, 0); z = Vec3(0, 0, 1); along = G.w; return true; } if (place == "wall_s") { o = Vec3(0, 0, -G.s); x = Vec3(-1, 0, 0); z = Vec3(0, 0, -1); along = G.w; return true; }
  if (place == "wall_e" || place == "wall_w") { float s = place == "wall_e" ? 1.f : -1.f; o = Vec3(s * G.w, 0, (G.n - G.s) * .5f); x = Vec3(0, 0, -s); z = Vec3(s, 0, 0); along = (G.n + G.s) * .5f; return true; } return false; }
std::vector<Night::Piece> Night::drawing(const Json &shape, const std::string &place, int level, bool night) const { // the timbers of one level of it, where they go
  std::vector<Piece> r; Vec3 o, x, z; float along; if (!works || !frameOf_(place, o, x, z, along)) return r; const Json &L = shape[night ? "night" : "day"]; auto at = [&](float a, float b, float c) { return o + x * a + Vec3(0, b, 0) + z * c; };
  if (L.a.empty()) return r; for (auto &q : L[level % L.size()].a) { Piece p; p.kind = works->shop.part(q[0].str()); p.a = at(q[1].f(), q[2].f(), q[3].f()); p.b = at(q[4].f(), q[5].f(), q[6].f()); p.roll = q[7].f(); p.tie = works->shop.tie(q[8].str()); const float every = q[9].f(); if (p.kind < 0) continue;
    if (every <= 0) { r.push_back(p); continue; } int k = 0; for (float a = -along + .9f; a <= along - .9f; a += every, ++k) { Piece s = p; float j = hash3(k, level, (int)seed0) - .5f; s.a += x * (a + j * .12f); s.b += x * (a + j * .5f); s.b += Vec3(0, (hash3(k, level + 7, (int)seed0) - .5f) * .22f, 0); bool gateway = false; for (auto &g : w.gates) gateway |= flat(s.a, g.at) < 6.5f && std::abs((s.a - g.at).Dot(x)) < 1.9f; if (!gateway) r.push_back(s); } } /* the road to a gate is left open: your own people use it */
  return r; }
int Night::stand(const Json &shape, const std::string &place, int from, int to, bool night) { // puts up levels from..to-1. How many timbers
  int n = 0; auto P = std::vector<Piece>(); for (int l = from; l < to; ++l) for (auto &q : drawing(shape, place, l, night)) P.push_back(q); if (P.empty()) return 0; works->pause(true);
  for (auto &q : P) { Vec3 d = q.b - q.a; if (q.tie != works->shop.tie("earth") && w.ray(q.a + d * .04f, d * .92f) <= 1) continue; /* something of the fort is there already, and serves as well */ if (int t = works->raise(q.kind, q.a, q.b, q.roll, q.tie, .9f); t >= 0) { ++n; if (night) works->dusk.push_back(works->frame.t[t].id); } }
  works->pause(false); return n; }
float Night::standing(const Json &shape, const std::string &place, int level, bool clear) { // how much of it is still there. clear: and take away what is
  int all = 0, up = 0; for (auto &q : drawing(shape, place, level, false)) { ++all; for (size_t i = 0; i < works->frame.t.size(); ++i) { auto &t = works->frame.t[i]; if (!t.on || (t.mid() - (q.a + q.b) * .5f).Length() > .3f) continue; float wh = 1; for (float k : t.whole) wh = std::min(wh, k); if (wh > .3f) ++up; if (clear) { int id = t.id; works->pull((int)i); w.remove(id); } break; } }
  return all ? up / (float)all : 0; }
