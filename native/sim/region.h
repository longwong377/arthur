// The country round the fort (master prompt 14.2: "One seamless region about three to four kilometers across"). One answer to "how high is it here",
// for what is drawn, for what is stood on, for the trees and for the roads. Everything in it comes from the seed.
#pragma once
#include "json.h"
#include <cstdint>
#include <string>
#include <vector>
namespace lamp {
struct Region {
  static constexpr float SPAN = 3584, HALF = SPAN / 2; static constexpr int LEAF = 28; // metres on a side; the smallest square of ground that is drawn in one piece
  struct Pt { float x = 0, z = 0; };
  struct Site { std::string id, say; float x = 0, z = 0, y = 0, rx = 0, rz = 0, soft = 40; bool flat = false; }; // rx, rz: half its made ground. flat: the ground is levelled for it
  struct Road { std::string id; std::vector<Pt> p; std::vector<float> y; float half = 1.2f; bool stone = false; };
  Region(uint32_t seed, const Json &fort, const Json &home);
  float ox = 0, oz = 0, oy = 0; void stand(const std::string &site); // whose ground is at 0, 0, 0 now
  float height(float x, float z) const;                                // here and below: where you stand is measured from there
  float drawn(float x, float z) const;                                 // the same, but out of the way under ground somebody made
  float wet(float x, float z) const, wood(float x, float z) const;     // standing water and bog 0..1; how thick the trees stand 0..1
  struct Near { float side = 99, y = 0; int road = -1; }; Near road(float x, float z, float reach = 14) const; // which side of the nearest road, how far, and how high it lies there
  bool river(float x, float z, float &off, float &half) const;         // how far from the middle of it
  float lean(float x) const { return (course(x + ox + 9) - course(x + ox - 9)) / 18; } float wall(float x) const { return line(x + ox) - oz; } // which way it runs there; where the great Wall stands
  const Site *site(const std::string &id) const; std::string json() const;
  std::vector<Site> sites; std::vector<Road> roads; Pt mid; float level = 0, bed = 1.2f, run = 1; // the river: how high it stands, how deep, how fast
  void mesh(float x0, float z0, float size, std::vector<float> &pos, std::vector<float> &nrm, std::vector<float> &tone, std::vector<int> &idx) const;
  void woods(int cx, int cz, float cell, int most, std::vector<float> &out) const; // x y z turn size pick, six to a tree
  void tufts(int cx, int cz, float cell, int most, std::vector<float> &out) const; // x y z turn size reed
  struct Sow { float many, scale, from, to, wet0, wet1, s0, s1; };          // how many to a square metre, how big its patches are, where in the swell they begin and are full, how wet it likes it, size
  void flora(int cx, int cz, float cell, int kind, const Sow &k, std::vector<float> &out) const; // twelve numbers to a plant, as a MultiMesh keeps them
  void paint(int n, std::vector<float> &out) const;                      // the roads from above, for the ground to be painted by
private:
  uint32_t sd; float lx, z0, z1, amp, drop, far_, trees, wetness, bloom = 0; std::vector<float> hole; bool curtain = false, own = false; float cg = 0, cz = 0; float rz = 0, rw = 4; Pt gs, gn; bool hasS = false; int odd = 0;
  std::vector<std::vector<uint32_t>> cells; static constexpr float CELL = 32; int cellOf(float x, float z) const;
  float n2(float x, float z) const, base(float x, float z) const, valley(float x, float z, float h) const, line(float x) const, ridge(float x, float z) const, course(float x) const, bare(float x, float z) const, raw(float x, float z) const;
  std::vector<Pt> find(Pt a, Pt b) const; void lay(const std::string &id, std::vector<Pt> p, float half, bool stone); std::vector<uint8_t> shut;
  friend struct RegionTest;
};
}
