// One night at the fort: who knows what, who dares what, and what everyone does about it.
// No Godot, no graphics. The same minds run in tests, behind the player and against them.
#pragma once
#include <map>
#include "world.h"
#include "works.h"
#include <functional>
namespace lamp {
struct Nav {                                 // where feet can go
  struct Node { std::string name; Vec3 p; std::vector<int> to; }; std::vector<Node> n;
  void load(const Json &j); int find(const std::string &s) const; int near(Vec3 p) const;
  std::vector<int> path(int a, int b, float cut = 24) const; float wz0 = 0, wz1 = 0, wx = 0; /* a river across the way, and where its bridge is: wading counts for more than twice as far */ std::map<uint64_t, int> shut; /* ways with timber across them, and which. cut: how far somebody would rather walk than hack through; under 0, not at all */
};
enum Job { J_POST, J_SLEEP, J_WAKE, J_DEFEND, J_HUNT, J_CREEP, J_LADDER, J_RAM, J_CLIMB, J_OPEN, J_FLEE, J_PLAYER, J_TORCH, J_GONE, J_WORK };
struct Chore { Vec3 at{0, 0, 0}; float yaw = 0, low = 0; int task = 0; bool lie = false, out = false, there = false; Vec3 face{0, 0, 0}; bool facing = false, wild = false; /* open country: straight there, there are no paths */ float room = 0; int run = 0; /* after somebody: 1 to lay hands on him, 2 to kill him */ }; // by day: where someone's work is, which way they face at it, what their hands do. out: through the gate and away
struct Mind {
  int man = -1; Job job = J_POST; int post = -1, goal = -1, haul = -1, slot = 0, group = 0; std::vector<int> path; size_t at = 0; Vec3 aim{0, 0, 0}; float shootT = 0; int sentN = 0, mark = -1, duel = -1, price = -1; float duelT = 0; /* who they have sworn to fight, and until when; who there is a price on */ bool toAim = false, leader = false, awake = true;
  float nerve = .75f, brave = .75f, skill = .5f, wait = 0, think = 0, stuck = 0, gateT = 0, upT = 0, look = 0, useT = 0, stoneT = 0; Vec3 last{0, 0, 0}; std::vector<float> known; /* by man */ Vec3 goQ{1e6f, 0, 0}; int round = 0; float roundT = -1; float goBest = 1e9f, goT = 0, navT = -1; bool wet = false; /* in the river, when they last looked */ bool warned = false, saidFlee = false, torch = false, ringer = false, lame = false, within = false;
  bool away = false, carry = false; int hold = -1, rope = -1, plan = 0, way = 0; float rob = 0, wayT = 0; Vec3 via{0, 0, 0}; /* in the open (open.inl): too far off to know of it; arms full; whom he leads off, and who leads him; how a villager takes it */
  Chore ch; float dodge = 1, dodgeT = 0, cornered = 0, heard = 0, orderT = 0; int order = -1, need = -1, obj = -1;
};
struct Fire { Vec3 p; float heat = 1; bool roof = false; };
struct Someone { std::string who, title, name, model, weapon, shield, way, shot, ways; /* ways: how somebody who once was you was seen to fight (11.1) */ std::vector<std::string> wears; int shots = 0; /* what else hangs on them, and what they have to shoot */ int group = 0; float skill = 0, brave = 0, fame = 0, dogged = 0; bool chief = false, second = false, helper = false, guest = false, wake = false; }; // one person of tonight: what they are, what they carry and how they fight. group: 0 and 1 a ladder, 2 the ram, 3 bare hands
std::vector<Someone> musterRoll(const Json &people, const Json &names, int side, int n, uint32_t seed); // who is here tonight, from the seed (game/data/fighters.json, names.json). The first of them leads
std::vector<Someone> guestRoll(const Json &people, const Json &guests, int side); // people who already have a name and a life: each always looks the same, from what they are
struct RaidPlan { std::string aim, target, say; std::vector<std::string> places; bool rush = false; }; // what the Romans came to the Britons' home for. aim: burn, steal, kill, free
struct Cast { RaidPlan raid; int romans = 6, britons = 8; float romanSkill = .55f, britonSkill = .55f; int side = -1; bool day = false; Json people, names, guests[2]; int field[2] = {0, 0}; }; // field: the most who stand in the yard at once, 0 for everyone. The rest come as others fall. // guests: the week's own people, if this night belongs to a week. side: the player's, or -1 for nobody
struct Hands {                               // whoever owns the models puts bodies and things into the world for us
  std::function<int(const Someone &who, int side, Vec3 at, float yaw, int i)> man; std::function<int(const char *model)> thing, gear; /* gear: a weapon by its name */ std::function<int(const char *model, Vec3 at, bool rooted)> prop; }; // man is called again later, when more people come

class Night {
public:
  World &w; Nav nav; Json plan; std::vector<Mind> minds; std::vector<Fire> fires; int place = -1; uint32_t seed0 = 1; std::mt19937 rng{1};
  float t = 0, length = 420, moon = .10f, wet = .6f; bool alarm = false, bell = false; float alarmT = -1; bool lamp = true; int lampObj = -1; int result = 0; std::string why; // result: 1 the Romans held, 2 the Britons took it
  struct Ground { float w = 12, n = 10.2f, s = 12, t = 2.2f, h = 3.6f, gx = 0, far = 17, creep = 5.3f, lie = 7.3f, ram = 8.8f; /* how far the ground runs out in front, and where in it the climbers, the ladders and the ram wait for their moment */ Vec3 hq{0, 0, 0}; float hx = 2.7f, hz = 1.85f; std::vector<float> climbs; } G; // the shape of this fort, from its plan
  bool inside(Vec3 p) const { return std::abs(p.GetX()) < G.w && (p.GetY() > G.h - .6f ? p.GetZ() < G.n - .1f && p.GetZ() > -G.s + .1f : p.GetZ() < G.n - 1.3f && p.GetZ() > -G.s + 1.3f); }
  bool inHq(Vec3 p) const { return std::abs(p.GetX() - G.hq.GetX()) < G.hx && std::abs(p.GetZ() - G.hq.GetZ()) < G.hz; }
  bool lastStand = false; float hqT = 0; int north = 0, south = 1; int leaderOf[2] = {-1, -1}; int player = -1; int began[2] = {0, 0}, dead[2] = {0, 0}, fled[2] = {0, 0}, lame[2] = {0, 0}; std::string planName; std::vector<std::pair<int, std::string>> said; std::vector<Someone> roll[2]; std::vector<std::pair<int, int>> whoIs; /* by man: side, and place in the roll */ const Someone *someone(int man) const { return man >= 0 && man < (int)whoIs.size() && whoIs[man].second >= 0 ? &roll[whoIs[man].first][whoIs[man].second] : nullptr; }
  std::unique_ptr<Works> works; void wood(const Json &shop, bool stock = true); bool goTo(int man, Vec3 p); void crewTalk(); // timber to build with, and getting to where it is wanted
  bool day = false; int exit = 0; void send(int man, const Chore &c); int fetch(int side, int i, const Chore &c, bool here); void drop_(int man); /* out of sight, out of the yard: nobody sees them go */ void wider(const Json &nav_, Vec3 at); /* the south road and the village at the end of it, to walk on */ void toil(Mind &m); void settle_(Chore &c, int man); /* room > 0: find a free place to stand near there, with nobody else's work on it */ // day: nobody is fighting. send: go and do this. fetch: someone of the roll comes into the world, in place or through the gate
  float brk = 2; bool calledOff = false; int waiting(int side) const { return (int)rest[side].size(); } // brk: the share of losses at which the attackers call it off
  Night(World &world, const Json &placePlan, int placeObj, uint32_t seed);
  ~Night();
  void addRoman(int man, float skill, float brave, int k, bool sentry); void addBriton(int man, float skill, float brave, int k, int group);
  void addHaul(int haul, int group); void begin(); void muster(const Cast &c, const Hands &h);
  void step();                                // called by the world between thinking and moving
  void order(int byMan, int kind); std::string use(int man); std::string canUse(int man) const; bool take(int man); void leave(); int next(int man) const; // take: carry on as this man
  float watched(int man) const;            // how sure the other side is that you are there, 0 to 1
  float light(Vec3 p) const; bool lampBroken() const; float nerveOf(int man) const; int mindOf(int man) const; int nearest(Vec3 p) const;
  void walkTo(Mind &m, Vec3 p, bool run, bool low); bool follow(Mind &m, int goal, bool run, bool low); struct Piece { int kind = 0, tie = 0; float roll = 0; Vec3 a, b; }; bool frameOf_(const std::string &place, Vec3 &o, Vec3 &x, Vec3 &z, float &along) const; std::vector<Piece> drawing(const Json &shape, const std::string &place, int level, bool night) const; std::vector<Vec3> stages; /* archers' platforms: where to stand on each */ bool mount(Mind &m); void lookUp(Mind &m); void dread(); bool duelling(Mind &m); struct Feared { float t = 0, again = 0; int answers = 0; bool price = false; }; std::vector<Feared> feared; int snare(const std::string &place, int log, int frame); float snared(const std::string &place) const; std::vector<std::string> trapAt; int hang(const std::string &place, int pot, int fork, int n = 9); float hung(const std::string &place) const; std::vector<std::string> potAt; int stand(const Json &shape, const std::string &place, int from, int to, bool night); float standing(const Json &shape, const std::string &place, int level, bool clear = false); // what was ordered on the slate
  size_t navN = 0; int waysAt = 0, waysT = -1, waysU = 0; void ways(); bool hew(Mind &m, int obj); bool clearWay(Vec3 a, Vec3 b, int *by) const; void polite(Mind &m);
  // ---- the Britons' own ground, and Rome in it (raid.inl). A attacks, D lives here
  enum RaidAim { R_BURN, R_STEAL, R_KILL, R_FREE }; struct Goal { std::string place; Vec3 at{0, 0, 0}, face{0, 0, 0}; float work = 0, much = 0; bool done = false; };
  struct Raid { int aim = R_BURN; std::vector<Goal> goals; std::string target, say; int prey = -1; bool go = false, leave = false, done = false, rush = false; std::vector<int> laden; } raid; bool home = false; int A = 1, D = 0, away = 0; bool slipped = false; bool over = false; Vec3 overIn{0, 0, 0}, overOut{0, 0, 0}, overTop{0, 0, 0}; /* a place at the back where the palisade can be climbed (6.7) */ std::vector<int> posts; int preyMan() const; bool errand(int man, float dt);
  // ---- in the open, by day or night, among people who are there already (open.inl)
  struct Clash { bool on = false, done = false, left = false; Vec3 c{0, 0, 0}, from{0, 0, 0}, safe{0, 0, 0}; float far = 70; int most = 12, laden = 0; std::vector<Vec3> rob, hide; std::vector<float> robT; std::vector<int> civil; std::vector<char> isCivil; std::vector<std::pair<int, int>> led; } open; // c: the middle of it. from: where the Britons come from, and go. safe: where the others run. led: who was led off, and by whom. left: you were gone before the end
  int breakOut(const Json &people, const Json &guests, const Clash &k); void settleDown(); bool civil(int man) const { return open.on && man >= 0 && man < (int)open.isCivil.size() && open.isCivil[man]; }
private:
  bool roam(Mind &m, Vec3 q, bool run, bool low); Vec3 ground(Vec3 p) const; int nearFoe(const Mind &m, float r, bool any) const; void offWith(Mind &m, bool ran); bool seenOff(Vec3 p) const; void openMind(Mind &m); void letLoose(Mind &m); void rover(Mind &m); void stander(Mind &m); void bystander(Mind &m); void openFlee(Mind &m); void openJudge();
  std::vector<Vec3> from[2]; int slotAt = -1; Goal *goalNow(); Vec3 goalAt(const Goal &g) const; void raidStart(const Cast &c, const Hands &h); void addHome(int man, float skill, float brave, int k, bool post); void finished(int man); void kindle(Vec3 c); bool douse(Vec3 p, float dt); void raider(Mind &m); void waker(Mind &m); void raidJudge(); void backWay(Vec3 goal); bool crossing(Mind &m, bool in); void backOut(Mind &m);
  struct HaulPlan { int haul = -1, group = 0; Vec3 foot, top, c, dir{0, 0, -1}; bool ram = false, lost = false; /* the river has it */ }; std::vector<HaulPlan> gear; int tick = 0; float assaultT = 60, groupT[4] = {0, 0, 0, 0}; struct Burn { int part, chunk; float fuel, heat; Vec3 p; bool wide = false; }; // wide: not only thatch: whatever will burn
  std::vector<Burn> burn, thatch; bool looked = false; float gateT = -99, lampT = 0; bool wallAhead(int man, Vec3 &foot, Vec3 &top) const;
  float r01() { return (rng() % 100000) / 100000.f; }
  std::vector<int> rest[2]; Hands hands; int field[2] = {0, 0}, mySide = -1; float restT = 0, baseSkill[2] = {.55f, .55f}; void arrive(); void place_(int side, int i, Vec3 at, float yaw, bool post);
  void heaps(const Hands &h); int potOver(int man, bool sure) const; int potBy(int man) const; int trapBy(int man) const; bool inWay(Vec3 p, float more = 0) const; int below(int man, float far) const; void letOver(int man, int who); bool stones(Mind &m); /* drop.inl */ void senses(); void nerves(); void hearEvents(); void mind(Mind &m); int foeFor(Mind &m, float reach); bool volley(Mind &m, bool hidden); void fight(Mind &m, int foe); void shout(int man, const std::string &s, float loud); void flee(Mind &m); void fireStep(); void judge(); void ring(int man); void carry(Mind &m, HaulPlan &g, bool now); void drop(HaulPlan &g);
  Vec3 pos(int man) const { return Vec3(w.men[man]->body->centre) - Vec3(0, .35f, 0); } bool up(int man) const { auto &f = *w.men[man]; return !f.dead && !f.down; } bool out(int man) const; int threats(Vec3 p, int side, float r) const;
public:
  void ignite(Vec3 p, float r); std::vector<Vec3> flames() const;
};
} // namespace lamp
