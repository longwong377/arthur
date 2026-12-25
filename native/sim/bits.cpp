#include "bits.h"
#include <algorithm>
namespace lamp {
static uint32_t rgb(int r, int g, int b) { return r | g << 8 | b << 16 | 255u << 24; }
void Bits::onEvent(World &w, const Event &e) {
  auto blood = [&](int n, Vec3 dir, float sp) { n = (int)(n * gore); for (int i = 0; i < n; ++i) { int c = 96 + (int)(r() * 60); add(e.p + rv() * .02f, dir * (sp * (.3f + r())) + rv() * (.5f + sp * .18f) + Vec3(0, .5f, 0), .008f + r() * .012f, 3, rgb(c, 8 + (int)(r() * 8), 8), 0); } };
  auto spark = [&](int n) { for (int i = 0; i < n; ++i) add(e.p, rv() * (1.5f + r() * 3.5f) + Vec3(0, 1, 0), .006f + r() * .006f, .12f + r() * .3f, rgb(255, 200 + (int)(r() * 50), 120), 1); };
  auto chips = [&](int n, uint32_t c, float sp) { for (int i = 0; i < n; ++i) add(e.p, rv() * sp + e.d * sp * .5f + Vec3(0, 1.2f, 0), .010f + r() * .018f, 2.5f + r() * 2, c, 2); };
  switch (e.type) {
    case EV_SPLASH: { const int n = 3 + (int)(e.e * 44); const float k = .5f + e.e; for (int i = 0; i < n; ++i) { const float a = r() * 6.2832f, o = .12f + .22f * k * r(); add(e.p + Vec3(std::cos(a) * o, .02f, std::sin(a) * o), Vec3(std::cos(a), 0, std::sin(a)) * (.5f + 1.1f * k * r()) + e.d * .22f + Vec3(0, (1.1f + 2.2f * r()) * k, 0), .008f + r() * .016f * k, .35f + r() * .45f, 190u | 208u << 8 | 214u << 16, 5); } break; } // thrown up in a ring, and falling back
    case EV_SCALD: { const int n = std::min(16, 3 + (int)(e.e * 14)); for (int i = 0; i < n; ++i) { add(e.p + rv() * .07f, rv() * 1.3f + Vec3(0, 1.2f, 0), .007f + r() * .010f, .35f + r() * .3f, 186u | 206u << 8 | 214u << 16, 5); } break; }
    case EV_CUT: blood(std::min(46, 4 + (int)(e.e * .7f)), e.d, std::min(4.5f, 1.6f + e.e * .04f)); break;
    case EV_SEVER: blood(70, Vec3(0, 1, 0), 2.4f); break;
    case EV_SLAP: if (e.e > 25) blood(5, e.d, 1.4f); break;
    case EV_CLASH: spark(std::min(14, 3 + (int)(e.e * .5f))); break;
    case EV_ARMOR: spark(std::min(10, 2 + (int)(e.e * .2f))); break;
    case EV_SHIELD: chips(std::min(9, 1 + (int)(e.e * .08f)), rgb(150, 112, 70), 1.7f); break;
    case EV_BREAK: chips(26, rgb(140, 100, 62), 2.4f); for (int i = 0; i < 10; ++i) add(e.p + rv() * .15f, rv() * .5f, .05f + r() * .05f, .5f + r() * .4f, rgb(120, 104, 86), 4); break;
    case EV_FALL: for (int i = 0; i < 12; ++i) add(Vec3(e.p.GetX(), .06f, e.p.GetZ()) + rv() * Vec3(.4f, .03f, .4f), rv() * .8f + Vec3(0, .5f, 0), .03f + r() * .04f, .4f + r() * .4f, rgb(108, 92, 72), 4); break;
    default: break; }
}
bool Bits::stain(World &w, Vec3 p, int amount, int rad) {
  for (auto &o : w.objs) { if (!o->alive || o->kind != 4) continue; Part &P = o->vol.parts[0]; Vec3 q = p; int x = (int)std::floor(q.GetX() / P.v) - P.o[0], y = (int)std::floor(q.GetY() / P.v) - P.o[1], z = (int)std::floor(q.GetZ() / P.v) - P.o[2]; if (!P.get(x, y, z)) continue; int mat = o->model->pal[P.get(x, y, z)].mat; (void)mat;
    for (int c = -rad; c <= rad; ++c) for (int a = -rad; a <= rad; ++a) for (int b = 2; b >= -2; --b) { if (a * a + c * c > rad * rad + 1) continue; if (!P.get(x + a, y + b, z + c) || P.get(x + a, y + b + 1, z + c)) continue; Chunk *k = P.edit(P.ci((x + a) >> 4, (y + b) >> 4, (z + c) >> 4)); uint8_t &s = k->stain[Part::vi(x + a, y + b, z + c)]; s = (uint8_t)std::min(255, s + (a || c ? amount * 2 / 3 : amount)); break; }
    o->vol.touch(0, x, y, z); return true; }
  return false;
}
void Bits::step(World &w, float dt, Vec3 wind) {
  for (auto &q : w.water) for (int i = 0; i < 2; ++i) add(q.at + rv() * .05f, q.v + rv() * .35f, .010f + r() * .014f, .10f + r() * .12f, 206u | 222u << 8 | 230u << 16, 5); // hot water on its way down
  for (auto &f : w.men) for (auto &wd : f->wounds) { if (wd.flow < .004f || b.size() > cap * 3 / 4) continue; float rate = std::min(60.f, wd.flow * 420) * gore; if (r() > rate * dt) continue; Obj &o = *f->body; Body *bd = o.body[o.alias[wd.bone]]; if (!bd) continue; Vec3 p = o.pose().m[wd.bone] * wd.bind; float pulse = wd.artery && f->blood > .2f && !f->dead ? (.6f + .6f * std::sin(w.time * 9)) * std::min(1.f, wd.flow * 9) : 0; int c = 90 + (int)(r() * 60); add(p, bd->GetPointVelocity(JPH::RVec3(p)) * .7f + rv() * .25f + (bd->GetRotation() * -wd.nrm + Vec3(0, .6f, 0)) * (pulse * 1.7f), .007f + r() * .010f, 3, rgb(c, 8, 8), 0); }
  for (size_t i = 0; i < b.size();) { Bit &q = b[i]; q.age += dt; bool gone = q.age > q.life;
    if (q.kind == 3) { q.v += (Vec3(wind.GetX() * .5f, .9f, wind.GetZ() * .5f) + rv() * 3.2f - q.v * .8f) * dt; } else if (q.kind == 4) { q.v += (wind * .25f - q.v * 3.f) * dt; } else q.v += Vec3(0, -9.81f, 0) * dt; q.p += q.v * dt;
    if (q.kind == 0 && q.p.GetY() < 4.6f) { bool hit = false; for (auto &o : w.objs) if (o->kind == 4 && o->alive) { Part &P = o->vol.parts[0]; if (P.get((int)std::floor(q.p.GetX() / P.v) - P.o[0], (int)std::floor(q.p.GetY() / P.v) - P.o[1], (int)std::floor(q.p.GetZ() / P.v) - P.o[2])) { hit = true; break; } } if (hit) { stain(w, q.p, 60 + (int)(q.size * 5200), q.size > .013f ? 1 : 0); gone = true; } if (q.p.GetY() < -.2f) gone = true; }
    if (q.kind == 2 || q.kind == 1) if (q.p.GetY() < .045f && q.v.GetY() < 0) { q.p.SetY(.045f); q.v = Vec3(q.v.GetX() * .45f, -q.v.GetY() * .28f, q.v.GetZ() * .45f); }
    if (gone) { b[i] = b.back(); b.pop_back(); } else ++i; }
}
} // namespace lamp
