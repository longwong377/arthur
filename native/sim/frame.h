// Loads in anything built: weight travels through every joint to the ground (master prompt 7.1, 21.2).
// Knows nothing about bodies or pictures. Timbers are stiff, joints are springs that hold so much and no more.
#pragma once
#include <Jolt/Jolt.h>
#include <Jolt/Math/Quat.h>
#include <Jolt/Math/Vec3.h>
#include <string>
#include <vector>
#include "json.h"
namespace lamp {
using JPH::Quat; using JPH::Vec3;
struct TieKind { std::string name; float kn = 5e6f, ks = 5e6f, kr = 2e3f; float pull = 1500, shear = 6000, turn = 150; bool rest = false; float mu = .45f; float work = 6; }; // stiffness; strength in N and Nm; rest: only pushes; work: seconds to make
struct PartKind { std::string name, shape, ramp, mat; float w = .2f, h = .2f, min = .5f, max = 5; float density = 750, bend = 38e6f; float work = 4; bool laid = false; }; // bend: Pa at which it breaks
struct Shop { std::vector<TieKind> ties; std::vector<PartKind> parts; int tie(const std::string &n) const; int part(const std::string &n) const; void load(const Json &j); };

constexpr int ST = 16;                       // places along a timber where the section is watched
struct Timber {
  int id = -1; bool on = true; Vec3 a, b; Quat rot = Quat::sIdentity(); float w = .2f, h = .2f, density = 750, bend = 38e6f; // a to b is the length, w and h the section, in the frame of rot (y along)
  float whole[ST]; float made = 1;           // how much of the section is left at each place; how well it was made
  struct Load { Vec3 at, f; }; std::vector<Load> loads; float use = 0; int worst = 0; // use: 1 is the most it can carry
  Timber() { for (float &q : whole) q = 1; } float length() const { return (b - a).Length(); } Vec3 mid() const { return (a + b) * .5f; } float mass() const { return length() * w * h * density; }
};
struct Tie { int a = -1, b = -1; int kind = 0; Vec3 at, n{0, 1, 0}; float half = .08f, made = 1; bool on = true; float use = 0; Vec3 f{0, 0, 0}; char why = ' '; bool open = false, slide = false, tip = false; }; // b -1: the ground, a wall or bedrock; n points from b to a; f: force on a; why: p pulled, s sheared, t turned

struct Collapse { std::vector<int> snapped, parted, fallen; int rounds = 0; bool any() const { return !snapped.empty() || !parted.empty() || !fallen.empty(); } };
struct Frame {
  const Shop *shop = nullptr; std::vector<Timber> t; std::vector<Tie> j; int its = 0;
  void solve();                               // fills use and f; changes nothing else
  Collapse settle();                          // solve, break the worst, solve again, until it stands or lies
  float give(int timber, Vec3 at, Vec3 dir) const; // metres per newton pushed there: how far a blow is taken up
  std::vector<int> loose() const;             // timbers with no way down to the ground
private:
  std::vector<double> u; std::vector<char> gone; void forces(); };
} // namespace lamp
