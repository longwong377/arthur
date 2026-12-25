// All tuning, lists and small rules of the week, read from game/data (master prompt 0, rule 6: everything is data).
// The files hold plain sums such as "2-food_days+sick*.5". Lore turns each into a short list of steps once, at load, so a week can ask them thousands of times.
#pragma once
#include "folk.h"
namespace lamp::days { // its own room: the real-time world already has a Wound, a Part and a Mind of its own
enum Region { FORT, VILL, WILD, CAMP, HOME, REGIONS };
enum Group { G_FORT, G_CAMP, G_HOME, G_VILL, GROUPS };                        // who works together: the garrison, the war band in the field, its people at home, the village
enum Good { GRAIN, MEAT, ROOTS, MEAL, BEER, WOOD, TIMBER, STONE, IRON, HIDES, LINEN, HERBS, FAT, ROPE, SHOT, ARMS, SILVER, GOODS };
enum Gear { LADDERS, HOOKS, RAM, SCREENS, TOWER, THROWER, TUNNEL, BOLTS, MASKS, POSTS_, DOGS, HORSES, CART, KIT, GEARS };   // things a side has made or owns. BOLTS: bolt-throwers. POSTS_: listening bowls sunk in the ground. CART: a captured supply cart. KIT: sets of stolen Roman armour
enum JobId { J_SLEEP, J_REST, J_GUARD, J_COOK, J_WOOD, J_TIMBER, J_SALVAGE, J_BUILD, J_FORGE, J_FLETCH, J_HEAL, J_HUNT, J_FORAGE, J_FISH, J_DRILL, J_SCOUT, J_BURY, J_CLEAN, J_BREW, J_TEND, J_CRAFT, J_TALK, J_JAIL, J_TRADE, J_CARRY, J_BLOCK, J_MASKS, J_COUNCIL, J_WRECK, J_HOLD, J_HIDE, J_CAPTIVE, J_PARTY, J_IDLE, J_SICK, JOBS };
struct Op1 { enum K { NUM, SIDE_, WHO, REL, ADD, SUB, MUL, DIV, LT, GT, LE, GE, EQ, AND, OR, NOT, NEG } k = NUM; int a = 0, b = 0; float n = 0; };
struct Expr { std::vector<Op1> code; bool empty() const { return code.empty(); } };
struct Deed { std::string verb; std::vector<std::string> arg; std::string text; float odds = 1; }; // one effect: "hurt a hand_r .2 crush". "?.3 ill a fever" happens three times in ten
struct GoodDef { std::string id, say, unit; float kg = 1, food = 0, burns = 0, rots = 0; };
struct PlaceDef { std::string id, say, tag; int at = 0, cap = 10; float snug = 0, burns = 0, front = 4, high = 0; bool hearth = false; std::vector<int> near; std::array<float, GOODS> gives{}; };
struct JobDef { std::string id, say; int skill = 0; float tire = 1; bool night = false, wild = false, sit = false; std::vector<int> at[GROUPS]; std::array<float, GOODS> in{}, out{}; Expr want[GROUPS], urge[GROUPS]; };
struct BuildDef { std::string id, say, done, tag; int side = 0, skill = BUILD, crew = 6, most = 9; float hours = 10, noise = 0; std::array<float, GOODS> need{}; std::vector<Deed> make; Expr want; bool secret = false; };
struct Lean { std::string id; float n = 1; };                                 // how a way of fighting the week leans towards a job, a building or a night's plan
struct Doctrine { std::string id, say; int side = 0; std::vector<Lean> jobs, ops, builds; Expr want; float need = 0, wait = 0; float lean(const std::vector<Lean> &v, const std::string &k) const { for (auto &x : v) if (x.id == k) return x.n; return 1; } };
struct OpDef { std::string id, say, trick, target; int side = 0, least = 0, most = 99; bool assault = false, raid = false, day = false, quiet = false; std::vector<std::string> use; Expr want, when; };
struct CastDef { std::string id; Expr who; };
struct Choice { std::string id, say, then; Expr w; std::vector<Deed> make; };
struct EventDef { std::string id, size, side, ask, where; int tone = 0; float odds = 1; bool chain = false; Expr when; std::vector<CastDef> cast; std::string say; std::vector<Deed> make; std::vector<Choice> opts; };
struct Crack { std::string id, say; Expr odds, when; std::vector<CastDef> cast; std::vector<Deed> make; };
struct TraitDef { std::string id, kind, say; std::vector<std::pair<int, float>> add; int flag = -1; float odds = 1; }; // add: 0.. skills, 100.. mind, 200 reach 201 strong 202 wind
struct SickDef { std::string id, say; float catches = 0, grows = 0, kills = 0, length = 72, start = .1f; bool lasting = true; };
struct SeasonDef { std::string id; int rise = 7, set = 18; float temp = 8, swing = 5, rain = .3f, fog = .1f, food = 1; };
struct SizeDef { std::string id; int romans = 30, warriors = 100, home = 60, villagers = 25, clans = 5; };
struct LevelDef { std::string id; float men = 1, food = 1, walls = 1, clever = 0, luck = 0, band = 1; };
struct WhyDef { std::string id; std::array<float, GOODS> goods{}; float walls = 0, wounds = 0, sick = 0, grief = 0, skill = 0, rooms = 0; };
struct KindDef { std::string id; float wall = .7f, gate = .7f, rooms = .8f, burns = 1; };
struct TemperDef { std::string id; float small = 3, medium = 1, large = .1f, bad = 1, good = 1, press = 0, weak = 0; };

// every number a designer may want to turn. Each sits in game/data/week.json as [value, reason]
#define LAMP_TUNES(X) \
 X(meal_food) X(food_hour) X(starve_blood) X(thirst_hour) X(bad_water_ill) X(rest_awake) X(rest_sleep) X(warm_pull) X(dry_rate) X(cold_ill) X(cold_blood) X(wood_room) \
 X(filth_person) X(filth_ill) X(clean_rate) X(catch_rate) X(bleed_rate) X(blood_back) X(heal_rate) X(rot_odds) X(rot_grow) X(rot_kill) X(treat_hour) X(bleed_kill) \
 X(mood_pull) X(crack_mood) X(crack_odds) X(fear_fade) X(grief_fade) X(talk_share) X(like_step) X(drill_step) X(love_step) X(quit_odds) \
 X(skill_step) X(build_step) X(salvage_step) X(burn_step) X(burn_out) X(burn_spread) X(douse) X(wreck_step) X(ruin_done) \
 X(scout_see) X(scout_err) X(sign_odds) X(meet_odds) X(road_odds) X(escape_odds) X(catch_thief) \
 X(assault_need) X(assault_bold) X(assault_press) X(assault_noise) X(assault_wait) X(raid_again) X(squeeze) X(brk_low) X(brk_high) X(too_few) X(pledge_loss) X(pledge_leave) X(pledge_day) X(wary_step) X(wary_fade) X(front_wall) \
 X(hit) X(hit_shot) X(hit_climb) X(hit_foot) X(depth) X(arm_stop) X(shield_stop) X(tire_min) X(fear_dead) X(fear_wound) X(fear_odds) X(run_at) X(wake_min) X(spot) X(ram_min) X(gate_hp) X(foot_min) X(keep_hp) X(fire_set) X(dead_neck) X(dead_deep) X(down_deep) X(pair_help) X(line_help) X(limit_min) X(limit_raid) X(spare) X(push) X(chase)
struct Tune {
#define X(n) float n = 0;
  LAMP_TUNES(X)
#undef X
};
struct Lore {
  Json names, traitsRaw, clans, raw; Tune t; std::vector<std::string> faults;                 // faults: anything in the data files that could not be understood
  std::vector<GoodDef> goods; std::vector<PlaceDef> places; std::vector<std::vector<int>> links; std::vector<JobDef> jobs; std::vector<BuildDef> builds; std::vector<Doctrine> doctrines; std::vector<OpDef> ops; std::vector<EventDef> events; std::vector<Crack> cracks; std::vector<TraitDef> traits; std::vector<SickDef> sick;
  std::vector<SeasonDef> seasons; std::vector<SizeDef> sizes; std::vector<LevelDef> levels; std::vector<WhyDef> whys; std::vector<KindDef> kinds; std::vector<TemperDef> tempers;
  int WALL[4]{}, GATE[2]{}, YARD = 0, HQ = 0, WELL = 0, GRANARY = 0, HOSPITAL = 0, COOKHOUSE = 0, SHRINE = 0, LOCKUP = 0, LATRINE = 0, STABLE = 0, HOUSES = 0, ROAD = 0, WOODS = 0, BOGS = 0, MOORS = 0, OLDFORT = 0, EDGE = 0, CAMPFIRE = 0, CAMPYARD = 0, CAMPSTORE = 0, CAMPSICK = 0, PIT = 0, HALL = 0, HOMESTORE = 0, WORKSHOP = 0;
  bool load(const std::function<std::string(const char *)> &read);                              // read: gives the text of a file in game/data by its name without the ending
  int place(const std::string &id) const, good(const std::string &id) const, job(const std::string &id) const, build(const std::string &id) const, op(const std::string &id) const, doctrine(const std::string &id) const, event(const std::string &id) const, sickness(const std::string &id) const;
  Expr sum(const std::string &text); std::vector<Deed> deeds(const Json &j);
  const Json &tale(const char *k) const { return raw[k]; }
private: void fault(const std::string &s) { faults.push_back(s); }
};
int sideWord(const std::string &s), whoWord(const std::string &s), relWord(const std::string &s), partOf(const std::string &s), hurtOf(const std::string &s), skillOf(const std::string &s), mindOf(const std::string &s), flagOf(const std::string &s), gearOf(const std::string &s), roleOf(const std::string &s);
bool knownVerb(const std::string &v); bool hiddenWord(int code);              // hiddenWord: true for the few words that tell what the other side is really like. Commanders may never use them (6.8)
} // namespace lamp::days
