// Hands, ground and finishing (master prompt 8.3): "Grip limbs, hair, armor, straps, shields, ledges, and weapons. ... Leverage and
// footing decide it." Part of world.cpp. A hold is a joint between his hand and the thing; a pull is a force on it with the same force
// back on him; who goes over is worked out from where the feet of both are.

// ------------------------------------------------------------------ who keeps his feet
// A sideways force, high up, against the weight of a man standing on what his feet cover. Past the edge of them he goes.
void World::lever(Fighter &f, Vec3 F, Vec3 at) {
  if (f.down || f.climb || !f.body->body[PELVIS] || !f.body->body[CHEST]) return; Vec3 d(F.GetX(), 0, F.GetZ()); float push = d.Length(); if (push < 20) return; d /= push;
  Vec3 com = Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()) * .45f + Vec3(f.body->body[CHEST]->GetCenterOfMassPosition()) * .55f + f.vel * .30f; // where his weight is about to be
  float edge = -.10f; bool any = false; for (int s = 0; s < 2; ++s) { bool up = f.foot[s].t < 1 || (s == 1 && f.kickT < .5f); if (up) continue; any = true; Vec3 q = f.foot[s].pos - com; edge = std::max(edge, q.Dot(d) + .11f); }
  if (!any) edge = -.05f; if (f.in.crouch) edge += .06f; float h = std::max(.1f, at.GetY() - f.gnd), G = f.mass * 9.81f; if (f.in.crouch) h *= .9f; float over = (push * h - G * std::max(0.f, edge)) / (G * .32f); if (edge < 0) over += -edge * 3; f.shook = std::max(f.shook, std::min(1.f, push / 400));
  if (over > 0) f.balance -= std::min(over, 3.5f) * .95f * DT; }

// ------------------------------------------------------------------ taking hold
void World::release(Fighter &f) { Hold &h = f.hold; if (h.k) ps->RemoveConstraint(h.k); h = Hold(); }
void World::freeBlade(Fighter &f) { Hold &h = f.lodge; if (h.k) { ps->RemoveConstraint(h.k); if (f.weapon) ev(EV_FREE, bladeTip(*f.weapon), Vec3::sZero(), 1, f.id); f.stuck = 0; } h = Hold(); }
void World::forget(int obj) { for (auto &m : men) for (Hold *h : {&m->hold, &m->lodge}) if (h->b && (int)(h->b->GetUserData() >> 8) == obj) { if (h->k) ps->RemoveConstraint(h->k); *h = Hold(); } }

bool World::seek(Fighter &f, Vec3 &at, Body *&b, int &kind) { // of all that can be gripped, what lies nearest the way he is reaching
  const Model &m = *f.body->model; Vec3 S = f.body->pose().m[CHEST] * m.bones[UARM_L].head, D = dirP(f.in.grabAt, f.yaw); float best = 1e9f, arm = (m.bones[UARM_L].tail - m.bones[UARM_L].head).Length() + (m.bones[FARM_L].tail - m.bones[FARM_L].head).Length() + .06f; b = nullptr;
  auto offer = [&](Vec3 x, Body *q, int k, float dull) { if (!q) return; Vec3 d = x - S; float l = d.Length(); if (l > arm + .22f || d.Dot(fwd(f.yaw)) < .02f) return; float s = std::acos(clampf(d.Dot(D) / std::max(.05f, l), -1, 1)) + std::max(0.f, l - arm) * 2 + dull; if (s < best) { best = s; at = x; b = q; kind = k; } };
  if (f.neck >= 0 && time - f.neckT < .6f && !men[f.neck]->dead && men[f.neck]->body->body[HEAD]) { Fighter &v = *men[f.neck]; at = v.body->pose().m[HEAD] * v.body->model->bones[HEAD].head + fwd(v.yaw) * .055f + rgt(v.yaw) * .02f; b = v.body->body[HEAD]; kind = 6; return true; }
  for (auto &v : men) { if (v->id == f.id || v->side == f.side || !v->body->alive || (v->body->centre - f.body->centre).Length() > 2.2f) continue; const Obj &o = *v->body; const Model &vm = *o.model; SkinPose q = o.pose(); Vec3 to = (S - v->body->centre).NormalizedOr(fwd(f.yaw)); to.SetY(0);
    auto on = [&](int c, float u, float out, int k, float dull) { if (!o.body[c] || o.alias[c] != c) return; const Bone &bn = vm.bones[c]; offer(q.m[c] * (bn.head + (bn.tail - bn.head) * u) + to * out, o.body[c], k, dull); };
    on(FARM_R, .6f, .02f, 1, 0); on(FARM_L, .6f, .02f, 1, .1f); on(UARM_R, .5f, .03f, 1, .1f); on(CHEST, .8f, .12f, 4, .05f); on(HEAD, .8f, .09f, 5, .1f); on(PELVIS, .6f, .11f, 4, .15f); if (v->down) for (int c : {SHIN_L, SHIN_R, FOOT_L, FOOT_R}) on(c, .5f, .02f, 1, 0);
    if (v->shield && v->shield->body[0]) { Mat44 M = v->shield->pose().m[0]; const Json &j = v->shield->model->meta; float w = j["w"].f(.5f) * .47f, h = j["h"].f(.8f) * .47f; for (Vec3 x : {Vec3(w, 0, 0), Vec3(-w, 0, 0), Vec3(0, h, 0), Vec3(w * .8f, h * .7f, 0), Vec3(-w * .8f, h * .7f, 0)}) offer(M * x, v->shield->body[0], 2, 0); }
    if (v->weapon && v->weapon->body[0] && v->weapon->tip > 1) { Mat44 M = v->weapon->pose().m[0]; for (float u : {.35f, .55f, .75f, .95f}) offer(M * Vec3(0, std::min(u * v->weapon->base, v->weapon->base - .08f), 0), v->weapon->body[0], 3, 0); } }
  return b != nullptr; }

void World::hands(Fighter &f) {
  Hold &h = f.hold; Obj &o = *f.body; const Model &m = *o.model;
  if (f.lodge.k) { Hold &l = f.lodge; l.t += DT; float F = std::min(1500.f, static_cast<PointConstraint *>(l.k.GetPtr())->GetTotalLambdaPosition().Length() / DT); if (l.t > .08f) l.load += (F - l.load) * .12f; l.force *= 1 - DT * .45f; if (l.load > l.force || l.force < 50 || !f.weapon) freeBlade(f); } // pulled out, or worked loose
  Body *hb = o.alias[HAND_L] == HAND_L ? o.body[HAND_L] : nullptr; float grip = std::min(f.func[HAND_L], std::min(f.func[FARM_L], f.func[UARM_L])); bool can = f.in.grab && hb && !f.shield && !f.down && !f.climb && grip > .25f; h.reaching = false; if (!can) { if (h.b) release(f); return; }
  Vec3 S = o.pose().m[CHEST] * m.bones[UARM_L].head, H = o.pose().m[HAND_L] * ((m.bones[HAND_L].head + m.bones[HAND_L].tail) * .5f);
  if (!h.b) { Vec3 x; Body *b; int k; if (f.stunned > 0 || !seek(f, x, b, k)) return; h.reaching = true; h.to = x; Vec3 d = x - H; float l = d.Length(); hb->AddForce(d * (std::min(l, .2f) / std::max(.01f, l) * 5 * 160 * f.muscle) - (hb->GetLinearVelocity() - b->GetPointVelocity(RVec3(x))) * 6); // the hand goes after it
    if (l > (k == 6 ? .17f : .11f)) return; f.neck = -1; int grasped = (int)(b->GetUserData() >> 8); PointConstraintSettings s; s.mSpace = EConstraintSpace::WorldSpace; s.mPoint1 = RVec3(H); s.mPoint2 = RVec3(x); h.k = s.Create(*hb, *b); ps->AddConstraint(h.k); h.b = b; h.kind = k; h.reaching = false; h.at = b->GetRotation().Conjugated() * (x - Vec3(b->GetCenterOfMassPosition())); f.breath -= .03f; h.force = 0; Obj &g = *objs[grasped]; ev(EV_GRAB, x, d, (float)k, f.id, g.fighter >= 0 ? g.fighter : g.owner, 0, k); return; }
  // ---- holding: the grip is as strong as the hand, and the pull goes both ways
  static const float MOST[7] = {500, 520, 470, 430, 560, 420, 1250}; Obj &g = *objs[h.b->GetUserData() >> 8]; int vi = g.fighter >= 0 ? g.fighter : g.owner; Fighter *v = vi >= 0 ? men[vi].get() : nullptr; h.t += DT; Vec3 L = static_cast<PointConstraint *>(h.k.GetPtr())->GetTotalLambdaPosition(); float F = L.Length() / DT; h.load += (std::min(F, 1500.f) - h.load) * .09f; /* a hand gives way to a steady force, not to a jolt */ Vec3 X = Vec3(h.b->GetCenterOfMassPosition()) + h.b->GetRotation() * h.at;
  float most = MOST[h.kind] * grip * f.muscle * (.6f + .4f * f.breath) * (1 - .3f * wet); if (h.load > most || (X - S).Length() > 1.05f || !g.alive) {
#ifdef LAMP_TESTS
  if (getenv("DBG")) printf("   slip kind %d load %.0f of %.0f, %.2f m, now %.0f\n", h.kind, h.load, most, (X - S).Length(), F);
#endif
  ev(EV_SLIP, X, L, h.load, f.id, vi, 0, h.kind); release(f); return; }
  V2 q = f.in.haul; float ql = q.len(); if (ql > 1) { q = q * (1 / ql); ql = 1; } f.breath = std::max(.05f, f.breath - DT * .05f * (.3f + ql)); Vec3 way = rgt(f.yaw) * q.x + fwd(f.yaw) * q.y; h.to = X + way * .12f + (S + fwd(f.yaw) * .42f - X) * (.25f * (1 - ql));
  Vec3 P = way * ((h.kind == 6 ? 80 : 310) * f.muscle * grip * std::min(1.f, h.t * 6)); if (ql > .05f) { h.b->AddForce(P, RVec3(X)); if (Body *cb = o.body[CHEST]) cb->AddForce(-P, RVec3(S)); lever(f, -P, S); }
  if (!v) return; v->heldBy = f.id; v->heldT = time; v->heldHow = h.kind; if (ql > .05f && !v->dead) { if (h.kind == 2) lever(*v, P * .55f, X); else if (h.kind == 3) lever(*v, P * .5f, X); else lever(*v, P, X); v->lastPush = time; v->pushedBy = f.id; } // through a shield or a shaft only what his own arm passes on
  if (h.kind == 6 && !v->dead) { Vec3 back = fwd(f.yaw) * (-120 * f.muscle); h.b->AddForce(back, RVec3(X)); if (Body *cb = o.body[CHEST]) cb->AddForce(-back, RVec3(S)); }
  if ((h.kind == 2 || h.kind == 3) && ql > .5f && v && !v->dead) { float his = h.kind == 2 ? 520 * v->func[HAND_L] * v->func[FARM_L] : 460 * v->func[HAND_R] * v->func[FARM_R]; his *= v->muscle * (v->stunned > 0 ? .45f : 1) * (v->down ? .6f : 1) * (.55f + .45f * v->breath); if (P.Length() > his && h.t > .25f) { drop(*v, h.kind == 3); return; } }
  wring(f, *v, ql, way); // torn out of a hand that is weaker than mine
}

// ------------------------------------------------------------------ feet
bool World::footwork(Fighter &f, Obj &B, int bone, Vec3 p, float sp) {
  Body *tb = B.body[B.alias[bone]]; if (!tb || tb->IsStatic()) return false; auto &bi = ps->GetBodyInterfaceNoLock(); Fighter *v = B.fighter >= 0 ? men[B.fighter].get() : nullptr;
  if (f.footDo == 1) { // hooked away from under him: worth much when his weight is on it and little when it is not
    if (!v || bone < THIGH_L) return false; f.kickT = .34f; int s = bone >= THIGH_R; Vec3 d = rgt(f.yaw) * -1.f; Vec3 J = d * (24 * f.muscle); tb->AddImpulse(J, RVec3(p)); if (v->body->body[PELVIS]) v->body->body[PELVIS]->AddImpulse(J * -.15f); bi.ActivateBody(tb->GetID()); if (v->down) return true;
    auto &q = v->foot[s], &k = v->foot[1 - s]; bool planted = q.t >= 1, other = k.t >= 1; float run = v->vel.Length(); float on = planted ? 1 : clampf(run / 2.5f, 0, 1); /* a man who runs is about to come down on the leg he swings */ if (on > .2f) { q.gone = std::max(q.gone, on); if (!planted) { q.pos = Vec3(tb->GetCenterOfMassPosition()); q.pos.SetY(floorAt(q.pos, .6f)); } q.t = 0; q.from = q.pos; q.to = q.pos + d * .34f; q.dur = .42f; } float loss = planted ? .20f + .10f * std::min(run, 3.f) + (other ? 0 : .55f) + (1 - v->balance) * .25f : .12f; if (v->in.crouch) loss *= .75f; if (time - v->heldT < .1f) loss += .22f * v->shook; v->balance -= loss; v->lastPush = time; v->pushedBy = f.id; ev(EV_TRIP, p, d, loss, f.id, v->id, 0, bone); return true; }
  // the whole leg and some of the body behind the heel, against whatever lies under it
  f.kickT = .34f; float E = .5f * 13.f * sp * sp * f.muscle; E = std::min(E, 260.f); tb->AddImpulse(Vec3(0, -1, 0) * (12 * f.muscle), RVec3(p)); ev(EV_STOMP, p, Vec3(0, -1, 0), E, f.id, v ? v->id : -1 - B.id, 0, bone); if (f.lodge.k && f.lodge.b && (f.lodge.b->GetUserData() >> 8) == (uint64)B.id) freeBlade(f); if (!v) { if (B.kind == 0) smash(B.id, p, Vec3(0, -1, 0), E); return true; }
  blunt(*v, bone, E * .6f, p, Vec3(0, -1, 0), f.id); if (v->dead) return true; float floor_ = p.GetY() - floorAt(p, .1f); if (floor_ > .45f) return true; // on the ground there is nowhere for it to go
  float hard = 1 - .55f * cover(*v->body)[bone == HEAD ? T_FACE : bone <= CHEST ? T_CHEST : T_FORER]; v->boneOk[bone] = std::max(0.f, v->boneOk[bone] - E * hard / (bone == HEAD ? 210.f : bone <= CHEST ? 620.f : 190.f)); if (bone == HEAD && v->boneOk[HEAD] <= 0) { kill(*v, "the skull crushed", f.id); return true; } if (bone > HEAD && v->boneOk[bone] < .25f) v->func[bone] = std::min(v->func[bone], .15f); if (bone <= CHEST) { v->breath = std::max(.03f, v->breath - E / 500); v->pain += E / 700; } return true; }

void World::shove(Fighter &f, Fighter &v, Vec3 p) { // an open hand with the body behind it
  f.bashT = .4f; Vec3 d = fwd(f.yaw); if (v.body->body[CHEST]) v.body->body[CHEST]->AddImpulse(d * (52 * f.muscle), RVec3(p)); v.lastPush = time; v.pushedBy = f.id; bool step = v.foot[0].t < 1 || v.foot[1].t < 1; Vec3 back = v.vel; float with = back.Dot(d); v.balance -= clampf(.36f + (step ? .16f : 0) + .08f * with - (v.in.crouch ? .08f : 0), .1f, .55f); v.stunned = std::max(v.stunned, .18f); if (v.sw.phase == 1) v.sw = Swing(); ev(EV_SHOVE, p, d, 52, f.id, v.id); }

// ------------------------------------------------------------------ a blade that stays where it stopped
void World::lodge(Fighter &f, Obj &o, Body *b, Vec3 p, float force) {
  if (f.lodge.k || !f.weapon || !f.weapon->body[0] || b->IsStatic()) return; PointConstraintSettings s; s.mSpace = EConstraintSpace::WorldSpace; s.mPoint1 = s.mPoint2 = RVec3(p); f.lodge.k = s.Create(*f.weapon->body[0], *b); ps->AddConstraint(f.lodge.k); f.lodge.b = b; f.lodge.force = force; f.lodge.t = 0; f.lodge.load = 0; ev(EV_LODGE, p, Vec3::sZero(), force, f.id, o.fighter >= 0 ? o.fighter : -1 - o.id); }
