#include "week.h"
#include "../sim/week.h"
#include "../sim/json.h"
#include <godot_cpp/core/class_db.hpp>
#include <map>
using namespace godot; namespace D = lamp::days;
static std::string S(const String &s) { CharString c = s.utf8(); return std::string(c.get_data(), c.length()); }
static String U(const std::string &s) { return String::utf8(s.data(), (int64_t)s.size()); }
static Variant V(const lamp::Json &j) { using T = lamp::Json; switch (j.t) { case T::Num: return j.n; case T::Str: return U(j.s); case T::Bool: return j.n != 0; case T::Arr: { Array a; for (auto &x : j.a) a.push_back(V(x)); return a; } case T::Obj: { Dictionary d; for (auto &x : j.o) d[U(x.first)] = V(x.second); return d; } default: return Variant(); } }
template <class T> static std::string text(const T &v) { D::Save s; s.put(v); return std::move(s.s); }
template <class T> static void from(const std::string &x, T &v) { lamp::Json j = lamp::Json::parse(x); if (j.t == lamp::Json::Obj) D::Load::get(j, v); }
LampWeek::LampWeek() {} LampWeek::~LampWeek() {}
bool LampWeek::load(const Dictionary &texts) { lore = std::make_unique<D::Lore>(); w.reset(); return lore->load([&](const char *n) { return S(texts.get(String(n), "")); }); }
String LampWeek::begin(const String &setup) { if (!lore) return "the data was not read"; D::Setup s; std::string t = S(setup); if (!t.empty()) from(t, s); w = std::make_unique<D::Week>(*lore); w->begin(s); return ""; }
String LampWeek::onward(const String &setup, const Dictionary &how) { if (!w || !w->over()) return "these eight days are not over"; D::Setup s = w->setup; s.why = s.season = ""; std::string t = S(setup); if (!t.empty()) from(t, s); D::Between b; b.who = S(how.get("who", "stay")); b.wait = S(how.get("wait", "season")); b.as = (int)how.get("as", -1); b.gone = (bool)how.get("gone", false); Array c = how.get("care", Array()); for (int i = 0; i < c.size(); ++i) b.care.push_back(S(c[i])); w->onward(s, b); return ""; }
void LampWeek::step() { if (w && !w->over() && !w->waiting()) w->step(); }
bool LampWeek::over() const { return !w || w->over(); }
bool LampWeek::waiting() const { return w && w->waiting(); }
Variant LampWeek::read(const String &what, int side, int n) { if (!w) return Variant(); std::string k = S(what), r; side = side == 1 ? 1 : 0;
  if (k == "status") r = w->status(side); else if (k == "people") r = w->people(side, n == 1); else if (k == "bodies") r = w->bodies(side); else if (k == "village_bodies") r = w->bodies(0, true); else if (k == "villagers") r = w->villagers(); else if (k == "captives") r = w->captives(side); else if (k == "person") r = n >= 0 && n < (int)w->men.size() ? w->person(n) : ""; else if (k == "stores") r = w->stores(side); else if (k == "places") r = w->places(side); else if (k == "fallen") r = w->fallen(); else if (k == "fates") r = w->fates(side); else if (k == "heirs") { r = "["; for (int i : w->heirs()) r += (r.size() > 1 ? "," : "") + std::to_string(i); r += "]"; } else if (k == "board") r = w->board(side); else if (k == "works") r = w->works_(side); else if (k == "known") r = w->known(side); else if (k == "clans") r = w->clans_(); else if (k == "plans") r = w->plans(side); else if (k == "asks") r = w->asks(side); else if (k == "log") r = w->log(side, n); else if (k == "chronicle") r = w->chronicle(side); else if (k == "explain") r = n >= 0 && n < (int)w->book.size() ? w->explain(n) : ""; else if (k == "end_of") r = n >= 0 && n < (int)w->men.size() ? w->explainEnd(n) : "";
  if (r.empty()) return Variant(); if (r[0] != '{' && r[0] != '[') return U(r); return V(lamp::Json::parse(r)); }
String LampWeek::order(const String &what, const Array &a) { if (!w) return "there is no week"; std::string k = S(what); auto i = [&](int n, int d = -1) { return n < a.size() ? (int)a[n] : d; }; auto s = [&](int n) { return n < a.size() ? S(String(a[n])) : std::string(); }; int me = i(0); auto who = [&](int p) { return p >= 0 && p < (int)w->men.size(); };
  if (me >= (int)w->men.size()) return "nobody by that number"; if ((k == "setJob" || k == "setShift" || k == "post" || k == "appoint" || k == "sendAway" || k == "carryOn") && !who(k == "carryOn" ? i(0) : i(1))) return "nobody by that number"; std::string r = "no such order";
  if (k == "planNow") { return U(w->planNow(s(0))); } // for tests: the enemy does this in the coming hour
  if (k == "onFoot") { w->ownEyes = i(0) != 0; return ""; }
  if (k == "feet") { w->feet = a.size() > 1 ? w->L.place(s(1)) : -1; return ""; }
  if (k == "join") { w->join(me); return ""; }
  if (k == "stayIn") { w->stayIn = i(1, 0) != 0; return ""; }
  if (k == "slip") { std::vector<int> v; if (a.size() > 1) { Array q = a[1]; for (int j = 0; j < q.size(); ++j) v.push_back((int)q[j]); } w->slip(me, v); return ""; }
  if (k == "taken") { if (me >= 0) { if (i(1, 0)) w->men[me].give(lamp::days::IS_TONGUES); w->taken(me); } return ""; } if (k == "dragged") { w->dragged(me); return ""; } if (k == "slew") { w->slew(me, i(1), i(2, 0) != 0); return ""; } if (k == "tongues") return me >= 0 && w->men[me].has(lamp::days::IS_TONGUES) ? "yes" : ""; if (k == "listen") { std::string say; const int h = w->listen(me, say); return h ? U(std::to_string(h) + "|" + say) : String(); }
  if (k == "nod") { r = ""; if (me >= 0 && w->men[me].live() && w->men[me].awake) w->nod(me); }
  else if (k == "woke") { r = ""; if (me >= 0 && w->men[me].live()) w->men[me].awake = true; }
  else if (k == "chooseJob") r = w->chooseJob(me, s(1)); else if (k == "volunteer") r = w->volunteer(me, s(1)); else if (k == "speakUp") r = w->speakUp(me, s(1)); else if (k == "setJob") r = w->setJob(me, i(1), s(2)); else if (k == "setShift") r = w->setShift(me, i(1), i(2, 0)); else if (k == "post") r = w->post(me, i(1), s(2)); else if (k == "raid") { std::vector<int> v; if (a.size() > 3) { Array q = a[3]; for (int j = 0; j < q.size(); ++j) if (who((int)q[j])) v.push_back((int)q[j]); } r = w->raid(me, s(1), s(2), v); }
  else if (k == "startWork") r = w->startWork(me, s(1), s(2)); else if (k == "stopWork") r = w->stopWork(me, i(1)); else if (k == "tearDown") r = w->tearDown(me, s(1)); else if (k == "setPriority") r = w->setPriority(me, s(1), a.size() > 2 ? (float)(double)a[2] : 1.f); else if (k == "tonight") r = w->tonight(me, s(1), s(2), i(3)); else if (k == "doctrine") r = w->doctrine(me, s(1)); else if (k == "setRule") r = w->setRule(me, s(1), i(2, 1)); else if (k == "setArea") r = w->setArea(me, s(1), i(2, 0));
  else if (k == "standing") r = w->standing(me, i(1, 0), s(2), i(3, 101)); else if (k == "sentries") r = w->sentries(me, i(1, 4), i(2, 3)); else if (k == "handOff") r = w->handOff(me, i(1, 0)); else if (k == "appoint") r = w->appoint(me, i(1), s(2)); else if (k == "sendAway") r = w->sendAway(me, i(1)); else if (k == "answer") r = w->answer(me, i(1), i(2, 0)); else if (k == "carryOn") r = w->carryOn(i(0));
  return U(r); }
Dictionary LampWeek::info() const { Dictionary d; if (!w) return d; d["hour"] = w->t; d["clock"] = w->clock(); d["day"] = w->day(); d["dark"] = w->dark(); d["left"] = w->hoursLeft(); d["player"] = w->player; d["side"] = w->setup.side; d["stayIn"] = w->stayIn != 0; d["kind"] = U(w->setup.kind); d["title"] = U(w->title); d["story"] = U(w->story); d["over"] = w->over(); d["waiting"] = w->waiting(); d["rain"] = w->sky.rain; d["snow"] = w->sky.snow; d["fog"] = w->sky.fog; d["wind"] = w->sky.wind; d["temp"] = w->sky.temp; d["season"] = w->season; d["seed"] = (int64_t)w->setup.seed; d["alive"] = Array::make(w->alive(0), w->alive(1)); d["end"] = U(w->end.say); d["runs"] = w->runs; d["ago"] = w->ago; d["year"] = w->year; d["ground"] = w->ground; d["seasonId"] = U(w->setup.season); d["roman"] = w->end.roman; d["briton"] = w->end.briton; return d; }
Variant LampWeek::due() { if (!waiting()) return Variant(); return V(lamp::Json::parse(text(w->due))); }
String LampWeek::settle(const String &t) { if (!waiting()) return "no fight is waiting"; D::FrayOut o; from(S(t), o); if (o.held.size() != w->due.zones.size()) return "the fight did not say who holds what"; w->settle(o); return ""; }
String LampWeek::settle_fast() { if (!waiting()) return "no fight is waiting"; auto o = D::fray(w->due, w->L.t); std::string t = text(o); w->settle(o); return U(t); }
String LampWeek::quick() { return waiting() ? U(text(D::fray(w->due, w->L.t))) : String(); }
void LampWeek::by_hand(int how) { if (w) { w->byHand = how == 2; w->byHandNear = how == 1; } }
String LampWeek::save() { return w ? U(w->save()) : String(); }
bool LampWeek::restore(const String &t) { if (!lore) return false; auto n = std::make_unique<D::Week>(*lore); if (!n->restore(S(t))) return false; w = std::move(n); return true; }
PackedInt32Array LampWeek::heirs() const { PackedInt32Array r; if (w) for (int i : w->heirs()) r.push_back(i); return r; }
void LampWeek::set_player(int id) { if (w && id >= 0 && id < (int)w->men.size()) w->player = id; }
void LampWeek::_bind_methods() {
#define B(n, ...) ClassDB::bind_method(D_METHOD(#n, ##__VA_ARGS__), &LampWeek::n)
  B(load, "texts"); B(begin, "setup"); B(onward, "setup", "how"); B(step); B(over); B(waiting); ClassDB::bind_method(D_METHOD("read", "what", "side", "n"), &LampWeek::read, DEFVAL(0)); B(order, "what", "args"); B(info); B(due); B(settle, "out"); B(settle_fast); B(quick); B(by_hand, "how"); B(save); B(restore, "text"); B(heirs); B(set_player, "id");
#undef B
}
