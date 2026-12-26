// How somebody fights, seen from outside, and kept: "Remember habits that distinguish one player from another ... Keep separate observations for
// different weapons, injuries, and company. When the game takes that person over, let those habits guide the same decisions any fighter makes" (11.1).
// Nothing here makes anybody better. It only says what he tends to do. Part of world.cpp.
static int kindOfArm(const Fighter &f) { if (!f.weapon) return 0; const float L = f.weapon->tip, h = f.weapon->base; return L > 1 ? 2 : h > .3f ? 3 : L > .6f ? 1 : 0; } // short blade, long blade, spear, axe or club
static Vec3 standsAt(const Fighter &f) { return f.body->body[PELVIS] ? Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()) : f.body->centre; }
static float flatTo(Vec3 a, Vec3 b) { a -= b; a.SetY(0); return a.Length(); }
int World::wayKey(const Fighter &f) const { bool hurt = f.blood < .8f || f.pain > .45f, near_ = false; for (int i : {UARM_R, FARM_R, THIGH_L, THIGH_R, SHIN_L, SHIN_R}) hurt |= f.func[i] < .75f; for (auto &m : men) near_ |= m->id != f.id && m->side == f.side && !m->dead && !m->down && flatTo(standsAt(*m), standsAt(f)) < 3; return kindOfArm(f) * 4 + hurt * 2 + near_; }
static void ease(float &mean, float x, float n) { mean += (x - mean) / std::min(n, 60.f); } // what he did lately counts for more than what he did once

void World::notice(Fighter &f, size_t from) {
  Noticing &q = seen_; if (q.man != f.id) { q = Noticing(); q.man = f.id; } if (f.dead) return; const Vec3 me = standsAt(f); const int ph = f.sw.phase; int foe = -1; float bd = 4.5f; for (auto &m : men) if (m->side != f.side && !m->dead) { float d = flatTo(standsAt(*m), me) + (m->down ? 1 : 0); if (d < bd) { bd = d; foe = m->id; } }
  auto way = [&]() -> Way & { int k = wayKey(f); for (auto &w : f.noted) if (w.key == k) return w; Way w; w.key = k; f.noted.push_back(w); return f.noted.back(); };
  const bool was = q.phase == 1 || q.phase == 4, is = ph == 1 || ph == 4;
  if (foe >= 0 && f.weapon && f.weapon->use == USE_HAND && !men[foe]->down) { const float d = flatTo(standsAt(*men[foe]), me);
    if (is && !was) { Way &w = way(); ++w.n; ease(w.far, d, w.n); q.t0 = time; }
    if (is) { q.high = f.sw.centre.y; q.over = f.sw.dir.y; }
    if (was && ph == 0 && f.in.pull && !f.down) { Way &w = way(); ++w.sham; w.n = std::max(0.f, w.n - 1); q.sham = time; q.shamHigh = q.high > .05f || q.over < -.6f; } // shown, and taken back
    if (ph == 2 && q.phase != 2) { Way &w = way(); ++w.blows; ease(w.thrust, f.sw.type == 2, w.blows); ease(w.low, f.sw.centre.y < -.34f, w.blows); if (time - q.sham < .9f) { ++w.after; ease(w.knee, q.shamHigh && f.sw.centre.y < -.30f, w.after); q.sham = -9; } }
    if (f.kickT < q.kickT && f.kickT < .1f) ++way().kick; if (f.bashT < q.bashT && f.bashT < .1f) ++way().bash; }
  q.phase = ph; q.kickT = f.kickT; q.bashT = f.bashT;
  // boards and blades have met: which way does he go round?
  if (q.bind < -8 && foe >= 0) for (size_t i = from; i < events.size(); ++i) { const Event &e = events[i]; if ((e.type == EV_SHIELD || e.type == EV_CLASH) && ((e.a == f.id && e.b >= 0) || (e.b == f.id && e.a >= 0))) { const int o = e.a == f.id ? e.b : e.a; if (o >= (int)men.size() || men[o]->side == f.side) continue; q.bind = time; q.at = me; q.line = (standsAt(*men[o]) - me); q.line.SetY(0); q.line = q.line.NormalizedOr(fwd(f.yaw)); break; } }
  if (q.bind > -8 && time - q.bind > .6f) { const float side = (me - q.at).Dot(Vec3(-q.line.GetZ(), 0, q.line.GetX())); if (std::abs(side) > .15f) { Way &w = way(); ++w.turns; ease(w.turn, side > 0 ? 1.f : -1.f, w.turns); } q.bind = -9; }
  // a friend goes down
  for (auto &m : men) if (m->side == f.side && m->id != f.id) { const bool d = m->down || m->dead; if ((int)q.downs.size() <= m->id) q.downs.resize(m->id + 1, 0); if (d && !q.downs[m->id] && time > .5f) { float l = flatTo(standsAt(*m), me); if (l < 7) q.falls.push_back({m->id, time, l}); } q.downs[m->id] = d; }
  for (size_t i = 0; i < q.falls.size();) { auto &a = q.falls[i]; if (time - a.t < 1.6f) { ++i; continue; } const float l = flatTo(standsAt(*men[a.who]), me); Way &w = way(); ++w.falls; ease(w.ahead, l < 1.9f || a.d - l > .7f, w.falls); q.falls.erase(q.falls.begin() + i); }
}

const Way *World::wayNow(const Fighter &f) const { // the nearest thing to now that has been seen of him: the same kind of weapon above all, then whether he is hurt, then who is there
  if (f.ways.empty()) return nullptr; const int k = wayKey(f); const Way *b = nullptr; float bs = 0; for (auto &w : f.ways) { const int d = w.key ^ k; float s = w.n * ((d >> 2) ? .08f : 1.f) * (d & 2 ? .35f : 1.f) * (d & 1 ? .6f : 1.f); if (s > bs) { bs = s; b = &w; } } return bs > .5f ? b : nullptr; }

const Style &World::styleOf(const Fighter &f, Style &own) const {
  const Style &y = styles[f.bot.style]; const Way *w = wayNow(f); if (!w) return y; own = y; auto mix = [](float &v, float to, float n) { v += (to - v) * n / (n + 6); }; // a few blows seen say little, and many say much
  mix(own.thrust, clampf(-.45f + 1.9f * w->thrust, -.4f, 1.4f), w->blows); mix(own.low, w->low < .05f ? -.3f : clampf(-.1f + 2.4f * w->low, 0, 2), w->blows); const float all = std::max(1.f, w->n);
  mix(own.feint, clampf(w->sham / all, 0, 2), w->n); mix(own.kick, clampf(w->kick / all, 0, 2), w->n); mix(own.bash, clampf(w->bash / all, 0, 2), w->n); return own; }

std::string World::wayOut(int man) const { std::string s; char b[256]; for (auto &w : men[man]->noted) { snprintf(b, sizeof b, "%d", w.key); s += b; for (const float *v : w.all()) { snprintf(b, sizeof b, " %.3g", *v); s += b; } s += ";"; } return s; }
void World::wayIn(int man, const std::string &s) { Fighter &f = *men[man]; f.ways.clear(); const char *p = s.c_str(); while (*p) { Way w; char *e; w.key = (int)strtol(p, &e, 10); if (e == p) break; p = e; for (float *v : w.all()) { float x = strtof(p, &e); if (e == p || !std::isfinite(x)) return; *v = clampf(x, -1e4f, 1e4f); p = e; } if (w.key >= 0 && w.key < 16) f.ways.push_back(w); while (*p == ';' || *p == ' ') ++p; } f.noted = f.ways; }
