// A fighter who isn't you: what he sees, what he decides, how he aims. Part of world.cpp.
// He moves his body through Intent alone, as you do. He sees late, and only what a body shows: where the blade is cocked,
// where the eyes look, where the shield hangs. He is never told what the other man means to do.

// ------------------------------------------------------------------ ways of fighting
void Style::load(const Json &j) {
  name = j["name"].str(); struct F { const char *k; float *v; } fs[] = {{"gap", &gap}, {"press", &press}, {"circle", &circle}, {"thrust", &thrust}, {"low", &low}, {"wide", &wide}, {"board", &board}, {"power", &power}, {"tempo", &tempo}, {"feint", &feint}, {"kick", &kick}, {"bash", &bash}, {"step", &step}, {"combo", &combo}, {"grab", &grab}, {"trip", &trip}, {"stomp", &stomp}, {"rush", &rush}, {"howl", &howl}, {"rattle", &rattle}, {"tackle", &tackle}, {"leap", &leap}, {"half", &half}};
  for (auto &f : fs) *f.v = j[f.k].f(*f.v); if (j.has("guard")) guard = j["guard"].i() != 0; kit = j["kit"].str(); note = j["note"].str();
}
void World::loadStyles(const Json &j) { for (auto &q : j["styles"].a) { Style s; s.load(q); int i = style(s.name); if (i >= 0) styles[i] = s; else styles.push_back(s); } }
int World::style(const std::string &n) const { for (size_t i = 0; i < styles.size(); ++i) if (styles[i].name == n) return (int)i; return -1; }
void World::manner(int man, const std::string &n) { int i = style(n); men[man]->bot.style = i < 0 ? 0 : i; }

// ------------------------------------------------------------------ hands know where they are
static void handAt(const Fighter &f, V2 p, int type, float ext, Vec3 &H, Vec3 &b) { // where the grip will be and where the blade will point, once the hips have turned
  const Obj &o = *f.body; const Model &m = *o.model; Vec3 pp = Vec3(o.body[PELVIS]->GetCenterOfMassPosition()), q = m.bones[UARM_R].head - o.com[PELVIS]; float base = f.shield ? .30f : .12f, tw = type == 2 ? base - .75f : base + .42f * clampf(p.x, -1.6f, 1.6f), y = f.yaw - tw * .8f;
  Vec3 S = pp - rgt(y) * q.GetX() + Vec3(0, q.GetY(), 0) + fwd(y) * q.GetZ() + fwd(f.yaw) * .07f; V2 hp = p * .62f; float hl = hp.len(); if (hl > 1.45f) hp = hp * (1.45f / hl); H = S + dirP(hp, f.yaw) * ext; if (p.x < 0) H += rgt(f.yaw) * (p.x * .11f); if (f.weapon && f.weapon->tip > 1) H += Vec3(0, -.08f, 0); b = dirP(p, f.yaw); }

V2 World::aimAt(const Fighter &f, Vec3 x, int type, float &along) const { // the way to point so that the blade passes through a place in the world
  if (!f.body->body[PELVIS] || !f.weapon) { along = 0; return V2(); } const float L = f.weapon->tip; V2 p; Vec3 H, b;
  for (int i = 0; i < 9; ++i) { handAt(f, p, type, type == 2 ? .62f : .50f, H, b); Vec3 d = x - H; along = d.Length(); p = p * .3f + realP(d / std::max(.05f, along), f.yaw) * .7f; }
  if (type == 2 && L < 1) p = V2(p.x * 1.22f - .02f, p.y * 1.12f); /* a short thrust falls a little short of where it is sent: measured */ else if (type == 2) p.x -= .03f;
  return p; }

// ------------------------------------------------------------------ what a body shows
struct BodyAim { int bone; float u, worth; };
static const BodyAim AT[NT] = {{HEAD, .55f, 9}, {HEAD, -.12f, 9}, {CHEST, .60f, 6}, {ABDOMEN, .40f, 5}, {UARM_R, .60f, 4.5f}, {FARM_R, .50f, 4.5f}, {HAND_R, .50f, 3}, {UARM_L, .50f, 3.5f}, {FARM_L, .50f, 3}, {THIGH_L, .40f, 4.5f}, {THIGH_R, .40f, 4.5f}, {SHIN_L, .40f, 3}, {SHIN_R, .40f, 3}};

const float *World::cover(const Obj &o) { // how much metal lies over each of those places, seen from the front: anyone can see that
  auto &c = im->cover[o.model]; if (!c.empty()) return c.data(); c.assign(NT, 0); const Model &m = *o.model;
  for (int t = 0; t < NT; ++t) { const Bone &b = m.bones[AT[t].bone]; Vec3 x = b.head + (b.tail - b.head) * AT[t].u; int hit = 0, metal = 0; for (int i = -3; i <= 3; ++i) for (int j = -3; j <= 3; ++j) { float best = -9; int mat = 0; for (auto &P : m.vol.parts) for (float z = x.GetZ() + .30f; z > x.GetZ() - .1f && z > best; z -= P.v) { int k = P.get((int)std::floor((x.GetX() + i * .012f) / P.v) - P.o[0], (int)std::floor((x.GetY() + j * .012f) / P.v) - P.o[1], (int)std::floor(z / P.v) - P.o[2]); if (k) { best = z; mat = m.pal[k].mat; break; } } if (best > -9) { ++hit; metal += mats.m[mat].cut > 3e5f; } } c[t] = hit ? metal / (float)hit : 0; }
  return c.data(); }

void World::see(Fighter &f, const Fighter &t) {
  Bot::Seen &s = f.bot.mem[f.bot.seen++ % Bot::MEM]; const Obj &o = *t.body; const Model &m = *o.model; SkinPose ps_ = o.pose(); Vec3 U(0, 1, 0); s.at = o.body[PELVIS] ? Vec3(o.body[PELVIS]->GetCenterOfMassPosition()) : o.centre; s.vel = t.vel; s.yaw = t.yaw; s.has = 0;
  for (int i = 0; i < NT; ++i) { const Bone &b = m.bones[AT[i].bone]; bool there = o.body[AT[i].bone] != nullptr; s.part[i] = ps_.m[there ? AT[i].bone : CHEST] * (b.head + (b.tail - b.head) * AT[i].u); if (there) s.has |= 1 << i; }
  s.boardW = s.boardH = 0; s.guard = false; if (t.shield && t.shield->body[0]) { Mat44 q = t.shield->pose().m[0]; const Json &j = t.shield->model->meta; s.board = q * t.shield->com[0]; s.boardN = q.GetColumn3(2); s.boardU = q.GetColumn3(1); s.boardW = j["w"].f(.6f); s.boardH = j["h"].f(.8f); s.guard = t.in.guard; }
  s.armed = t.weapon && t.weapon->body[0]; if (s.armed) { s.grip = t.weapon->pose().m[0] * Vec3::sZero(); s.tip = bladeTip(*t.weapon); s.blade = realP((s.tip - s.grip).Normalized(), t.yaw); }
  Vec3 look = o.body[HEAD] ? o.body[HEAD]->GetRotation() * Vec3(0, 0, 1) : fwd(t.yaw); s.eyes = (.06f + std::asin(clampf(look.GetY(), -1, 1))) * 2; // where he looks, up or down, as the height of a blow
  s.phase = t.sw.phase; s.type = t.sw.type == 2 ? 2 : 1; s.s = t.sw.t; s.down = t.down; s.reel = !t.down && (t.stunned > .08f || t.balance < .25f); }

// does a straight line meet his shield, as it was seen
static bool meets(const Bot::Seen &s, Vec3 a, Vec3 b) { if (s.boardW <= 0) return false; float x = (a - s.board).Dot(s.boardN), y = (b - s.board).Dot(s.boardN); if ((x > .03f) == (y > .03f)) return false; Vec3 p = a + (b - a) * (x / (x - y)) - s.board; float v = p.Dot(s.boardU), u = p.Dot(s.boardU.Cross(s.boardN)); return std::abs(u) < s.boardW * .5f + .03f && std::abs(v) < s.boardH * .5f + .03f; }

// ------------------------------------------------------------------ where to strike: every blow he can think of, against what he can see
Stroke World::choose(Fighter &f, const Bot::Seen &s, float care, bool now) {
  Bot &b = f.bot; Style own_; const Style &y = styleOf(f, own_); const float L = f.weapon->tip; const float *cov = cover(*men[b.target]->body); Stroke best; auto rnd = [&]() { return (b.rng() % 10000) / 10000.f; }; Vec3 F = fwd(f.yaw); bool spear = L > 1; (void)now; const int height = b.height;
  static const V2 LINES[7] = {V2(-1, -.12f), V2(1, -.12f), V2(-.7f, -.7f), V2(.7f, -.7f), V2(-.12f, -1), V2(-.75f, .6f), V2(.75f, .6f)};
  for (int t = 0; t < NT; ++t) { if (!(s.has >> t & 1)) continue; bool leg = t >= T_THIGHL; float worth = AT[t].worth * (leg ? .5f + 1.2f * y.low : 1); if (s.down) worth *= leg ? .4f : t <= T_CHEST ? 1.5f : .8f; else if (height) worth *= leg == (height == 1) ? 1 : .12f;
    for (int type = spear ? 2 : 1; type <= 2; ++type) { float hit = type == 2 ? .30f : .40f; Vec3 rel = s.vel - f.vel; rel.SetY(0); float rl = rel.Length(); if (rl > 1.6f) rel *= 1.6f / rl; Vec3 x = s.part[t] + rel * (hit * .6f * care) - F * (type == 2 ? .12f : .08f); float al; V2 c = aimAt(f, x, type, al); if (c.len() > 2.1f) continue; float far = type == 2 ? 1.02f * L : .97f * L, ideal = type == 2 ? .85f * L : .78f * L;
      float fit = al > far ? std::exp(-(al - far) * 5) : al < .35f * L ? .15f : 1 - .25f * std::min(1.f, std::abs(al - ideal) / (.5f * L)); float bite = 1 - cov[t] * (type == 2 ? .70f : .93f); float base = worth * bite * fit * (type == 2 ? .5f + y.thrust : 1.5f - y.thrust);
      auto offer = [&](V2 dir, bool clear) { float q = base * (clear || rnd() > care ? 1 : .10f) * std::exp((rnd() - .5f) * 3.2f * (1.1f - care)); if (q > best.score) { best.type = type; best.where = t; best.dir = dir; best.centre = c; best.score = q; best.along = al; best.clear = clear; } };
      if (type == 2) { Vec3 H, d; handAt(f, c, 2, .16f, H, d); bool ok = !meets(s, H, s.part[t]); offer(V2(-.7f, -.7f), ok); continue; }
      for (V2 q : LINES) { V2 dir = q.norm(); if (leg && dir.y > .3f) continue; if (s.down && dir.y > -.3f) continue; bool ok = true; for (float k = -1.3f; k < .05f && ok; k += .26f) { Vec3 H, d; V2 p = c * (k < -.5f ? .8f : 1) + dir * k; handAt(f, p, 1, .36f + .17f * sstep(-1.3f, .1f, k), H, d); ok = !meets(s, H, H + d * std::min(al + .05f, L)); }
        if (ok) for (auto &m : men) if (m->id != f.id && m->side == f.side && !m->dead && (m->body->centre - f.body->centre).Length() < 1.9f) for (float k = -1.3f; k < 1.f && ok; k += .3f) { Vec3 H, d; handAt(f, c + dir * k, 1, .5f, H, d); Vec3 g = m->body->centre - H; float a = clampf(g.Dot(d), 0, L); ok = (g - d * a).Length() > .30f; } // a friend stands in the way of that one
        offer(dir, ok); } } }
  if (y.board > 0 && s.boardW > 0 && !spear) { // the shield itself: hack its top edge, split it, drag it down
    float al; Vec3 x = s.board + s.boardU * (s.boardH * .30f); V2 c = aimAt(f, x, 1, al); float fit = al > L ? std::exp(-(al - L) * 5) : al < .35f * L ? .15f : 1; for (V2 q : {V2(-.35f, -1), V2(.35f, -1), V2(-.8f, -.6f), V2(.8f, -.6f)}) { float v = 6.5f * y.board * fit * std::exp((rnd() - .5f) * 1.6f * (1.1f - care)); if (v > best.score) { best.type = 1; best.where = T_FOREL; best.dir = q.norm(); best.centre = c; best.score = v; best.along = al; best.clear = 1; } } }
  return best; }

// ------------------------------------------------------------------ the shield goes where the blow will come
void World::parry(Fighter &f, const Bot::Seen &s) {
  Bot &b = f.bot; Vec3 U(0, 1, 0), F = fwd(f.yaw), R = rgt(f.yaw), P; const Model &m = *f.body->model; Mat44 cm = f.body->pose().m[CHEST]; Vec3 C = (cm * m.bones[UARM_L].head + cm * m.bones[UARM_R].head) * .5f, Q = C + F * .42f;
  if (s.type == 2) { Vec3 d = (s.tip - s.grip).Normalized(); float go = std::max(.05f, -d.Dot(F)), l = (Q - s.tip).Dot(-F) / go; Vec3 X = s.tip + d * clampf(l, -.8f, 1.5f), Y = Q + rgt(s.yaw) * (s.blade.x * .25f) + U * (clampf(s.eyes, -.9f, .5f) * .7f - .12f); float sure = s.phase == 2 ? 1 : sstep(.05f, .17f, s.s); P = lerp(Y, X, sure); } // where he looks, until the point is level; then straight down his blade
  else { float e = clampf(s.eyes, -.9f, .6f); V2 from = s.phase == 2 ? s.blade * .5f : s.blade; float l = from.len(); if (l > .8f) from = from * (.8f / l); P = Q + U * (e < -.38f ? -.85f : e * .8f) + (rgt(s.yaw) * from.x + U * from.y) * .30f; } // from the side the blade is cocked, at the height the eyes give away
  // no further from where it hangs than it must go: a big board already covers most of a man
  float W = .1f, H = .1f, big = 0; if (f.shield) { const Json &j = f.shield->model->meta; W = std::max(.02f, j["w"].f(.6f) * .5f - .16f); H = std::max(.02f, j["h"].f(.8f) * .5f - .16f); big = j["h"].f(.8f) > .9f ? .10f : 0; }
  float x = (P - C).Dot(R), y = P.GetY() - C.GetY() + .16f + big; float cx = .03f, cy = .06f; x = clampf(cx, x - W, x + W); y = clampf(cy, y - H, y + H);
  f.in.guard = true; f.in.guardAt = V2(clampf(std::asin(clampf(x / .42f, -1, 1)) / .7f + b.slip.x, -1.2f, 1.2f), clampf(std::asin(clampf(y / .42f, -1, 1)) / .62f + b.slip.y, -1.2f, 1.f)); }

// ------------------------------------------------------------------ people who have done this together (13.2)
void World::practise(int man, int partner, int cue, int answer, float amount) { auto &hs = men[man]->habits; for (auto &h : hs) if (h.partner == partner && h.cue == cue && h.answer == answer) { h.practice += (1 - h.practice) * amount; return; } Habit h; h.partner = partner; h.cue = cue; h.answer = answer; h.practice = amount; hs.push_back(h); }

// Which man a body is turned to and close enough to fight. All anyone can tell about whom a friend means to hit, whether a bot or a player moves him.
int World::facing(const Fighter &p) const { int x = -1; float best = 1e9f; Vec3 look = fwd(p.yaw); for (auto &m : men) if (m->side != p.side && !m->dead) { Vec3 d = m->body->centre - p.body->centre; d.SetY(0); float l = d.Length(), c = d.Dot(look) / std::max(.1f, l); if (l > 3 || c < .5f) continue; float s = l + (1 - c) * 3; if (s < best) best = s, x = m->id; } return x; }

// Is a partner giving a sign I know, and can I see it? Everybody sees a friend draw back; only who has practised with him knows what comes next, and is moving before it lands.
bool World::together(Fighter &f, int &foe, int &answer) {
  Bot &b = f.bot; Vec3 me = f.body->centre, look = fwd(f.yaw);
  auto sign = [&](const Fighter &p, int cue, int &x) { x = facing(p); if (cue == CUE_BUSY) { if (x < 0 || x == b.target) return false; Vec3 d = me - men[x]->body->centre; d.SetY(0); float l = d.Length(); return l < 2.4f && d.Dot(fwd(men[x]->yaw)) < .6f * l; }
    if (cue == CUE_DRAW) return x >= 0 && (p.sw.phase == 1 || p.sw.phase == 2); if (cue == CUE_SHOVE) return x >= 0 && (p.bashT < .35f || p.kickT < .35f); if (cue == CUE_HOLD) { if (!p.hold.b) return false; Obj &g = *objs[p.hold.b->GetUserData() >> 8]; x = g.fighter >= 0 ? g.fighter : g.owner; return x >= 0; }
    for (auto &m : men) if (m->side != p.side && !m->dead && (m->sw.phase == 1 || m->sw.phase == 2)) { Vec3 d = p.body->centre - m->body->centre; float l = d.Length(); if (l < 2.1f && d.Dot(fwd(m->yaw)) > .8f * l) { x = m->id; return true; } } return false; };
  bool go = false; for (auto &h : f.habits) { if (h.partner < 0 || h.partner >= (int)men.size()) continue; const Fighter &p = *men[h.partner]; if (p.dead || p.down || p.side != f.side) { h.on = false; continue; } Vec3 d = p.body->centre - me; float l = d.Length(); int x = -1; bool now = l < 6 && sign(p, h.cue, x); bool sees = !b.cuesHidden && l < 4.5f && d.Dot(look) > -.35f * l;
    if (!now) { h.on = false; h.at = -9; continue; } if (!h.on) { h.on = true; if (!sees) { ++h.unseen; h.at = -9; continue; } h.at = (b.rng() % 1000) / 1000.f < h.practice ? time + .07f + .24f * (1 - h.practice) : -9; } // the better they know each other, the more often he takes it up, and the sooner
    if (h.at > 0 && time >= h.at && x >= 0 && !men[x]->dead && (men[x]->body->centre - me).Length() < 2.5f) { h.at = -9; if (h.cue == CUE_BUSY) h.on = false; /* he may be busy a good while: look again */ if (f.sw.phase == 1 || f.sw.phase == 2) continue; /* already at it */ ++h.tried; foe = x; answer = h.answer; b.with = h.partner; b.withT = time; go = true; } }
  return go; }

// ------------------------------------------------------------------ deciding
enum { PLAY_NONE, PLAY_STRIKE, PLAY_FEINT, PLAY_KICK, PLAY_BASH, PLAY_GRAB, PLAY_STOMP, PLAY_TACKLE };
void World::think(Fighter &f) {
  Bot &b = f.bot; if (!b.on) return;
#ifdef LAMP_TESTS
  if (b.brain == 1) { thinkOld(f); return; }
#endif
  Intent &in = f.in; in.attack = 0; in.kick = in.bash = in.guard = in.sprint = in.pull = in.grab = in.trip = in.stomp = in.howl = in.rattle = in.aim = in.hurl = in.marked = false; in.haul = V2(); in.move = V2(); if (f.dead) return; auto rnd = [&]() { return (b.rng() % 10000) / 10000.f; };
  if (b.led && (b.target < 0 || men[b.target]->dead)) { b.seen = 0; return; }
  if (b.target < 0 || men[b.target]->dead) { float bd = 1e9; b.target = -1; for (auto &m : men) if (m->side != f.side && !m->dead) { float d = (m->body->centre - f.body->centre).Length() + (m->down ? .8f : 0); if (d < bd) { bd = d; b.target = m->id; } } b.seen = 0; }
  if (b.target < 0) return; int foe = -1, answer = 0; bool joined = !f.habits.empty() && !b.passive && !f.down && together(f, foe, answer);
  if (joined && foe != b.target) { const Bot::Seen &q = b.mem[(b.seen - 1 + Bot::MEM) % Bot::MEM]; if (!b.led && !(b.seen > 0 && (q.phase == 1 || q.phase == 2) && (q.at - f.body->centre).Length() < 1.9f)) { b.was = b.target; b.target = foe; b.seen = 0; b.wait = std::max(b.wait, .30f - .17f * b.skill); } else joined = false; } // turn on his man, unless mine is at my throat; it takes a moment to see what he is doing
  if (!joined && b.was >= 0 && time - b.withT > .9f && !b.led) { const Fighter &o = *men[b.was]; Vec3 d = f.body->centre - o.body->centre; float l = d.Length(); if (!o.dead && !o.down && l < 2.4f && d.Dot(fwd(o.yaw)) > .7f * l) { b.target = b.was; b.seen = 0; b.wait = std::max(b.wait, .30f - .17f * b.skill); } b.was = -1; } // the thrust is in: back to my own man, if he is coming
  Fighter &t = *men[b.target]; see(f, t); const float skill = b.skill, sl = 1 - skill, disc = sstep(.25f, .75f, skill); Style own_; const Style &y = styleOf(f, own_); const Way *mine = wayNow(f);
  int lag = std::min((int)((.30f - .17f * skill) * 120), std::min(b.seen, (int)Bot::MEM) - 1); const Bot::Seen &s = b.mem[(b.seen - 1 - lag) % Bot::MEM];
  Vec3 me = f.body->body[PELVIS] ? Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()) : f.body->centre, his = s.at + s.vel * (lag * DT * .8f * skill); V2 d(his.GetX() - me.GetX(), his.GetZ() - me.GetZ()); float dist = d.len(); V2 F = d.norm(), R(-F.y, F.x); in.yaw = std::atan2(d.x, d.y);
  b.wait -= DT; b.guardT -= DT; b.next -= DT; b.go -= DT; b.playT -= DT; b.stepT -= DT; b.thinkT -= DT; if (!f.sw.phase) in.centre = V2(); else if (b.masks) in.centre = V2(); /* trained eyes stay on the chest and give nothing away */
  if (b.passive) return; if (f.changing >= 0) { in.move = dist < 3 ? F * -1.f : V2(); return; }
  if (!f.down && farOf(f, true)) { const bool in_hand = farOf(f, false) != 0; const int u = farOf(f, true); if (dist > (in_hand ? 4.2f : 6.5f) && dist < (u == USE_JAVELIN ? 13.f : 40.f) && clearShot(f, t.body->centre + Vec3(0, .16f, 0)) && shootAt(f, t.id, lightAt ? lightAt(t.body->centre) : 1.f)) return; } // out of reach of his blade, but not of mine
  if (shooter(f) || (!f.weapon && !worn(f).empty())) { if (change(f.id, 2)) { in.move = F * -1.f; return; } } // too close for that: the blade
  if (!f.weapon) { if (int o = loose(f, 5.f, 1); o >= 0 && f.taking < 0) { Vec3 d = objs[o]->centre - f.body->centre; V2 v(d.GetX(), d.GetZ()); in.guard = f.shield != nullptr; if (v.len() < 1.05f) { take(f.id, o); in.move = V2(); } else { in.move = v.norm(); in.sprint = true; } return; } /* empty hands look for something to put in them */ if (!f.down && dist < 1.25f && !f.slung) { in.guard = f.shield != nullptr; in.move = F * clampf((dist - .72f) * 4, -1, 1); if (f.hiltT > .6f && dist < 1.f && rnd() < .06f * b.aggression) in.attack = 1; return; } /* cornered: fists */ in.move = F * -1.f; in.guard = f.shield != nullptr; return; } if (f.down) { b.go = 0; b.play = 0; if (!f.lame && f.outT <= 0 && !t.down && dist < 1.1f && rnd() < .004f + .02f * skill) in.kick = true; return; }
  { const float *cv = cover(*t.body); const float L = f.weapon->tip; const bool shaft = f.weapon->base > .3f && L < 1.6f; in.manner = f.shield || f.weapon->use != USE_HAND ? 0 : shaft ? 1 : L < 1 && !y.grab && skill > .5f && cv[T_CHEST] > .6f && dist < 3 && !s.down ? (f.id & 1 ? 2 : 1) : 0; } /* two hands on a long axe; and a man left with only a sword, against one in mail, takes it by the blade */
  const float L = f.weapon->tip, hisL = s.armed ? (s.tip - s.grip).Length() : 0; const float reachT = .74f + L * .92f, reachC = .64f + L * .80f, reach0 = L > 1 ? reachT : reachC + (reachT - reachC) * clampf(y.thrust, 0, 1), reach = mine ? reach0 + (clampf(mine->far, reach0 - .35f, reach0 + .15f) - reach0) * mine->n / (mine->n + 6) : reach0, hisReach = s.armed ? .80f + hisL * .92f : .6f;
  bool faces = fwd(s.yaw).Dot(Vec3(-F.x, 0, -F.y)) > .4f, wind = s.phase == 1 || s.phase == 4, longer = s.armed && !s.down && faces && disc > .25f && f.weapon->use == USE_HAND && L > hisL + .015f, threat = s.armed && !s.down && faces && (wind || s.phase == 2) && dist < hisReach + (longer ? .06f : .35f), felt = time - b.felt > .05f + .14f * sl && time - b.felt < .40f; bool open = s.down || s.reel || (s.phase == 3 && s.s < .2f) || (felt && !wind); bool spent = f.breath < .25f || f.balance < .4f;
  const float shy = clampf(2 - 2 * y.press, 0, 1); /* some come on whatever is swung at them */ const float awe = b.target == f.aweOf && !s.down ? f.awe : f.awe * .4f; /* what this one has just been seen to do (8.5) */ const float heart = b.aggression * (1 - .55f * f.fear) * (1 - .6f * awe); b.rushT -= DT; b.noiseT -= DT; b.handT -= DT; b.quiet = s.phase || s.guard || s.vel.Length() > .8f ? 0 : b.quiet + DT; const bool meek = b.quiet > 2.f && !s.down; // he only stands there: anyone grows bold
 
  bool ready = !f.sw.phase || (f.sw.phase == 3 && f.sw.t > .11f && rnd() < .3f + .7f * skill);

  // ---- his blow: seen, read, and answered once
  if (!threat) b.plan = 0; else if (!b.plan) { b.plan = 1; b.read = time > f.blindT && rnd() < .12f + .92f * skill; float e = .10f + 1.0f * sl; b.slip = V2((rnd() - .5f) * e, (rnd() - .5f) * e); b.held = V2(rnd() * 2 - 1, rnd() * 2 - 1); b.back = !(hisL > L + .25f && dist < .40f + hisL * .75f) && rnd() < (f.shield ? y.step : .45f + .55f * y.step) * disc * 1.4f && dist > hisReach - (f.shield ? .42f : .60f); b.guardT = b.read ? .30f : .25f; b.wait = std::max(b.wait, .35f * sl);
    if (f.sw.phase == 1 && f.sw.t < .15f && rnd() < .7f * disc) { in.pull = true; b.go = 0; } }
  if (y.guard && f.shield) { if (threat || b.guardT > 0) { if (b.read) parry(f, s); else { in.guard = true; in.guardAt = b.held; } } else if (rnd() < 1 && disc > .5f && dist < hisReach + 1.2f) { in.guard = true; in.guardAt = V2(-.05f, L > 1 ? .1f : .28f); } } // trained men carry the shield up
  else if (threat && b.read && y.guard) { bool low = s.type == 1 && s.eyes < -.38f; float side = s.type == 2 ? -.5f : clampf(s.blade.x * -1.2f, -.9f, .9f); in.guard = true; in.guardAt = V2(side * 1.4f + b.slip.x * .5f, low ? -1.9f : s.type == 2 ? .5f : 1.35f); } // no shield: the blade itself, set upright (or hanging) across the way he comes

  bool charge = !threat && !s.down && s.armed && faces && s.vel.GetX() * -F.x + s.vel.GetZ() * -F.y > 2.9f && dist < 4.2f; // he comes at a run: cover up at once, and let him find the point
  if (charge && y.guard) { in.guard = true; in.guardAt = f.shield ? V2(-.02f + b.slip.x * .4f, .12f + b.slip.y * .4f) : V2(-.5f, 1.1f); }

  // ---- where to stand
  if (rnd() < (b.press ? .006f : .024f * y.press + .04f * y.press * heart)) b.press = !b.press; if (spent) b.press = false; if (s.down || s.reel) b.press = true; if (rnd() < .004f) b.circle = rnd() < .5f ? -1 : 1;
  float loose = (b.press ? reachC - .12f : reachC + .45f) + (y.gap - .12f) * .8f, wise = hisReach + y.gap; float want = loose + (wise - loose) * disc; if (b.go > 0) want = b.play == PLAY_KICK ? .94f : b.play == PLAY_BASH ? .90f : reach - .10f; if (open && !spent) want = reach - .08f;
  const bool outreached = hisL > L + .25f && !s.down, inside = outreached && dist < .40f + hisL * .75f; // against a long weapon: past the point there is little he can do, so go in behind his thrust and stay in
  if (outreached && disc > .3f && !spent) { if (inside) { want = reach - .22f; b.next = std::min(b.next, .12f); } else if (open && b.go <= 0) { b.go = .8f; b.play = PLAY_STRIKE; b.playT = .8f; } }
  // the other way about: mine is the longer. Keep him at the end of it, let him have it as he steps in, and give ground when he is past the head
  const bool past = longer && dist < hisReach - .12f && f.hold.b == nullptr; const float closing = (t.vel.GetX() - f.vel.GetX()) * -F.x + (t.vel.GetZ() - f.vel.GetZ()) * -F.y;
  if (longer && !open && b.go <= 0) want = std::max(want, std::max(reach + .04f, hisReach + .22f)); if (longer && !open && ready && !spent && closing > .7f && dist > hisReach - .05f && dist < reach + .12f + closing * .28f && b.play != PLAY_STRIKE && rnd() < (.05f + .22f * skill) * disc) { b.go = .5f; b.play = PLAY_STRIKE; b.playT = .5f; b.wait = 0; }
  if (s.down) { Vec3 x = s.part[T_CHEST]; V2 e(x.GetX() - me.GetX(), x.GetZ() - me.GetZ()); dist = e.len(); F = e.norm(); in.yaw = std::atan2(e.x, e.y); want = .30f + L * .45f; in.crouch = dist < want + .35f && disc > .3f; } else in.crouch = false;
  if (awe > .25f && !open) { b.press = false; if (b.go > 0 && f.sw.phase == 0 && !b.back && rnd() < awe * .05f) { b.go = 0; b.next = std::max(b.next, .5f); } if (b.target == f.aweOf) { want = std::max(want, hisReach + .10f + .5f * awe); if (awe > .55f) { want = std::max(want, hisReach + .4f + 2.6f * (awe - .55f)); b.go = 0; } } } /* first they falter, then they give ground */
  if (mine && mine->blows > 5 && !b.height) b.height = (time - b.shownT < .9f && mine->after > 2 ? rnd() < std::max(mine->knee, mine->low) : rnd() < mine->low) ? 1 : 2; /* where the next one is meant to go: where he was used to sending it */ if (b.height == 1 && !s.down) want -= .16f;
  if (mine) { // what he always did, he does: round the same way after a bind, and in (or back) when a friend goes down
    if (time - b.felt < .7f || time - b.boundT < .7f) { if (mine->turns > 2 && std::abs(mine->turn) > .3f) { b.circle = mine->turn > 0 ? 1.f : -1.f; if (dist < reach + 1) in.move = in.move + R * (b.circle * 1.3f * std::abs(mine->turn)); } }
    if (mine->falls > 1) for (auto &m : men) if (m->id != f.id && m->side == f.side && m->down && m->downT < .05f && b.over != m->id && flatTo(m->body->centre, f.body->centre) < 7) { b.over = m->id; b.overT = rnd() < mine->ahead ? time : -9; }
    if (b.over >= 0 && time - b.overT < 1.8f) { V2 g(men[b.over]->body->centre.GetX() - me.GetX(), men[b.over]->body->centre.GetZ() - me.GetZ()); if (g.len() > 1.2f) { in.move = g.norm(); in.sprint = g.len() > 2.5f && !threat; if (!threat && dist > reach) return; } } }
  const V2 round_ = mine ? in.move : V2(); float push = clampf((dist - want) * 3.f, -1, 1); in.move = F * push + R * (b.circle * y.circle * (.3f + skill) * (dist < reach + 1.2f && !s.down ? 1 : 0)) + round_; if (dist > hisReach + 2.5f) in.sprint = b.aggression > .4f;
  if (outreached && b.go > 0 && dist > reach && !threat) in.sprint = true; if (threat && b.read && !inside) in.move = in.move + F * (b.back ? -2.f : -.5f * disc * shy); if (disc > .5f && f.sw.phase == 3 && !open && !inside && dist < hisReach) in.move = in.move + F * -1.2f; // out again, before he answers
  if (past && f.sw.phase != 2) in.move = in.move + F * -1.6f;
  if (threat && !b.back && b.go > 0 && f.sw.phase != 2 && b.read && shy > .3f) b.go = 0;

  // ---- in at a run, and when one goes the others see it and go too
  if (y.rush > 0 && !s.down && awe < .3f) { bool others = false; for (auto &m : men) if (m->id != f.id && m->side == f.side && !m->dead && m->bot.target == b.target && (m->body->centre - f.body->centre).Length() < 5 && m->vel.GetX() * F.x + m->vel.GetZ() * F.y > 2.5f && rnd() < .10f * skill) others = true;
    if ((b.rushT <= 0 || others) && !spent && f.breath > .55f && dist < 6 && !threat) { b.rushT = (2.5f + 3 * rnd()) / y.rush; b.go = 1.3f; b.play = PLAY_STRIKE; b.playT = 1.3f; b.press = true; } if (b.go > 0 && dist > reach + .25f) { in.sprint = true; in.move = F; } }
  if (b.noiseT <= 0 && !f.sw.phase && !threat && dist > hisReach && dist < 9) { if (y.howl > 0 && f.breath > .5f) { in.howl = true; b.noiseT = (3.6f + 3 * rnd()) / y.howl; b.rushT = std::min(b.rushT, .7f); } else if (y.rattle > 0 && L > 1) { in.rattle = true; b.noiseT = (.95f + .8f * rnd()) / y.rattle; } }

  if (time - f.heldT < .08f && f.heldHow >= 4 && f.buttT > .8f && rnd() < (f.heldHow == 6 ? .035f : .012f) * (.4f + skill)) in.bash = true; // teeth, or the brow
  if (y.tackle > 0 && !s.down && !threat && f.breath > .5f && f.lungeT > 6 && dist > 1.7f && dist < 4.2f && awe < .3f) { if (b.rushT <= 0 || rnd() < .004f * y.tackle) f.lungeT = 1.6f + 0 * rnd(), b.handT = -.01f, b.play = PLAY_TACKLE, b.playT = 1.4f; }
  if (b.play == PLAY_TACKLE) { if (b.playT <= 0 || s.down || f.lungeT < 1) b.play = PLAY_NONE; else { in.sprint = in.grab = true; in.guard = false; in.move = F; return; } }
  if (y.leap > 0 && in.sprint && !s.down && f.breath > .5f && dist > reach + .5f && dist < reach + 1.4f && f.vel.Length() > 3 && f.leapT > 5 && rnd() < .05f * y.leap) { in.leap = true; b.go = .8f; b.play = PLAY_STRIKE; b.playT = .8f; }
  // ---- hands: hold him, drag him, take his leg, and use the other hand meanwhile
  if (y.grab > 0 && !f.shield && f.func[HAND_L] > .4f && !s.down) { bool have = f.hold.b != nullptr; if (!have && b.handT < -2.f / y.grab && dist < (open ? 1.7f : 1.15f) && !threat && f.breath > .3f && rnd() < (open ? .15f : .02f) * y.grab) { b.handT = 1.5f; b.play = PLAY_GRAB; b.playT = 1.5f; }
    if (b.handT > 0 || have) { if (have && f.hold.t > 1.6f && f.hold.kind != 6) b.handT = -.01f; else { in.grab = true; Vec3 x = s.boardW > 0 ? s.board + s.boardU.Cross(s.boardN) * (s.boardW * .45f) * (s.boardU.Cross(s.boardN).Dot(Vec3(-R.x, 0, -R.y)) > 0 ? 1.f : -1.f) : (wind || s.phase == 2) ? s.part[T_FORER] : s.part[T_CHEST] + Vec3(0, .12f, 0); Vec3 S = f.body->pose().m[CHEST] * f.body->model->bones[UARM_L].head; in.grabAt = realP((x - S).NormalizedOr(fwd(f.yaw)), f.yaw); want = .80f; in.move = F * clampf((dist - want) * 4, -1, 1); in.sprint = dist > 1.2f; if (f.neck >= 0 && time - f.neckT < .6f) b.handT = std::max(b.handT, .3f); if (have && (f.hold.kind == 6 || ((f.hold.kind == 4 || f.hold.kind == 5) && behindHim(f, t)))) { in.haul = V2(0, -1); in.move = F * clampf((dist - .5f) * 4, -.3f, 1); b.wait = .1f; return; } if (have && dist < .9f && f.buttT > 1.1f && rnd() < .010f * y.grab) in.bash = true; if (have) { in.haul = f.hold.kind == 1 && y.grab > 1.5f ? V2(1, -.15f) : V2(.55f, -.85f); in.move = F * -.6f; b.wait = std::min(b.wait, 0.f); if (y.trip > 0 && f.hold.t > .22f && f.kickT > .95f && !f.sw.phase && rnd() < .08f * y.trip) in.trip = true; else if (!f.sw.phase && f.hold.t > .15f) b.play = PLAY_STRIKE, b.playT = .3f, b.go = .3f; } } } }
  if (s.down && y.stomp > 0 && b.play != PLAY_STOMP && b.wait <= 0 && ready && f.kickT > .9f && rnd() < .02f * y.stomp * (.3f + skill)) { b.play = PLAY_STOMP; b.playT = 1.f; }
  if (b.play == PLAY_STOMP) { if (!s.down || b.playT <= 0) b.play = PLAY_NONE; else { Vec3 x = s.part[skill > .4f ? T_FACE : T_CHEST]; V2 e(x.GetX() - me.GetX(), x.GetZ() - me.GetZ()); float l = e.len(); e = e.norm(); in.yaw = std::atan2(e.x, e.y); in.move = e * clampf((l - .42f) * 5, -1, 1); in.crouch = false; if (std::abs(l - .42f) < .11f && f.kickT > .9f && !f.sw.phase) { in.stomp = true; b.play = PLAY_NONE; b.wait = .3f; } return; } }

  if (charge) { in.sprint = false; in.move = F * -.5f + R * (b.circle * .9f * disc); if (dist < reach + 1.1f && rnd() < .10f * skill * skill && b.play != PLAY_STRIKE) { b.go = .5f; b.play = PLAY_STRIKE; b.playT = .5f; } }

  if (joined && !f.sw.phase && f.breath > .2f) { if (answer == ANS_SEIZE && !f.shield) { b.handT = 1.2f; b.play = PLAY_GRAB; b.playT = 1.2f; } else { b.play = PLAY_STRIKE; b.playT = .8f; } b.go = .8f; b.wait = std::min(b.wait, .02f); }
  const bool pairing = time - b.withT < .8f && b.go > 0;
  if (!b.cuesHidden && !s.down) for (auto &h : f.habits) { if (h.practice < .3f || h.partner < 0 || h.partner >= (int)men.size()) continue; const Fighter &p = *men[h.partner]; if (p.dead || p.down || facing(p) != b.target) continue; // two on one man: each knows to leave the other room and take the far side of him
    V2 m(p.body->centre.GetX() - his.GetX(), p.body->centre.GetZ() - his.GetZ()); float l = m.len(); if (l > 3.2f || l < .1f) break; m = m * (1 / l); V2 u = F * -1.f; float c = u.x * m.x + u.y * m.y, turn = u.x * m.y - u.y * m.x; /* between us, seen from him */ if (c > -.55f) { V2 side = (turn > 0 ? V2(u.y, -u.x) : V2(-u.y, u.x)); in.move = in.move + side * (1.1f * h.practice * (threat ? .4f : 1)); } break; }

  if (ready && !s.down && L < 1 && dist < .72f && b.wait <= 0 && f.hiltT > .6f && f.breath > .2f && rnd() < .03f + .08f * skill) { in.attack = 1; b.wait = .25f; return; } // no room for the blade

  // ---- a feint in the air: did he fall for it?
  if (b.play == PLAY_FEINT && f.sw.phase == 1) { bool fell = (s.board - b.boardWas).Length() > .13f; if (fell || f.sw.t > .17f) { in.pull = true; b.play = PLAY_STRIKE; b.playT = .5f; b.wait = 0; } return; }

  // ---- his opening, or mine to make
  if (!ready || b.wait > 0 || f.breath < .15f || (threat && !open && !pairing && disc > .4f)) return;
  if (disc < .5f) { // the untrained: near enough, and he swings
    float eager = heart * (open || meek ? 9.f : 2.6f) * (.45f + .8f * skill) * (spent ? .3f : 1) * y.tempo; if (!(dist < reach + .18f) || (!pairing && rnd() > eager * DT)) return; }
  else if (!open && b.play == PLAY_NONE) { // the trained: wait for a mistake, and now and then ask for one
    if (b.go <= 0) { if (b.next > 0 || spent || f.breath < .5f) return; b.next = (.5f + 1.4f * rnd()) * (1 + 1.6f * awe) / (y.tempo * (.4f + heart)); if (awe > .3f && rnd() < awe * .8f) return; b.go = 1.f; float q = rnd() * (1 + y.feint + y.kick + y.bash); b.play = q < 1 ? PLAY_STRIKE : q < 1 + y.feint ? PLAY_FEINT : q < 1 + y.feint + y.kick ? PLAY_KICK : PLAY_BASH; b.playT = 1.2f; } else return; }
  if (b.playT <= 0 && b.play) { b.play = 0; if (!open) return; }
  if (open && disc >= .5f) b.play = PLAY_STRIKE, b.playT = .3f;
  if (b.play == PLAY_KICK) { if (dist > 1.02f) return; in.kick = true; b.play = PLAY_NONE; b.wait = .22f; b.go = .8f; return; }
  if (b.play == PLAY_BASH) { if (!f.shield && (y.bash < .3f || f.hold.b)) { b.play = PLAY_KICK; return; } if (dist > 1.10f) return; in.bash = true; b.play = PLAY_NONE; b.wait = .22f; b.go = .8f; return; }
  if (disc < .5f && f.breath > .4f && !s.down && rnd() < .25f * (y.kick + y.bash)) { if (rnd() * (y.kick + y.bash) < y.bash * 1.1f && (f.shield || y.bash > .3f)) in.bash = true; else in.kick = true; b.wait = .45f; return; }
  if (b.thinkT > 0) return; b.thinkT = disc > .5f ? .035f : 0; Stroke q = choose(f, s, std::min(1.f, .15f + .85f * skill + (meek ? .3f : 0)), true); if (q.where < 0) return; float far = q.type == 2 ? 1.05f * L : 1.0f * L; if (disc >= .5f && q.along > far + (charge ? .7f : 0)) return; if (pairing && !open && q.clear < .5f) return; if (disc >= .5f && !open && q.clear < .5f && b.playT > .3f) return; // nothing to hit yet: keep looking while closing
  if (mine && b.play == PLAY_STRIKE && !s.down && L < 1.6f && time - b.shownT > 1 && rnd() < mine->sham / std::max(1.f, mine->sham + mine->n)) b.play = PLAY_FEINT; /* as often as he did it */ b.height = 0;
  in.attack = q.type; in.dir = q.dir; float er = .02f + sl * (meek ? .25f : .50f); in.centre = q.centre + V2((rnd() - .5f) * er, (rnd() - .5f) * er); in.power = (.75f + .4f * rnd()) * (.66f + .36f * skill) * y.power; in.edgeErr = (rnd() - .5f) * 2 * sl * 1.55f; b.st = q; b.masks = rnd() < skill * .9f; b.boardWas = s.board;
  for (auto &m : men) if (m->id != f.id && m->side == f.side && !m->dead && (m->sw.phase == 1 || m->sw.phase == 2) && facing(*m) == b.target && (m->body->centre - f.body->centre).Length() < 2.6f && !b.cuesHidden) practise(f.id, m->id, CUE_DRAW, ANS_STRIKE, .015f); // it happened to come together: that is how it starts
  if (b.play == PLAY_FEINT) { if (mine && mine->after > 2 && mine->knee > .4f && rnd() < mine->knee) { in.attack = 1; in.dir = V2(-.25f, -1).norm(); in.centre = V2(in.centre.x, .35f); } b.shownT = time; b.wait = 0; return; } /* the high opening he used to offer, and then the knee */ b.play = PLAY_NONE; b.wait = meek || (disc > .5f && rnd() < y.combo) ? 0 : disc > .5f ? .25f : .30f + .5f * sl * rnd(); b.next = std::max(b.next, .35f);
}
