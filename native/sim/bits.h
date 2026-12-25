// Small flying things: blood, sparks, splinters, embers, dust. For the eye only; they never change a fight.
#pragma once
#include "world.h"
namespace lamp {
struct Bit { Vec3 p, v; float size, life, age; uint32_t col; uint8_t kind; };   // kind 0 blood, 1 spark, 2 chip, 3 ember, 4 dust or steam, 5 water
struct Bits { std::vector<Bit> b; std::mt19937 rng{7}; float gore = 1; size_t cap = 2600;
  float r() { return (rng() & 0xffff) / 65535.f; } Vec3 rv() { return Vec3(r() * 2 - 1, r() * 2 - 1, r() * 2 - 1); }
  void add(Vec3 p, Vec3 v, float size, float life, uint32_t col, uint8_t kind) { if (b.size() < cap) b.push_back({p, v, size, life, 0, col, kind}); }
  void onEvent(World &w, const Event &e); void step(World &w, float dt, Vec3 wind); bool stain(World &w, Vec3 p, int amount, int radius); };
}
