// Hero moments (master prompt 8.5): "Fight cleanly in real danger and the world changes around you. It can't be bought or triggered by a
// button. 1. It goes quiet. 2. They hesitate. 3. They step back. ... You gain no damage, armor, or speed. They move because they're truly
// afraid. One sloppy moment ends it." Part of world.cpp. It is the same for everybody on either side (2, rule 3): f.flow is how well it has
// been going, and nothing in the fight reads it but the eyes of those who are watching.

static const float FLOW_QUIET = .45f, FLOW_DOUBT = .70f, FLOW_DREAD = .92f;

void World::poise() {
  auto lose = [&](Fighter &f, float keep) { f.flow *= keep; if (keep < .2f) f.flow = 0; }; auto gain = [&](Fighter &f, float x) { if (f.dead || f.down) return; f.flow = std::min(1.f, f.flow + x * f.peril); };
  if (tickN % 12 == 0) for (auto &q : men) { Fighter &f = *q; int n = 0; if (!f.dead && !f.down) for (auto &o : men) if (o->side != f.side && !o->dead && !o->down && o->weapon && !o->slung && !o->bot.passive) { Vec3 d = f.body->centre - o->body->centre; float l = d.Length(); if (l < 3.8f && std::abs(d.GetY()) < 1.2f && d.Dot(fwd(o->yaw)) > .35f * l) ++n; } // real danger: armed, awake, near, and turned this way
    float want = n ? std::min(1.5f, .55f + .32f * (n - 1)) : 0; f.peril = want > f.peril ? want : std::max(want, f.peril - .035f); if (f.flow > 0) f.flow = std::max(0.f, f.flow - (n ? .0014f : .0045f)); }
  for (size_t i = evFrom; i < events.size(); ++i) { const Event &e = events[i]; auto who = [&](int k) -> Fighter * { return k >= 0 && k < (int)men.size() ? men[k].get() : nullptr; }; Fighter *a = who(e.a), *b = who(e.b);
    if (e.type == EV_DEATH) { Fighter *k = who(e.b); if (k && a && k->side != a->side) { gain(*k, .30f); k->fame = std::min(1.f, k->fame + .05f * std::min(1.f, k->peril)); } else if (k && a && k != a) lose(*k, 0); }
    else if ((e.type == EV_CUT || e.type == EV_SEVER) && b && a != b) { if (e.type == EV_CUT && e.e < .8f) continue; lose(*b, 0); if (a) { if (a->side == b->side) lose(*a, 0); else if (time - a->goodT > .35f) { a->goodT = time; gain(*a, .10f); } } }
    else if ((e.type == EV_ARMOR || e.type == EV_SLAP) && b && a != b && e.e > 12) lose(*b, .55f);
    else if (e.type == EV_SHIELD && b && a && a->side != b->side && e.e > 6 && time - b->goodT > .35f) { b->goodT = time; gain(*b, b->in.guard ? .07f : .02f); }
    else if (e.type == EV_CLASH && a && b && a->side != b->side) { for (Fighter *q : {a, b}) if (q->sw.phase != 2 && time - q->goodT > .35f) { q->goodT = time; gain(*q, q->in.guard ? .07f : .03f); } }
    else if ((e.type == EV_KICK || e.type == EV_STOMP || e.type == EV_TRIP) && b && a != b) lose(*b, .5f); else if (e.type == EV_FALL && a) lose(*a, 0); }
  evFrom = events.size();
  for (auto &q : men) { Fighter &f = *q; if (f.dead) { f.flow = f.awe = 0; continue; } if (f.balance < .22f || f.stunned > .25f) lose(f, .97f); const int was = f.wasPhase; f.wasPhase = f.sw.phase; // a blow that has just gone by
    if (was == 2 && f.sw.phase == 3 && !f.sw.hit) { const float L = f.weapon ? f.weapon->tip : .3f; Fighter *near_ = nullptr; float bd = 9; for (auto &o : men) if (o->side != f.side && !o->dead && !o->down) { Vec3 d = o->body->centre - f.body->centre; float l = d.Length(); if (l < bd && d.Dot(fwd(f.yaw)) > .6f * l) { bd = l; near_ = o.get(); } } if (near_ && bd < .95f + L) { if (time - near_->goodT > .35f) { near_->goodT = time; gain(*near_, .06f); } lose(f, .75f); } else if (f.peril > 0) lose(f, .85f); }
    if (f.awe > 0) f.awe = std::max(0.f, f.awe - DT * .35f); if (f.steady > time) f.awe = std::min(f.awe, .15f); }
  if (tickN % 12 == 6) for (auto &q : men) { Fighter &f = *q; if (f.flow < FLOW_DOUBT || f.dead) continue; const float show = (f.flow - FLOW_DOUBT) / (1 - FLOW_DOUBT); // whoever stands near enough to have seen it, and looks at him
    for (auto &o : men) { if (o->side == f.side || o->dead || o->down || o->bot.passive || o->steady > time) continue; Vec3 d = f.body->centre - o->body->centre; float l = d.Length(); if (l > 7.5f || d.Dot(fwd(o->yaw)) < .15f * l) continue; if (l > 1.5f && ray(o->body->centre + Vec3(0, .5f, 0), d) < 1) continue; if (lightAt && lightAt(f.body->centre) < .06f && l > 3) continue;
      const float pride = .55f * o->bot.aggression + .25f * o->bot.skill + o->dogged; float to = .46f + .40f * show + (f.flow > FLOW_DREAD ? .75f * f.fame : .25f * f.fame) - .45f * pride + .2f * o->pain; to = clampf(to, 0, f.flow > FLOW_DREAD && f.fame > .3f ? 1.f : .5f); /* giving ground takes a name as well */ if (to > o->awe) { o->awe = std::min(to, o->awe + .14f); o->aweOf = f.id; } } }
}
