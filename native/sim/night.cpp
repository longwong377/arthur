#include "night.h"
#include <Jolt/Physics/Body/Body.h>
#include <algorithm>
#include <cmath>
#include <queue>
namespace lamp {
using JPH::Vec3;
static float cl(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static float flat(Vec3 a, Vec3 b) { float x = a.GetX() - b.GetX(), z = a.GetZ() - b.GetZ(); return std::sqrt(x * x + z * z); }
static Vec3 v3(const Json &j) { return Vec3(j[0].f(), j[1].f(), j[2].f()); }
static float turnTo(Vec3 a, Vec3 b) { return std::atan2(b.GetX() - a.GetX(), b.GetZ() - a.GetZ()); }

// ------------------------------------------------------------------ the ground they know
void Nav::load(const Json &j) {
  for (auto &p : j["nodes"].o) n.push_back({p.first, v3(p.second), {}});
  for (auto &l : j["links"].a) { int a = find(l[0].str()), b = find(l[1].str()); if (a >= 0 && b >= 0) { n[a].to.push_back(b); n[b].to.push_back(a); } }
}
int Nav::find(const std::string &s) const { for (size_t i = 0; i < n.size(); ++i) if (n[i].name == s) return (int)i; return -1; }
int Nav::near(Vec3 p) const { int b = 0; float bd = 1e9; for (size_t i = 0; i < n.size(); ++i) { float d = flat(n[i].p, p) + 5 * std::max(0.f, std::abs(n[i].p.GetY() - p.GetY()) - .5f); if (d < bd) { bd = d; b = (int)i; } } return b; }
std::vector<int> Nav::path(int a, int b) const {
  std::vector<float> d(n.size(), 1e9f); std::vector<int> from(n.size(), -1); std::priority_queue<std::pair<float, int>> q; d[a] = 0; q.push({0, a});
  while (!q.empty()) { auto [c, i] = q.top(); q.pop(); if (-c > d[i]) continue; if (i == b) break; for (int k : n[i].to) { float e = d[i] + (n[k].p - n[i].p).Length(); if (e < d[k]) { d[k] = e; from[k] = i; q.push({-e, k}); } } }
  std::vector<int> r; if (a != b && from[b] < 0) return r; for (int i = b; i >= 0; i = from[i]) { r.push_back(i); if (i == a) break; } std::reverse(r.begin(), r.end()); return r;
}

// ------------------------------------------------------------------ setting the board
Night::Night(World &world, const Json &pl, int placeObj, uint32_t seed) : w(world), plan(pl), place(placeObj), rng(seed) {
  const Json &M = plan["meta"], &fo = M["fort"]; nav.load(M["nav"]); G.w = fo["w"].f(12); G.n = fo["n"].f(10); G.s = fo["s"].f(12); G.t = fo["t"].f(2.2f); G.h = fo["h"].f(3.6f); G.gx = M["gates"][0]["x"].f(); G.hq = Vec3(M["hq"][0].f(), 0, M["hq"][1].f()); G.hx = M["hq"][2].f(2.7f); G.hz = M["hq"][3].f(1.85f); for (auto &c : M["britons"]["climbs"].a) G.climbs.push_back(c.f()); if (G.climbs.empty()) G.climbs.push_back(G.gx + 2.6f);
  for (auto &f : plan["meta"]["fires"].a) fires.push_back({Vec3(f[1].f(), .5f, f[2].f()), .8f, false}); for (auto &f : plan["meta"]["torches"].a) fires.push_back({v3(f) + Vec3(0, .3f, 0), .8f, false}); fires.push_back({v3(plan["meta"]["lamp"]) + Vec3(0, .9f, 0), 1.3f, false});
  w.minds = [this] { step(); }; w.fresh.clear();
}
Night::~Night() { w.minds = nullptr; w.labour = nullptr; w.struck = nullptr; }
void Night::wood(const Json &shop) { // what lies about to build with, and who will help
  works = std::make_unique<Works>(w, shop); for (auto &q : plan["meta"]["lumber"].a) { int k = works->shop.part(q[0].str()); if (k >= 0) works->lumber(k, q[1].f(), Vec3(q[2].f(), q[3].f(), q[4].f()), 0); } works->go = [this](int m, Vec3 p) { return goTo(m, p); }; works->skill = [this](int m) { int i = mindOf(m); return i < 0 ? .5f : minds[i].skill; };
}
void Night::crewTalk() { // the people who did the work tell you what they think of it
  for (auto &q : works->tasks) { int by = q.men.empty() ? q.last : q.men[0]; if (by < 0 || by == player || w.men[by]->dead || w.men[by]->down) continue;
    if (q.phase >= 4 && q.told < 2) { q.told = 2; float u = q.phase == 4 && !q.undo ? works->strain(q.obj) : 0; shout(by, q.phase == 5 ? "It won't hold like that." : q.undo ? "That's out. Mind your feet." : u > .8f ? "Hear it creak? It won't take much more." : u > .45f ? "It'll hold. Don't all stand on it at once." : r01() < .5f ? "Done. That's solid." : "That's not going anywhere.", 6); }
    else if (q.phase == 0 && q.why.compare(0, 3, "no ") == 0 && q.told < 1) { q.told = 1; shout(by, "There's " + q.why + ".", 6); } else if (q.phase < 3 && q.why == "it needs more hands" && q.told < 1 && q.t > 4) { q.told = 1; shout(by, "Give me a hand with this!", 7); } } }
bool Night::goTo(int man, Vec3 q) { int i = mindOf(man); Vec3 p = pos(man); float d = flat(p, q); if (man == player || i < 0) return d < .6f; Mind &m = minds[i]; Fighter &f = *w.men[man]; if (f.down || f.climb) return false; bool level = std::abs(q.GetY() - p.GetY()) < 1.9f, open = d < .7f || (w.ray(p + Vec3(0, -.2f, 0), Vec3(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ())) > 1 && w.way(p + Vec3(0, -.2f, 0), Vec3(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ()) * (std::min(d - .3f, .9f) / d))); if (open && d > .5f) { /* only straight across where the ground is even all the way */ float y = w.floorAt(p, .1f), y1 = w.floorAt(q, .5f); if (y1 < -40) y1 = y; for (float a = .3f; open && a < d; a += .3f) { Vec3 at = p + Vec3(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ()) * (a / d); float z = w.floorAt(at, .1f); if (z < y + (y1 - y) * a / d - .4f) open = false; } } if ((q - m.goQ).Length() > 1) { m.goQ = q; m.goBest = 1e9f; m.navT = -1; } if (d < m.goBest - .15f) { m.goBest = d; m.goT = w.time; } else if (w.time - m.goT > 2.5f && m.navT < w.time) { m.navT = w.time + 9; m.goT = w.time + 9; m.goBest = 1e9f; } /* no nearer by eye: take the way everybody knows */
  if (level && !open && d < 5 && m.navT < w.time) { // something in the way: round it, on whichever side is shorter
    Vec3 u = Vec3(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ()) / d; for (float a : {.5f, -.5f, 1.f, -1.f, 1.5f, -1.5f}) { if (m.dodge && a * m.dodge < 0 && std::abs(a) < 1.4f) continue; Vec3 v(u.GetX() * std::cos(a) + u.GetZ() * std::sin(a), 0, u.GetZ() * std::cos(a) - u.GetX() * std::sin(a)); if (w.way(p + Vec3(0, -.2f, 0), v * 1.1f) && w.floorAt(p + v * .8f, .1f) > p.GetY() - 2.1f) { m.goal = -1; walkTo(m, p + v * 1.5f, false, false); polite(m); return false; } } }
  if (level && open) { m.goal = -1; if (d > .3f) walkTo(m, q, false, false); else f.in.move = V2(); } else { int n = nav.near(q - Vec3(0, .5f, 0)); if (follow(m, n, false, false)) walkTo(m, q, false, false); } polite(m); return d < .6f; }
int Night::mindOf(int man) const { for (size_t i = 0; i < minds.size(); ++i) if (minds[i].man == man) return (int)i; return -1; }
float Night::nerveOf(int man) const { int i = mindOf(man); return i < 0 ? 1 : minds[i].nerve; }
bool Night::out(int man) const { int i = mindOf(man); return i >= 0 && minds[i].job == J_GONE; }

void Night::addRoman(int man, float skill, float brave, int k, bool sentry) {
  Mind m; m.man = man; m.skill = skill; m.brave = m.nerve = brave; m.slot = k; const Json &R = plan["meta"]["romans"]; const Json &posts = R["posts"];
  m.post = nav.find(posts[k % (int)posts.a.size()].str()); m.job = sentry ? J_POST : J_SLEEP; m.awake = sentry; m.leader = k == 0; m.look = r01() * 6; m.wait = 8 + r01() * 25; w.bot(man, skill, .5f + .3f * r01(), -1); w.men[man]->bot.led = true; if (man == player) m.job = J_PLAYER, m.awake = true; else if (!sentry) { w.men[man]->down = true; }
  if (m.leader) leaderOf[0] = man; minds.push_back(m); ++began[0]; for (auto &q : minds) if ((int)q.known.size() <= man) q.known.resize(man + 48, 0.f);
}
void Night::addBriton(int man, float skill, float brave, int k, int group) {
  Mind m; m.man = man; m.skill = skill; m.brave = m.nerve = brave; m.slot = k; m.group = group; m.job = J_CREEP; m.leader = k == 0; w.bot(man, skill, .6f + .3f * r01(), -1); w.men[man]->bot.led = true; if (man == player) m.job = J_PLAYER; if (m.leader) leaderOf[1] = man; minds.push_back(m); ++began[1]; for (auto &q : minds) if ((int)q.known.size() <= man) q.known.resize(man + 48, 0.f);
}
void Night::addHaul(int h, int group) {
  HaulPlan g; g.haul = h; g.group = group; Obj &o = *w.objs[w.hauls[h].obj]; g.ram = o.kind == 7;
  if (g.ram) { g.foot = w.gates[north].at; g.top = g.foot; } else { const Json &l = plan["meta"]["britons"]["ladders"][group % 2]; g.top = Vec3(l[0].f(), std::min(G.h + 1.15f, 4.95f), l[1].f() - .13f); float L = o.tip - o.base, d = std::sqrt(std::max(2.9f, L * L - g.top.GetY() * g.top.GetY())); g.foot = Vec3(l[0].f(), .04f, g.top.GetZ() + d); } // as steep as the wall is high
  g.c = o.centre; g.c.SetY(0); gear.push_back(g);
}
void Night::begin() { // nobody knows when, or how
  static const char *NAMES[] = {"everyone at once", "the left ladder first", "the right ladder first", "noise at the gate, then the ladders", "climbers in the dark to open the gate"}; int k = (int)(rng() % 5); planName = NAMES[k]; assaultT = 45 + r01() * 60; const float gap = 12 + 14 * r01(); // seconds
  float T[5][4] = {{0, 0, 0, 0}, {0, gap, gap * .6f, 0}, {gap, 0, gap * .6f, 0}, {gap, gap, 0, 0}, {gap * 1.6f, gap * 1.6f, gap * 1.8f, -6}}; for (int i = 0; i < 4; ++i) groupT[i] = T[k][i];
  int g = 0; for (auto &m : minds) if (w.men[m.man]->side == 1) m.torch = g++ % 5 == 3;
}

// Who is here tonight (11.2, 13.1): drawn from the seed. The chief comes first, nobody is like the one beside him while there is anyone else to choose, and the helpers of the fort never march with a war band.
std::vector<Someone> musterRoll(const Json &P, const Json &N, int side, int n, uint32_t seed) {
  std::mt19937 r(seed * 2654435761u + (side ? 0x51de5eadu : 0x0f1ce5u)); const char *S = side ? "briton" : "roman"; struct Kind { const std::string *who; const Json *j; int used; }; std::vector<Kind> all; for (auto &q : P.o) if (q.second.has("model") && q.second["side"].str() == S) all.push_back({&q.first, &q.second, 0}); std::vector<const Json *> got; std::vector<Someone> out; std::vector<std::string> taken;
  auto draw = [&](const char *role, bool ranks) -> bool { // someone of this sort: whoever has had the fewest turns, and not like the last two
    for (int lax = 0; lax < 2; ++lax) { int low = 1 << 30; auto fits = [&](const Kind &k) { const std::string &q = (*k.j)["role"].str(); if (ranks ? q != "ranks" && q != "second" : q != role) return false; if (!lax) for (size_t i = got.size() > 2 ? got.size() - 2 : 0; i < got.size(); ++i) if (got[i] == k.j) return false; return true; };
      auto pull = [&](const Kind &k) { float same = 0; for (auto *g : got) same += (*g)["way"].str() == (*k.j)["way"].str(); return (*k.j)["often"].f(1) / (1 + 2 * same); }; /* somebody who fights in a way nobody here does yet is likelier */ float sum = 0; for (auto &k : all) if (fits(k)) low = std::min(low, k.used); for (auto &k : all) if (fits(k) && k.used == low) sum += pull(k); if (sum <= 0) continue; float x = (r() % 100000) / 100000.f * sum; Kind *best = nullptr; for (auto &k : all) if (fits(k) && k.used == low) { best = &k; x -= pull(k); if (x < 0) break; }
      ++best->used; got.push_back(best->j); const Json &j = *best->j; Someone q; q.who = *best->who; q.title = j.has("called") ? j["called"].str() : j["title"].str(); q.model = j["model"].str(); q.weapon = j.has("sidearm") ? j["sidearm"].str() : j["weapon"].str(); q.shield = j["shield"].str(); q.way = j["way"].str(); q.skill = j["skill"].f(); q.brave = j["brave"].f(); q.chief = j["role"].str() == "chief"; q.second = j["role"].str() == "second"; q.helper = j["role"].str() == "helper"; out.push_back(q); return true; } return false; };
  const int helpers = side ? 0 : n / std::max(1, P["_muster"]["helpers_one_in"].i(6)), eight = std::max(2, P["_muster"]["seconds_one_in"].i(8)); if (n > 0 && !draw("chief", false)) draw("", true);
  for (int i = 1; i < n - helpers; ++i) if (i % eight || !draw("second", false)) draw("", true); for (int i = 0; i < helpers && (int)out.size() < n; ++i) if (!draw("helper", false)) draw("", true);
  // ---- everyone where he is most use
  if (!side) { size_t at = 1; for (size_t i = 1; i < out.size(); ++i) if (P[out[i].who.c_str()]["watch"].i() && at <= (size_t)std::max(2, n / 2)) std::swap(out[at++], out[i]); }
  else { static const int G[] = {2, 2, 0, 0, 1, 1, 2, 2, 3, 0, 1, 3}; /* two for each ladder, four for the ram, the rest climb with bare hands */ std::vector<int> g; for (int i = 0; i < (int)out.size(); ++i) g.push_back(G[i % 12]); auto job = [&](const Someone &q) { const std::string &j = P[q.who.c_str()]["job"].str(); return j == "climb" ? 3 : j == "ram" ? 2 : 0; }; int hands = 0; for (auto &q : out) hands += job(q) == 3; if (hands && out.size() > 7 && std::find(g.begin(), g.end(), 3) == g.end()) g[7] = 3; // someone who climbs walls for a living is not put on the ram
    for (size_t i = 1; i < out.size(); ++i) { size_t best = i; int bs = -9; for (size_t k = i; k < out.size(); ++k) { int j = job(out[k]), want = g[i] == 1 ? 0 : g[i], sc = j == want ? 3 : 0; if (out[k].who == out[i - 1].who) sc -= 8; if (sc > bs) { bs = sc; best = k; } } std::swap(out[i], out[best]); } for (size_t i = 0; i < out.size(); ++i) out[i].group = g[i]; }
  for (size_t i = 1; i < out.size(); ++i) if (out[i].who == out[i - 1].who) for (size_t k = 1; k < out.size(); ++k) if (out[k].helper == out[i].helper && out[k].who != out[i].who && out[k].who != out[i - 1].who && out[k - 1].who != out[i].who && (k + 1 >= out.size() || out[k + 1].who != out[i].who) && (i + 1 >= out.size() || out[i + 1].who != out[k].who)) { std::swap(out[i], out[k]); std::swap(out[i].group, out[k].group); break; }
  for (auto &q : out) { // a recorded name, of the right people, that nobody else here has
    const Json &j = P[q.who.c_str()]; const Json &L = N[(std::string(S) + (j["sex"].str() == "f" ? "_women" : "_men")).c_str()]; for (int lax = 0; lax < 2 && q.name.empty(); ++lax) { std::vector<const std::string *> c; for (auto &e : L.a) { const std::string &nm = e.t == Json::Arr ? e[0].str() : e.str(); if (std::find(taken.begin(), taken.end(), nm) != taken.end()) continue; if (!lax && j["from"].size()) { bool ok = false; for (auto &f : j["from"].a) ok |= f.str() == e[1].str(); if (!ok) continue; } c.push_back(&nm); } if (c.size()) q.name = *c[r() % c.size()]; } if (q.name.empty()) q.name = q.title; taken.push_back(q.name); }
  return out;
}

// The week's own people (13.1, 13.6). What somebody is decides what they carry; the rest hangs on the name, so a friend looks the same every night.
std::vector<Someone> guestRoll(const Json &P, const Json &G, int side) {
  const char *S = side ? "briton" : "roman"; enum { SMITH = 6, SURGEON = 5, COOK = 9, SCOUTS = 11, HORN = 12 }; std::vector<Someone> out; static const int GR[] = {2, 2, 0, 0, 1, 1, 2, 2, 3, 0, 1, 3};
  for (auto &g : G.a) { const std::string &name = g["name"].str(); uint32_t h = 2166136261u; for (char ch : name) h = (h ^ (uint8_t)ch) * 16777619u; const std::string *best = nullptr; float bs = -1e9f; const int role = g["role"].i();
    for (auto &k : P.o) { const Json &j = k.second; if (!j.has("model") || j["side"].str() != S) continue; if (g.has("who") && g["who"].str() == k.first) { best = &k.first; break; } const std::string &w = k.first, &r = j["role"].str(); float sc = 0; uint32_t t = h; for (char ch : w) t = (t ^ (uint8_t)ch) * 16777619u; t ^= t >> 15; sc += (t % 1000) / 1000.f * 1.2f * j["often"].f(1);
      if ((j["sex"].str() == "f") != (g["woman"].i() != 0)) sc -= 20; if ((r == "chief") != (g["officer"].i() && !out.size())) sc -= 6; if (r == "helper") sc += (w == "surgeon" && role == SURGEON) || (w == "smith" && role == SMITH) || (w == "brewer" && role == COOK) ? 8 : -8;
      if (j["from"].size()) { bool ok = false; for (auto &f : j["from"].a) ok |= f.str() == g["from"].str(); sc += ok ? .8f : -4; } if (w == "oathman") sc += g["oath"].i() ? 5 : -3; if (w == "veteran") sc += g["skill"].f() > .6f ? .8f : -2; if (w == "giant") sc += g["strong"].f() > .8f ? 1.5f : -3; if (w == "climber" || w == "stalker") sc += g["climb"].i() || role == SCOUTS ? 1.f : -.4f; if (w == "howler" && role == HORN) sc += 2; if (w == "watchman") sc += g["sentry"].i() ? .5f : -.5f;
      sc += (j["shield"].str().empty() ? -1 : 1) * (g["shield"].f() - .4f) * .8f; for (auto &o : out) if (o.who == w) sc -= .5f; if (sc > bs) { bs = sc; best = &k.first; } }
    if (!best) continue; const Json &j = P[best->c_str()]; Someone q; q.who = *best; q.name = name; q.title = j.has("called") ? j["called"].str() : j["title"].str(); q.model = j["model"].str(); q.weapon = j.has("sidearm") ? j["sidearm"].str() : j["weapon"].str(); q.shield = j["shield"].str(); q.way = j["way"].str(); q.skill = g["skill"].f(); q.brave = g["nerve"].f(); q.guest = true; q.chief = !out.size() && g["officer"].i(); q.group = j["job"].str() == "climb" ? 3 : GR[out.size() % 12]; out.push_back(q); }
  return out;
}

void Night::place_(int side, int i, Vec3 at, float yaw, bool post) { // one of tonight's people, into the world and into their job
  const Someone &q = roll[side][i]; int m = hands.man(q, side, at, yaw, i); if ((int)whoIs.size() <= m) whoIs.resize(m + 1, {0, -1}); whoIs[m] = {side, i}; w.manner(m, q.way); if (mySide == side && !i) player = m;
  float sk = q.guest ? cl(q.skill, .05f, .95f) : cl(baseSkill[side] + q.skill + .4f * (r01() - .5f) + (!i ? .2f : 0), .05f, .95f), br = q.guest ? q.brave : .62f + .3f * r01() + q.brave; if (side) addBriton(m, sk, br, i, q.group); else addRoman(m, sk, br, i, post);
}
void Night::arrive() { // the battle is bigger than the yard (6.10, 21.1): others come as people fall, out of the dark or out of the barracks, until there is nobody left to send
  const Json &M = plan["meta"]; if (!calledOff && brk < 1 && began[1] && (dead[1] + fled[1] + lame[1]) > brk * began[1]) { calledOff = true; int L = leaderOf[1]; if (L < 0 || w.men[L]->dead) for (auto &m : minds) if (w.men[m.man]->side && !w.men[m.man]->dead && m.job != J_GONE) { L = m.man; break; } if (L >= 0) shout(L, "Enough! Away! Back to the trees!", 40); for (auto &m : minds) if (w.men[m.man]->side && m.job != J_PLAYER && m.job != J_GONE) { m.job = J_FLEE; m.goal = -1; m.saidFlee = true; m.brave = std::min(m.brave, .3f); m.nerve = 0; } }
  if (t < restT) return; Vec3 eye = player >= 0 ? pos(player) : Vec3(1e6f, 0, 0);
  for (int s = 0; s < 2; ++s) { if (rest[s].empty() || (s ? calledOff || t < assaultT + 4 : !alarm)) continue; int up_ = 0; for (auto &m : minds) up_ += w.men[m.man]->side == s && !w.men[m.man]->dead && !w.men[m.man]->lame && m.job != J_GONE; if (up_ >= field[s]) continue;
    const Json &L = s ? M["britons"]["start"] : M["romans"]["beds"]; float bd = -1; Vec3 at(0, 0, 0); for (auto &b : L.a) { Vec3 p = s ? Vec3(b[0].f(), .05f, b[1].f()) : Vec3(b[0].f(), .08f + b[2].f(), b[1].f()); float near_ = 1e6f; for (auto &f : w.men) if (!f->dead && !out(f->id)) near_ = std::min(near_, (pos(f->id) - p).Length() + (f->side == s ? 3.f : 0.f)); if (near_ < 3.8f || (mySide != s && (eye - p).Length() < (s ? 13.f : 5.f))) continue; float d = std::min(near_, 9.f) + r01() * 5; if (d > bd) { bd = d; at = p; } } if (bd < 0) continue; // never on top of somebody, and never before your eyes
    int i = rest[s].front(); rest[s].erase(rest[s].begin()); --began[s]; place_(s, i, at, s ? 3.14159f : 0, true); Mind &m = minds.back(); m.leader = false; m.awake = true; if (!s) { m.job = J_DEFEND; m.goal = -1; } restT = t + 1.2f + 1.6f * r01(); break; }
}
// ------------------------------------------------------------------ the same place by day (4.1, 7.2): people go to their work, and do it
void Night::settle_(Chore &c, int man) {
  if (c.room > 0) { const Vec3 a = c.at; const float y0 = w.floorAt(a + Vec3(0, .6f, 0), 0); float best = 1e9f; Vec3 at = a; const float turn = r01() * 6.28f; const Fighter *me = man >= 0 ? w.men[man].get() : nullptr; (void)me;
    for (int i = 0; i < 48; ++i) { float r = c.room * std::sqrt(i / 47.f), g = turn + i * 2.39996f; Vec3 q = a + Vec3(std::sin(g) * r, 0, std::cos(g) * r); float y = w.floorAt(q + Vec3(0, .6f, 0), 0); if (std::abs(y - y0) > .22f) continue; q.SetY(y); bool ok = true; for (auto &f : fires) ok &= flat(f.p, q) > .85f || std::abs(f.p.GetY() - y) > 1.6f; ok &= r < .05f || w.ray(Vec3(a.GetX(), y0 + 1.f, a.GetZ()), Vec3(q.GetX() - a.GetX(), 0, q.GetZ() - a.GetZ())) > 1; for (int k = 0; ok && k < 6; ++k) { Vec3 d(std::sin(k * 1.047f) * .42f, 0, std::cos(k * 1.047f) * .42f); for (float h : {.35f, 1.1f}) ok &= w.ray(q + Vec3(0, h, 0), d) > 1; ok &= std::abs(w.floorAt(q + d * .7f + Vec3(0, .6f, 0), 0) - y) < .25f; } if (!ok) continue;
      float score = r * .35f; for (auto &m : minds) if (m.man != man && m.job == J_WORK && !m.ch.out) { float d = flat(m.ch.at, q); if (d < 1.1f && std::abs(m.ch.at.GetY() - y) < 1.2f) score += (1.1f - d) * 6; } if (score < best) { best = score; at = q; } }
    c.at = at; }
  if (c.facing && flat(c.face, c.at) > .15f) c.yaw = turnTo(c.at, c.face);
}
void Night::send(int man, const Chore &given) { Chore c = given; settle_(c, man); int i = mindOf(man); if (i < 0 || man == player) return; Mind &m = minds[i]; if (m.job == J_GONE) return; bool same = (m.ch.at - c.at).Length() < .3f && m.ch.lie == c.lie && m.ch.out == c.out; bool there = m.ch.there && same; m.ch = c; m.ch.there = there; m.job = J_WORK; m.awake = true; if (!same) { m.goal = -1; m.path.clear(); m.goQ = Vec3(1e6f, 0, 0); } }
int Night::fetch(int side, int i, const Chore &given, bool here) { Chore c = given; settle_(c, -1); if (i < 0 || i >= (int)roll[side].size()) return -1; int g = nav.find(exit ? "away_s" : "n0"); Vec3 p = here ? c.at : nav.n[g].p + Vec3(1.6f * (r01() - .5f), 0, 1.2f * (r01() - .5f)); p.SetY(here ? w.floorAt(p + Vec3(0, .9f, 0), 0) + .02f : .05f); place_(side, i, p, here ? c.yaw : exit ? 0 : 3.14159f, true); Mind &m = minds.back(); m.leader = false; w.men[m.man]->bot.passive = true; if (m.man != player) { m.job = J_WORK; m.ch = c; m.ch.there = here; } return m.man; }
void Night::toil(Mind &m) {
  Fighter &f = *w.men[m.man]; Chore &c = m.ch; Vec3 p = pos(m.man); f.bot.target = -1; f.in.guard = false; f.in.crouch = false; f.in.attack = 0; const bool armed = f.weapon && f.weapon->tip > .5f;
  if (c.out) { f.in.task = armed ? TK_WATCH : TK_EASE; f.in.low = 0; f.down = false; if (follow(m, nav.find(exit ? "away_s" : "n0"), false, false)) { m.job = J_GONE; w.gone(m.man); return; } polite(m); return; }
  float d = flat(p, c.at); if (c.there && d > 1.1f) c.there = false;
  if (!c.there) { f.in.task = c.task == TK_CARRY ? TK_CARRY : armed ? TK_WATCH : TK_EASE; f.in.low = 0; if (f.down && f.downT < .1f) f.downT = .1f; if (goTo(m.man, c.at) || d < .34f || (c.lie && d < 1.05f && std::abs(p.GetY() - .9f - c.at.GetY()) < .8f && w.time - m.goT > 1.5f)) { /* a bed with somebody in it: the floor beside it */ c.there = true; m.look = r01() * 5; } f.in.sprint = false; float l = f.in.move.len(); if (l > .52f) f.in.move = f.in.move * (.52f / l); return; } // nobody runs to work
  if (c.lie) { f.down = true; f.downT = 0; f.pain = 0; return; }
  f.in.move = d > .25f ? V2(c.at.GetX() - p.GetX(), c.at.GetZ() - p.GetZ()) * .8f : V2(); f.in.task = c.task; f.in.low = c.low; m.look -= DT; if (m.look < -1.6f) m.look = 3 + 6 * r01(); f.in.yaw = c.yaw + (m.look < 0 && !c.low ? .5f * std::sin(m.look * 1.96f) * (m.slot & 1 ? 1 : -1) : 0); // now and then a look round
  if (d > .25f) polite(m);
}
void Night::muster(const Cast &c, const Hands &h) {
  const Json &M = plan["meta"];
  for (auto &g : M["gates"].a) w.addGate(h.thing("gate"), Vec3(g["x"].f(), 0, g["z"].f()), g["w"].f(), g["inward"].i(), g["name"].str());
  Vec3 L = v3(M["lamp"]); lampObj = h.prop("lantern", L, false);
  const uint32_t draw = rng(); roll[0] = musterRoll(c.people, c.names, 0, c.romans, draw); roll[1] = musterRoll(c.people, c.names, 1, c.britons, draw); for (int k = 0; k < 2; ++k) if (c.guests[k].size()) roll[k] = guestRoll(c.people, c.guests[k], k); const int sentries = std::max(2, (int)roll[0].size() / 2); // half of them watch, half sleep
  const Json &posts = M["romans"]["posts"], &beds = M["romans"]["beds"], &start = M["britons"]["start"]; const int np = std::max<int>(1, posts.a.size()), nb = std::max<int>(1, beds.a.size()), ns = std::max<int>(1, start.a.size()); hands = h; baseSkill[0] = c.romanSkill; baseSkill[1] = c.britonSkill; mySide = c.side; for (int k = 0; k < 2; ++k) field[k] = c.field[k] > 0 ? c.field[k] : 1 << 20;
  if (c.day) { day = true; alarm = bell = false; for (size_t k = 0; k < w.gates.size(); ++k) if ((int)k == exit) w.unbar((int)k, false); return; } // by day each comes in where their work is: fetch()
  for (int i = 0; i < (int)roll[0].size(); ++i) { if (i >= field[0]) { rest[0].push_back(i); continue; } bool post = i <= std::min(sentries, field[0] / 2); Vec3 p; if (post) p = nav.n[nav.find(posts[i % np].str())].p + Vec3((i ? 0 : -.9f) + .8f * (i / np), 0, 0); else { int k = i - std::min(sentries, field[0] / 2) - 1; const Json &b = beds[k % nb]; p = Vec3(b[0].f() + .7f * (k / nb), .06f + b[2].f(), b[1].f()); } place_(0, i, p + Vec3(0, .02f, 0), 0, post); }
  for (int i = 0; i < (int)roll[1].size(); ++i) { if (i >= field[1]) { rest[1].push_back(i); continue; } const Json &b = start[i % ns]; place_(1, i, Vec3(b[0].f(), .05f, b[1].f() + 1.3f * (i / ns)), 3.14159f, false); }
  for (int k = 0; k < 2; ++k) began[k] += (int)rest[k].size();
  Quat flat_ = Quat::sRotation(Vec3(1, 0, 0), -1.5708f); const Json &laid = M["britons"]["laid"]; for (int k = 0; k < 2; ++k) addHaul(w.addLong(h.thing("ladder"), 5, Vec3(laid[k][0].f(), .25f, laid[k][1].f()), flat_), k); addHaul(w.addLong(h.thing("ram"), 7, Vec3(laid[2][0].f(), .3f, laid[2][1].f()), flat_), 2); begin();
}

// ------------------------------------------------------------------ light, sight, sound
float Night::light(Vec3 p) const { float l = moon; for (auto &f : fires) { if (&f == &fires.back() && !lamp) continue; float d = (f.p - p).Length(); l += f.heat * .9f / (1 + d * d / 7.f); } for (auto &b : burn) { float d = (b.p - p).Length(); l += b.heat * .25f / (1 + d * d / 9.f); } return cl(l, 0, 1); }
int Night::threats(Vec3 p, int side, float r) const { int n = 0; for (auto &f : w.men) if (f->side != side && !f->dead && !out(f->id) && (pos(f->id) - p).Length() < r) ++n; return n; }
void Night::shout(int man, const std::string &s, float loud) {
  Fighter &f = *w.men[man]; Vec3 p = pos(man); w.say(EV_SHOUT, p + Vec3(0, .7f, 0), loud, man); said.push_back({man, s}); int me = mindOf(man);
  for (auto &m : minds) { Fighter &o = *w.men[m.man]; if (o.dead || m.man == man) continue; float d = (pos(m.man) - p).Length(); if (d > loud) continue; if (o.side == f.side) { if (!m.awake && m.wait > 3) m.wait = .5f + r01() * 2.5f, m.job = J_WAKE; if (me >= 0) for (size_t i = 0; i < m.known.size() && i < minds[me].known.size(); ++i) m.known[i] = std::max(m.known[i], minds[me].known[i] * .8f); } else m.known[man] = std::max(m.known[man], .8f); }
}
void Night::ring(int man) { if (bell) return; bell = true; w.say(EV_BELL, fires.back().p, 60, man); for (auto &m : minds) if (w.men[m.man]->side == 0 && !m.awake) { m.job = J_WAKE; m.wait = 1.f + r01() * 4.f; } }

void Night::senses() { // ten times a second
  const float dt = .1f; int n = (int)minds.size(); for (int i = 0; i < n; ++i) { Mind &m = minds[i]; Fighter &f = *w.men[m.man]; if (f.dead || m.job == J_GONE || m.job == J_PLAYER) continue; Vec3 eye = pos(m.man) + Vec3(0, .72f, 0); Vec3 ahead(std::sin(f.yaw), 0, std::cos(f.yaw));
    for (int j = 0; j < n; ++j) { int q = minds[j].man; Fighter &o = *w.men[q]; if (o.side == f.side) continue; float &k = m.known[q]; if (o.dead || minds[j].job == J_GONE) { k = 0; continue; } k = std::max(0.f, k - dt * .03f); if (!m.awake || f.down) continue; if ((tick / 12 + i + j) % 3) continue; // a third of them each time
      Vec3 at = pos(q) + Vec3(0, .35f, 0), d = at - eye; float dist = d.Length(); if (dist > 34) continue; float face = d.Dot(ahead) / std::max(.1f, dist); if (face < .15f && dist > 2.2f) continue; if (w.ray(eye, d) <= 1) continue;
      float seen = light(at) * (o.in.crouch ? .45f : 1.f) * (.45f + .55f * cl(o.vel.Length() / 2.5f, 0, 1.4f)) * cl(1.15f - dist / 32, 0, 1) * (.4f + .6f * cl(face, 0, 1)) * (dist < 4 ? 4 : 1.35f) * (1 - .25f * wet); seen = std::max(0.f, seen - .055f); /* the dark forgives a little */ k = std::min(1.2f, k + seen * dt * 3 * 1.5f); if (alarm) k = std::min(1.2f, k + dt * 3 * .5f * cl(1.2f - dist / 30, 0, 1)); } }
}
void Night::hearEvents() {
  std::vector<Event> E; E.swap(w.fresh); if (t < 2.5f) return; // things settling into place
  for (auto &e : E) { float r = 0; int who = e.a; switch (e.type) { case EV_STEP: r = e.e * 3.6f - .8f; break; case EV_CLASH: case EV_SHIELD: case EV_ARMOR: r = 17; break; case EV_CUT: case EV_FALL: r = 9; break; case EV_THUMP: r = std::min(34.f, e.e * .12f); break; case EV_BREAK: r = std::min(40.f, 8 + e.e * .1f); break; case EV_KICK: r = 10; break; default: break; }
    if (e.type == EV_DEATH) { int s = w.men[e.a]->side; ++dead[s]; bool chief = leaderOf[s] == e.a; for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.dead) continue; float d = (pos(m.man) - e.p).Length(); if (d > 10) continue; if (f.side == s) m.nerve -= chief ? .24f : .10f; else m.nerve = std::min(1.f, m.nerve + (chief ? .14f : .05f)); } if (s == 0 && !alarm) r = 9; }
    if (r <= .5f || who < 0) { if (r > 12) for (auto &m : minds) if (!m.awake && w.men[m.man]->side == 0 && (pos(m.man) - e.p).Length() < r && m.job == J_SLEEP) { m.job = J_WAKE; m.wait = .5f + 3 * r01(); } if (e.type == EV_THUMP && e.b <= -1) { int o = -1 - e.b; if (o >= 0 && o < (int)w.objs.size() && w.objs[o]->kind == 6 && e.e > 60) { gateT = t; for (auto &m : minds) if (w.men[m.man]->side == 0 && m.awake) m.heard = std::max(m.heard, 1.f); } } continue; }
    r *= 1 - .3f * wet; int s = w.men[who]->side; for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.side == s || f.dead) continue; float d = (pos(m.man) - e.p).Length(); if (d > r) continue; float k = .55f * (1 - d / r) * (m.awake ? 1 : .35f); m.known[who] = std::min(1.2f, m.known[who] + k); if (!m.awake && r > 12 && m.job == J_SLEEP) { m.job = J_WAKE; m.wait = 1 + 3 * r01(); } } }
}
void Night::nerves() { // four times a second
  const float dt = .25f; for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.dead || m.job == J_GONE || m.job == J_PLAYER) continue; Vec3 p = pos(m.man); int s = f.side; int foes = threats(p, s, 6), pals = threats(p, 1 - s, 6) - 1; float share = began[s] ? (dead[s] + fled[s] + lame[s]) / (float)began[s] : 0;
    m.nerve += dt * (.018f * cl((float)(pals - foes), -4, 4) - .03f * f.pain + .03f * (m.brave - m.nerve)); if (s == 0) m.nerve += dt * (lamp ? .004f : -.02f); int L = leaderOf[s]; if (L >= 0 && !w.men[L]->dead && L != m.man && (pos(L) - p).Length() < 8) m.nerve += dt * .012f; for (auto &b : burn) if ((b.p - p).Length() < 2.6f) { m.nerve -= dt * .05f; break; }
    m.nerve = cl(m.nerve, 0, cl(m.brave + .18f - .62f * share * (m.leader ? .6f : 1), .05f, 1)); if (m.nerve < .2f && m.job != J_FLEE && m.awake && !f.lame && (s || alarm)) { m.job = J_FLEE; m.goal = -1; if (!m.saidFlee) { m.saidFlee = true; shout(m.man, s ? "Back! Back to the trees!" : "It's lost! Get out!", 9); } } else if (m.job == J_FLEE && m.nerve > .42f && foes == 0) m.job = s ? J_HUNT : J_DEFEND; }
}

// ------------------------------------------------------------------ getting there
void Night::walkTo(Mind &m, Vec3 p, bool run, bool low) {
  Fighter &f = *w.men[m.man]; Vec3 a = pos(m.man); float d = flat(a, p); V2 v(p.GetX() - a.GetX(), p.GetZ() - a.GetZ()); f.in.move = d > .06f ? v * (std::min(1.f, d * 2.2f) / d) : V2(); f.in.sprint = run && d > 1 && a.GetY() < G.h - .4f; /* nobody runs on a wall in the dark */ f.in.crouch = low; if (d > .3f) f.in.yaw = turnTo(a, p);
  if (d > .7f) { m.stuck += DT; if (m.stuck > 1.1f) { if ((a - m.last).Length() < .22f) { m.dodge = r01() < .5f ? -1 : 1; m.dodgeT = .55f; m.path.clear(); m.goal = -1; } m.last = a; m.stuck = 0; } } Vec3 h(v.x, 0, v.y); h = h.NormalizedOr(Vec3(0, 0, 1)) * .75f; Vec3 g0 = a; g0.SetY(w.floorAt(a, .1f)); if (d > .8f && !f.climb) { float k1 = w.ray(g0 + Vec3(0, .6f, 0), h), k0 = w.ray(g0 + Vec3(0, .25f, 0), h); if (k1 <= 1 && std::abs(k1 - k0) < .2f && w.ray(g0 + Vec3(0, 1.4f, 0), h * 1.9f) > 1 && w.floorAt(g0 + h * 2.1f + Vec3(0, 1.2f, 0), 0) > g0.GetY() - 1) f.in.climb = true; } // a low wall with ground behind it: over it
  if (m.dodgeT > 0) { m.dodgeT -= DT; f.in.move = V2(v.y, -v.x).norm() * m.dodge + v * (.4f / std::max(.1f, d)); }
}
bool Night::follow(Mind &m, int goal, bool run, bool low) {
  Vec3 p = pos(m.man); p.SetY(w.floorAt(p, .1f)); if (goal < 0) return true;
  if (m.goal != goal || m.path.empty()) { int old = m.at < m.path.size() ? m.path[m.at] : -1; m.goal = goal; m.path = nav.path(nav.near(p), goal); m.at = 0; if (m.path.empty()) { m.goal = -1; return flat(p, nav.n[goal].p) < .8f; }
    if (m.path.size() > 1) { Vec3 a = nav.n[m.path[0]].p, b = nav.n[m.path[1]].p, ab = b - a, on = a + ab * cl((p - a).Dot(ab) / std::max(.01f, ab.LengthSq()), 0, 1); if ((std::abs(a.GetY() - b.GetY()) < .4f && std::abs(a.GetY() - p.GetY()) < .5f && flat(p, b) < flat(a, b) + .15f) || (p - on).Length() < .6f) m.at = 1; } // already on the way, on the flat or on a stair
    if (old >= 0) for (size_t i = 0; i < m.path.size() && i < 3; ++i) if (m.path[i] == old && i > m.at) m.at = i; } // a small change of goal does not send anyone back
  if (m.at >= m.path.size()) { if (flat(p, nav.n[goal].p) < 1.2f) return true; m.path.clear(); return false; }
  Vec3 q = nav.n[m.path[m.at]].p; if (flat(p, q) < (m.at + 1 < m.path.size() ? .55f : .30f) && std::abs(p.GetY() - q.GetY()) < 1.1f) { if (++m.at >= m.path.size()) return true; q = nav.n[m.path[m.at]].p; }
  for (size_t k = 0; k < w.gates.size(); ++k) { const Gate &g = w.gates[k]; float me = (p.GetZ() - g.at.GetZ()) * g.inward, to = (q.GetZ() - g.at.GetZ()) * g.inward; if (me > 0 && me < 4 && to < 0 && !g.barred && w.gateOpen((int)k) < 1.15f) { Vec3 back(g.at.GetX() + (p.GetX() - g.at.GetX()) * .8f, 0, g.at.GetZ() + g.inward * 2.2f); walkTo(m, back, false, false); if (flat(p, back) < .4f) { V2 z; w.men[m.man]->in.move = z; w.men[m.man]->in.yaw = turnTo(p, g.at); } return false; } } // it opens towards you: stand clear of it
  bool level = std::abs(p.GetY() - q.GetY()) < .6f; if (m.at > 0) { Vec3 a = nav.n[m.path[m.at - 1]].p, u = q - a; if (std::abs(u.GetY()) > .6f) { u.SetY(0); float L = std::max(.01f, u.Length()); u /= L; float s = cl((p - a).Dot(u), 0, L), off = flat(p, a + u * s); q = a + u * std::min(L, s + std::max(.75f, 1.2f - off)); } 
    else if (float L = u.Length(); L > .5f) { u.SetY(0); u /= L; float s = cl((p - a).Dot(u), 0, L), off = flat(p, a + u * s); Vec3 d(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ()); float l = d.Length(); if (off > .3f && l > .6f && !w.way(p + Vec3(0, -.2f, 0), d * (std::min(l - .3f, 1.2f) / l))) q = a + u * std::min(L, s + .25f); } } /* crowded off the path and up against a corner: back onto it first */ // a stair has an edge: get onto the middle of it first, and keep to it
  walkTo(m, q, run && level, low); return false;
}
void Night::polite(Mind &m) { // no shoving, no walking off walls, no swinging through a friend
  Fighter &f = *w.men[m.man]; if (f.climb) return; Vec3 p = pos(m.man); V2 v = f.in.move; for (auto &o : w.men) if (o->id != m.man && o->side == f.side && !o->dead && !out(o->id)) { Vec3 d = p - pos(o->id); if (std::abs(d.GetY()) > 1) continue; float l = flat(p, pos(o->id)); if (l < .8f && l > .01f) v = v + V2(d.GetX(), d.GetZ()) * (.55f * (1 - l / .8f) / l);
    if ((f.in.attack || f.in.kick || f.in.bash) && f.bot.target >= 0 && l < 1.6f) { Vec3 e = pos(f.bot.target) - p; float le = flat(pos(f.bot.target), p); if (l < le + .1f && -(d.GetX() * e.GetX() + d.GetZ() * e.GetZ()) / std::max(.01f, l * le) > .72f) { f.in.attack = 0; f.in.kick = f.in.bash = false; } } }
  if (f.bot.target < 0 && v.len() > .2f) { const Fighter *in = nullptr; float near_ = 1.9f; V2 h = v.norm(); for (auto &o : w.men) if (o->id != m.man && o->side == f.side && !o->dead && !o->climb && !out(o->id)) { Vec3 d = pos(o->id) - p; float l = flat(p, pos(o->id)); if (std::abs(d.GetY()) < 1 && l < near_ && l > .01f && (d.GetX() * h.x + d.GetZ() * h.y) / l > .55f) { near_ = l; in = o.get(); } } /* somebody in the way */
    if (in) { float k = cl(1 - (near_ - .5f) / 1.4f, 0, 1); if (in->vel.GetX() * h.x + in->vel.GetZ() * h.y > .5f) { if (near_ < 1.1f) v = v * .55f; } else v = v * (1 - .8f * k) + V2(-h.y, h.x) * (.95f * k); } } // going my way: I keep off his heels. Coming at me, or standing there: each passes on his own right, and nobody shoves
  const float yf = w.floorAt(p, .1f), deep = yf > 2.2f ? .8f : 1.5f; /* off the wall walk even the steps beside it are a fall */
  float l = v.len(); if (l > .05f) { float y = yf; auto safe = [&](V2 q) { q = q.norm(); Vec3 u(q.x, 0, q.y); float far = .38f + .20f * f.vel.Length(); if (w.floorAt(p + u * far, .1f) <= y - deep) return false; if (y < 2.2f) return true; Vec3 r(q.y, 0, -q.x); return w.floorAt(p + u * .24f, .1f) > y - deep && w.floorAt(p + u * .30f + r * .17f, .1f) > y - deep && w.floorAt(p + u * .30f - r * .17f, .1f) > y - deep; }; /* high up: the next step and both feet, not only the far side of a gap */ if (!safe(v)) { V2 n = v.norm(); bool ok = false; for (float a : {.7f, -.7f, 1.4f, -1.4f, 2.2f, -2.2f}) { V2 q(n.x * std::cos(a) - n.y * std::sin(a), n.x * std::sin(a) + n.y * std::cos(a)); if (safe(q)) { v = q * (l * .7f); ok = true; break; } } if (!ok) { v = V2(); } } } V2 g(f.vel.GetX(), f.vel.GetZ()); if (g.len() > .6f) { V2 u = g.norm(); Vec3 a = p + Vec3(u.x, 0, u.y) * (.24f + .24f * g.len()); if (yf > -40 && (w.floorAt(a, .1f) < yf - deep || (yf > 2.2f && w.floorAt(p + Vec3(u.x, 0, u.y) * .24f, .1f) < yf - deep))) v = (v - u * (v.x * u.x + v.y * u.y)) * .3f - u; } /* carried towards a drop: that comes before wherever he was going */ if (v.len() > 1) v = v.norm(); f.in.move = v;
}
int Night::foeFor(Mind &m, float reach) { // someone close enough to matter, on the same footing
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); int best = -1; float bd = reach; for (auto &o : w.men) { if (o->side == f.side || o->dead || out(o->id)) continue; Vec3 q = pos(o->id); if (std::abs(q.GetY() - p.GetY()) > 1.35f) continue; float d = flat(p, q) + (o->down ? .6f : 0) + (o->id == f.bot.target ? -.7f : 0); if (d > 2.4f && m.known[o->id] < .5f) continue; if (d < bd && (d < 1.3f || w.ray(p + Vec3(0, .5f, 0), q - p) > 1)) { bd = d; best = o->id; } } return best;
}
void Night::fight(Mind &m, int foe) { Fighter &f = *w.men[m.man]; f.bot.target = foe; f.in.climb = false; f.in.crouch = false; m.known[foe] = 1.2f; m.goal = -1; }

void Night::flee(Mind &m) {
  Fighter &f = *w.men[m.man]; int s = f.side; Vec3 p = pos(m.man); int foe = foeFor(m, 1.7f); if (foe >= 0 && f.balance > .3f && m.cornered > .8f) { fight(m, foe); return; } m.cornered = f.vel.Length() < .6f ? m.cornered + DT : std::max(0.f, m.cornered - DT);
  int g = s ? north : south; if (inside(p) && w.gates[g].barred) { if (follow(m, nav.find(s ? "gate_in" : "south_in"), true, false)) { f.in.move = V2(); m.useT += DT; if (m.useT > 1.4f) { w.unbar(g, false); m.useT = 0; } } return; }
  if (follow(m, nav.find(s ? "n0" : "away_s"), true, false) || (s ? p.GetZ() > G.n + 12.3f : p.GetZ() < -G.s - 4.2f)) { ++fled[s]; m.job = J_GONE; w.gone(m.man); }
}

// ------------------------------------------------------------------ what each of them does next
void Night::mind(Mind &m) {
  Fighter &f = *w.men[m.man]; if (f.dead || m.job == J_GONE || m.job == J_PLAYER) return; Vec3 p = pos(m.man); int s = f.side; if (f.down && m.job != J_SLEEP && m.job != J_WAKE) { f.in.climb = false; if (f.lame && !m.lame) { m.lame = true; ++lame[s]; shout(m.man, s ? "My leg! Help me!" : "I'm hurt! I can't stand!", 7); } return; }
  if (f.climb) { // hanging on: nothing else matters
    f.bot.target = -1; Vec3 d = -f.climbN; f.in.climb = true; f.in.move = V2(d.GetX(), d.GetZ()); return; }
  f.in.climb = false; m.think -= DT; f.bot.target = f.bot.target >= 0 && (w.men[f.bot.target]->dead || out(f.bot.target)) ? -1 : f.bot.target;
  if (m.job == J_WORK) { toil(m); return; }
  if (m.job == J_SLEEP) { f.down = true; f.downT = 0; f.pain = 0; return; } if (m.job == J_WAKE) { m.wait -= DT; if (m.wait > 0) { f.down = true; f.downT = 0; return; } m.awake = true; m.job = J_DEFEND; m.think = 0; return; }
  if (m.job == J_FLEE) { if (works) works->leave(m.man); f.bot.target = -1; flee(m); polite(m); return; }
  if (works && works->taskOf(m.man) >= 0) { if (foeFor(m, 3.2f) >= 0 || (alarm && m.order != 1)) works->leave(m.man); else { f.bot.target = -1; f.in.guard = false; f.in.move = V2(); m.orderT = std::max(m.orderT, 8.f); return; } } // hands full: the work moves them
  // a leader's word, for a while
  if (m.orderT > 0 && m.job != J_CLIMB) { m.orderT -= DT; int foe = foeFor(m, m.order == 3 ? 1.6f : 2.8f); if (foe >= 0) { fight(m, foe); polite(m); return; } f.bot.target = -1; if (m.order == 1 && player >= 0) { Vec3 q = pos(player); if (flat(q, p) > 2.4f || std::abs(q.GetY() - p.GetY()) > 1) follow(m, nav.near(q - Vec3(0, .95f, 0)), flat(q, p) > 5, w.men[player]->in.crouch), m.dodgeT = 0; else f.in.yaw = w.men[player]->yaw; } else if (m.order == 3) follow(m, nav.find(s ? "n0" : "hq_c"), true, false); else f.in.guard = threats(p, s, 7) > 0; polite(m); return; }
  if (s == 0) { // ---------------- the garrison
    int sure = -1; float kn = 0; for (auto &q : minds) if (w.men[q.man]->side == 1 && m.known[q.man] > kn) { kn = m.known[q.man]; sure = q.man; }
    if (m.awake && !alarm && (kn >= 1 || m.heard > .9f)) { alarm = true; alarmT = t; shout(m.man, sure >= 0 && w.men[sure]->climb ? "On the wall! They're on the wall!" : m.heard > .9f ? "The gate! They're at the gate!" : "Britons! To arms!", 15); }
    if (alarm && !bell && kn > .5f && (m.post == nav.find("w3") || r01() < .002f) && m.job != J_SLEEP) m.ringer = true;
    int foe = foeFor(m, alarm ? 4.2f : 2.6f); if (foe >= 0 && (kn >= 1 || flat(pos(foe), p) < 1.8f)) { fight(m, foe); polite(m); return; } f.bot.target = -1; if (m.ringer && !bell) { if (follow(m, nav.find("w3"), true, false)) { m.useT += DT; if (m.useT > .7f) { ring(m.man); m.useT = 0; } } polite(m); return; }
    if (m.awake && !alarm && kn > .5f && !m.warned) { m.warned = true; shout(m.man, r01() < .5f ? "Who's there?" : "What was that?", 5); } else if (kn < .15f) m.warned = false;
    if (!lamp && m.awake && m.job != J_FLEE) { int near_ = -1; float nd = 1e9; for (auto &o : minds) if (w.men[o.man]->side == 0 && up(o.man) && o.awake && o.job != J_FLEE && o.man != player) { float d = (pos(o.man) - fires.back().p).Length(); if (d < nd) { nd = d; near_ = o.man; } } if (near_ == m.man) { if (follow(m, nav.find("w3"), true, false)) { f.in.move = V2(); m.useT += DT; if (m.useT > 3) { use(m.man); m.useT = 0; shout(m.man, "The lamp! Get it lit!", 12); } } polite(m); return; } }
    if (!alarm || (m.job == J_POST && kn < .6f && !bell)) { // on watch: look out, look round, stretch the legs
      m.wait -= DT; int node = m.post; if (m.wait < 0) { node = nav.n[m.post].to[m.slot % nav.n[m.post].to.size()]; if (m.wait < -14) m.wait = 14 + r01() * 26; } if (std::abs(nav.n[node].p.GetY() - nav.n[m.post].p.GetY()) > .5f) node = m.post; if (follow(m, node, false, false)) { Vec3 q = nav.n[node].p; float o = std::abs(q.GetZ()) >= std::abs(q.GetX()) - .5f ? (q.GetZ() > 0 ? 0.f : 3.14159f) : (q.GetX() > 0 ? 1.5708f : -1.5708f); m.look += DT * .35f; f.in.yaw = kn > .3f && sure >= 0 ? turnTo(p, pos(sure)) : o + .8f * std::sin(m.look) + .35f * std::sin(m.look * 2.7f); f.in.move = V2(); } polite(m); return; }
    if (lastStand) { // the wall is gone; this one building is not
      static const char *at[] = {"hq_i0", "hq_i1", "hq_c"}; int k = 0; for (auto &o : minds) { if (&o == &m) break; k += w.men[o.man]->side == 0 && up(o.man) && o.awake && o.job != J_FLEE && o.job != J_GONE; } int q = nav.find(at[k < 2 ? k : 2]); if (follow(m, q, true, false)) { f.in.move = V2(); f.in.yaw = turnTo(p, nav.n[nav.find(k == 1 ? "hq_o1" : "hq_o0")].p); f.in.guard = threats(p, 0, 7) > 0; f.in.guardAt = V2(-.1f, .2f); } polite(m); return; }
    m.job = J_DEFEND; if (m.think <= 0) { // where am I needed most?
      m.think = 1.1f + .8f * r01(); struct Need { Vec3 at; float n; int kind; int obj; }; std::vector<Need> N; for (auto &g : gear) { Haul &h = w.hauls[g.haul]; if (g.ram) continue; if (h.mode == 1 || h.mode == 2) { Vec3 a = g.top; a.SetY(G.h); a.SetZ(G.n - .92f); N.push_back({a, 2.2f, 1, h.obj}); } } if (w.gates[north].barred ? t - gateT < 9 : true) N.push_back({nav.n[nav.find("y0")].p, w.gates[north].barred ? 2.f : 3.5f, 2, -1});
      for (auto &q : minds) if (w.men[q.man]->side == 1 && !w.men[q.man]->dead && q.job != J_GONE && m.known[q.man] > .5f) { Vec3 a = pos(q.man); a.SetY(w.floorAt(a, .1f)); if (std::abs(a.GetX()) < G.w && a.GetZ() < G.n - .1f && a.GetZ() > -G.s + .1f) N.push_back({a, w.men[q.man]->down ? .7f : 1.4f, 3, q.man}); else if (w.men[q.man]->climb == 1 && a.GetZ() > G.n - .2f) N.push_back({Vec3(a.GetX(), G.h, G.n - .95f), 1.1f, 1, -1}); }
      float best = 1e9; m.need = -1; for (auto &q : N) { float d = flat(q.at, p) + 3 * std::abs(q.at.GetY() + .95f - p.GetY()); int have = 0; for (auto &o : minds) if (&o != &m && w.men[o.man]->side == 0 && !w.men[o.man]->dead && o.need >= 0 && flat(o.aim, q.at) < 2.5f && std::abs(o.aim.GetY() - q.at.GetY()) < 1) ++have; float c = d + 9 * std::max(0.f, have + 1 - q.n) - 3 * q.n; if (c < best) { best = c; m.need = q.kind; m.aim = q.at; m.obj = q.obj; } } m.path.clear(); }
    if (m.need < 0) { if (follow(m, bell && m.slot % 3 == 2 ? nav.find("y0") : m.post, false, false)) { f.in.move = V2(); f.in.yaw = 0; } polite(m); return; }
    if (flat(m.aim, p) < 3.2f && std::abs(m.aim.GetY() + .95f - p.GetY()) < 1) { walkTo(m, m.aim, true, false); if (m.need == 1 && flat(m.aim, p) < .75f) { f.in.yaw = 0; m.useT += DT; bool there = m.obj >= 0 && w.objs[m.obj]->kind == 5; Vec3 a, b; if (there && w.ends(*w.objs[m.obj], a, b) && b.GetY() > G.h - .4f && m.useT > .8f) { f.in.kick = true; m.useT = -.5f * r01(); } } else if (m.need == 2 && flat(m.aim, p) < 1.5f) { f.in.move = V2(); f.in.yaw = 0; f.in.guard = !w.gates[north].barred; f.in.guardAt = V2(-.1f, .2f); } }
    else follow(m, nav.near(m.aim), true, false); polite(m); return; }
  // ---------------------------- the clans
  float go = assaultT + groupT[m.group & 3]; if (alarm) go = std::min(go, alarmT + 1.5f + 2 * (m.group & 3)); bool now = t > go; int foe = foeFor(m, p.GetY() > G.h - .6f || now ? 4.2f : 2.2f); HaulPlan *g = nullptr; for (auto &q : gear) if (q.group == m.group && w.objs[w.hauls[q.haul].obj]->alive && w.objs[w.hauls[q.haul].obj]->kind >= 5) g = &q;
  if (m.torch && !burn.size() && t > go + 4) for (auto &c : thatch) if (flat(c.p, p) < 3.4f && c.p.GetY() < p.GetY() + 4) { ignite(c.p, .5f); shout(m.man, "Burn it! Burn it all!", 12); m.torch = false; break; }
  if (foe >= 0 && m.job != J_CLIMB) { fight(m, foe); polite(m); return; } f.bot.target = -1; f.in.climb = false;
  bool in = inside(p); if ((in || !w.gates[north].barred) && m.job != J_OPEN) { if (g && m.job != J_HUNT) for (int &q : w.hauls[g->haul].man) if (q == m.man) q = -1; m.job = J_HUNT; }
  if (m.job == J_CREEP || m.job == J_LADDER || m.job == J_RAM || m.job == J_CLIMB) {
    if (g && !g->ram) { Haul &h = w.hauls[g->haul];
      if (h.mode == 2) { m.job = J_CLIMB; int on = 0, first = -1; float fd = 1e9; for (auto &o : minds) if (o.group == m.group && w.men[o.man]->side == 1 && up(o.man)) { if (w.men[o.man]->climb == 2) { ++on; if (w.men[o.man]->climbS < 2.0f) on = 9; continue; } Vec3 q = pos(o.man); if (q.GetZ() < G.n || o.job == J_FLEE || o.man == player) continue; float d = flat(q, g->foot); if (d < fd) { fd = d; first = o.man; } } Vec3 foot, top; w.ends(*w.objs[h.obj], foot, top); foot.SetZ(foot.GetZ() + .35f);
        if (on < 2 && first == m.man) { walkTo(m, foot, true, false); if (flat(p, foot) < .75f) { f.in.climb = true; f.in.yaw = 3.14159f; f.in.move = V2(0, -1); } } else { int steady = -1; float sd = 1e9; for (auto &o : minds) if (o.group == m.group && w.men[o.man]->side == 1 && up(o.man) && !w.men[o.man]->climb && o.man != first && o.man != player && pos(o.man).GetZ() > G.n) { float d = flat(pos(o.man), foot); if (d < sd) { sd = d; steady = o.man; } } if (steady == m.man || (on && first == m.man)) { Vec3 q = foot + Vec3(first == m.man ? -.55f : .55f, 0, -.1f); walkTo(m, q, false, false); if (flat(p, q) < .5f) f.in.yaw = 3.14159f; polite(m); return; } walkTo(m, foot + Vec3((m.slot % 3 - 1) * 1.3f, 0, 1.6f + .7f * (m.slot % 4)), false, false); } f.in.guard = !f.in.climb; f.in.guardAt = V2(-.1f, .8f); polite(m); return; }
      if (h.mode == 1) { f.in.move = V2(); f.in.yaw = 3.14159f; return; } carry(m, *g, now); return; }
    if (g && g->ram) { if (!w.gates[north].barred) { drop(*g); m.job = J_HUNT; } else { carry(m, *g, now); return; } }
    if (m.job != J_HUNT) { // no ladder: hands and feet
      Vec3 q(G.climbs[m.slot % G.climbs.size()], 0, now ? G.n + .75f : G.n + 5.3f); if (!w.gates[north].barred) { m.job = J_HUNT; return; } if (p.GetZ() > G.n + 7.8f && follow(m, nav.find(q.GetX() < G.gx ? "fl" : "fr"), now && alarm, !alarm)) walkTo(m, q, now && alarm, !alarm); else if (p.GetZ() <= G.n + 7.8f) walkTo(m, q, now && alarm, !alarm); if (now && flat(p, q) < .5f && f.breath > .8f) { f.in.climb = true; f.in.yaw = 3.14159f; f.in.move = V2(0, -1); } polite(m); return; } }
  if (m.job == J_OPEN) { if (!w.gates[north].barred) m.job = J_HUNT; else { if (follow(m, nav.find("gate_in"), true, false)) { f.in.move = V2(); f.in.yaw = 0; m.useT += DT; if (m.useT > 2.2f) { w.unbar(north, false); shout(m.man, "The gate! The gate is open!", 26); m.useT = 0; m.job = J_HUNT; } } polite(m); return; } }
  // inside: finish it
  if (in && w.gates[north].barred) { int openers = 0; for (auto &o : minds) openers += o.job == J_OPEN && up(o.man); if (!openers) { m.job = J_OPEN; m.useT = 0; return; } }
  if (m.think <= 0) { m.think = 1 + r01(); m.need = -1; float bd = 1e9; for (auto &o : minds) { Fighter &q = *w.men[o.man]; if (q.side == 1 || q.dead || o.job == J_GONE) continue; Vec3 a = pos(o.man); float d = flat(a, p) + 4 * std::abs(a.GetY() - p.GetY()) + 3 * r01(); if (d < bd) { bd = d; m.need = o.man; } } m.path.clear(); }
  if (m.need >= 0) { Vec3 a = pos(m.need); if (flat(a, p) < 3 && std::abs(a.GetY() - p.GetY()) < 1) walkTo(m, a, true, false); else follow(m, nav.near(a - Vec3(0, .95f, 0)), true, false); } polite(m);
}

// ------------------------------------------------------------------ carrying together
void Night::drop(HaulPlan &g) { Haul &h = w.hauls[g.haul]; for (int &q : h.man) q = -1; }
void Night::carry(Mind &m, HaulPlan &g, bool now) {
  Haul &h = w.hauls[g.haul]; Obj &o = *w.objs[h.obj]; Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); float mid = (o.base + o.tip) * .5f, sg = g.ram ? 1.f : -1.f; f.in.guard = false;
  int slot = -1, held = 0; for (int i = 0; i < h.n; ++i) { if (h.man[i] == m.man) slot = i; held += h.man[i] >= 0; } int want = std::min(h.n, g.ram ? 4 : 2); Vec3 D = g.dir, R(-D.GetZ(), 0, D.GetX()); auto place_ = [&](int i) { return g.c + D * (sg * (h.grip[i].GetY() - mid)) - R * h.grip[i].GetX(); };
  if (slot < 0) { for (int i = 0; i < want; ++i) if (h.man[i] < 0) { Vec3 q = o.pose().m[0] * h.grip[i]; if (flat(q, p) < 1.5f) { bool taken = false; for (int k = 0; k < h.n; ++k) taken |= h.man[k] == m.man; if (!taken) h.man[i] = m.man; break; } walkTo(m, q, now, !alarm); polite(m); return; } // someone fell: take his place
    Vec3 q = g.c - D * (2.8f + .6f * (m.slot % 4)) + R * ((m.slot % 3 - 1) * 1.4f); if (q.GetZ() < G.n + 1.3f) q.SetZ(G.n + 1.3f); walkTo(m, q, now, !alarm); polite(m); return; }
  int lead = -1; for (int i = 0; i < h.n; ++i) if (h.man[i] >= 0) { lead = h.man[i]; break; }
  if (lead == m.man) { // one of them sets the pace
    Vec3 goal = g.ram ? Vec3(G.gx, 0, now ? G.n + 2.0f : G.n + 8.8f) : Vec3(g.foot.GetX(), 0, now ? g.foot.GetZ() + mid : G.n + 7.3f); float d = flat(goal, g.c), lag = 0; for (int i = 0; i < h.n; ++i) if (h.man[i] >= 0) lag = std::max(lag, flat(pos(h.man[i]), place_(i)) ); if (held >= (g.ram ? 2 : 1) && d > .05f && lag < 1.1f) { Vec3 v = goal - g.c; v.SetY(0); v = v.Normalized(); g.c += v * (std::min(d, DT * (now ? 2.5f : 1.05f) * (held > 1 ? 1.f : .6f) * (1 - .6f * lag))); } Vec3 face(0, 0, -1); g.dir = (g.dir + (face - g.dir) * std::min(1.f, DT * 1.2f)).Normalized();
    if (!g.ram && now && d < .3f && h.mode == 0 && held >= 1) { h.mode = 1; h.t = 0; h.foot = g.foot; h.top = g.top; } }
  if (g.ram && now && g.c.GetZ() < G.n + 2.4f) { // swing it
    float x = place_(slot).GetX(), z = (o.pose().m[0] * h.grip[slot]).GetZ(); f.in.move = V2(cl((x - p.GetX()) * 2.5f, -.6f, .6f), (h.back ? .8f : -1) + cl((z - p.GetZ()) * .8f, -.3f, .3f)); /* in line, and in step with the log */ f.in.yaw = 3.14159f; f.in.crouch = false; if (held < 2) f.in.move = V2(); return; }
  walkTo(m, place_(slot), now, !alarm && !now); f.in.yaw = std::atan2(D.GetX(), D.GetZ());
}

// ------------------------------------------------------------------ fire in the thatch
void Night::ignite(Vec3 p, float r) { int b = -1; float bd = r; for (size_t i = 0; i < thatch.size(); ++i) { float d = (thatch[i].p - p).Length(); if (d < bd) { bd = d; b = (int)i; } } if (b < 0) return; for (auto &q : burn) if (q.chunk == thatch[b].chunk) return; burn.push_back(thatch[b]); burn.back().heat = .15f; w.say(EV_FIRE, thatch[b].p, 1, -1); }
void Night::fireStep() { // twice a second
  Obj &o = *w.objs[place]; if (thatch.empty() && !looked) { looked = true; for (size_t pi = 0; pi < o.vol.parts.size(); ++pi) { Part &P = o.vol.parts[pi]; for (int z = 0; z < P.c[2]; ++z) for (int y = 0; y < P.c[1]; ++y) for (int x = 0; x < P.c[0]; ++x) { const Chunk *c = P.ch[P.ci(x, y, z)].get(); if (!c || !c->count) continue; int k = 0; for (int i = 0; i < CV; i += 3) if (c->pal[i] && o.model->pal[c->pal[i]].name == "thatch") ++k; if (k > 40) thatch.push_back({(int)pi, P.ci(x, y, z), 1, 0, P.pos(x * 16 + 8, y * 16 + 8, z * 16 + 8)}); } } }
  size_t n = burn.size(); for (size_t i = 0; i < n; ++i) { Burn b = burn[i]; b.heat = std::min(1.f, b.heat + (b.fuel > .25f ? .09f : -.2f) * (1 - .35f * wet)); b.fuel -= .5f / 46; if (r01() < .16f * b.heat * (1 - .5f * wet) && n < 90) for (int k = 0; k < 3; ++k) { auto &q = thatch[rng() % thatch.size()]; float d = (q.p - b.p).Length(); if (d > .1f && d < 1.45f) { ignite(q.p, .05f); break; } }
    Part &P = o.vol.parts[b.part]; if (b.heat > .4f && ((tick / 60 + i) % 3 == 0 || b.fuel <= 0)) { Chunk *c = P.edit(b.chunk); if (c) { int cx = b.chunk % P.c[0], cy = b.chunk / P.c[0] % P.c[1], cz = b.chunk / P.c[0] / P.c[1]; int hit = 0; for (int v = 0; v < CV; ++v) { if (!c->pal[v] || o.model->pal[c->pal[v]].name != "thatch") continue; if (b.fuel <= 0 || r01() < .05f) { c->pal[v] = 0; --c->count; ++hit; } else if (c->stain[v] < 200 && r01() < .3f) c->stain[v] = 0; } if (hit) o.vol.touch(b.part, cx * 16 + 8, cy * 16 + 8, cz * 16 + 8); } }
    burn[i] = b; }
  burn.erase(std::remove_if(burn.begin(), burn.end(), [&](const Burn &b) { if (b.fuel > 0) return false; for (size_t i = 0; i < thatch.size(); ++i) if (thatch[i].chunk == b.chunk) { thatch.erase(thatch.begin() + i); break; } return true; }), burn.end());
  for (auto &f : w.men) if (!f->dead) { Vec3 p = pos(f->id); for (auto &b : burn) if (b.heat > .5f && flat(b.p, p) < 1.0f && b.p.GetY() - p.GetY() < 1.2f && b.p.GetY() - p.GetY() > -1) { f->pain += .10f; f->blood -= .012f; if (f->cause.empty()) f->cause = "burned"; break; } }
}
std::vector<Vec3> Night::flames() const { std::vector<Vec3> r; for (auto &b : burn) if (b.heat > .2f) r.push_back(b.p); return r; }

// ------------------------------------------------------------------ who has won
void Night::judge() {
  if (result) return; int in = 0, able = 0, hold = 0, held = 0; Mind *who = nullptr; for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.dead || f.lame || m.job == J_GONE) continue; Vec3 p = pos(m.man); if (f.side) { in += inside(p); hold += inHq(p); } else { held += inHq(p); if (m.awake) { ++able; if (m.job != J_FLEE && m.job != J_PLAYER && !f.down && (!who || m.leader)) who = &m; } } }
  if (!lastStand && !w.gates[north].barred && in >= 3 && able > 0 && (in > able || able <= 2) && who) { lastStand = true; shout(who->man, "The wall is lost! Back to the headquarters!", 26); for (auto &m : minds) m.path.clear(); } else if (lastStand && !in && who) { lastStand = false; shout(who->man, "They're out! Back to the walls!", 26); }
  if (hold && !held) hqT += .25f; else hqT = 0; // seconds they have held it
  int here[2] = {0, 0}; for (auto &m : minds) if (!w.men[m.man]->dead && m.job != J_GONE && !w.men[m.man]->lame) ++here[w.men[m.man]->side];
  for (int k = 0; k < 2; ++k) if (!(k ? calledOff || t < assaultT : 0)) here[k] += (int)rest[k].size(); // they are still coming
  if (!here[0]) { result = 2; why = hqT > 1 ? "They hold the headquarters, and no one is left to take it back." : fled[0] ? "The garrison is dead or running." : "The garrison is dead."; } else if (!here[1]) { result = 1; why = calledOff ? "They called it off and went back to the trees." : fled[1] ? "They broke and ran for the trees." : "None of them left the field."; } else if (t > length) { result = 1; why = lastStand ? "Dawn. They hold one building, and it is enough." : "Dawn. The fort still stands."; }
}
void Night::step() {
  t += DT; ++tick; hearEvents(); if (!day) { if (tick % 12 == 0) senses(); if (tick % 30 == 0) nerves(); if (tick % 60 == 0) fireStep(); } for (auto &m : minds) mind(m);
  if (works && tick % 30 == 19) crewTalk();
  if (works && tick % 60 == 11) for (auto &q : works->tasks) { if (q.phase >= 4 || works->waits(q)) continue; int want = std::max(works->hands(q.kind, q.len()), 1) + (q.phase < 3 ? !q.why.empty() && !q.men.empty() && q.phase > 0 : 1); while ((int)q.men.size() < want) { int best = -1; float bd = 22; for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (m.man == player || f.side != q.side || f.dead || f.down || f.climb || !m.awake || m.order != 1 || m.orderT <= 0 || works->taskOf(m.man) >= 0) continue; float d = flat(pos(m.man), (q.a + q.b) * .5f); if (d < bd) { bd = d; best = m.man; } } if (best < 0) break; works->join(q.id, best); } } // whoever is with you lends a hand
  if (tick % 60 == 41 && !day) arrive();
  if (tick % 30 == 7) { if (!day) judge(); for (int k = 0; k < 2; ++k) { int a = nav.find(k ? "south_in" : "gate_in"), b = nav.find(k ? "south_out" : "gate_out"); auto &A = nav.n[a].to; bool has = std::find(A.begin(), A.end(), b) != A.end(), is = !w.gates[k].barred; if (is && !has) { A.push_back(b); nav.n[b].to.push_back(a); } else if (!is && has) { A.erase(std::find(A.begin(), A.end(), b)); auto &C = nav.n[b].to; C.erase(std::find(C.begin(), C.end(), a)); } } }
  for (int k = 0; k < (int)w.gates.size(); ++k) if (!w.gates[k].barred && w.gateOpen(k) < 1.35f) for (auto &f : w.men) if (!f->dead && flat(pos(f->id), w.gates[k].at) < 2.4f && (pos(f->id).GetZ() - w.gates[k].at.GetZ()) * w.gates[k].inward > 0) { w.swingGate(k, 1, 110); break; }
  if (lamp && lampObj >= 0 && t - lampT > 1) { Obj &o = *w.objs[lampObj]; bool over = !o.alive || !o.body[0] || (o.centre - fires.back().p).Length() > 1.2f || (o.body[0]->GetRotation() * Vec3(0, 1, 0)).GetY() < .55f; if (over) { lamp = false; w.say(EV_FIRE, o.centre, -1, -1); } }
}

// ------------------------------------------------------------------ a person's words and hands
void Night::order(int by, int kind) { static const char *S[2][4] = {{"Hold! Stand where you are!", "With me!", "At them!", "Back! Back to the street!"}, {"Wait. Not yet.", "Follow me!", "Now! Over the wall!", "Away! Back to the trees!"}}; Fighter &f = *w.men[by]; shout(by, S[f.side][kind & 3], 16); if (kind == 2 && f.side == 1) assaultT = std::min(assaultT, t), groupT[0] = groupT[1] = groupT[2] = groupT[3] = 0; Vec3 p = pos(by); for (auto &m : minds) { Fighter &o = *w.men[m.man]; if (o.side != f.side || o.dead || m.man == by || !m.awake || (pos(m.man) - p).Length() > 18) continue; m.order = kind; m.orderT = kind == 2 ? 0 : 30; if (works && kind != 1) works->leave(m.man); m.nerve = std::min(1.f, m.nerve + .04f); } }
float Night::watched(int man) const { float k = 0; int s = w.men[man]->side; for (auto &m : minds) if (w.men[m.man]->side != s && !w.men[m.man]->dead && m.awake && m.job != J_GONE) k = std::max(k, m.known[man]); return cl(k, 0, 1); }
int Night::next(int man) const { int s = w.men[man]->side, best = -1; float bd = 1e9; Vec3 p = pos(man); for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.side != s || f.dead || f.lame || m.man == man || m.job == J_GONE || m.job == J_FLEE) continue; float d = (Vec3(f.body->centre) - p).Length(); if (d < bd) { bd = d; best = m.man; } } return best; }
void Night::leave() { int i = mindOf(player); if (i >= 0) { minds[i].job = w.men[player]->side ? J_CREEP : bell ? J_DEFEND : J_POST; w.men[player]->bot.on = true; w.men[player]->in = Intent(); } player = -1; }
bool Night::take(int man) { int i = mindOf(man); if (i < 0 || w.men[man]->dead) return false; int old = mindOf(player); if (old >= 0 && !w.men[player]->dead) { minds[old].job = w.men[player]->side ? J_HUNT : J_DEFEND; w.men[player]->bot.on = true; } player = man; minds[i].job = J_PLAYER; minds[i].awake = true; w.men[man]->bot.on = false; w.men[man]->in = Intent(); w.men[man]->in.yaw = w.men[man]->yaw; for (auto &h : w.hauls) for (int &q : h.man) if (q == man) q = -1; return true; }
static int holding(const World &w, int man) { for (size_t i = 0; i < w.hauls.size(); ++i) for (int q : w.hauls[i].man) if (q == man) return (int)i; return -1; }
bool Night::wallAhead(int man, Vec3 &foot, Vec3 &top) const { // room to raise a ladder?
  const Fighter &f = *w.men[man]; Vec3 p = pos(man) + Vec3(0, .4f, 0), d(std::sin(f.yaw), 0, std::cos(f.yaw)), n; float k = w.ray(p, d * 6, &n); if (k > 1) return false; n.SetY(0); if (n.Length() < .7f) return false; n = n.Normalized(); Vec3 q = p + d * (6 * k); float y = w.floorAt(q - n * .25f + Vec3(0, 4.6f, 0), 0), g = w.floorAt(p, .1f); if (y < g + 2.2f) return false; foot = q + n * 2.1f; foot.SetY(g + .04f); top = q + n * .06f; top.SetY(std::min(y + .45f, g + 4.95f)); return true; }
std::string Night::canUse(int man) const {
  const Fighter &f = *w.men[man]; if (f.dead || f.down || f.climb) return ""; Vec3 p = pos(man);
  if (int h = holding(w, man); h >= 0) { Vec3 a, b; return w.objs[w.hauls[h].obj]->kind == 5 && wallAhead(man, a, b) ? "raise the ladder" : "let go"; } for (size_t k = 0; k < w.gates.size(); ++k) { const Gate &g = w.gates[k]; if (flat(p, g.at) < 2.3f && p.GetY() < 2 && (p.GetZ() - g.at.GetZ()) * g.inward > 0 && g.bar > 0) return g.barred ? "lift the bar" : w.gateOpen((int)k) < .12f ? "drop the bar" : "pull the gate shut"; }
  for (auto &h : w.hauls) { const Obj &o = *w.objs[h.obj]; if (h.mode || !o.alive || !o.body[0]) continue; Mat44 M = o.pose().m[0]; for (int i = 0; i < h.n; ++i) if (h.man[i] < 0 && (M * h.grip[i] - p).Length() < 1.5f) return o.kind == 5 ? "take hold of the ladder" : "take hold of the ram"; }
  if (f.side == 0 && !lamp && flat(p, fires.back().p) < 2.4f && p.GetY() > G.h - .6f) return "light the lamp again";
  if (f.side == 0 && !bell && (p - fires.back().p).Length() < 2.4f) return "ring the bell"; if (f.side == 1) for (auto &c : thatch) if (flat(c.p, p) < 3.2f && c.p.GetY() < p.GetY() + 3.5f) { bool b = false; for (auto &q : burn) b |= q.chunk == c.chunk; if (!b) return "throw a brand on the thatch"; } return "";
}
std::string Night::use(int man) {
  std::string c = canUse(man); Vec3 p = pos(man); if (c.empty()) return c;
  if (c == "let go" || c == "raise the ladder") { Haul &h = w.hauls[holding(w, man)]; if (c[0] == 'r') { wallAhead(man, h.foot, h.top); h.mode = 1; h.t = 0; } else for (int &q : h.man) if (q == man) q = -1; return c; }
  if (c.compare(0, 9, "take hold") == 0) { for (auto &h : w.hauls) { const Obj &o = *w.objs[h.obj]; if (h.mode || !o.alive) continue; Mat44 M = o.pose().m[0]; int b = -1; float bd = 1.5f; for (int i = 0; i < h.n; ++i) if (h.man[i] < 0) { float d = (M * h.grip[i] - p).Length(); if (d < bd) { bd = d; b = i; } } if (b >= 0) { h.man[b] = man; break; } } return c; }
  if (c[0] == 'l' && c[1] == 'i' && c[2] == 'g') { lamp = true; Vec3 L = fires.back().p - Vec3(0, .9f, 0); if (lampObj >= 0 && w.objs[lampObj]->alive) w.ps->GetBodyInterfaceNoLock().SetPositionAndRotation(w.objs[lampObj]->body[0]->GetID(), JPH::RVec3(L) + Quat::sIdentity() * w.objs[lampObj]->com[0], Quat::sIdentity(), JPH::EActivation::Activate); lampT = t; w.say(EV_FIRE, fires.back().p, 2, man); return c; } if (c == "ring the bell") { alarm = true; if (alarmT < 0) alarmT = t; ring(man); return c; } if (c[0] == 't') { float bd = 9; Vec3 q = p; for (auto &b : thatch) { float d = flat(b.p, p); if (d < bd) { bd = d; q = b.p; } } ignite(q, .5f); return c; }
  for (size_t k = 0; k < w.gates.size(); ++k) { Gate &g = w.gates[k]; if (flat(p, g.at) > 2.3f) continue; if (g.barred) w.unbar((int)k, false); else if (!w.rebar((int)k)) for (int i = 0; i < 40; ++i) w.swingGate((int)k, -1, 900.f / 40); } return c;
}
} // namespace lamp
