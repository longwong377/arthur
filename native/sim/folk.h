// The people of a world and what happened between them before the first morning (master prompt 3.1, 5, 13, 14.1).
// Everything here comes from a seed and from the lists in game/data. No graphics, no clock: week.h makes them live.
#pragma once
#include "json.h"
#include <array>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <utility>
namespace lamp::days { // its own room: the real-time world already has a Wound, a Part and a Mind of its own
// ---- chance: one small generator whose whole state is a single number, so a saved week goes on exactly as it would have
struct Rng { uint64_t s = 1;
  uint32_t next() { uint64_t z = (s += 0x9E3779B97F4A7C15ull); z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull; z = (z ^ (z >> 27)) * 0x94D049BB133111EBull; return (uint32_t)((z ^ (z >> 31)) >> 32); }
  float u() { return (next() >> 8) * (1.f / 16777216.f); } int n(int k) { return k > 0 ? (int)(((uint64_t)next() * (uint64_t)k) >> 32) : 0; }
  float in(float a, float b) { return a + (b - a) * u(); } bool p(float c) { return u() < c; } float bell() { return (u() + u() + u()) * (2.f / 3) - 1; } }; // bell: -1 to 1, mostly near 0
inline float clamp01(float x) { return x < 0 ? 0 : x > 1 ? 1 : x; }

// ---- saving: each struct lists its fields once, in io(), and that one list both writes and reads them
class Save { public: std::string s; bool comma = false;
  template <class T> Save &operator()(const char *k, const T &v) { if (comma) s += ','; s += '"'; s += k; s += "\":"; put(v); comma = true; return *this; }
  void put(bool v) { s += v ? '1' : '0'; } void put(int v) { char b[16]; snprintf(b, sizeof b, "%d", v); s += b; } void put(uint64_t v) { char b[32]; snprintf(b, sizeof b, "\"%llu\"", (unsigned long long)v); s += b; }
  void put(float v) { if (v == (float)(int)v && v < 1e6f && v > -1e6f) { put((int)v); return; } char b[32]; snprintf(b, sizeof b, "%.9g", v); s += b; }
  void put(const std::string &v) { s += '"'; for (char c : v) { if (c == '"' || c == '\\') { s += '\\'; s += c; } else if (c == '\n') s += "\\n"; else s += c; } s += '"'; }
  template <class T> void put(const std::vector<T> &v) { s += '['; for (size_t i = 0; i < v.size(); ++i) { if (i) s += ','; put(v[i]); } s += ']'; }
  template <class T, size_t N> void put(const std::array<T, N> &v) { s += '['; for (size_t i = 0; i < N; ++i) { if (i) s += ','; put(v[i]); } s += ']'; }
  template <class T, class = decltype(std::declval<T &>().io(std::declval<Save &>()))> void put(const T &v) { s += '{'; comma = false; const_cast<T &>(v).io(*this); s += '}'; comma = true; }
};
class Load { public: const Json *j; size_t at = 0; explicit Load(const Json &x) : j(&x) {}
  template <class T> Load &operator()(const char *k, T &v) { for (size_t i = 0, n = j->o.size(); i < n; ++i) { size_t q = (at + i) % n; if (j->o[q].first == k) { get(j->o[q].second, v); at = q + 1; break; } } return *this; }
  static void get(const Json &x, bool &v) { v = x.n != 0; } static void get(const Json &x, int &v) { v = (int)x.n; } static void get(const Json &x, uint64_t &v) { v = strtoull(x.s.c_str(), nullptr, 10); } static void get(const Json &x, float &v) { v = (float)x.n; } static void get(const Json &x, std::string &v) { v = x.s; }
  template <class T> static void get(const Json &x, std::vector<T> &v) { v.resize(x.a.size()); for (size_t i = 0; i < v.size(); ++i) { T t{}; get(x.a[i], t); v[i] = t; } }
  template <class T, size_t N> static void get(const Json &x, std::array<T, N> &v) { for (size_t i = 0; i < N; ++i) get(x[i], v[i]); }
  template <class T, class = decltype(std::declval<T &>().io(std::declval<Load &>()))> static void get(const Json &x, T &v) { Load l(x); v.io(l); }
};

// ---- people
enum Side { ROMAN, BRITON, VILLAGE, SIDES };
enum Skill { FIGHT, SHOOT, BUILD, SMITH, HEAL, COOK, CRAFT, HUNT, SCOUT, BEASTS, SPEAK, LEAD, SKILLS };
enum Mind { BRAVE, TEMPER, CARE, KIND, LOYAL, GREED, FAITH, CLEVER, MINDS };
enum Part { HEAD, NECK, CHEST_, BELLY, ARM_L, ARM_R, HAND_L_, HAND_R_, LEG_L, LEG_R, PARTS };
enum Hurt { CUT, STAB, CRUSH, BURN, ARROW, FROST, HURTS };
enum Rank { NOBODY, FIGHTER, LEADER, SECOND, COMMAND };                    // 5.4
enum Role { R_NONE, R_BOSS, R_SECOND, R_WATCH, R_STANDARD, R_SURGEON, R_SMITH, R_ENGINEER, R_STORES, R_COOK, R_CLANHEAD, R_SCOUTS, R_HORN, R_MASKS, R_SEER, R_LEADER, ROLES }; // 13.1. Britons: BOSS is the war leader
enum Tie { T_KIN = 1, T_FRIEND = 2, T_RIVAL = 4, T_LOVER = 8, T_SPOUSE = 16, T_PART = 32 };         // T_PART: were lovers once
enum Life { LIVE, DEAD, GONE };                                            // GONE: walked away, marched home or ran, and is out of this week
extern const char *const SKILL_NAME[SKILLS], *const MIND_NAME[MINDS], *const PART_NAME[PARTS], *const PART_ID[PARTS], *const HURT_ID[HURTS], *const ROLE_NAME[2][ROLES], *const RANK_NAME[2][5], *const FLAG_NAME[];
enum Flag { IS_LAME, IS_CLIMB, IS_LIGHT, IS_HEAVY, IS_SWIM, IS_SNORE, IS_COLD, IS_SICKLY, IS_HARDY, IS_BOG, IS_NIGHT, IS_STEADY, IS_HORSE, IS_TONGUES, IS_WEATHER, IS_MINER, IS_SING, IS_THIEF, IS_BLOOD, IS_LAUGH, IS_GRUDGE, IS_HONEST, IS_DARK, IS_DRINK, IS_GAMBLE, IS_SOFT, IS_CRUEL, IS_FUNNY, IS_PROUD, IS_NIGHTMARE, IS_PROTECT, IS_HATES, IS_LONER, IS_HOMESICK, IS_OMENS, IS_ONEGOD, IS_STONES, IS_OATH, IS_CHAMPION, IS_SPY, FLAGS };

struct Wound { int part = 0, kind = 0, cause = -1, t = 0; float deep = 0, bleed = 0, rot = 0; bool dressed = false, set = false; template <class A> void io(A &a) { a("p", part)("k", kind)("c", cause)("t", t)("d", deep)("b", bleed)("r", rot)("w", dressed)("s", set); } };
struct Bond { int to = -1, tie = 0, debt = 0; float like = 0, trust = 0, drill = 0; template <class A> void io(A &a) { a("to", to)("tie", tie)("debt", debt)("like", like)("trust", trust)("drill", drill); } }; // drill: what the two have practised and lived through together (13.2)
struct Memory { int t = 0, cause = -1, who = -1; float weight = 0; std::string say; template <class A> void io(A &a) { a("t", t)("c", cause)("who", who)("w", weight)("say", say); } };

struct Person {
  int id = -1; std::string name, by, origin, past, god, fear_of; int side = ROMAN, clan = -1, band = -1, rank = NOBODY, role = R_NONE, woman = 0, age = 25, trade = FIGHT, wants = 0; // wants: 0 nobody, 1 men, 2 women, 3 either
  bool fighter = false; std::array<float, SKILLS> skill{}; std::array<float, MINDS> mind{}; float reach = .5f, strong = .5f, wind = .5f; std::vector<int> traits; uint64_t is = 0; int loves = 0, hates = 0; // jobs
  float food = .8f, water = 1, warm = .9f, wet = 0, rest = .8f, clean = .7f, blood = 1, mood = .55f, fear = .15f, grief = 0, drunk = 0, fury = 0, fame = 0; std::vector<Wound> wounds;
  int ill = -1, illT = 0, illCause = -1; float illness = 0; int immune = 0;                                        // immune: one bit for each sickness
  int state = LIVE, captor = -1, place = 0, job = 0, shift = 0, idle = 0, party = -1, post = -1, told = -1, keen = -1, spoke = -99, came = -99; bool awake = true, hiding = false, buried = false; /* told: a job somebody ordered them to do. keen: a night's plan they asked to go on. spoke: when they last told the leader what they think. came: the hour they arrived, if they were not here at the start */ float armour = 0, shield = 0, arm = .5f; // arm: how good the weapon is
  int endCause = -1, endT = 0; std::string end; int hungerCause = -1, tiredCause = -1, sadCause = -1, fearCause = -1, seen = -1; // seen: the last hour the other side saw this person
  std::vector<Bond> bonds; std::vector<Memory> memories; std::vector<std::string> secrets;
  bool has(Flag f) const { return is >> f & 1; } void give(Flag f) { is |= 1ull << f; }
  Bond *bond(int to_) { for (auto &b : bonds) if (b.to == to_) return &b; return nullptr; } const Bond *bond(int to_) const { return const_cast<Person *>(this)->bond(to_); }
  Bond &tie(int to_) { if (auto *b = bond(to_)) return *b; bonds.emplace_back(); bonds.back().to = to_; return bonds.back(); }
  bool live() const { return state == LIVE; } bool here() const { return state == LIVE && captor < 0; }           // here: alive, and still with their own side
  float worst() const { float w = 0; for (auto &x : wounds) w = w > x.deep ? w : x.deep; return w; }
  float part(int a, int b) const { float w = 0; for (auto &x : wounds) if ((x.part == a || x.part == b) && x.deep > w) w = x.deep; return w; }
  float pain() const { float p = 0; for (auto &x : wounds) p += x.deep * (.5f + x.rot); return clamp01(p * .7f + illness * .3f); }
  bool walks() const { return blood > .5f && part(LEG_L, LEG_R) < .5f && illness < .65f && worst() < .8f; }
  bool fit() const { return here() && fighter && walks() && blood > .6f && illness < .4f && part(ARM_R, HAND_R_) < .5f && worst() < .55f && food > .12f; } // can stand in a line tonight
  bool hands() const { return here() && walks() && part(HAND_L_, HAND_R_) < .6f && part(ARM_L, ARM_R) < .6f; }                                    // can work
  template <class A> void io(A &a) { a("id", id)("name", name)("by", by)("origin", origin)("past", past)("god", god)("fear_of", fear_of)("side", side)("clan", clan)("band", band)("rank", rank)("role", role)("woman", woman)("age", age)("trade", trade)("wants", wants)("fighter", fighter)("skill", skill)("mind", mind)("reach", reach)("strong", strong)("wind", wind)("traits", traits)("is", is)("loves", loves)("hates", hates)
    ("food", food)("water", water)("warm", warm)("wet", wet)("rest", rest)("clean", clean)("blood", blood)("mood", mood)("fear", fear)("grief", grief)("drunk", drunk)("fury", fury)("fame", fame)("wounds", wounds)("ill", ill)("illT", illT)("illCause", illCause)("illness", illness)("immune", immune)
    ("state", state)("captor", captor)("place", place)("job", job)("shift", shift)("idle", idle)("party", party)("post", post)("told", told)("keen", keen)("spoke", spoke)("came", came)("awake", awake)("hiding", hiding)("buried", buried)("armour", armour)("shield", shield)("arm", arm)("endCause", endCause)("endT", endT)("end", end)("hungerCause", hungerCause)("tiredCause", tiredCause)("sadCause", sadCause)("fearCause", fearCause)("seen", seen)("bonds", bonds)("memories", memories)("secrets", secrets); }
};
struct Clan { std::string id, name, way, want, says, brings; int kind = 0, head = -1, rival = -1, due = 0, losses = 0; float pledge = .6f, grudge = 0, loot = 0, share = 0; bool here = false, home = false; int cause = -1; // due: the hour they mean to arrive; home: gave up and left
  template <class A> void io(A &a) { a("id", id)("name", name)("way", way)("want", want)("says", says)("brings", brings)("kind", kind)("head", head)("rival", rival)("due", due)("losses", losses)("pledge", pledge)("grudge", grudge)("loot", loot)("share", share)("here", here)("home", home)("cause", cause); } };
struct Past { std::string say; std::vector<int> who; int clan = -1; template <class A> void io(A &a) { a("say", say)("who", who)("clan", clan); } };        // something both sides remember

struct Setup { uint32_t seed = 1; int side = -1, rank = LEADER; bool survivor = false; std::string kind, why, season, size = "standard", difficulty = "soldier", temper = "wild", death = "carry_on", trade; // side -1: nobody plays, both commanders decide for themselves
  template <class A> void io(A &a) { uint64_t s = seed; a("seed", s); seed = (uint32_t)s; a("side", side)("rank", rank)("survivor", survivor)("kind", kind)("why", why)("season", season)("size", size)("difficulty", difficulty)("temper", temper)("death", death)("trade", trade); } };

struct Lore;                                                                 // every list and number from game/data, see lore.h
struct Folk { std::vector<Person> people; std::vector<Clan> clans; std::vector<Past> past; int bands = 0; };
Folk makeFolk(const Setup &s, const std::string &why, const Lore &L, Rng &r);
int addPerson(std::vector<Person> &people, const Lore &L, Rng &r, int side, bool fighter, const std::string &origin = "", int woman = -1); // a new, whole, adult person with nobody of their own yet
void refill(const Setup &s, const Lore &L, Rng &r, std::vector<Person> &people, std::vector<Clan> &clans, int &bands, bool more, int keep);              // between one eight days and the next: new people come to where the others were lost. more: the Britons won, and another clan joins them (3.5). keep: nobody who shares a band with this person is sent away
} // namespace lamp::days
