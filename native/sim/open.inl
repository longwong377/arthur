// Out in the open (master prompt 6.9, 13.10, 14.5): the village street, or two parties in the same wood. No walls and no gate. Part of night.cpp.
// It breaks out among people who are already there, on the ground they stand on, and when it is over they go on living on it.
int Night::breakOut(const Json &people, const Json &guests, const Clash &k) {
  open = k; open.on = true; day = false; alarm = bell = false; alarmT = -1; t = 0; result = 0; why.clear(); calledOff = false; lastStand = false; assaultT = restT = 0; for (int s = 0; s < 2; ++s) dead[s] = fled[s] = lame[s] = began[s] = 0, rest[s].clear(); leaderOf[0] = leaderOf[1] = -1; open.robT.assign(open.rob.size(), 0.f);
  open.isCivil.assign(w.men.size() + 64, 0); for (int c : k.civil) if (c >= 0 && c < (int)w.men.size()) open.isCivil[c] = 1;
  for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.dead || m.job == J_GONE) continue; m.duel = m.mark = m.price = m.hold = m.rope = -1; m.carry = m.saidFlee = m.warned = false; m.order = -1; m.orderT = 0; m.plan = 0; if (flat(pos(m.man), open.c) > open.far) { m.away = true; continue; } m.away = false; m.nerve = m.brave; m.awake = true; if (!civil(m.man)) ++began[f.side]; if (m.man != player && !civil(m.man) && (leaderOf[0] < 0 || m.slot < minds[mindOf(leaderOf[0])].slot)) leaderOf[0] = m.man; } if (player >= 0 && leaderOf[0] < 0) leaderOf[0] = player;
  const int had = (int)roll[1].size(); { auto more = guestRoll(people, guests, 1); roll[1].insert(roll[1].end(), more.begin(), more.end()); } Vec3 in = open.c - open.from; in.SetY(0); in = in.NormalizedOr(Vec3(0, 0, 1)); const Vec3 r(in.GetZ(), 0, -in.GetX()); from[1].clear(); field[1] = open.most; int n = 0;
  for (int i = had; i < (int)roll[1].size(); ++i, ++n) { Vec3 p = ground(open.from + r * (1.5f * ((n % 5) - 2)) - in * (1.7f * (n / 5)) + Vec3(.5f * (r01() - .5f), 0, .5f * (r01() - .5f))); if (n < 5) from[1].push_back(p); if (n >= open.most) { rest[1].push_back(i); ++began[1]; continue; } place_(1, i, p, std::atan2(in.GetX(), in.GetZ()), false); Mind &m = minds.back(); m.leader = n == 0; if (!n) leaderOf[1] = m.man; m.slot = n; }
  return n;
}
Vec3 Night::ground(Vec3 p) const { float h = w.country ? w.country->height(p.GetX(), p.GetZ()) : 0.f; float y = w.floorAt(Vec3(p.GetX(), h + 2.2f, p.GetZ()), 0); p.SetY((y > h - 1 ? y : h) + .03f); return p; }
void Night::settleDown() { // it is over, and it is still the same day
  open.on = false; day = true; alarm = bell = false; calledOff = false; rest[0].clear(); rest[1].clear(); for (auto &m : minds) { Fighter &f = *w.men[m.man]; if (f.dead || m.job == J_GONE) continue; m.rope = m.hold = m.duel = -1; m.carry = false; m.orderT = 0; m.order = -1; f.bot.target = -1; if (m.man == player) continue; f.bot.passive = true; f.in = Intent(); f.in.yaw = f.yaw; if (m.job != J_WORK) { m.job = J_WORK; m.ch = Chore(); m.ch.at = pos(m.man) - Vec3(0, .95f, 0); m.ch.yaw = f.yaw; m.ch.there = true; } }
}
// Over open country there are no paths: straight there, and round whatever is in the way. Among houses the street is known
bool Night::roam(Mind &m, Vec3 q, bool run, bool low) {
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); const float d = flat(p, q); if (d < .8f) { f.in.move = V2(); return true; } Vec3 foot = p - Vec3(0, .95f, 0);
  if ((m.wayT -= DT) <= 0) { m.wayT = .45f + .3f * r01(); Vec3 u(q.GetX() - p.GetX(), 0, q.GetZ() - p.GetZ()); u /= std::max(.01f, d); const float L = std::min(d - .2f, 6.f); m.way = 0; m.via = q;
    auto free_ = [&](Vec3 v, float l) { return l < .3f || clearWay(foot, foot + v * l, nullptr); };
    if (!free_(u, L)) { m.way = 2; int a = nav.near(q), b = nearest(p); if (a >= 0 && b >= 0 && a != b && flat(nav.n[a].p, q) < 7 && flat(nav.n[b].p, p) < 7 && flat(nav.n[a].p, nav.n[b].p) < 80) m.way = 1; else for (float g : {.45f, -.45f, .9f, -.9f, 1.4f, -1.4f}) { const float h = g * m.dodge, c = std::cos(h), s = std::sin(h); Vec3 v(u.GetX() * c + u.GetZ() * s, 0, u.GetZ() * c - u.GetX() * s); if (free_(v, 3.5f)) { m.via = p + v * 3.5f; m.way = 0; break; } } } }
  if (m.way == 1) { if (follow(m, nav.near(q), run, low)) m.way = 0, m.wayT = .5f; return false; } m.goal = -1; walkTo(m, m.via, run, low); return false;
}
int Night::nearFoe(const Mind &m, float r, bool any) const { int b = -1; float bd = r; const int s = w.men[m.man]->side; Vec3 p = pos(m.man); for (auto &o : minds) { const Fighter &q = *w.men[o.man]; if (q.side == s || q.dead || o.job == J_GONE || o.away || (!any && civil(o.man))) continue; if (m.known[o.man] < .4f && !(alarm && s == 1)) continue; float d = flat(pos(o.man), p) + (q.down ? 6.f : 0.f); if (d < bd) bd = d, b = o.man; } return b; }
void Night::offWith(Mind &m, bool ran) { if (ran) ++fled[w.men[m.man]->side]; m.job = J_GONE; w.gone(m.man); }
bool Night::seenOff(Vec3 p) const { return flat(p, open.c) > open.far && (player < 0 || flat(p, pos(player)) > 40); }

void Night::openMind(Mind &m) {
  Fighter &f = *w.men[m.man]; if (m.away) { m.job = J_WORK; toil(m); return; } Vec3 p = pos(m.man); const int s = f.side; f.bot.passive = false; f.in.task = 0; f.in.low = 0; if (f.slung) w.stow(f, false), f.slung = false;
  if (s == 0 && civil(m.man)) { bystander(m); return; }
  if (m.duel >= 0) { const Fighter &o = *w.men[m.duel]; const float d = flat(pos(m.duel), p); if (o.dead || out(m.duel) || d > 26 || (m.duelT > 0 && t > m.duelT)) m.duel = -1, m.duelT = 0; else { if (d < 4.5f) fight(m, m.duel); else { f.bot.target = -1; roam(m, pos(m.duel), true, false); } polite(m); return; } }
  if (m.hold < 0 && !m.carry && volley(m, false)) { polite(m); return; }
  const int foe = foeFor(m, m.hold >= 0 || m.carry ? 2.f : m.orderT > 0 && m.order == 3 ? 1.6f : 4.4f); if (foe >= 0) { if (m.hold >= 0) letLoose(m); m.carry = false; fight(m, foe); polite(m); return; } f.bot.target = -1;
  if (s == 1) rover(m); else stander(m); polite(m);
}
void Night::letLoose(Mind &m) { if (m.hold < 0) return; if (int i = mindOf(m.hold); i >= 0) { minds[i].rope = -1; minds[i].plan = 1; } m.hold = -1; }
// ---- those who came
void Night::rover(Mind &m) {
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); if (m.hold >= 0 && (w.men[m.hold]->dead || out(m.hold))) m.hold = -1;
  if (m.hold >= 0 || m.carry || calledOff || open.done) { f.in.task = m.carry ? TK_CARRY : 0; const bool slow = m.hold >= 0; if (slow) { const float gap = flat(pos(m.hold), p); if (gap > 2.4f) { f.in.move = V2(); f.in.yaw = turnTo(p, pos(m.hold)); return; } } Vec3 a = open.from - open.c; a.SetY(0); const Vec3 q = open.c + a.NormalizedOr(Vec3(0, 0, 1)) * (open.far + 25); roam(m, q, !slow && !m.carry, false); if (slow) f.in.move = f.in.move * .55f; if (seenOff(p)) { if (slow) { int i = mindOf(m.hold); open.led.push_back({m.hold, m.man}); if (i >= 0) minds[i].job = J_GONE, w.gone(m.hold); } if (m.carry) ++open.laden; offWith(m, !slow && !m.carry && calledOff); } return; }
  if (int e = nearFoe(m, alarm ? 45.f : 12.f, false); e >= 0 && (alarm || flat(pos(e), p) < 12)) { roam(m, pos(e), alarm, false); return; }
  // nobody to stop them
  if (open.rob.size()) {
    if (m.slot % 4 == 1 && alarm) { int b = -1; float bd = 16; for (auto &o : minds) if (civil(o.man) && o.rope < 0 && o.job != J_GONE && !w.men[o.man]->dead && !o.away) { float d = flat(pos(o.man), p); if (d < bd) bd = d, b = o.man; } if (b >= 0) { if (bd < 1.1f) { m.rob += DT; f.in.move = V2(); f.in.yaw = turnTo(p, pos(b)); if (m.rob > 1.1f) { m.rob = 0; m.hold = b; Mind &c = minds[mindOf(b)]; c.rope = m.man; shout(b, r01() < .5f ? "No! Let go of me! Somebody!" : "Help! They've got me!", 24); } } else roam(m, pos(b), true, false); return; } }
    int b = -1; float bd = 1e9f; for (size_t i = 0; i < open.rob.size(); ++i) { if (open.robT[i] >= 14) continue; float d = flat(open.rob[i], p) + 9.f * ((m.slot + i) % 3); if (d < bd) bd = d, b = (int)i; }
    if (b >= 0) { if (flat(open.rob[b], p) < 1.8f) { f.in.move = V2(); f.in.crouch = true; f.in.yaw = turnTo(p, open.rob[b]); m.rob += DT; open.robT[b] += DT; if (m.rob > 6) { m.rob = 0; m.carry = true; if (r01() < .4f) shout(m.man, r01() < .5f ? "Take the grain! Leave the pots!" : "That's all I can carry!", 14); } } else roam(m, open.rob[b], alarm, false); return; }
    open.done = true; if (leaderOf[1] >= 0 && !w.men[leaderOf[1]]->dead) shout(leaderOf[1], "That's everything! Away!", 40); return; }
  if (flat(p, open.c) > 6 + m.slot % 4) roam(m, open.c + Vec3(1.4f * ((m.slot % 5) - 2), 0, 1.4f * ((m.slot / 5) - 1)), false, false); else { f.in.move = V2(); m.look += DT * .7f; f.in.yaw += .01f * std::sin(m.look); if (t > 45) open.done = true; }
}
// ---- soldiers who happen to be there
void Night::stander(Mind &m) {
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); const bool led = player >= 0 && player != m.man && up(player) && w.men[player]->side == 0 && flat(pos(player), p) < 45; if (m.orderT > 0) m.orderT -= DT;
  if (m.orderT > 0 && m.order == 0) { f.in.move = V2(); f.in.guard = threats(p, 0, 7) > 0; if (int e = nearFoe(m, 60, true); e >= 0) f.in.yaw = turnTo(p, pos(e)); return; }
  if (m.orderT > 0 && (m.order == 1 || m.order == 3) && led) { Vec3 q = pos(player); if (flat(q, p) > 2.4f) roam(m, q, flat(q, p) > 5, false); else { f.in.move = V2(); f.in.yaw = w.men[player]->yaw; } return; }
  const int e = nearFoe(m, 60, true); if (e < 0) { if (led && flat(pos(player), p) > 5) roam(m, pos(player), false, false); else f.in.move = V2(); return; }
  const float d = flat(pos(e), p); int near_ = 0; for (auto &o : minds) near_ += o.man != m.man && w.men[o.man]->side == 0 && !civil(o.man) && up(o.man) && o.job != J_GONE && !o.away && flat(pos(o.man), p) < 7; const int them = threats(pos(e), 0, 7);
  bool roped = false; for (auto &o : minds) roped |= o.man == e && o.hold >= 0; if (d < 9 || roped || near_ + 1 >= them || m.nerve > .85f) { roam(m, pos(e), d > 6, false); return; } // enough of us, or no choice
  if (led && flat(pos(player), p) > 3) roam(m, pos(player), true, false); else { f.in.move = V2(); f.in.guard = d < 9; f.in.yaw = turnTo(p, pos(e)); }
}
// ---- "they run, hide, freeze, fight, loot, or go back for someone" (13.10)
void Night::bystander(Mind &m) {
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); f.bot.target = -1; f.in.guard = false; f.in.attack = 0;
  if (m.rope >= 0) { if (w.men[m.rope]->dead || w.men[m.rope]->lame || out(m.rope)) { for (auto &o : minds) if (o.hold == m.man) o.hold = -1; m.rope = -1; m.plan = 1; return; } Vec3 q = pos(m.rope); if (flat(q, p) > 1.2f) { walkTo(m, q, false, false); } else f.in.move = V2(); if ((m.wait -= DT) < 0) { m.wait = 5 + 5 * r01(); shout(m.man, r01() < .5f ? "Help me! Please!" : "Let me go!", 22); } return; }
  if (!m.plan) { const float r = r01(); m.plan = r < .15f + .25f * (m.brave - .5f) ? 4 : r < .4f && open.hide.size() ? 2 : r < .55f ? 3 : 1; m.wait = m.plan == 3 ? 3 + 6 * r01() : 1.5f * r01(); if (r01() < .35f) shout(m.man, m.plan == 4 ? "Get out of my house!" : r01() < .5f ? "Run! Run for the fort!" : "They're here! They're in the street!", 22); }
  if (m.plan == 4) { open.isCivil[m.man] = 0; ++began[0]; return; } if ((m.wait -= DT) > 0 && m.plan != 2) { f.in.move = V2(); f.in.low = m.plan == 3 ? .5f : 0; return; }
  int e = nearFoe(m, 18, true); if (m.plan == 2) { Vec3 q = open.hide[m.slot % open.hide.size()]; if (flat(q, p) > 1.4f) roam(m, q, true, false); else { f.in.move = V2(); f.in.crouch = true; f.in.low = .9f; if (e >= 0 && flat(pos(e), p) < 2.5f) m.plan = 1; } polite(m); return; }
  if (seenOff(p)) { offWith(m, false); return; } Vec3 a = open.safe - p; a.SetY(0); a = a.NormalizedOr(Vec3(0, 0, 1)); if (e >= 0) { Vec3 b = p - pos(e); b.SetY(0); const float d = b.Length(); a = (a + b.NormalizedOr(a) * (d < 9 ? 2.2f : .8f)).NormalizedOr(a); } roam(m, p + a * 14, true, false); polite(m);
}
void Night::openFlee(Mind &m) {
  Fighter &f = *w.men[m.man]; Vec3 p = pos(m.man); if (m.hold >= 0) letLoose(m); m.carry = false; f.in.task = 0; int foe = foeFor(m, 1.6f); if (foe >= 0 && f.balance > .3f && m.cornered > .8f) { fight(m, foe); return; } m.cornered = f.vel.Length() < .6f ? m.cornered + DT : std::max(0.f, m.cornered - DT); f.bot.target = -1; if (seenOff(p)) { offWith(m, true); return; }
  Vec3 to = f.side ? open.from : open.safe, a = to - open.c; a.SetY(0); a = a.NormalizedOr(Vec3(0, 0, 1)); if (int e = nearFoe(m, 12, true); e >= 0) { Vec3 b = p - pos(e); b.SetY(0); a = (a + b.NormalizedOr(a)).NormalizedOr(a); } roam(m, p + a * 14, true, false);
}
void Night::openJudge() {
  if (result) return; if (!alarm) { int say = -1; float near_ = 1e9f; for (auto &m : minds) { if (w.men[m.man]->side || w.men[m.man]->dead || m.job == J_GONE || m.away) continue; for (auto &o : minds) if (w.men[o.man]->side && !w.men[o.man]->dead && o.job != J_GONE) { const float d = flat(pos(o.man), pos(m.man)); if (d < near_ && (m.known[o.man] >= 1 || d < 20)) near_ = d, say = m.man; } } if (say >= 0 && (near_ < 55)) { alarm = true; alarmT = t; int who_ = say == player ? -1 : say; for (auto &m : minds) if (m.job == J_WORK && !m.away && m.man != player) { if (who_ < 0) who_ = m.man; m.job = w.men[m.man]->side ? J_CREEP : J_DEFEND; m.goal = -1; m.path.clear(); if (w.men[m.man]->down && w.men[m.man]->downT < .1f) w.men[m.man]->downT = .1f; w.men[m.man]->in = Intent(); w.men[m.man]->in.yaw = w.men[m.man]->yaw; } if (who_ >= 0) shout(who_, open.rob.size() ? "Britons! Britons in the fields! They're coming here!" : "Britons! There, in front of you!", 45); } }
  auto able = [&](int i) { const Fighter &f = *w.men[i]; return !f.dead && !f.lame; }; /* on his back for a moment is not out of it */ auto over_ = [&](int k) { result = k; if (k == 2) for (auto &m : minds) { if (m.job == J_GONE || !able(m.man)) continue; if (m.hold >= 0) open.led.push_back({m.hold, m.man}); if (m.carry) ++open.laden; } }; // what they have in their hands when you see no more of it, they keep
  int here[2] = {0, 0}; for (auto &m : minds) if (able(m.man) && m.job != J_GONE && !m.away && !civil(m.man)) ++here[w.men[m.man]->side]; if (!calledOff) here[1] += (int)rest[1].size(); const bool mine = player >= 0 && able(player);
  if (!here[1]) { const int got = open.laden + 2 * (int)open.led.size(); result = got >= std::max(3, began[1] / 3) ? 2 : 1; why = result == 2 ? "They have what they came for, and they are gone." : calledOff ? "They have had enough, and they are running." : got ? "They are gone, and they did not get much." : fled[1] ? "They broke and ran." : "None of them left the field."; return; }
  if (mine && t > 6 && flat(pos(player), open.c) > open.far + 25 && !threats(pos(player), 0, 35)) { open.left = true; over_(here[0] > here[1] ? 1 : 2); why = "You are out of it. Behind you it goes on."; return; }
  if (!here[0] && (open.rob.empty() || !mine)) { if ((hqT += .25f) > (open.rob.empty() ? 2 : 8)) { over_(2); open.left = open.rob.size() > 0; why = fled[0] ? "Those who can still run are running." : "There is nobody left to stop them."; } return; } hqT = 0;
  if (t > length) { open.done = true; if (t > length + 60) over_(here[0] > here[1] ? 1 : 2), why = "Both sides have had enough."; }
}
