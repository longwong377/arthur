// Voxel volumes: the one material system behind bodies, gear, props and buildings.
#pragma once
#include <array>
#include <Jolt/Jolt.h>
#include <Jolt/Math/Mat44.h>
#include <Jolt/Math/Vec3.h>
#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>
#include "json.h"
namespace lamp {
using JPH::Mat44; using JPH::Quat; using JPH::Vec3;

struct Material {
  std::string name; float cut = 5000;   // J per m2 of cut face, edge-on
  float blunt = 1e4;                    // J per m2 to break by force
  float density = 1000; bool soft = false; // soft: cannot hold a limb on (cloth, mail, hair, plate)
  bool flesh = false, bone = false, organ = false, vital = false, vessel = false; int sound = 0;
};
struct Materials { std::vector<Material> m; int find(const std::string &n) const; void load(const Json &j); };

struct PalEntry { uint8_t r, g, b; uint8_t mat; float gloss; std::string name; uint8_t axis = 0; int16_t of = -1; uint8_t made = 0; }; // of: the shade this one stands in for, made: 2 mended with fresh stuff, 3 charred. axis: way the grain runs, 0 up, 1 along x, 2 along z

constexpr int CN = 16, CV = CN * CN * CN;
struct Chunk {
  uint8_t pal[CV], bn[CV], w[CV], stain[CV]; int count = 0;
  // cached connectivity
  uint8_t lab[CV]; uint8_t nlab = 0; uint8_t softLab[64]; bool labOk = false; uint16_t bones = 0;
};
using ChunkP = std::shared_ptr<Chunk>;

struct Part {
  float v = .006f; int o[3] = {0, 0, 0}, c[3] = {0, 0, 0}; std::string name; std::vector<ChunkP> ch;
  int ci(int x, int y, int z) const { return x + c[0] * (y + c[1] * z); }
  const Chunk *chunk(int x, int y, int z) const { return (unsigned)x < (unsigned)c[0] && (unsigned)y < (unsigned)c[1] && (unsigned)z < (unsigned)c[2] ? ch[ci(x, y, z)].get() : nullptr; }
  static int vi(int x, int y, int z) { return (x & 15) | (y & 15) << 4 | (z & 15) << 8; }
  uint8_t get(int x, int y, int z) const { const Chunk *k = x < 0 || y < 0 || z < 0 ? nullptr : chunk(x >> 4, y >> 4, z >> 4); return k ? k->pal[vi(x, y, z)] : 0; }
  Vec3 pos(int x, int y, int z) const { return Vec3((x + o[0] + .5f) * v, (y + o[1] + .5f) * v, (z + o[2] + .5f) * v); }
  Chunk *edit(int i);                       // copy on write
  void set(int x, int y, int z, uint8_t p, uint8_t b = 0, uint8_t w = 0);
  void alloc(int ox, int oy, int oz, int nx, int ny, int nz, float vs);
};

struct Bone { std::string name; int parent = -1; Vec3 head, tail, lo, hi; float radius = .05f; };
struct Seam { int fp, fx, fy, fz, cp, cx, cy, cz; };

struct Volume {                             // what a thing is made of, right now
  std::vector<Part> parts; std::vector<uint64_t> dirty; // mesh blocks to rebuild: part<<48|bx<<32|by<<16|bz
  void touch(int part, int x, int y, int z);
  long count() const;
};
struct Model {                              // the asset
  std::vector<PalEntry> pal; std::vector<Bone> bones; std::vector<Seam> seams; Volume vol; Json meta; std::string name; std::vector<std::array<float, 7>> pits; std::vector<std::array<float, 6>> tufts; /* where a tree carries leaves: middle and size */ /* where the flat ground is dug away: x0, z0, x1, z1, how deep, which end is the causeway (0: neither end, it runs on), and how steep the sides are */
  bool load(const uint8_t *d, size_t n, const Materials &mats);
  void findSeams(); void stitch(const std::vector<Material> &mats); // sewn on: a sole, a buckle or a knife at the belt that touches nothing solid is still part of the whole, until somebody cuts it off
};

constexpr int BN = 48;                      // mesh block edge in voxels (3 chunks)
struct MeshOut { std::vector<float> pos, nrm, uv; std::vector<uint32_t> col; std::vector<int32_t> bones; std::vector<float> wts; std::vector<int32_t> idx; };
// Faces with stepped edges and smooth normals. `greedy` merges flat runs (buildings).
void meshBlock(const Part &p, const std::vector<PalEntry> &pal, const std::vector<Material> &mats, int bx, int by, int bz, MeshOut &out, bool skinned, bool greedy, int shade = 0); // shade: outline only, for shadows; 2 leaves the bare ground out
Part halve(const Part &p); // the same thing at half the detail, for distance

// ---- cutting
struct SkinPose { Mat44 m[16]; };           // bind space -> world, per bone
struct Sweep { Vec3 a0, b0, a1, b1; float half = .004f; };
struct Hit { float s; int obj; int part; uint32_t vox; uint8_t pal; Vec3 p; }; // s: how far through the sweep, 0..1
void sweepVoxels(const Volume &v, const SkinPose &pose, const Sweep &s, int obj, std::vector<Hit> &out);
Vec3 skinPos(const SkinPose &p, uint8_t bn, uint8_t w, Vec3 b);

// ---- falling apart
struct Comp { long voxels = 0, solid = 0; uint32_t boneCount[16] = {0}; Vec3 bmin[16], bmax[16], sum[16]; };
struct Split { std::vector<Comp> comps; std::vector<std::vector<int16_t>> of; }; // of[part][chunk*64+label] -> comp
void relabel(Part &p, const std::vector<PalEntry> &pal, const std::vector<Material> &mats);
Split connect(Volume &v, const std::vector<Seam> &seams, const std::vector<PalEntry> &pal, const std::vector<Material> &mats, const std::function<bool(Vec3)> &anchored = nullptr);
Volume extract(Volume &from, const Split &s, int comp);   // moves one component out

uint32_t hash(uint32_t x); inline float h01(int x, int y, int z, int s = 0) { return (hash(x * 73856093u ^ y * 19349663u ^ z * 83492791u ^ s * 2654435761u) & 0xffff) / 65535.f; }
} // namespace lamp
