// Walls, ladders, gates, rams and long falls. Part of world.cpp: it needs the same muscles.
// Everything here is force on bodies: a ladder leans because it leans, and falls because someone kicked it.

void World::put(Fighter &f, Vec3 p) { Body *b = f.body->body[PELVIS]; if (!b) return; p.SetY(floorAt(p + Vec3(0, 1, 0)) + f.stand + .02f); Vec3 d = p - Vec3(b->GetCenterOfMassPosition()); auto &bi = ps->GetBodyInterfaceNoLock(); auto shift = [&](Body *q) { if (!q) return; bi.SetPosition(q->GetID(), q->GetPosition() + RVec3(d), EActivation::Activate); if (!q->IsStatic()) q->SetLinearVelocity(Vec3::sZero()); };
  for (Obj *o : {f.body, f.weapon, f.shield}) if (o) { /* what hangs on him follows by itself */ for (auto *q : o->body) shift(q); o->centre += d; o->hasPrev = false; } shift(f.ghostR); shift(f.ghostL); for (auto &q : f.foot) { q.pos += d; q.from += d; q.to += d; } f.gnd = f.flo = f.flo0 = p.GetY() - f.stand; f.gv = f.air = 0; f.climb = 0; }
bool World::way(Vec3 a, Vec3 d) const { Vec3 q = Vec3(d.GetZ(), 0, -d.GetX()).NormalizedOr(Vec3(1, 0, 0)); for (float o : {0.f, .1f, -.1f, .2f, -.2f, .28f, -.28f}) if (ray(a + q * o, d) <= 1) return false; return true; }
float World::ray(Vec3 a, Vec3 d, Vec3 *n, int *obj) const {        // against what stands still; 2 when nothing is hit
  RRayCast r{RVec3(a), d}; RayCastResult h; const auto &q = ps->GetNarrowPhaseQueryNoLock();
  if (!q.CastRay(r, h, SpecifiedBroadPhaseLayerFilter(BroadPhaseLayer(0)))) return 2;
  if (obj) { const Body *b = ps->GetBodyLockInterfaceNoLock().TryGetBody(h.mBodyID); uint64 u = b ? b->GetUserData() : ~0ull; *obj = u == ~0ull ? -1 : (int)(u >> 8); }
  if (n) { const Body *b = ps->GetBodyLockInterfaceNoLock().TryGetBody(h.mBodyID); *n = b ? b->GetWorldSpaceSurfaceNormal(h.mSubShapeID2, r.GetPointOnRay(h.mFraction)) : Vec3(0, 1, 0); }
  return h.mFraction;
}

bool World::ends(const Obj &o, Vec3 &foot, Vec3 &top) const { // the two ends of a long thing, lower one first
  if (!o.alive || !o.body[0]) return false;
  Mat44 m = o.pose().m[0]; foot = m * Vec3(0, o.base, 0); top = m * Vec3(0, o.tip, 0);
  if (foot.GetY() > top.GetY()) std::swap(foot, top);
  return true;
}

void World::stow(Fighter &f, bool away) {                 // hands are for holding on: gear hangs and touches nothing
  auto &bi = ps->GetBodyInterfaceNoLock();
  if (f.weapon && f.weapon->body[0]) bi.SetObjectLayer(f.weapon->body[0]->GetID(), away ? L_GHOST : L_BLADE);
  if (f.shield && f.shield->body[0]) bi.SetObjectLayer(f.shield->body[0]->GetID(), away ? L_GHOST : L_SHIELD);
  if (f.weapon) f.weapon->havePrev = false;
  f.slung = false;
}

void World::letGoWall(Fighter &f, bool lost) {
  if (!f.climb) return; f.gnd = -99;
  f.climb = 0; f.climbT = 0; f.climbObj = -1; stow(f, false);
  Vec3 pp = Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()); float gy = floorAt(pp, .1f);
  for (int s = 0; s < 2; ++s) { f.foot[s].t = 1; f.foot[s].pos = pp + rgt(f.yaw) * (s ? .15f : -.15f); f.foot[s].pos.SetY(gy); }
  if (lost) { f.upT = 9; fall(f, "lost hold"); }
}

// Two-bone reach shared by hands and feet on a wall.
void World::reach(Fighter &f, int up, Vec3 target, Vec3 pole, bool leg, float tq) {
  Obj &o = *f.body; const Model &m = *o.model; int lo = up + 1, par = leg ? PELVIS : CHEST;
  if (!o.body[up] || !o.body[lo] || !o.body[par] || !o.joints[up] || !o.joints[lo]) return;
  Rig rg = rigOf(m); Vec3 S = o.pose().m[par] * m.bones[up].head;
  float a = (m.bones[up].tail - m.bones[up].head).Length(), b = (m.bones[lo].tail - m.bones[lo].head).Length();
  Vec3 d = target - S; float L = clampf(d.Length(), .2f, (a + b) * .985f); d = d.NormalizedOr(Vec3(0, -1, 0));
  float ca = clampf((a * a + L * L - b * b) / (2 * a * L), -1, 1);
  Vec3 n = (pole - d * pole.Dot(d)).NormalizedOr(Vec3(0, 0, 1)), E = S + d * a * ca + n * a * std::sqrt(std::max(0.f, 1 - ca * ca));
  Vec3 du = (E - S).Normalized(), dl = (S + d * L - E).Normalized(), h = leg ? -rgt(f.yaw) : du.Cross(dl).NormalizedOr(Vec3(0, 1, 0));
  Quat ru = aim(rg.d[up], rg.h[up], du, h), rl = aim(rg.d[lo], rg.h[lo], dl, h);
  motor(f, up, o.body[par]->GetRotation().Conjugated() * ru, 6, tq * f.func[up]); motor(f, lo, o.body[up]->GetRotation().Conjugated() * rl, 6, tq * .8f * f.func[lo]);
}

// Climbing: a wall by its joints, a ladder by its rungs. True while the body hangs on something.
bool World::climb(Fighter &f) {
  Obj &o = *f.body; Body *pb = o.body[PELVIS], *cb = o.body[CHEST]; const Vec3 U(0, 1, 0); Vec3 pp = Vec3(pb->GetCenterOfMassPosition()); f.climbT += DT;
  float hold = .5f * (std::min(f.func[UARM_L], f.func[FARM_L]) + std::min(f.func[UARM_R], f.func[FARM_R]));
  if (!f.climb) {
    if (!f.in.climb || f.climbT < .45f || f.breath < .1f || hold < .45f || f.upT < .8f || f.sw.phase == 2) return false;
    float best = .8f;
    for (auto &l : objs) { Vec3 a, b; if (l->kind != 5 || !ends(*l, a, b) || b.GetY() - a.GetY() < 1.5f) continue;
      Vec3 ax = b - a; float len = ax.Length(); ax /= len; float s = clampf((pp - a).Dot(ax), .3f, len); Vec3 off = pp - (a + ax * s); float dist = off.Length(); if (dist > best) continue;
      best = dist; f.climb = 2; f.climbObj = l->id; f.climbS = s; off.SetY(0); Vec3 lean = ax; lean.SetY(0); f.climbN = lean.Length() > .05f ? -lean.Normalized() : off.NormalizedOr(-fwd(f.yaw)); }
    if (!f.climb) {
      Vec3 d(f.in.move.x, 0, f.in.move.y); d = d.Length() > .3f ? d.Normalized() : fwd(f.yaw); Vec3 n; float k = ray(pp + U * .1f, d * .95f, &n), kl = 2;
      if (k > 1) { kl = ray(pp - U * .35f, d * .95f, &n); if (kl > 1) return false; k = kl; }
      n.SetY(0); if (n.Length() < .5f) return false; f.climbN = n.Normalized(); f.climb = 1; }
    f.climbT = 0; f.climbY = pp.GetY(); stow(f, true); f.sw = Swing(); f.pv = V2();
  }
  if (!f.in.climb) { letGoWall(f, false); return false; }
  if (f.balance <= .02f || f.stunned > .35f || f.breath < .02f || hold < .3f) { letGoWall(f, true); return true; }
  Vec3 F = -f.climbN, R = Vec3(-F.GetZ(), 0, F.GetX()); // R: to the climber's right
  V2 mv = f.in.move; float up = clampf(mv.x * F.GetX() + mv.y * F.GetZ(), -1, 1), side = clampf(mv.x * R.GetX() + mv.y * R.GetZ(), -1, 1);
  float strong = f.muscle * (.55f + .45f * f.breath) * hold; Vec3 want = pp, vwant = Vec3::sZero(); Body *lb = nullptr; Vec3 lp = pp;
  if (f.climb == 1 && up > .3f && std::abs(side) < .3f) { bool l = ray(pp + U * .45f - R * .27f, F * .95f) > 1, r = ray(pp + U * .45f + R * .27f, F * .95f) > 1; if (l != r) side = r ? .7f : -.7f; } // one shoulder against a merlon, the other in the gap: he feels his way across
  auto crest = [&] { // clear over the top, and a floor beyond it. The hips have to pass whatever stands highest in the way, not only the floor behind it
    if (ray(pp + U * .45f, F * 1.0f) <= 1) return false; float y = floorAt(pp + F * .72f + U * .45f, 0), top = y; for (float d : {.40f, .55f, .72f, .90f}) for (float s : {-.2f, 0.f, .2f}) top = std::max(top, floorAt(pp + F * d + R * s + U * .45f, 0)); if (top > pp.GetY() + .3f || y < pp.GetY() - 1.35f) return false;
    f.climb = 3; f.climbT = 0; f.climbS = 0; f.climbP = pp; f.climbY = std::max(top + .62f, pp.GetY() + .05f); return true; };
  if (f.climb == 2) {
    f.ladderT = time; Obj &l = *objs[f.climbObj]; Vec3 a, b; if (!ends(l, a, b)) { letGoWall(f, true); return true; }
    Vec3 ax = b - a; float len = ax.Length(); ax /= len; lb = l.body[0]; if (ax.GetY() < .55f) { letGoWall(f, true); return true; } // it is going over, and so are you
    f.climbS = clampf(f.climbS + up * 1.05f * strong * DT, .3f, len + .15f); f.climbD += std::abs(up) * 1.05f * DT; lp = a + ax * std::min(f.climbS, len); want = a + ax * f.climbS + f.climbN * .33f; vwant = lb->GetPointVelocity(RVec3(lp)) + ax * (up * 1.05f * strong); f.breath -= DT * (.012f + .028f * std::abs(up));
    if (up > .3f && f.climbS > len * .55f && crest()) lb = nullptr;
    else if (up < -.3f && pp.GetY() - floorAt(pp, .1f) < f.stand * .98f) { letGoWall(f, false); return false; }
  } else if (f.climb == 1) {
    float v = .62f * strong * (1 - .30f * wet); Vec3 n; float k = ray(pp + U * .05f, F * 1.1f, &n); if (k > 1) k = ray(pp - U * .3f, F * 1.1f, &n);
    if (k > 1) { if (!(up > .3f && crest())) { letGoWall(f, false); return false; } }
    else { n.SetY(0); if (n.Length() > .6f) f.climbN = (f.climbN * .9f + n.Normalized() * .1f).Normalized(); f.climbY = clampf(f.climbY + up * v * DT, pp.GetY() - .25f, pp.GetY() + .25f); f.climbD += (std::abs(up) + std::abs(side)) * v * DT; want = pp + F * (k * 1.1f - .33f) + R * (side * v * .08f); want.SetY(f.climbY); vwant = U * (up * v) + R * (side * v); f.breath -= DT * (.022f + .055f * (std::abs(up) + .6f * std::abs(side))) * (1 + .5f * wet);
      if (up > .3f && crest()) {} else if (up < -.3f && pp.GetY() - floorAt(pp, .1f) < f.stand * .98f) { letGoWall(f, false); return false; } }
  }
  if (f.climb == 3) { // over the top
    if (f.climbT > 4.f) { letGoWall(f, true); return true; }
    { auto open_ = [&](float s) { for (float h : {-.1f, .3f, .6f}) if (ray(pp + U * h + R * s, F * .75f) <= 1) return false; return true; }; bool l = open_(-.29f), r = open_(.29f); if (l != r) f.climbP += R * ((r ? .55f : -.55f) * DT); } // a shoulder is caught on the merlon: edge along until both go through
    float lag = (f.climbP + F * std::min(f.climbS, 1.16f) - pp).Dot(F); bool high = pp.GetY() > f.climbY - .14f; if ((high || f.climbS > .3f) && lag < .3f) f.climbS += 1.35f * strong * DT; float gone = std::min(f.climbS, 1.16f); want = f.climbP + F * gone; float down = floorAt(want + U * .3f, 0) + f.stand; want.SetY(gone < .8f ? std::min(f.climbY, pp.GetY() + .35f) : std::max(down, pp.GetY() - .25f)); /* hauled up hand over hand, not thrown up */ vwant = f.climbS < 1.16f && f.climbS > 0 ? F * (1.2f * strong) : Vec3::sZero(); f.breath -= DT * .05f;
    if (f.climbS > 1.3f) { letGoWall(f, false); f.upT = .8f; return false; } }
  // ---- the pull of two arms and two legs, and its price to whatever is being climbed
  float M = f.mass; for (int i = 0; i < 16; ++i) if (o.body[i]) o.body[i]->AddForce(U * (9.81f / o.body[i]->GetMotionProperties()->GetInverseMass()));
  Vec3 P = pdForce(want - pp, vwant - f.vel, M, 13, M * 32); pb->AddForce(P * .6f); cb->AddForce(P * .4f); if (lb) lb->AddForce(-P.Normalized() * std::min(P.Length(), 500.f) - U * (9.81f * M), RVec3(lp));
  float yw = std::atan2(F.GetX(), F.GetZ()), dy = yw - f.yaw; while (dy > 3.14159f) dy -= 6.28319f; while (dy < -3.14159f) dy += 6.28319f; f.yaw += clampf(dy, -6 * DT, 6 * DT);
  Quat face = Quat::sRotation(U, f.yaw) * Quat::sRotation(Vec3(1, 0, 0), f.climb == 3 ? .45f : .08f); pdTorque(pb, face, 22, 700); pdTorque(cb, face, 22, 700); motor(f, ABDOMEN, Quat::sIdentity(), 9, 200); motor(f, CHEST, Quat::sIdentity(), 9, 200); motor(f, HEAD, Quat::sRotation(Vec3(1, 0, 0), -.45f), 6, 40);
  float ph = f.climbD * 5.2f, w = std::sin(ph) * .17f; Vec3 cp = Vec3(cb->GetCenterOfMassPosition()); float dep = f.climb == 3 ? .34f : .30f, high = f.climb == 3 ? -.05f : .42f;
  Vec3 hr = cp + F * dep + U * (high + w) + R * .20f, hl = cp + F * dep + U * (high - w) - R * .20f; reach(f, UARM_R, hr, U * -1.f + R * .8f, false, 90 * f.muscle); reach(f, UARM_L, hl, U * -1.f - R * .8f, false, 90 * f.muscle); motor(f, HAND_R, Quat::sIdentity(), 2, f.weapon ? -1 : 3.f); motor(f, HAND_L, Quat::sIdentity(), 2, f.shield ? -1 : 3.f);
  float tuck = f.climb == 3 ? .42f : .70f; reach(f, THIGH_R, pp + F * .24f - U * (tuck + w) + R * .13f, F + R * .5f, true, 260); reach(f, THIGH_L, pp + F * .24f - U * (tuck - w) - R * .13f, F - R * .5f, true, 260); for (int ft : {FOOT_L, FOOT_R}) motor(f, ft, Quat::sIdentity(), 7, 40);
  auto hang = [&](bool right, Vec3 at) { Vec3 b = (U * -.75f + f.climbN * .65f).Normalized(), e = (R - b * R.Dot(b)).Normalized(); if (!right) { b = U; e = f.climbN; } Quat q = Mat44(Vec4(b.Cross(e), 0), Vec4(b, 0), Vec4(e, 0), Vec4(0, 0, 0, 1)).GetQuaternion().Normalized(); pull(f, right, at, q, 6, 260, 60); };
  if (f.weapon) hang(true, hr); if (f.shield) hang(false, hl + f.climbN * .12f);
  if ((int)(ph / 3.14159f) != f.climbStep) { f.climbStep = (int)(ph / 3.14159f); ev(EV_STEP, pp - U * .7f, Vec3::sZero(), f.climb == 2 ? .5f : .25f, f.id, f.climbStep & 1); }
  return true;
}

// ------------------------------------------------------------------ gates
int World::addGate(int leaf, Vec3 mid, float w, int inward, const std::string &name) {
  gates.push_back({}); Gate &g = gates.back(); g.name = name; g.at = mid; g.inward = inward; g.bar = g.barMax;
  for (int s = 0; s < 2; ++s) { Obj *o = newObj(models[leaf].get()); o->vol = o->model->vol; o->name = "gate"; o->kind = 6; o->gate = (int)gates.size() - 1; float sx = s ? 1.f : -1.f; Vec3 hinge = mid + Vec3(sx * w * .5f, 0, 0);
    bodyFromVoxels(*o, hinge, Quat::sRotation(Vec3(0, 1, 0), s ? 3.14159265f : 0), L_DEBRIS, -1, 0, false); o->body[0]->SetAllowSleeping(true); g.leaf[s] = o->id;
    HingeConstraintSettings h; h.mPoint1 = h.mPoint2 = RVec3(hinge); h.mHingeAxis1 = h.mHingeAxis2 = Vec3(0, 1, 0); h.mNormalAxis1 = h.mNormalAxis2 = Vec3(1, 0, 0); h.mMaxFrictionTorque = 55; h.mLimitsMin = h.mLimitsMax = 0;
    auto *k = h.Create(Body::sFixedToWorld, *o->body[0]); static_cast<HingeConstraint *>(k)->SetLimits(-.004f, .004f); ps->AddConstraint(k); o->joints.push_back(k); }
  return (int)gates.size() - 1;
}
float World::gateOpen(int gi) const { float a = 9; for (int l : gates[gi].leaf) { const Obj &o = *objs[l]; if (!o.alive || o.joints.empty()) return 1.6f; a = std::min(a, std::abs(static_cast<const HingeConstraint *>(o.joints[0].GetPtr())->GetCurrentAngle())); } return a; }
void World::unbar(int gi, bool broken) {
  Gate &g = gates[gi]; if (!g.barred) return; g.barred = false; if (broken) g.bar = 0; ev(broken ? EV_BREAK : EV_GATE, g.at + Vec3(0, 1.2f, 0), Vec3(0, 0, (float)g.inward), broken ? 400.f : 1.f, -1, -1 - g.leaf[0]);
  for (int s = 0; s < 2; ++s) { Obj &o = *objs[g.leaf[s]]; if (!o.alive || o.joints.empty()) continue; bool plus = (g.inward < 0) != (s == 1); static_cast<HingeConstraint *>(o.joints[0].GetPtr())->SetLimits(plus ? -.02f : -1.62f, plus ? 1.62f : .02f); ps->GetBodyInterfaceNoLock().ActivateBody(o.body[0]->GetID()); if (broken) o.body[0]->AddImpulse(Vec3(0, 0, g.inward * o.mass * 1.6f)); }
}
bool World::rebar(int gi) { Gate &g = gates[gi]; if (g.barred || g.bar <= 0 || gateOpen(gi) > .12f) return false; for (int l : g.leaf) { Obj &o = *objs[l]; if (!o.alive || o.joints.empty()) return false; static_cast<HingeConstraint *>(o.joints[0].GetPtr())->SetLimits(-.004f, .004f); } g.barred = true; ev(EV_GATE, g.at + Vec3(0, 1.2f, 0), Vec3::sZero(), .5f); return true; }
void World::hurtGate(int leaf, float E, Vec3 p) { Obj &o = *objs[leaf]; if (o.gate < 0 || E < 12) return; Gate &g = gates[o.gate]; ev(EV_THUMP, p, Vec3(0, 0, (float)g.inward), std::min(E, 300.f), -1, -1 - leaf, o.model->pal.size() > 1 ? o.model->pal[1].mat : 0); if (!g.barred) return; g.bar -= E; if (g.bar <= 0) unbar(o.gate, true); }
void World::swingGate(int gi, float dir, float force) { Gate &g = gates[gi]; for (int l : g.leaf) { Obj &o = *objs[l]; if (o.alive && o.body[0]) { ps->GetBodyInterfaceNoLock().ActivateBody(o.body[0]->GetID()); o.body[0]->AddForce(Vec3(0, 0, dir * g.inward * force)); } } }

// ------------------------------------------------------------------ long things carried together
int World::addLong(int mi, int kind, Vec3 pos, Quat rot) {
  Obj *o = newObj(models[mi].get()); o->vol = o->model->vol; o->name = o->model->name; o->kind = kind; o->base = o->model->meta["base"].f(); o->tip = o->model->meta["tip"].f(); bodyFromVoxels(*o, pos, rot, L_HAUL, -1, o->model->meta["mass"].f(0), false); o->body[0]->SetFriction(.95f);
  Haul h; h.obj = o->id; const Json &g = o->model->meta["grips"]; for (auto &q : g.a) if (h.n < 6) h.grip[h.n++] = Vec3(q[0].f(), q[1].f(), q[2].f()); hauls.push_back(h); return (int)hauls.size() - 1;
}
void World::haul() {
  auto &bi = ps->GetBodyInterfaceNoLock();
  for (auto &h : hauls) { Obj &o = *objs[h.obj]; if (!o.alive || !o.body[0]) continue; Body *b = o.body[0]; Mat44 m = o.pose().m[0]; int hands = 0; h.t += DT;
    for (int i = 0; i < h.n; ++i) { if (h.man[i] < 0) continue; Fighter &f = *men[h.man[i]]; Vec3 w = m * h.grip[i], at = Vec3(f.body->centre); at.SetY(at.GetY() - .12f); if (f.dead || f.down || f.climb || (w - at).Length() > 2.6f) { h.man[i] = -1; continue; } ++hands; }
    if (h.mode == 1 || (h.mode == 0 && hands)) { // held up by hands: each carries its share, none is a crane
      bi.ActivateBody(b->GetID()); bool two = hands >= std::min(2, h.n); float share = o.mass / std::max(1, hands); if (h.mode == 0 && two) b->AddForce(Vec3(0, 9.81f * o.mass, 0));
      if (h.mode == 0) for (int i = 0; i < h.n; ++i) if (h.man[i] >= 0) { Fighter &f = *men[h.man[i]]; Vec3 w = m * h.grip[i], at = f.body->centre + Vec3(0, -.16f, 0); Vec3 P = pdForce(at - w, f.vel - b->GetPointVelocity(RVec3(w)), share * 1.4f, 9, 420); b->AddForce(P, RVec3(w)); }
      if (h.mode == 0 && two) { // and they steer it the way they face, as hard as their arms allow
        Vec3 F = Vec3::sZero(); for (int i = 0; i < h.n; ++i) if (h.man[i] >= 0) F += fwd(men[h.man[i]]->yaw); Vec3 ax = m.GetColumn3(1) * (o.tip > 0 ? 1.f : -1.f); F = F.NormalizedOr(ax); if (o.kind == 5 && F.Dot(ax) < 0) F = -F; // a ladder may be carried either end first
        Vec3 c = ax.Cross(F), w = b->GetAngularVelocity(); w -= ax * w.Dot(ax); float L = o.tip - o.base, I = o.mass * L * L / 12; if (F.Dot(ax) < 0) c = c.NormalizedOr(Vec3(0, 1, 0)); Vec3 T = c * (I * 49) - w * (I * 11); float can = 170.f * hands; if (T.Length() > can) T *= can / T.Length(); b->AddTorque(T); }
      if (h.mode == 1) { // walk it up against the wall
        Vec3 a = m * Vec3(0, o.base, 0), t = m * Vec3(0, o.tip, 0); float u = sstep(0, 2.4f, h.t), len = o.tip - o.base; Vec3 lean = h.top - h.foot; float th = std::atan2(lean.GetY(), Vec3(lean.GetX(), 0, lean.GetZ()).Length()); Vec3 flat = Vec3(lean.GetX(), 0, lean.GetZ()).Normalized(); Vec3 tt = h.foot + (flat * std::cos(th * u) + Vec3(0, 1, 0) * std::sin(th * u)) * len; float can = 330.f * std::max(1, hands);
        b->AddForce(Vec3(0, 9.81f * o.mass, 0)); b->AddForce(pdForce(h.foot - a, -b->GetPointVelocity(RVec3(a)), o.mass * .5f, 9, can), RVec3(a)); b->AddForce(pdForce(tt - t, -b->GetPointVelocity(RVec3(t)), o.mass * .5f, 9, can), RVec3(t));
        if (!hands && h.t > .5f) h.mode = 0; else if (h.t > 3.0f) h.mode = 2; } }
    if (o.kind == 7) for (auto &g : gates) { Vec3 tip = m * Vec3(0, o.tip, 0) - g.at; tip.SetY(0); if (tip.Length() > 6) continue; float gap = -tip.GetZ() * g.inward; if (gap < .32f) h.back = true; else if (gap > 1.9f) h.back = false; float go = std::abs(b->GetLinearVelocity().GetZ()); h.still = go < .22f ? h.still + DT : 0; if (h.still > .4f) { h.back = !h.back; h.still = -.3f; } } // a swing needs room
    if (h.mode == 2 && o.kind == 5) for (auto &q : men) { // whoever stands at its foot leans on it
      Fighter &f = *q; if (f.dead || f.down || f.climb || f.sw.phase) continue; Vec3 p = f.body->centre, w = m * Vec3(0, o.base + 1.35f, 0), d = p - w; d.SetY(0); if (d.Length() > .95f || std::abs(p.GetY() - w.GetY()) > .8f) continue; Vec3 v = b->GetPointVelocity(RVec3(w)); v.SetY(0); if (v.Length() > 1e-3f) b->AddForce(-v.Normalized() * std::min(v.Length() * 900, 380 * f.muscle), RVec3(w)); }
    if (h.mode == 2) { Vec3 a, t; if (ends(o, a, t) && (t - a).Normalized().GetY() < .5f) h.mode = 0; } // standing, until it isn't
  }
}
void World::shoveLadders(Fighter &f) { // a foot against the top rungs
  Vec3 F = fwd(f.yaw), at = f.body->centre + F * .8f;
  for (auto &l : objs) { Vec3 a, b; if (l->kind != 5 || !ends(*l, a, b) || (b - a).Normalized().GetY() < .5f) continue; Vec3 ax = (b - a).Normalized(); float s = clampf((at - a).Dot(ax), 0, (b - a).Length()); Vec3 q = a + ax * s; if ((q - at).Length() > (f.kickT > .16f + 2 * DT ? 1.4f : .95f)) continue; /* once his foot is on it he follows it out */
    bool first = f.kickT < .16f + 1.5f * DT; Vec3 push = F * (600 * f.muscle); l->body[0]->AddImpulse(push * DT, RVec3(b)); if (f.body->body[PELVIS]) f.body->body[PELVIS]->AddForce(-push * .45f); ps->GetBodyInterfaceNoLock().ActivateBody(l->body[0]->GetID()); // a braced shove with the foot, not a tap: about 0.4 s of a man's leg, and it pushes back
    f.kickT -= DT * .6f; if (first) ev(EV_KICK, q, F, 60, f.id, -1); return; }
}

// ------------------------------------------------------------------ coming down hard
void World::landed(Fighter &f, int bone, Vec3 p, float v) {
  if (v < 5.6f || f.dead) return; float m = MASS[bone] * 1.5f + 7, E = .5f * m * (v * v - 28); ev(EV_THUMP, p, Vec3(0, -1, 0), E, f.id, -1); f.fell = time;
  int by = time - f.lastPush < 4 ? f.pushedBy : -1; const char *how = time - f.ladderT < 4 ? "a ladder going over backwards" : "a fall from the wall"; if (bone == HEAD && E > 300) { f.cause = time - f.ladderT < 4 ? how : "a fall that broke the neck"; kill(f, f.cause, by); return; }
  if (bone <= CHEST && E > 900) { f.cause = how; kill(f, f.cause, by); return; }
  std::string was = f.cause; blunt(f, bone, std::min(E, 420.f) * .6f, p, Vec3(0, 1, 0), by); if (bone >= THIGH_L && E > 260) { f.func[bone] = std::min(f.func[bone], .25f); f.boneOk[bone] = .3f; } f.blood -= clampf(E / 6000.f, 0, .06f); if (f.cause.empty()) f.cause = how; (void)was;
}
