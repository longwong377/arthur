// The fight, and everything physical around it. No Godot, no graphics: runs headless in tests.
#pragma once
#include "region.h"
#include <array>
#include <array>
#include "vox.h"
#include <Jolt/Physics/PhysicsSystem.h>
#include <Jolt/Physics/Body/Body.h>
#include <Jolt/Physics/Constraints/TwoBodyConstraint.h>
#include <deque>
#include <functional>
#include <random>
namespace lamp {
using JPH::Body; using JPH::Ref; using JPH::Quat;
constexpr float DT = 1.f / 120.f;
enum B { PELVIS, ABDOMEN, CHEST, HEAD, UARM_L, FARM_L, HAND_L, UARM_R, FARM_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R, NB };
enum Ev { EV_SWING, EV_CLASH, EV_CUT, EV_SLAP, EV_ARMOR, EV_SHIELD, EV_STEP, EV_FALL, EV_DEATH, EV_SEVER, EV_BREAK, EV_THUMP, EV_KICK, EV_THRUST, EV_WORLD, EV_GETUP, EV_DROP, EV_GATE, EV_FIRE, EV_SHOUT, EV_BELL, EV_GONE, EV_GRAB, EV_SLIP, EV_TRIP, EV_STOMP, EV_SHOVE, EV_LODGE, EV_FREE, EV_RATTLE, EV_LOOSE, EV_HURL, EV_STICK, EV_POUR, EV_SCALD, EV_HILT, EV_BUTT, EV_BITE, EV_GOUGE, EV_CHOKE, EV_SNAP, EV_TACKLE, EV_LEAP, EV_SPLASH };
struct Event { int type; Vec3 p, d; float e; int a, b, mat, bone; float t; };
struct V2 { float x = 0, y = 0; V2() {} V2(float a, float b) : x(a), y(b) {} V2 operator+(V2 o) const { return {x + o.x, y + o.y}; } V2 operator-(V2 o) const { return {x - o.x, y - o.y}; } V2 operator*(float s) const { return {x * s, y * s}; } float len() const { return std::sqrt(x * x + y * y); } V2 norm() const { float l = len(); return l > 1e-6f ? V2(x / l, y / l) : V2(0, -1); } };

enum Use { USE_HAND, USE_BOW, USE_SLING, USE_JAVELIN, USE_SPEAR, USE_SHOT, USE_STONE, USE_POT }; // what a thing is for: striking with, shooting, slinging, throwing, thrusting; or being shot
constexpr float BOW = 52, SLING = 44;        // metres a second for an arrow from a full draw, and for a lead shot after a good swing
struct Obj {                                // anything made of voxels
  int use = 0;
  int id = 0; Model *model = nullptr; const struct SweepIndex *index = nullptr; Volume vol; Body *body[16] = {}; Vec3 com[16]; int alias[16]; int nb = 1; std::string name;
  int fighter = -1, owner = -1;             // whose body it is; who is holding it
  int from = -1; float fromT = -9, ran = 0, floats = -1; // who last threw it or let it fall, and when
  int kind = 0;                             // 0 prop, 1 person, 2 weapon, 3 shield or bow, 4 building, 5 ladder, 6 gate leaf, 7 ram, 8 timber (rooted: built into something), 9 arrow or shot
  int gate = -1; int who = -1, since = -1; // whose remains these are, by their number in the week; since: the hour it came to lie here
  bool alive = true, rooted = false; float radius = 1; Vec3 centre; int parentObj = -1;
  float base = 0, tip = 0, width = 0, thick = 0, point = 1, edges = 2, mass = 1, gy = 0; bool flip = false; /* held the other way round, and where along it */ Vec3 pa, pb; bool havePrev = false;
  std::vector<Ref<JPH::Constraint>> joints;
  Vec3 pp[16]; Quat pq[16]; bool hasPrev = false; SkinPose pose() const; SkinPose poseAt(float a) const; // between the last two steps
};

struct SweepIndex { struct K { int x, y, z, bones; Vec3 c; }; struct P { std::vector<K> list; Vec3 lo[16], hi[16]; }; std::vector<P> parts; explicit SweepIndex(const Volume &v); };
void sweepFast(const SweepIndex &x, const Volume &v, const SkinPose &pose, const Sweep &s, int obj, std::vector<Hit> &out); // sweep.cpp: the same hits as sweepVoxels, sooner

enum Busy { TK_NONE, TK_EASE, TK_HAMMER, TK_STIR, TK_CARRY, TK_DIG, TK_MEND, TK_TEND, TK_WARM, TK_TALK, TK_WATCH, TK_FOLD, NTASK }; // ease: arms hanging, swinging as he walks. watch: a weapon at rest beside him
struct Intent {                             // the only way anyone, human or not, moves a body
  V2 move; float yaw = 0; bool sprint = false, crouch = false;
  int attack = 0;                           // 1 tap cut, 2 thrust, 3 steer
  V2 dir{-.7f, -.7f}, centre; float power = 1; V2 steer; float edgeErr = 0;
  bool guard = false; V2 guardAt; bool kick = false, bash = false, climb = false;
  bool pull = false;                        // take back a blow that has not left yet: a feint, if the body sold it
  bool aim = false;                         // held: the arm draws back and the point follows centre; let go, and it drives (attack 2 drives too, pull puts it away)
  bool grab = false; V2 grabAt, haul;       // held: the empty left hand takes hold of what lies nearest that line (same terms as centre) and keeps it; haul drags it: x to the right, y away from you
  bool trip = false, stomp = false;         // the right foot: hook a leg away; come down on whoever is lying there
  int task = 0; float low = 0;               // what the hands are busy with when they are not fighting (enum Busy), and how far down he works, 0 to 1
  int manner = 0; bool leap = false;         // manner: 1 both hands on the weapon (on a sword, the left takes the blade), 2 the sword turned round and held by the blade. leap: off the ground, with whatever speed he has
  int cast = 0; bool howl = false, rattle = false;
  bool hurl = false; int change = 0; Vec3 mark{0, 0, 0}; bool marked = false, lob = false; /* lob: allow for the fall for me (help, 8.1) */ // hurl: held, whatever is in the right hand is drawn back to be thrown, and let go it flies. With a bow or a sling aim does that. mark: the very place it is meant for. change: reach for something else, 1 whatever comes next, 2 to shoot or throw, 3 to fight with // cast: open the hand, 1 the shield (which frees it to grab), 2 the weapon
};
struct Wound { int bone; Vec3 bind, nrm; float flow, area; bool artery; float t; };
struct Swing { int type = 0, phase = 0; float t = 0, s = 0; V2 dir, centre, from; float power = 1, err = 0; bool hit = false; float wind = 0; bool held = false; }; // wind: how long this one takes to draw back
struct Hold { Body *b = nullptr; Ref<JPH::Constraint> k; int kind = 0; float t = 0, load = 0, force = 0; Vec3 at{0, 0, 0}, to{0, 0, 0}; bool reaching = false; }; // a hand on something, or a blade stuck in it. kind: 1 limb, 2 shield, 3 weapon, 4 clothes and straps, 5 hair or helmet, 6 an arm round the neck; at: the place, in that body's own frame; to: where the hand is going

enum At { T_FACE, T_NECK, T_CHEST, T_BELLY, T_ARMR, T_FORER, T_HANDR, T_ARML, T_FOREL, T_THIGHL, T_THIGHR, T_SHINL, T_SHINR, NT }; // where a blow can be sent
struct Style {                              // a way of fighting: what someone tends to do, never what he can do (game/data/styles.json)
  std::string name = "soldier"; float gap = .12f, press = .5f, circle = .35f; // how far outside his enemy's reach he waits, how much he walks at him, how much he goes round him
  float thrust = .5f, low = .4f, wide = .5f, board = 0, power = 1, tempo = 1; // what he strikes with and at; board: blows meant for the shield itself
  float feint = .2f, kick = .2f, bash = .2f, step = .5f, combo = .5f;         // step: gives ground rather than block
  float grab = 0, trip = 0, stomp = .3f, rush = 0, howl = 0, rattle = 0, tackle = 0, leap = 0, half = 0; bool guard = true; std::string kit, note; void load(const Json &j); // rush: comes in at a run, and with the others; howl and rattle: works on the nerves first
};
enum Cue { CUE_DRAW, CUE_SHOVE, CUE_HOLD, CUE_PRESSED, CUE_BUSY, NCUE }; // what a partner's body shows: he draws back; he shoves or kicks the man; he has hold of him; he is the one being struck at; he keeps his man's face, so that man's side is to me
enum Answer { ANS_STRIKE, ANS_SEIZE };       // go in on that man now, from where I stand; take hold of him
struct Way { int key = 0; float n = 0, far = 1.4f, blows = 0, thrust = .5f, low = .3f, sham = 0, after = 0, knee = 0, kick = 0, bash = 0, turns = 0, turn = 0, falls = 0, ahead = .5f; // how one person was seen to fight, with this kind of weapon, hurt or whole, alone or in company (11.1). far: how far off a blow is begun; knee: the high one shown and the low one meant; turn: the way round after a bind; ahead: goes in when a friend goes down
  std::array<float *, 14> all() { return {&n, &far, &blows, &thrust, &low, &sham, &after, &knee, &kick, &bash, &turns, &turn, &falls, &ahead}; } std::array<const float *, 14> all() const { return {&n, &far, &blows, &thrust, &low, &sham, &after, &knee, &kick, &bash, &turns, &turn, &falls, &ahead}; } };
struct Noticing { int man = -1, phase = 0; double t0 = 0; float high = 0, over = 0, kickT = 9, bashT = 9; bool shamHigh = false; double sham = -9, bind = -9; Vec3 at{0, 0, 0}, line{0, 0, 1}; struct Fall { int who; double t; float d; }; std::vector<Fall> falls; std::vector<char> downs; };
struct Habit { int partner = -1, cue = 0, answer = 0; float practice = 0; int tried = 0, worked = 0, unseen = 0; bool on = false; float at = -9; }; // what two people have learned to do together. It belongs to this partner and this sign, and is nothing without them
struct Stroke { int type = 0, where = -1; V2 dir{-.7f, -.7f}, centre; float score = 0, along = 0, clear = 1; };
struct Bot {
  Vec3 miss{0, 0, 0}; float hold = 0, patience = 1; bool sent = true; /* shooting: how far off this one will go, and how long he waits on it */
  bool on = false; float skill = .5f, aggression = .5f; int target = -1; float wait = 0, circle = 1, guardT = 0; bool passive = false, press = true, led = false; /* led: someone else chooses who to fight */ std::mt19937 rng{1};
  struct Seen { Vec3 at, vel, part[NT], board, boardN, boardU, grip, tip; float yaw = 0, boardW = 0, boardH = 0, eyes = 0, s = 0; V2 blade; int phase = 0, type = 0, has = 0; bool down = false, reel = false, armed = false, guard = false; };
  static constexpr int MEM = 40; Seen mem[MEM]; int seen = 0; // what the eyes brought, a moment ago
  int style = 0, brain = 0, plan = 0, play = 0; float next = 0, go = 0, felt = -9, stepT = 0, thinkT = 0, rushT = 2, playT = 0, noiseT = 1, handT = 0, quiet = 0; bool read = false, back = false, masks = false; V2 slip, held; Stroke st; bool cuesHidden = false; int with = -1, was = -1, over = -1, height = 0; float overT = -9, shownT = -9, boundT = -9; float withT = -9; Vec3 boardWas{0, 0, 0}; // brain 1: the old one, in tests only
};

struct Fighter { bool winded = false;
  std::vector<Way> ways, noted; /* what he does, and what has been seen of him */ std::vector<Habit> habits; int id = 0, side = 0; std::string name; Obj *body = nullptr, *weapon = nullptr, *shield = nullptr; Ref<JPH::Constraint> gripR, gripL, pullR, pullL; Body *ghostR = nullptr, *ghostL = nullptr; Intent in; Bot bot; Swing sw;
  float yaw = 0, stand = .93f, mass = 78; V2 p{.15f, .8f}, pv; V2 gp; float ext = .3f, bladeRoll = 0;
  float breath = 1, blood = 1, pain = 0, balance = 1, muscle = 1, support = 1, stunned = 0; float func[16], boneOk[16];
  bool down = false, dead = false; float downT = 0, upT = 9, deadT = 0, t = 0, kickT = 9, bashT = 9, breathT = 0; std::string cause; int killer = -1;
  struct Foot { Vec3 pos, from, to; float t = 1, dur = .3f, gone = 0; /* taken from under him: 1 when his weight was on it, until it stands again */ } foot[2]; std::vector<Wound> wounds; Vec3 vel; float hits = 0; Quat lastEdge;
  float stuck = 0; V2 pLast; Vec3 dbgH{0, 0, 0}, wristR{0, 0, 0}, wristL{0, 0, 0}; Quat q0R{0, 0, 0, 1}, q0L{0, 0, 0, 1}; Vec3 hLast{0, 0, 0}; bool hasLast = false; Vec3 wantB{0, 0, 1}, wantE{1, 0, 0}; float steerLag = 0; V2 steerP; int lastPhase = 0; float swingHeat = 0, lastBlow = -9, lastTouch = -9, lastE = 0;
  bool slung = false; /* hands full: the weapon hangs on him and touches nothing */
  int climb = 0, climbObj = -1, climbStep = 0; float climbT = 9, climbS = 0, climbY = 0, climbD = 0; Vec3 climbN{0, 0, 1}, climbP{0, 0, 0}; // 1 a wall, 2 a ladder, 3 going over the top
  float gnd = -99, flo = 0, flo0 = 0, gv = 0, air = 0, ladderT = -9, lastPush = -9, fell = -9; bool lame = false; Hold hold, lodge;
  int shot = -1, shots = 0, nocked = -1, changing = -1; float draw = 0, drawT = 0, loadT = 0, whirl = 0, spin = 0, hurl = 0, hurlT = 9, hurlP = 0, changeT = 0, farUp = 0, shaky = 0; Vec3 string{0, 0, 0}; /* shooting and throwing (missile.inl): what flies and how much of it is left, the one on the string, what he is reaching for; draw: 0 to 1; farUp: how far the arms have come up to it; string: where the fingers are */
  int tipping = -1, winding = -1; float tipT = 0, scald = 0, scaldT = -9; int load = -1, puts[2] = {-1, -1}; float heldFor = 0, loadGoT = 0, putT = -1, crushT = -9, crushE = 0; bool loadUp = false, loadGo = false; Vec3 loadV{0, 0, 0}; /* a stone in both hands (heave.inl), and what he hung on himself to have them free */
  int taking = -1; float takeT = 0; Ref<JPH::Constraint> both; bool toWeapon = false, hiltHit = false, buttHit = false; Vec3 onWeapon{0, 0, 0}; int tooClose = -1, neck = -1; float wade = 0, under = 0, tug = 0; /* how deep they stand in water, against the height of their hips; how long their head has been under it; how long it has had hold of the shield */ float reachT = 0, hiltT = 9, buttT = 9, leapT = 9, turnT = 9, lungeT = 9, neckT = -9, choke = 0, outT = 0, blindT = -9; /* close.inl: the left hand on the weapon; who the hilt or fist is for; whose neck the arm goes round; how long he has had no air; how long he will lie senseless; until when he cannot see */
  int footDo = 0, heldBy = -1, heldHow = 0; float flow = 0, peril = 0, awe = 0, fame = 0, goodT = -9, steady = -9, dogged = 0; int aweOf = -1, wasPhase = 0; /* nerve.inl: how cleanly it has gone, in how much danger, for this one; how far this one is cowed, and by whom; what is told of them, 0 to 1; until when nothing cows them; and how little they care anyway */ float heldT = -9, fear = 0, lungs = 0, howlT = 9, shook = 0; /* footDo: 0 kick, 1 trip, 2 stomp; lungs: where in a breath he is, under half he is drawing it in; shook: how hard he is being dragged; gnd: the ground under the feet; lame: will not stand again tonight */ int pushedBy = -1;
};
struct Gate { std::string name; Vec3 at; int leaf[2] = {-1, -1}; int inward = -1; float bar = 0, barMax = 6500; bool barred = true; };
struct Haul { int obj = -1, n = 0; Vec3 grip[6]; int man[6] = {-1, -1, -1, -1, -1, -1}; int mode = 0; Vec3 foot, top; float t = 0; bool back = false; float still = 0; }; // 0 carried or lying, 1 being raised, 2 standing
struct Ride { int obj, onto, bone; Mat44 rel; bool worn; }; // something that goes where something else goes: a sword at a hip, an arrow in a shoulder
struct Missile { int obj = -1, by = -1, passed = -1; Vec3 at{0, 0, 0}, v{0, 0, 0}, spin{0, 0, 0}; Quat q{0, 0, 0, 1}; float t = 0, drag = 0; bool point = true; }; // at: its point, or its middle if it tumbles
struct Pot { int obj = -1, frame = -1, by = -1; Vec3 at{0, 0, 0}, out{0, 0, 1}; float litres = 0, full = 0, hot = 0, owe = 0, said = -9, byT = -9; bool lit = false; }; // pot.inl
struct Trap { int obj = -1, frame = -1, by = -1; Vec3 at{0, 0, 0}, out{0, 0, 1}, sill{0, 0, 0}; bool set = false; float wind = 0, sprungT = -9; }; // snare.inl
struct Water { Vec3 at, v; float litres, hot, t; int by; };
struct Stats { int stones = 0, stoned = 0, scalded = 0, snared = 0; int cuts = 0, slaps = 0, armor = 0, shield = 0, clash = 0, severed = 0; double maxSpeed = 0; };

class World {
public:
  void helpers(int n); int watched = -1; std::string wayOut(int man) const; void wayIn(int man, const std::string &s); // whoever is being watched has his ways written down
  Materials mats; Json tune; std::vector<std::unique_ptr<Model>> models; std::vector<std::unique_ptr<Obj>> objs; std::vector<std::unique_ptr<Fighter>> men; std::vector<Event> events; Stats stats; float time = 0; double msStep = 0, msCut = 0; double msPart[6] = {}; /* thinking, orders, muscles, blades, physics, the rest */
  World(); ~World();
  int addModel(const std::string &name, const uint8_t *d, size_t n);
  int addModel(std::unique_ptr<Model> m);
  int spawnMan(int model, int side, Vec3 pos, float yaw, int weaponModel, int shieldModel, const std::string &name);
  int spawnProp(int model, Vec3 pos, Quat rot, bool rooted);
  int spawnBuilding(int model, Vec3 pos);   // static voxels
  void ground(float half);
  void step(); void poise(); size_t evFrom = 0; long tickN = 0;
  struct Flood { bool on = false; float z0 = 0, z1 = 0, top = 0, bed = 0, run = 0; } flood; void current(); /* a river: from bank to bank, its level, its bed and how fast it runs (river.inl) */ std::unique_ptr<Region> country; struct Tile { Body *b = nullptr; double used = 0; }; std::map<std::pair<int, int>, Tile> tiles; void underfoot(); void settle(std::unique_ptr<Region> r, float x, float z0, float z1); int trod = 0; float plot[4] = {}; /* the made ground: x, x, z, z */ std::vector<Body *> slabs; float wide = 0; // the flat ground, round whatever is dug out of it
  float floorAt(Vec3 p, float up = 1.f);
  void bot(int man, float skill, float aggression, int target);
  void smash(int obj, Vec3 p, Vec3 dir, float energy);
  void arm(int man, int weaponModel, int shieldModel); // what is in his hands from now on: -1 nothing, -2 as it was
  Obj *grip(Fighter &f, int model, bool right, Obj *have = nullptr); // have: this very thing, notches and all, instead of a new one
  int loose(const Fighter &f, float far, int what = 0) const; // the nearest weapon (1), shield (2) or either (0) that nobody holds, and that would be of use to these hands
  void drop(Fighter &f, bool weapon); bool take(int man, int obj);                // he bends for it; it is in his hand a moment later
  void remove(int obj); void clearAll(); int addPlace(std::unique_ptr<Model> m, Vec3 pos);
  std::vector<Trap> traps; int setTrap(int logModel, int frameModel, Vec3 axle, float yaw); void spring(int trap, int by); bool wind(int man, int trap); void snares(); /* the log on a trip line */
  std::vector<Pot> pots; std::vector<Water> water; std::function<void(Vec3, float)> wetted; int hangPot(int potModel, int frameModel, Vec3 axle, float yaw, float litres, float hot); float potTilt(const Pot &p) const; bool tip(int man, int pot); void boil(); void scald(Fighter &f, int bone, float litres, float hot, int by); // boiling water
  int stoneNear(Vec3 p, float far) const; bool lift(int man, int obj); void heave(int man, Vec3 v); void unload(Fighter &f, Vec3 v); void loads(); Vec3 dropOn(Vec3 from, Vec3 at) const; void crush(Fighter &f, int bone, float E, Vec3 p, Vec3 d, Obj &o); // stones on the wall
  void letFall(int man, bool weapon) { drop(*men[man], weapon); }
  Vec3 bladeTip(const Obj &w) const; Vec3 bladeBase(const Obj &w) const; Vec3 bladeEdge(const Obj &w) const;
  // sieges
  std::vector<Event> fresh; void say(int type, Vec3 p, float e, int a) { ev(type, p, Vec3::sZero(), e, a); } void gone(int man);
  std::vector<Gate> gates; std::vector<Haul> hauls; std::function<void()> minds, labour; std::function<void(int obj, Vec3 p, Vec3 dir, float joules, int by)> struck; void snapAcross(int obj, Vec3 p, Vec3 axis); float wet = 0;
  float ray(Vec3 a, Vec3 d, Vec3 *n = nullptr, int *obj = nullptr) const; bool way(Vec3 a, Vec3 d) const; void put(Fighter &f, Vec3 p); /* lifts a person and what they hold to another place */ /* room for the shoulders */ bool ends(const Obj &o, Vec3 &foot, Vec3 &top) const;
  int addGate(int leaf, Vec3 mid, float w, int inward, const std::string &name); float gateOpen(int g) const; void unbar(int g, bool broken); bool rebar(int g); void hurtGate(int leaf, float E, Vec3 p); void swingGate(int g, float dir, float force);
  int addLong(int model, int kind, Vec3 pos, Quat rot); void letGoWall(Fighter &f, bool lost);
  void unhand(Fighter &f); void tether(Fighter &f); void second(Fighter &f); void turnBlade(Fighter &f, bool over); void upend(Obj &w, bool over); void closeIn(Fighter &f, float legsOk); void fromBelow(Fighter &f); void wring(Fighter &f, Fighter &v, float ql, Vec3 way); void hit(Fighter &f, Fighter &v, int bone, float m, float sp, Vec3 p, Vec3 d, int kind, float hard); float helm(const Fighter &f); Fighter *nearest(const Fighter &f, float far, bool lying); // close.inl
  void release(Fighter &f); void freeBlade(Fighter &f); bool inhaling(const Fighter &f) const { return f.lungs < .5f; }
  void practise(int man, int partner, int cue, int answer, float amount); // a morning in the yard: amount 0..1 of what there is left to learn
  std::vector<Style> styles{Style()}; void loadStyles(const Json &j); int style(const std::string &name) const; void manner(int man, const std::string &style); // ways of fighting; the first is the plain soldier
  V2 aimAt(const Fighter &f, Vec3 x, int type, float &along) const; // which way to point, so that the blade passes through x; along: how far down the blade x will meet it
  // what flies (missile.inl)
  std::vector<Ride> rides; uint32_t rounds = 0; std::vector<Missile> air; void equip(int man, const std::vector<int> &things, int shot, int shots); bool change(int man, int want); std::vector<Obj *> worn(const Fighter &f) const; int farOf(const Fighter &f, bool any) const; bool shootAt(Fighter &f, int foe, float lit); bool clearShot(const Fighter &f, Vec3 x) const; static bool shooter(const Fighter &f) { return (f.shield && f.shield->use == USE_BOW) || (f.weapon && f.weapon->use == USE_SLING); } float speedOf(const Fighter &f) const; Vec3 aimed(const Fighter &f, Vec3 from) const; Vec3 over(const Fighter &f, Vec3 x, Vec3 vel) const; std::function<float(Vec3)> lightAt;
  JPH::PhysicsSystem *ps = nullptr;
  void stow(Fighter &f, bool away);
  // what a place remembers (7.6): every cut, burn and stain in its walls, what stands or lies in it, and the dead where they fell
  std::vector<uint8_t> keepScars(int place, class Works *k, int hour, const std::function<bool(const Obj &)> &skip = nullptr);
  struct Laying { std::function<int(const std::string &)> model; std::function<bool(int who)> lying; int hour = 0; int gates = 3; /* one bit each: whose leaves are as the scars have them. The rest have been hung anew */ int things = 0, dead = 0, timbers = 0, cuts = 0; };
  int shade(Model &m, int of, int made); // the same stuff mended (2) or charred (3), as a colour of its own
  void mendGround(int place, float much, int seed); /* what months of work put back */
  float roof(int place, float x0, float z0, float x1, float z1, float whole, int seed); // burns, tears or thatches a roof until that much of it is there; says how much was. Below 0 it only looks
  bool layScars(int place, class Works *k, const uint8_t *d, size_t n, Laying &how);
private:
  Body *limb(Obj &o, int i, Vec3 org, Quat R, int grp);
  friend class Works;
  void hands(Fighter &f); bool seek(Fighter &f, Vec3 &at, Body *&b, int &kind); void lever(Fighter &f, Vec3 force, Vec3 at); bool footwork(Fighter &f, Obj &o, int bone, Vec3 p, float v); void shove(Fighter &f, Fighter &v, Vec3 p); void lodge(Fighter &f, Obj &o, Body *b, Vec3 p, float force); void forget(int obj);
  bool climb(Fighter &f); void reach(Fighter &f, int up, Vec3 target, Vec3 pole, bool leg, float tq); void haul(); void shoveLadders(Fighter &f); void landed(Fighter &f, int bone, Vec3 p, float v);
  struct Impl; std::unique_ptr<Impl> im; std::mt19937 rng{180};
  Body *makeBody(const JPH::Shape *s, Vec3 p, Quat q, int layer, float mass, int group, const JPH::MassProperties *mp = nullptr);
  Ref<JPH::Constraint> joint(Obj &o, int c, Body *a, Vec3 ca, Body *b, Vec3 cb, bool limp);
  void drive(Fighter &f); void think(Fighter &f); void thinkOld(Fighter &f); void see(Fighter &f, const Fighter &t); bool together(Fighter &f, int &foe, int &answer); int facing(const Fighter &p) const; Stroke choose(Fighter &f, const Bot::Seen &s, float care, bool now); const float *cover(const Obj &o); void parry(Fighter &f, const Bot::Seen &s); void arms(Fighter &f, float str); void legs(Fighter &f); void swing(Fighter &f); void health(Fighter &f);
  void ghost(Obj &o); void unride(int obj); void loosen(Obj &o, Vec3 v, Vec3 w); void ride(Obj &o, Obj &onto, int bone, Mat44 rel, bool worn); void riding(); void wear(Fighter &f, Obj &o); void ungrip(Fighter &f, bool right); void toHand(Fighter &f, Obj &o); bool ready(const Fighter &f, int obj); void nock(Fighter &f); void unnock(Fighter &f, bool back); void launch(Fighter &f, Obj &o, Vec3 at, Vec3 v, bool point); bool shooting(Fighter &f, float str); int stuffAt(const Obj &o, Vec3 p, Vec3 d) const; void flights(); bool struck_(Missile &m, Obj &w, std::vector<Hit> &h, Vec3 step, Vec3 d, float sp); void carve(const std::vector<Hit> &h, size_t k, Vec3 n, int by, float used, int bone);
  void blades(); void strike(Obj &w, const Sweep &s, bool thrust); void clash(Obj &a, Obj &b);
  void wound(Fighter &f, Obj &o, const std::vector<Hit> &h, size_t n, Vec3 dir, int by, float energy); void blunt(Fighter &f, int bone, float energy, Vec3 p, Vec3 dir, int by); Noticing seen_; int wayKey(const Fighter &f) const; void notice(Fighter &f, size_t from); const Way *wayNow(const Fighter &f) const; const Style &styleOf(const Fighter &f, Style &own) const; void crack(Fighter &f, int bone, float energy, Vec3 p, Vec3 dir, int by);
  void apart(Obj &o, Vec3 dir, int by); int detach(Obj &o, const Split &s, int comp, Vec3 dir); void kill(Fighter &f, const std::string &why, int by); void fall(Fighter &f, const char *why);
  Obj *newObj(Model *m); void bodyFromVoxels(Obj &o, Vec3 pos, Quat rot, int layer, int group, float mass, bool fixed); void ev(int t, Vec3 p, Vec3 d, float e, int a = -1, int b = -1, int mat = 0, int bone = -1);
  void pull(Fighter &f, bool right, Vec3 at, Quat rot, float hz, float force, float torque); void letGo(Fighter &f, bool right);
  void motor(Fighter &f, int c, Quat target, float freq, float torque);
};
} // namespace lamp
