// Building with real timbers in the world (master prompt 7.1). A timber lies about, is carried by as many people as it
// needs, is lifted into its place by their arms, and is fixed with a joint that holds so much and no more.
// What is fixed stands still and is worked out by Frame; what gives way is a loose object again.
#pragma once
#include <map>
#include "frame.h"
#include "world.h"
namespace lamp {
struct Joinery { int other = -1; Vec3 at, n{0, 1, 0}; bool ground = false; }; // where a new timber would touch what is there
struct Aim { bool hit = false; Vec3 at, n; int timber = -1; float s = 0; }; // what the eye rests on; s runs along a timber from 0 to 1
struct Task {                                // one timber somebody wants somewhere
  int id = 0, kind = 0, tie = 0, side = 0; Vec3 a, b; Quat rot = Quat::sIdentity(); int obj = -1, timber = -1; std::vector<int> men; int phase = 0; // 0 needs a timber, 1 being fetched, 2 lifted into place, 3 being fixed, 4 done, 5 cannot be done
  bool undo = false; int again = 0 /* times it came down and went up once more */, told = 0, last = -1; int jam = 0; float near = 1e9f, nearT = 0, notT = 0; int not_ = -1, skip = -1; /* who gave it up as out of his reach, and the timber that lay badly, for a while */ /* how close it has been carried, and since when no closer */ float work = 0, need = 0, t = 0, made = 1; std::string why; float len() const { return (b - a).Length(); } };
class Works {
public:
  World &w; Shop shop; Frame frame; std::vector<Task> tasks; int parted = 0, snapped = 0, fallen = 0; float msSolve = 0; std::vector<std::string> said; std::map<int, std::pair<Vec3, float>> held; /* where somebody at work was, and since when they have got nowhere */
  Works(World &world, const Json &shopData);
  // making and taking apart
  int lumber(int kind, float len, Vec3 mid, float yaw, int var = -1);              // a loose timber on the ground; returns the object
  int fix(int obj, int kind, Vec3 a, Vec3 b, Quat rot, int tie, float made); // it is where it belongs: join it to what it touches. Timber number, or -1
  int raise(int kind, Vec3 a, Vec3 b, float roll, int tie, float made = 1); // creative building: there at once
  bool pull(int timber);                                              // knock the joints out and take it back
  std::vector<Joinery> touches(int kind, Vec3 a, Vec3 b, Quat rot, int self = -1) const; static Quat pose(Vec3 a, Vec3 b, float roll);
  Vec3 snap(Vec3 p, float reach, int *timber = nullptr) const;        // ends, thirds and the middle of what stands near
  Aim aim(Vec3 from, Vec3 to) const;
  // people
  int plan(int kind, Vec3 a, Vec3 b, float roll, int tie, int side); int unpick(int timber, int side); /* take it down again, with care */ const Task *waits(const Task &q) const; bool meets(const Task &p, const Task &q) const; void mend(); void drop(int task); bool join(int task, int man); void leave(int man); int taskOf(int man) const; int hands(int kind, float len) const; // how many people it takes
  std::function<bool(int man, Vec3 p)> go;                            // how a person walks there; true when they are close
  int player = -1;                                                    // moves by himself
  std::function<float(int man)> skill;                                // 0 to 1, building
  void step(); float strain(int obj) const; int timberOf(int obj) const { return obj >= 0 && obj < (int)at_.size() ? at_[obj] : -1; } bool stands(int timber) const { return timber >= 0 && frame.t[timber].on; }
  void struck(int obj, Vec3 p, Vec3 dir, float joules, int by = -1);              // a ram, a falling body, a kick
private:
  struct Blow { int timber; Vec3 p, f; float t, E; }; std::vector<Blow> blows; std::vector<int> at_; std::vector<long> whole_; int tick = 0, nextId = 1; bool stale = false; std::map<std::string, int> made_; std::vector<float> was_;
  friend class World; public: std::vector<int> dusk; /* put across at nightfall and taken away in the morning */ void pause(bool on) { hold = on; if (!on) resolve(); } private: bool hold = false; /* while a whole building is being put back, nothing is worked out until the last piece is in */
  int model(int kind, float len, int var = -1); void body(Obj &o, Vec3 mid, Quat rot, bool settled); void loads(); void resolve(); void watch(); void hand(Task &q);
};
} // namespace lamp
