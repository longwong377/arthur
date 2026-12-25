#include "world.h"
#include <set>
#include "build.h"
#include "works.h"
#include <Jolt/Core/Factory.h>
#include <Jolt/Core/JobSystemSingleThreaded.h>
#include <Jolt/Core/TempAllocator.h>
#include <Jolt/Physics/Body/BodyCreationSettings.h>
#include <Jolt/Physics/Collision/BroadPhase/BroadPhaseLayerInterfaceTable.h>
#include <Jolt/Physics/Collision/BroadPhase/ObjectVsBroadPhaseLayerFilterTable.h>
#include <Jolt/Physics/Collision/CastResult.h>
#include <Jolt/Physics/Collision/ContactListener.h>
#include <Jolt/Physics/Collision/GroupFilter.h>
#include <Jolt/Physics/Collision/ObjectLayerPairFilterTable.h>
#include <Jolt/Physics/Collision/CollideShape.h>
#include <Jolt/Physics/Collision/CollisionCollectorImpl.h>
#include <Jolt/Physics/Collision/NarrowPhaseQuery.h>
#include <Jolt/Physics/Collision/RayCast.h>
#include <Jolt/Physics/Collision/Shape/BoxShape.h>
#include <Jolt/Physics/Collision/Shape/CapsuleShape.h>
#include <Jolt/Physics/Collision/Shape/ConvexHullShape.h>
#include <Jolt/Physics/Collision/Shape/MeshShape.h>
#include <Jolt/Physics/Collision/Shape/StaticCompoundShape.h>
#include <atomic>
#include <thread>
#include <Jolt/Physics/Collision/Shape/OffsetCenterOfMassShape.h>
#include <Jolt/Physics/Collision/Shape/RotatedTranslatedShape.h>
#include <Jolt/Physics/Collision/Shape/SphereShape.h>
#include <Jolt/Physics/Constraints/FixedConstraint.h>
#include <Jolt/Physics/Constraints/HingeConstraint.h>
#include <Jolt/Physics/Constraints/PointConstraint.h>
#include <Jolt/Physics/Constraints/SixDOFConstraint.h>
#include <Jolt/Physics/Constraints/SwingTwistConstraint.h>
#include <Jolt/RegisterTypes.h>
#include <chrono>
#include <cstdio>
#include <map>
using namespace JPH;
namespace lamp {
enum { L_STATIC, L_LIMB, L_BLADE, L_SHIELD, L_DEBRIS, L_GHOST, L_HAUL, L_BUILT, L_CARRY, L_LOG, NL };
static float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static float sstep(float a, float b, float x) { float t = clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
static Vec3 lerp(Vec3 a, Vec3 b, float t) { return a + (b - a) * t; }
static double now() { return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

struct SameGroup final : public GroupFilter { bool CanCollide(const CollisionGroup &a, const CollisionGroup &b) const override { return a.GetGroupID() != b.GetGroupID(); } };
struct Touch { uint64 a, b; Vec3 p, n; float v; };
struct Listener final : public ContactListener { std::vector<Touch> t;
  void OnContactAdded(const Body &a, const Body &b, const ContactManifold &m, ContactSettings &s) override {
    Vec3 p = Vec3(m.GetWorldSpaceContactPointOn1(0)); float v = (b.GetPointVelocity(RVec3(p)) - a.GetPointVelocity(RVec3(p))).Dot(m.mWorldSpaceNormal); if (-v > .8f || v > .8f) t.push_back({a.GetUserData(), b.GetUserData(), p, m.mWorldSpaceNormal, std::abs(v)}); } };
struct World::Impl {
  std::unique_ptr<TempAllocatorImpl> tmp; std::unique_ptr<JobSystemSingleThreaded> jobs; BroadPhaseLayerInterfaceTable bp{NL, 2}; ObjectLayerPairFilterTable pair{NL}; std::unique_ptr<ObjectVsBroadPhaseLayerFilterTable> obp; PhysicsSystem ps; Listener lis; Ref<SameGroup> grp = new SameGroup; std::vector<Hit> hits; std::map<const Model *, std::unique_ptr<SweepIndex>> index; std::map<const Model *, std::vector<float>> cover; int nextGroup = 1; };

static int useOf(const Model &m);
static bool g_init = false;
World::World() {
  if (!g_init) { RegisterDefaultAllocator(); Factory::sInstance = new Factory(); RegisterTypes(); g_init = true; }
  im = std::make_unique<Impl>(); im->tmp = std::make_unique<TempAllocatorImpl>(24 * 1024 * 1024); im->jobs = std::make_unique<JobSystemSingleThreaded>(cMaxPhysicsJobs);
  im->bp.MapObjectToBroadPhaseLayer(L_STATIC, BroadPhaseLayer(0)); for (int i = 1; i < NL; ++i) im->bp.MapObjectToBroadPhaseLayer(ObjectLayer(i), BroadPhaseLayer(i == L_BUILT || i == L_LOG ? 0 : 1));
  int P[][2] = {{L_LIMB, L_STATIC}, {L_LIMB, L_LIMB}, {L_LIMB, L_SHIELD}, {L_LIMB, L_DEBRIS}, {L_BLADE, L_STATIC}, {L_SHIELD, L_SHIELD}, {L_SHIELD, L_STATIC}, {L_SHIELD, L_DEBRIS}, {L_DEBRIS, L_DEBRIS}, {L_DEBRIS, L_STATIC}, {L_HAUL, L_STATIC}, {L_HAUL, L_DEBRIS}, {L_HAUL, L_HAUL}, {L_LIMB, L_BUILT}, {L_SHIELD, L_BUILT}, {L_DEBRIS, L_BUILT}, {L_HAUL, L_BUILT}, {L_CARRY, L_STATIC}, {L_LOG, L_STATIC}, {L_LOG, L_LIMB}, {L_LOG, L_SHIELD}, {L_LOG, L_DEBRIS}, {L_LOG, L_HAUL}, {L_LOG, L_BUILT}, {L_LOG, L_LOG}}; /* logs: heavy enough to step on */  // what is carried with care slips past people and other loose wood
  for (auto &p : P) im->pair.EnableCollision(ObjectLayer(p[0]), ObjectLayer(p[1]));
  im->obp = std::make_unique<ObjectVsBroadPhaseLayerFilterTable>(im->bp, 2, im->pair, NL);
  im->ps.Init(4096, 0, 8192, 4096, im->bp, *im->obp, im->pair); im->ps.SetGravity(Vec3(0, -9.81f, 0)); im->ps.SetContactListener(&im->lis); ps = &im->ps;
  PhysicsSettings s = ps->GetPhysicsSettings(); s.mNumVelocitySteps = 12; s.mNumPositionSteps = 4; ps->SetPhysicsSettings(s);
}
World::~World() { for (auto &m : men) m.reset(); }

int World::addModel(const std::string &n, const uint8_t *d, size_t len) { auto m = std::make_unique<Model>(); if (!m->load(d, len, mats)) return -1; m->name = n; return addModel(std::move(m)); }
int World::addModel(std::unique_ptr<Model> m) { models.push_back(std::move(m)); return (int)models.size() - 1; }
Obj *World::newObj(Model *m) { objs.push_back(std::make_unique<Obj>()); Obj *o = objs.back().get(); o->id = (int)objs.size() - 1; o->model = m; o->use = useOf(*m); for (int i = 0; i < 16; ++i) { o->com[i] = Vec3::sZero(); o->alias[i] = i; } return o; }
void World::ev(int t, Vec3 p, Vec3 d, float e, int a, int b, int mat, int bone) { events.push_back({t, p, d, e, a, b, mat, bone, time}); if (minds) fresh.push_back(events.back()); }

SkinPose Obj::pose() const { SkinPose s; for (int i = 0; i < 16; ++i) { const Body *b = body[alias[i]]; if (b) s.m[i] = Mat44::sRotationTranslation(b->GetRotation(), Vec3(b->GetCenterOfMassPosition())) * Mat44::sTranslation(-com[alias[i]]); else s.m[i] = Mat44::sIdentity(); } return s; }

SkinPose Obj::poseAt(float a) const { if (!hasPrev || a >= 1) return pose(); SkinPose s; for (int i = 0; i < 16; ++i) { const Body *b = body[alias[i]]; if (!b) { s.m[i] = Mat44::sIdentity(); continue; } int k = alias[i]; Vec3 p = pp[k] + (Vec3(b->GetCenterOfMassPosition()) - pp[k]) * a; Quat q = pq[k].SLERP(b->GetRotation(), a).Normalized(); s.m[i] = Mat44::sRotationTranslation(q, p) * Mat44::sTranslation(-com[k]); } return s; }

Body *World::makeBody(const Shape *sh, Vec3 p, Quat q, int layer, float mass, int group, const MassProperties *mp) {
  BodyCreationSettings s(sh, RVec3(p), q, layer == L_STATIC ? EMotionType::Static : EMotionType::Dynamic, ObjectLayer(layer));
  if (layer != L_STATIC) { if (mp) { s.mOverrideMassProperties = EOverrideMassProperties::MassAndInertiaProvided; s.mMassPropertiesOverride = *mp; } else { s.mOverrideMassProperties = EOverrideMassProperties::CalculateInertia; s.mMassPropertiesOverride.mMass = mass; } }
  s.mLinearDamping = .04f; s.mAngularDamping = layer == L_LIMB ? .35f : .12f; s.mFriction = layer == L_LIMB ? .75f : .6f; s.mRestitution = .05f; s.mMaxAngularVelocity = 60; s.mMaxLinearVelocity = 60;
  if (layer == L_BLADE) { s.mMotionQuality = EMotionQuality::LinearCast; s.mAllowSleeping = false; } if (layer == L_LIMB || layer == L_SHIELD) s.mAllowSleeping = false;
  if (group >= 0) s.mCollisionGroup = CollisionGroup(im->grp, (CollisionGroup::GroupID)group, 0);
  auto &bi = ps->GetBodyInterfaceNoLock(); Body *b = bi.CreateBody(s); bi.AddBody(b->GetID(), layer == L_STATIC ? EActivation::DontActivate : EActivation::Activate); return b;
}

// Mass, balance and a hull straight from the voxels, so a chipped axe or half a barrel behaves like one.
static void massOf(const Volume &v, const Model &m, const std::vector<Material> &mats, Vec3 &com, MassProperties &mp, float want, std::vector<Vec3> &hull) {
  double M = 0; double c[3] = {0, 0, 0}, I[3][3] = {{0}}; static std::vector<Vec3> dirs; if (dirs.empty()) for (int i = 0; i < 46; ++i) { float y = 1 - (i + .5f) / 23.f, a = i * 2.39996f, r = std::sqrt(std::max(0.f, 1 - y * y)); dirs.push_back(Vec3(r * std::cos(a), y, r * std::sin(a))); }
  std::vector<float> best(dirs.size(), -1e9f); std::vector<Vec3> bp(dirs.size(), Vec3::sZero()); std::vector<std::pair<Vec3, float>> cells;
  for (auto &p : v.parts) for (int z = 0; z < p.c[2]; ++z) for (int y = 0; y < p.c[1]; ++y) for (int x = 0; x < p.c[0]; ++x) { const Chunk *k = p.ch[p.ci(x, y, z)].get(); if (!k || !k->count) continue;
    // per 4^3 cell is plenty for inertia
    for (int cz = 0; cz < 16; cz += 4) for (int cy = 0; cy < 16; cy += 4) for (int cx = 0; cx < 16; cx += 4) { float w = 0; Vec3 s = Vec3::sZero(); int n = 0; for (int q = 0; q < 64; ++q) { int i = Part::vi(cx + (q & 3), cy + (q >> 2 & 3), cz + (q >> 4)); if (!k->pal[i]) continue; Vec3 P = p.pos(x * 16 + cx + (q & 3), y * 16 + cy + (q >> 2 & 3), z * 16 + cz + (q >> 4)); float d = mats[m.pal[k->pal[i]].mat].density * p.v * p.v * p.v; w += d; s += P; ++n; }
      if (!n) continue; Vec3 P = s / (float)n; cells.emplace_back(P, w); M += w; for (int a = 0; a < 3; ++a) c[a] += w * P[a]; float hv = p.v * 1.6f; for (size_t d = 0; d < dirs.size(); ++d) { float t = P.Dot(dirs[d]); if (t > best[d]) { best[d] = t; bp[d] = P + Vec3(dirs[d].GetX() > 0 ? hv : -hv, dirs[d].GetY() > 0 ? hv : -hv, dirs[d].GetZ() > 0 ? hv : -hv); } } } }
  if (M <= 0) { com = Vec3::sZero(); mp.mMass = 1; mp.mInertia = Mat44::sScale(.01f); hull = {Vec3(0, 0, 0)}; return; }
  for (double &a : c) a /= M; com = Vec3((float)c[0], (float)c[1], (float)c[2]); double k = want > 0 ? want / M : 1; float sv = v.parts[0].v; double base = sv * sv * .5;
  for (auto &q : cells) { Vec3 r = q.first - com; double w = q.second * k; double x = r.GetX(), y = r.GetY(), z = r.GetZ(); I[0][0] += w * (y * y + z * z + base * 8); I[1][1] += w * (x * x + z * z + base * 8); I[2][2] += w * (x * x + y * y + base * 8); I[0][1] -= w * x * y; I[0][2] -= w * x * z; I[1][2] -= w * y * z; }
  mp.mMass = (float)(M * k); mp.mInertia = Mat44(Vec4((float)I[0][0], (float)I[0][1], (float)I[0][2], 0), Vec4((float)I[0][1], (float)I[1][1], (float)I[1][2], 0), Vec4((float)I[0][2], (float)I[1][2], (float)I[2][2], 0), Vec4(0, 0, 0, 1)); hull = bp;
}
static RefConst<Shape> hullShape(const std::vector<Vec3> &pts, Vec3 com) {
  Array<Vec3> a; Vec3 lo = Vec3::sReplicate(1e9f), hi = -lo; for (Vec3 p : pts) { a.push_back(p - com); lo = Vec3::sMin(lo, p - com); hi = Vec3::sMax(hi, p - com); }
  ConvexHullShapeSettings s(a, .004f); auto r = s.Create(); RefConst<Shape> sh; if (!r.HasError()) sh = r.Get(); else { Vec3 h = Vec3::sMax((hi - lo) * .5f, Vec3::sReplicate(.012f)); sh = new RotatedTranslatedShape((hi + lo) * .5f, Quat::sIdentity(), new BoxShape(h, .004f)); }
  return new OffsetCenterOfMassShape(sh, -sh->GetCenterOfMass()); // centre of mass back to where the voxels put it
}
void World::bodyFromVoxels(Obj &o, Vec3 pos, Quat rot, int layer, int group, float mass, bool fixed) {
  Vec3 com; MassProperties mp; std::vector<Vec3> h; massOf(o.vol, *o.model, mats.m, com, mp, mass, h); o.com[0] = com; o.mass = mp.mMass; for (int i = 0; i < 16; ++i) o.alias[i] = 0;
  o.radius = 0; for (Vec3 p : h) o.radius = std::max(o.radius, (p - com).Length()); o.body[0] = makeBody(hullShape(h, com), pos + rot * com, rot, fixed ? L_STATIC : layer, o.mass, group, &mp); if (fixed) ps->GetBodyInterfaceNoLock().SetObjectLayer(o.body[0]->GetID(), L_DEBRIS); /* rooted, but a blade passes into it and cuts; it does not bounce off its outline */ o.body[0]->SetUserData((uint64)o.id << 8); o.nb = 1; o.centre = pos + rot * com;
}

void World::ground(float half) { Body *b = makeBody(new BoxShape(Vec3(half, 1, half)), Vec3(0, -1, 0), Quat::sIdentity(), L_STATIC, 0, -1); b->SetUserData(~0ull); b->SetFriction(.9f); ps->OptimizeBroadPhase(); }
int World::addPlace(std::unique_ptr<Model> m, Vec3 pos) { return spawnBuilding(addModel(std::move(m)), pos); }
int World::spawnBuilding(int mi, Vec3 pos) {
  Obj *o = newObj(models[mi].get()); o->vol = o->model->vol; o->kind = 4; o->name = o->model->name; for (int i = 0; i < 16; ++i) o->alias[i] = 0;
  // the walls and floors as physics sees them, in strips made side by side: one piece would keep everybody waiting for a big place
  struct Strip { const Part *p; int z0, z1; ShapeSettings::ShapeResult r; int n = 0; }; std::vector<Strip> S; for (auto &p : o->vol.parts) { int nz = p.c[2] / 3 + 1, k = std::max(1, nz / 7); for (int i = 0; i < k; ++i) S.push_back({&p, nz * i / k, nz * (i + 1) / k, {}, 0}); }
  auto one = [&](Strip &q) { TriangleList tl; MeshOut out; for (int z = q.z0; z < q.z1; ++z) for (int y = 0; y <= q.p->c[1] / 3; ++y) for (int x = 0; x <= q.p->c[0] / 3; ++x) meshBlock(*q.p, o->model->pal, mats.m, x, y, z, out, false, true); tl.reserve(out.idx.size() / 3);
    for (size_t i = 0; i + 2 < out.idx.size(); i += 3) { Float3 v[3]; for (int k = 0; k < 3; ++k) v[k] = Float3(out.pos[out.idx[i + k] * 3], out.pos[out.idx[i + k] * 3 + 1], out.pos[out.idx[i + k] * 3 + 2]); tl.push_back(Triangle(v[0], v[2], v[1])); } q.n = (int)tl.size(); if (q.n) { MeshShapeSettings ms(tl); q.r = ms.Create(); } };
  { std::atomic<size_t> next{0}; std::vector<std::thread> T; auto run = [&] { for (size_t i; (i = next++) < S.size();) one(S[i]); }; for (unsigned i = 1; i < std::min(4u, std::max(1u, std::thread::hardware_concurrency())); ++i) T.emplace_back(run); run(); for (auto &t : T) t.join(); }
  StaticCompoundShapeSettings cs; int good = 0; for (auto &q : S) { if (!q.n) continue; if (q.r.HasError()) { printf("building mesh: %s\n", q.r.GetError().c_str()); continue; } cs.AddShape(Vec3::sZero(), Quat::sIdentity(), q.r.Get()); ++good; } if (!good) return o->id; ShapeSettings::ShapeResult r; if (good == 1) { for (auto &q : S) if (q.n && !q.r.HasError()) r = q.r; } else r = cs.Create(); if (r.HasError()) { printf("building: %s\n", r.GetError().c_str()); return o->id; }
  o->body[0] = makeBody(r.Get(), pos, Quat::sIdentity(), L_STATIC, 0, -1); o->com[0] = Vec3(r.Get()->GetCenterOfMass()); o->body[0]->SetUserData((uint64)o->id << 8); o->centre = pos; o->radius = 1e3f; return o->id;
}
int World::spawnProp(int mi, Vec3 pos, Quat rot, bool rooted) { Obj *o = newObj(models[mi].get()); o->vol = o->model->vol; o->name = o->model->name; o->rooted = rooted; bodyFromVoxels(*o, pos, rot, L_DEBRIS, -1, o->model->meta["mass"].f(0), rooted); return o->id; }
void World::remove(int id) { Obj &o = *objs[id]; if (!o.alive) return; forget(id); unride(id); for (auto &j : o.joints) if (j) ps->RemoveConstraint(j); o.joints.clear(); auto &bi = ps->GetBodyInterfaceNoLock(); for (auto &b : o.body) if (b) { bi.RemoveBody(b->GetID()); bi.DestroyBody(b->GetID()); b = nullptr; } o.alive = false; o.vol = Volume(); }
void World::clearAll() { rides.clear(); air.clear(); pots.clear(); water.clear(); traps.clear(); for (auto &f : men) { release(*f); freeBlade(*f); letGo(*f, true); letGo(*f, false); for (auto *g : {&f->gripR, &f->gripL}) if (*g) { ps->RemoveConstraint(*g); *g = nullptr; } } men.clear(); for (size_t i = 0; i < objs.size(); ++i) if (objs[i]->kind != 4) remove((int)i); gates.clear(); hauls.clear(); events.clear(); stats = Stats(); }
float World::floorAt(Vec3 p, float up) {
  float y = -50; for (int k = 0; k < 2; ++k) { RRayCast r(RVec3(p + Vec3(k * .011f, up, k * .007f)), Vec3(0, -up - 3, 0)); RayCastResult h; if (ps->GetNarrowPhaseQueryNoLock().CastRay(r, h, SpecifiedBroadPhaseLayerFilter(BroadPhaseLayer(0)))) y = std::max(y, (float)r.GetPointOnRay(h.mFraction).GetY()); if (y > p.GetY() - .75f) break; } /* a drop is looked at twice: one ray can slip through the seam between two pieces of floor */
  return y; }

// ------------------------------------------------------------------ people
static const float MASS[16] = {11, 9.5f, 18, 5.6f, 2.3f, 1.5f, .9f, 2.3f, 1.5f, .9f, 8.6f, 3.8f, 1.3f, 8.6f, 3.8f, 1.3f};
static const int PAR[16] = {-1, 0, 1, 2, 2, 4, 5, 2, 7, 8, 0, 10, 11, 0, 13, 14};
struct Rig { Vec3 d[16], h[16]; };          // bone direction and hinge in bind space
static Rig rigOf(const Model &m) { Rig r; for (int i = 0; i < 16; ++i) r.d[i] = (m.bones[i].tail - m.bones[i].head).Normalized();
  for (int i = 0; i < 16; ++i) { Vec3 h = Vec3(1, 0, 0); if (i == UARM_L || i == FARM_L) h = r.d[UARM_L].Cross(r.d[FARM_L]); if (i == UARM_R || i == FARM_R) h = r.d[UARM_R].Cross(r.d[FARM_R]); h = (h - r.d[i] * h.Dot(r.d[i])).Normalized(); r.h[i] = h; } return r; }
static Quat aim(Vec3 d0, Vec3 h0, Vec3 d, Vec3 h) { h = (h - d * h.Dot(d)).NormalizedOr(d.GetNormalizedPerpendicular()); Mat44 A(Vec4(d0, 0), Vec4(h0, 0), Vec4(d0.Cross(h0), 0), Vec4(0, 0, 0, 1)), C(Vec4(d, 0), Vec4(h, 0), Vec4(d.Cross(h), 0), Vec4(0, 0, 0, 1)); return (C * A.Transposed3x3()).GetQuaternion().Normalized(); }

Ref<Constraint> World::joint(Obj &o, int c, Body *a, Vec3 ca, Body *b, Vec3 cb, bool limp) {
  const Model &m = *o.model; Rig r = rigOf(m); Vec3 p = m.bones[c].head; SwingTwistConstraintSettings s; s.mSpace = EConstraintSpace::LocalToBodyCOM; s.mPosition1 = RVec3(p - ca); s.mPosition2 = RVec3(p - cb);
  Vec3 tw = Vec3(0, 1, 0); float n = .4f, pl = .4f, lo = -.35f, hi = .35f; float bend = std::acos(clampf(r.d[UARM_R].Dot(r.d[FARM_R]), -1, 1));
  switch (c) { case HEAD: n = pl = .6f; lo = -1.1f; hi = 1.1f; break; case UARM_L: case UARM_R: tw = r.d[c]; n = pl = 1.75f; lo = -1.6f; hi = 1.6f; break; case FARM_L: case FARM_R: tw = r.h[c]; n = pl = .12f; lo = -bend + .06f; hi = 1.8f; break;
    case HAND_L: case HAND_R: tw = r.d[PAR[c]]; n = pl = 3.0f; lo = -3.1f; hi = 3.1f; break; case THIGH_L: case THIGH_R: tw = r.d[c]; n = pl = 1.55f; lo = -.7f; hi = .7f; break; case SHIN_L: case SHIN_R: tw = Vec3(1, 0, 0); n = pl = .08f; lo = -.05f; hi = 2.4f; break; case FOOT_L: case FOOT_R: tw = Vec3(1, 0, 0); n = pl = .3f; lo = -.75f; hi = .75f; break; default: break; }
  s.mTwistAxis1 = s.mTwistAxis2 = tw; s.mPlaneAxis1 = s.mPlaneAxis2 = tw.GetNormalizedPerpendicular(); s.mNormalHalfConeAngle = n; s.mPlaneHalfConeAngle = pl; s.mTwistMinAngle = lo; s.mTwistMaxAngle = hi; s.mMaxFrictionTorque = limp ? 1.2f : 0;
  s.mSwingMotorSettings = s.mTwistMotorSettings = MotorSettings(8.f, 1.f); auto *k = static_cast<SwingTwistConstraint *>(s.Create(*a, *b)); if (!limp) { k->SetSwingMotorState(EMotorState::Position); k->SetTwistMotorState(EMotorState::Position); } ps->AddConstraint(k); return k;
}
void World::motor(Fighter &f, int c, Quat q, float hz, float tq) { auto *k = static_cast<SwingTwistConstraint *>(f.body->joints[c].GetPtr()); if (!k) return; for (MotorSettings *m : {&k->GetSwingMotorSettings(), &k->GetTwistMotorSettings()}) { m->mSpringSettings.mFrequency = std::max(.5f, hz); m->SetTorqueLimit(tq); } if (tq <= 0) { k->SetSwingMotorState(EMotorState::Off); k->SetTwistMotorState(EMotorState::Off); k->SetMaxFrictionTorque(tq < 0 ? 0 : 1.5f); return; } k->SetMaxFrictionTorque(0); k->SetSwingMotorState(EMotorState::Position); k->SetTwistMotorState(EMotorState::Position); k->SetTargetOrientationBS(q.Normalized()); }

// something put into a hand, on the day he is made or any time after
Obj *World::grip(Fighter &f, int wmi, bool right, Obj *have) {
  if (wmi < 0 && !have) return nullptr; if (have) { unride(have->id); if (have->body[0]) ps->GetBodyInterfaceNoLock().SetMotionType(have->body[0]->GetID(), EMotionType::Dynamic, EActivation::Activate); } Obj *o = f.body; const Model &m = *o->model; const int hb = right ? HAND_R : HAND_L; Body *hand = o->body[hb]; if (!hand || o->alias[hb] != hb) return nullptr; Mat44 P = o->pose().m[hb]; Quat R = P.GetQuaternion().Normalized(); const int grp = (int)hand->GetCollisionGroup().GetGroupID(); auto v3 = [](const Json &j) { return Vec3(j[0].f(), j[1].f(), j[2].f()); };
  const Json &g = m.meta["grips"][right ? "r" : "l"]; Vec3 gp = v3(g["pos"]), ax = v3(g["axis"]).Normalized(), fw = v3(g["fwd"]); fw = (fw - ax * fw.Dot(ax)).Normalized(); Vec3 X, Y, Z = fw; if (right) { Y = ax; X = Y.Cross(Z); } else { X = -ax; Y = Z.Cross(X); }
    Quat q0 = Mat44(Vec4(X, 0), Vec4(Y, 0), Vec4(Z, 0), Vec4(0, 0, 0, 1)).GetQuaternion().Normalized(); (right ? f.q0R : f.q0L) = q0; (right ? f.wristR : f.wristL) = m.bones[right ? HAND_R : HAND_L].head - gp; Obj *w = have ? have : newObj(models[wmi].get()); w->owner = f.id; const Json &t = w->model->meta; if (!have) { w->vol = w->model->vol; w->name = w->model->name; w->kind = right ? 2 : 3; w->base = t["base"].f(); w->tip = t["tip"].f(); w->width = t["width"].f(); w->thick = t["thick"].f(); w->point = t["point"].f(1); w->edges = t["edges"].f(2);
    bodyFromVoxels(*w, P * gp, R * q0, right ? L_BLADE : L_SHIELD, grp, t["mass"].f(1), false); }
    else { auto &bi = ps->GetBodyInterfaceNoLock(); Quat r = (R * q0).Normalized(); bi.SetPositionAndRotation(w->body[0]->GetID(), RVec3(P * gp + r * w->com[0]), r, EActivation::Activate); bi.SetLinearAndAngularVelocity(w->body[0]->GetID(), hand->GetLinearVelocity(), hand->GetAngularVelocity()); bi.SetObjectLayer(w->body[0]->GetID(), right ? L_BLADE : L_SHIELD); w->body[0]->SetAllowSleeping(false); w->body[0]->SetCollisionGroup(CollisionGroup(im->grp, grp, 0)); w->hasPrev = false; w->havePrev = false; } FixedConstraintSettings fc; fc.mAutoDetectPoint = true; auto *k = fc.Create(*o->body[right ? HAND_R : HAND_L], *w->body[0]); ps->AddConstraint(k); (right ? f.gripR : f.gripL) = k;
    BodyCreationSettings gs(new SphereShape(.02f), w->body[0]->GetPosition(), R * q0, EMotionType::Kinematic, L_GHOST); gs.mCollisionGroup = CollisionGroup(im->grp, grp, 0); Body *gh = ps->GetBodyInterfaceNoLock().CreateBody(gs); ps->GetBodyInterfaceNoLock().AddBody(gh->GetID(), EActivation::Activate); SixDOFConstraintSettings ss; ss.mSpace = EConstraintSpace::LocalToBodyCOM; ss.mPosition1 = RVec3::sZero(); ss.mPosition2 = RVec3(-w->com[0]); for (int i = 0; i < 6; ++i) { ss.MakeFreeAxis((SixDOFConstraintSettings::EAxis)i); ss.mMotorSettings[i] = MotorSettings(8.f, 1.f); }
    auto *pk = static_cast<SixDOFConstraint *>(ss.Create(*gh, *w->body[0])); for (int i = 0; i < 6; ++i) pk->SetMotorState((SixDOFConstraint::EAxis)i, EMotorState::Position); pk->SetEnabled(false); ps->AddConstraint(pk); (right ? f.pullR : f.pullL) = pk; (right ? f.ghostR : f.ghostL) = gh; return w;
}
void World::arm(int id, int wm, int sm) { Fighter &f = *men[id]; if (f.dead || f.climb) return; for (int k = 0; k < 2; ++k) { bool right = !k; int m = right ? wm : sm; Obj *&h = right ? f.weapon : f.shield; if (m < -1 || (h && m >= 0 && h->model == models[m].get()) || (!h && m < 0)) continue; if (right) freeBlade(f); letGo(f, right); auto &g = right ? f.gripR : f.gripL; if (g) ps->RemoveConstraint(g); g = nullptr; if (h) { if (!right) f.mass -= h->mass; remove(h->id); } h = grip(f, m, right); if (h && !right) f.mass += h->mass; } }
int World::loose(const Fighter &f, float far, int what) const {
  if (f.dead || f.down || f.climb || !f.body->body[PELVIS]) return -1; Vec3 p = Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()); int best = -1; for (auto &q : objs) { const Obj &o = *q; if (!o.alive || (o.kind != 2 && o.kind != 3 && !(o.kind == 9 && f.shot >= 0 && o.model == models[f.shot].get() && !what)) || o.owner >= 0 || !o.body[0]) continue; if (what && o.kind != what + 1) continue; if (o.kind == 3 && f.shield) continue; if (o.kind == 2 && f.weapon && o.model == f.weapon->model && o.use != USE_JAVELIN) continue;
    const int hb = o.kind != 3 ? HAND_R : HAND_L; if (f.body->alias[hb] != hb || !f.body->body[hb] || f.func[hb] < .3f) continue; Vec3 d = Vec3(o.body[0]->GetCenterOfMassPosition()) - p; if (d.GetY() > .7f || d.GetY() < -1.5f) continue; d.SetY(0); float l = d.Length(); if (l < far) { far = l; best = o.id; } } return best; }
bool World::take(int man, int obj) { Fighter &f = *men[man]; if (f.dead || f.down || f.climb || f.taking >= 0 || f.hold.b || obj < 0 || obj >= (int)objs.size() || !objs[obj]->alive || objs[obj]->owner >= 0) return false; f.taking = obj; f.takeT = 0; return true; }
Body *World::limb(Obj &o, int i, Vec3 org, Quat R, int grp) { // one bone's worth of a person: org is where the soles of a man standing straight would be
  const Model &m = *o.model; const Bone &b = m.bones[i]; Vec3 d = b.tail - b.head; float L = d.Length(); d /= L; RefConst<Shape> s; Vec3 c = (b.head + b.tail) * .5f;
    if (i == PELVIS || i == ABDOMEN || i == CHEST) { Vec3 lo = b.lo, hi = b.hi; c = (lo + hi) * .5f; if (i == CHEST) { lo.SetX(-.17f); hi.SetX(.17f); } Vec3 h = Vec3::sMax((hi - lo) * .5f - Vec3(.012f, 0, .012f), Vec3::sReplicate(.05f)); s = new BoxShape(h, .04f); }
    else if (i == HEAD) { c = Vec3((b.lo.GetX() + b.hi.GetX()) * .5f, b.hi.GetY() - .1f, (b.lo.GetZ() + b.hi.GetZ()) * .5f); s = new CapsuleShape(.03f, .098f); }
    else if (i == FOOT_L || i == FOOT_R) { c = (b.lo + b.hi) * .5f; c.SetY(.045f); s = new BoxShape(Vec3(.045f, .045f, .125f), .015f); }
    else { float r = std::max(.028f, b.radius * .92f); if (i == HAND_L || i == HAND_R) { r = .04f; L = .1f; } s = new CapsuleShape(std::max(.01f, L * .5f - r * .55f), r); s = new RotatedTranslatedShape(Vec3::sZero(), Quat::sFromTo(Vec3(0, 1, 0), d), s); }
    o.com[i] = c; Body *q = makeBody(s, org + R * c, R, L_LIMB, MASS[i], grp); q->SetUserData((uint64)o.id << 8 | i); return q; }
int World::spawnMan(int mi, int side, Vec3 pos, float yaw, int wm, int sm, const std::string &name) {
  men.push_back(std::make_unique<Fighter>()); Fighter &f = *men.back(); f.id = (int)men.size() - 1; f.side = side; f.name = name; f.yaw = f.in.yaw = yaw; Obj *o = newObj(models[mi].get()); f.body = o; o->vol = o->model->vol; o->kind = 1; o->fighter = f.id; o->name = name; o->nb = 16; o->radius = 1.35f; const Model &m = *o->model; int grp = im->nextGroup++;
  Quat R = Quat::sRotation(Vec3(0, 1, 0), yaw); for (int i = 0; i < 16; ++i) { f.func[i] = f.boneOk[i] = 1; o->body[i] = limb(*o, i, pos, R, grp); }
  o->joints.resize(16); for (int i = 1; i < 16; ++i) o->joints[i] = joint(*o, i, o->body[PAR[i]], o->com[PAR[i]], o->body[i], o->com[i], false);
  f.stand = o->com[PELVIS].GetY() * .975f; f.mass = 0; for (float q : MASS) f.mass += q;
  auto v3 = [](const Json &j) { return Vec3(j[0].f(), j[1].f(), j[2].f()); };
  f.weapon = grip(f, wm, true); f.shield = grip(f, sm, false); if (f.shield) f.mass += f.shield->mass; f.breathT = f.id * .7f;
  for (int s = 0; s < 2; ++s) { Vec3 q = pos + R * Vec3(s ? -.13f : .13f, 0, s ? -.16f : .16f); f.foot[s].pos = f.foot[s].to = f.foot[s].from = q; }
  o->centre = pos + Vec3(0, 1, 0); return f.id;
}
void World::gone(int id) { Fighter &f = *men[id]; if (!f.body->alive) return; ev(EV_GONE, f.body->centre, Vec3::sZero(), 1, id); unnock(f, true); for (size_t i = rides.size(); i-- > 0;) if (i < rides.size() && rides[i].onto == f.body->id) remove(rides[i].obj); /* what hangs on him, and what sticks in him, goes with him */ if (f.climb) f.climb = 0; release(f); freeBlade(f); letGo(f, true); letGo(f, false); for (auto *g : {&f.gripR, &f.gripL}) if (*g) { ps->RemoveConstraint(*g); *g = nullptr; } for (Obj *o : {f.weapon, f.shield, f.body}) if (o) remove(o->id); f.weapon = f.shield = nullptr; f.dead = true; f.down = true; f.cause = "ran"; }
void World::bot(int m, float s, float a, int t) { Bot &b = men[m]->bot; b.on = true; b.skill = s; b.aggression = a; b.target = t; b.rng.seed(m * 7919 + 17); }

static Vec3 fwd(float y) { return Vec3(std::sin(y), 0, std::cos(y)); }
static Vec3 rgt(float y) { return Vec3(-std::cos(y), 0, std::sin(y)); }
static Vec3 dirP(V2 p, float yaw) { float a = std::min(p.len(), 2.9f); V2 n = a > 1e-4f ? p * (1 / p.len()) : V2(0, 0); return fwd(yaw) * std::cos(a) + (rgt(yaw) * n.x + Vec3(0, 1, 0) * n.y) * std::sin(a); }
// where the blade really points, in the same terms the swing is asked for
static V2 realP(Vec3 b, float yaw) { float a = std::acos(clampf(b.Dot(fwd(yaw)), -1, 1)); V2 n(b.Dot(rgt(yaw)), b.GetY()); float l = n.len(); return l < 1e-4f ? V2(0, 0) : n * (a / l); }
Vec3 World::bladeBase(const Obj &w) const { return w.body[0] ? w.pose().m[0] * Vec3(0, w.base, 0) : Vec3::sZero(); }
Vec3 World::bladeTip(const Obj &w) const { return w.body[0] ? w.pose().m[0] * Vec3(0, w.tip, 0) : Vec3::sZero(); }
Vec3 World::bladeEdge(const Obj &w) const { return w.body[0] ? w.body[0]->GetRotation() * Vec3(0, 0, 1) : Vec3(0, 0, 1); }

static void pdTorque(Body *b, Quat target, float w, float maxT, float zeta = 1.f, Body *react = nullptr, float mul = 1, Vec3 ff = Vec3::sZero(), float gain = 1) { // implicit, so it never blows up
  Quat e = (target * b->GetRotation().Conjugated()).EnsureWPositive(); Vec3 ax; float an; e.GetAxisAngle(ax, an); Vec3 rel = b->GetAngularVelocity() - (react ? react->GetAngularVelocity() * .5f : Vec3::sZero()) - ff; float k = w * w, c = 2 * zeta * w; Vec3 al = (ax * an * k - rel * c) / (1 + c * DT + k * DT * DT);
  Vec3 T = b->GetInverseInertia().Inversed3x3().Multiply3x3(al) * gain; if (mul > 1) { Vec3 ab = b->GetRotation() * Vec3(0, 1, 0); float pa = T.Dot(ab), ia = 1 / std::max(1e-3f, ab.Dot(b->GetInverseInertia().Multiply3x3(ab))); T = (T - ab * pa) * mul + ab * (pa * (ia + .0022f) / ia); } float L = T.Length(); if (L > maxT) T *= maxT / L; b->AddTorque(T); if (react) react->AddTorque(T * -.3f); }
static Vec3 pdForce(Vec3 dx, Vec3 dv, float m, float w, float maxF) { float k = w * w, c = 2 * w; Vec3 F = (dx * k + dv * c) / (1 + c * DT + k * DT * DT) * m; float L = F.Length(); return L > maxF ? F * (maxF / L) : F; }

// ------------------------------------------------------------------ the swing: intent, never the result
void World::swing(Fighter &f) {
  Swing &s = f.sw; Intent &in = f.in; f.lastPhase = s.phase; float tired = (.72f + .28f * f.breath) * (1 - .30f * clampf(f.pain - .25f, 0, 1)) * (.75f + .25f * sstep(.4f, .8f, f.blood)); bool able = f.weapon && f.weapon->use != USE_SLING && f.hurl <= 0 && !in.hurl && f.hurlT > .3f && f.changing < 0 && !f.down && f.stunned <= 0 && f.func[UARM_R] > .25f && f.func[FARM_R] > .2f; bool breathOut = !inhaling(f);
  if (f.lodge.k && f.weapon) { if (in.attack && in.attack != 3) f.lodge.force -= 45; able = false; } // stuck fast: every tug works it a little looser
  if (!able) { s.phase = 0; s.type = 0; }
  if (able && in.attack && (s.phase == 0 || (s.phase == 3 && s.t > (in.attack == 1 && s.type == 1 && in.dir.x * s.dir.x + in.dir.y * s.dir.y < -.3f * in.dir.len() ? .03f : .10f))) && f.breath > .04f) {
    s = Swing(); s.type = in.attack; s.phase = in.attack == 3 ? 4 : 1; s.dir = in.dir.norm(); s.centre = in.centre; s.power = clampf(in.power, .4f, 1.2f); s.from = f.p; s.err = in.edgeErr; f.steerP = f.p; if (s.type == 1 && f.weapon->tip > 1) s.type = 2; /* a tapped spear thrusts */ if (in.attack != 3) f.breath -= (in.attack == 2 ? .055f : .085f) * s.power * (f.weapon->mass > 1.4f ? 1.2f : 1); }
  if (able && in.aim && !in.attack && s.phase == 0 && f.breath > .04f) { s = Swing(); s.type = 2; s.phase = 1; s.centre = in.centre; s.from = f.p; s.held = true; f.breath -= .055f * (f.weapon->mass > 1.4f ? 1.2f : 1); }
  if (s.held) { s.centre = in.centre; if (!in.aim || in.attack == 2) s.held = false; } // let go: it drives as soon as the arm is back
  if (s.phase == 1 && s.t == 0) { // drawing back takes as long as the way is far, and a blade already going there carries itself: a bounce, or the end of the last cut
    float Tw = s.type == 2 ? .20f / tired : (.20f + .10f * s.power) / tired; V2 e = s.type == 2 ? s.centre : s.centre * .4f + s.dir * (-1.75f - .25f * s.power), d = e - s.from; float far = d.len(); if (s.type != 2) Tw *= clampf(.35f + .65f * far / 1.7f, .45f, 1.1f);
    if (Body *wb = f.weapon->body[0]) { Vec3 tp = bladeTip(*f.weapon), ax = tp - bladeBase(*f.weapon); float L = ax.Length(); ax /= std::max(.01f, L); Vec3 v = wb->GetPointVelocity(RVec3(tp)) - f.vel; v -= ax * v.Dot(ax); V2 a = realP(ax, f.yaw), b = realP((ax + v * (DT / std::max(.3f, f.weapon->tip))).Normalized(), f.yaw), q = (b - a) * (1 / DT); float with = far > .05f ? (q.x * d.x + q.y * d.y) / far : 0; Tw *= clampf(1 - .45f * with * Tw / std::max(.2f, far), .60f, 1.15f); }
    s.wind = Tw; }
  if (in.pull && s.phase == 1) { f.breath -= .02f; s = Swing(); } // taken back; the hand stays where it got to
  if (s.phase) s.t += DT; if (s.held) s.t = std::min(s.t, s.wind * .99f);
  V2 ready(.12f, .62f); if (in.guard && !f.shield) ready = in.guardAt * .55f + V2(.1f, .35f);
  float hgt = f.weapon && f.weapon->tip > 1.0f ? 1 : 0; // long weapons are held level
  if (hgt > 0) ready = V2(.05f, .08f);
  V2 want = ready; float ext = .30f, w = 9;
  if (s.type == 1) { float Tw = s.wind; float a0 = -1.75f - .25f * s.power;
    if (s.phase == 1) { float u = clampf(s.t / Tw, 0, 1); u = u * u * (3 - 2 * u); V2 e = s.centre * .4f + s.dir * a0; f.p = s.from + (e - s.from) * u; ext = .30f + .06f * u; if (s.t >= Tw) { s.phase = 2; s.t = 0; s.s = a0; ev(EV_SWING, bladeTip(*f.weapon), Vec3::sZero(), s.power, f.id); } }
    else if (s.phase == 2) { float sp = (6.f + 95.f * s.t) * (.8f + .3f * s.power) * tired * f.muscle * (breathOut ? 1 : .93f); sp = std::min(sp, 19.f * tired); s.s += sp * DT; f.p = s.centre * (1 - .25f * sstep(.4f, 1.3f, s.s)) + s.dir * s.s; ext = .36f + .17f * sstep(-1.3f, .1f, s.s); if (s.s > 1.35f || s.t > .42f) { s.phase = 3; s.t = 0; s.from = f.p; } }
    else if (s.phase == 3) { float u = sstep(0, .30f / tired, s.t); f.p = s.from + (ready - s.from) * u; ext = .42f - .12f * u; if (s.t > .30f / tired) { s.phase = 0; s.type = 0; } }
    f.ext += (ext - f.ext) * .25f; }
  else if (s.type == 2) { float Tw = s.wind; V2 c = s.centre;
    if (s.phase == 1) { float u = sstep(0, Tw, s.t); f.p = s.from + (c - s.from) * u; ext = .30f - .16f * u; if (s.t >= Tw) { s.phase = 2; s.t = 0; ev(EV_SWING, bladeTip(*f.weapon), Vec3::sZero(), .6f, f.id); } }
    else if (s.phase == 2) { f.p = c; ext = .14f + .50f * sstep(0, .13f, s.t); if (s.t > .24f) { s.phase = 3; s.t = 0; s.from = f.p; } }
    else if (s.phase == 3) { float u = sstep(.02f, .26f, s.t); f.p = s.from + (ready - s.from) * u; ext = .60f - .30f * u; if (s.t > .28f) { s.phase = 0; s.type = 0; } }
    f.ext += (ext - f.ext) * (s.phase == 2 ? .6f : .25f); }
  else if (s.type == 3) { // held: the blade follows the hand, and pays for every change of mind
    if (in.attack != 3) { s.phase = 0; s.type = 0; } else { V2 d = in.steer - f.p; float l = d.len(), mx = 15.f * tired * f.muscle * DT; if (l > mx) d = d * (mx / l); V2 v = d * (1 / DT); f.pv = f.pv + (v - f.pv) * .16f; f.p = f.p + f.pv * DT; float spd = f.pv.len(); if (spd > 2.5f) s.dir = f.pv.norm(); ext = .34f + .18f * sstep(2, 11, spd) + .02f; f.ext += (ext - f.ext) * .2f; f.breath -= .0021f * sstep(4, 14, spd); } }
  else { V2 d = want - f.p; f.p = f.p + d * std::min(1.f, w * DT); f.ext += (ext - f.ext) * .08f; }
}

// The arm's will: an unseen hand leads, motors with human limits drag the real thing after it, and the shoulder pays.
void World::pull(Fighter &f, bool right, Vec3 at, Quat rot, float hz, float force, float torque) {
  Body *g = right ? f.ghostR : f.ghostL; auto *k = static_cast<SixDOFConstraint *>((right ? f.pullR : f.pullL).GetPtr()); if (!g || !k) return; Body *ch = f.body->body[CHEST]; auto &bi = ps->GetBodyInterfaceNoLock();
  if (!k->GetEnabled()) { bi.SetPositionAndRotation(g->GetID(), RVec3(at), rot, EActivation::Activate); k->SetEnabled(true); } else { k->GetTotalLambdaMotorTranslation(); Vec3 L = k->GetTotalLambdaMotorTranslation(), A = k->GetTotalLambdaMotorRotation(); Quat q = g->GetRotation(); L = q * L; A = q * A; if (ch) { float ll = L.Length(); if (ll > 6) L *= 6 / ll; ch->AddImpulse(-L * .7f, RVec3(f.body->pose().m[CHEST] * f.body->model->bones[right ? UARM_R : UARM_L].head)); ch->AddAngularImpulse(-A * .25f); } }
  if ((at - Vec3(g->GetPosition())).Length() > .5f) bi.SetPositionAndRotation(g->GetID(), RVec3(at), rot, EActivation::Activate); g->MoveKinematic(RVec3(at), rot, DT);
  for (int i = 0; i < 6; ++i) { auto &m = k->GetMotorSettings((SixDOFConstraint::EAxis)i); m.mSpringSettings.mFrequency = i == 4 ? hz * 7.f : hz; if (i < 3) m.SetForceLimit(std::max(0.f, force)); else m.SetTorqueLimit(std::max(0.f, torque)); } }
void World::letGo(Fighter &f, bool right) { auto &k = right ? f.pullR : f.pullL; Body *&g = right ? f.ghostR : f.ghostL; if (k) ps->RemoveConstraint(k); k = nullptr; if (g) { auto &bi = ps->GetBodyInterfaceNoLock(); BodyID id = g->GetID(); bi.RemoveBody(id); bi.DestroyBody(id); g = nullptr; } }

// What hands do all day (7.2, 13.1). Everything is a place for each hand to be, moving in time; the same muscles take them there.
static void busy(const Fighter &f, int tk, Vec3 SR, Vec3 SL, Vec3 &H, Vec3 &T, Vec3 &b) {
  Vec3 F = fwd(f.yaw), R = rgt(f.yaw), U(0, 1, 0), C = (SR + SL) * .5f; const float t = f.t + f.id * 1.713f, v = std::min(1.f, f.vel.Length() / 1.4f); auto at = [&](float r, float u, float n) { return C + R * r + U * u + F * n; }; auto cyc = [&](float s) { float x = t / s; return x - std::floor(x); }; b = (U * -1.f + F * .35f).Normalized();
  switch (tk) {
    case TK_HAMMER: { float c = cyc(1.15f), l = c < .62f ? sstep(0, .55f, c) : 1 - sstep(.62f, .76f, c); H = at(.17f, -.40f + .52f * l, .36f - .10f * l); T = at(-.14f, -.40f, .40f); b = (F * (1 - .75f * l) + U * (-.12f + 1.0f * l)).Normalized(); break; }
    case TK_STIR: { float a = t * 2.6f; H = at(.12f + .08f * std::sin(a), -.40f, .40f + .08f * std::cos(a)); T = at(-.26f, -.42f, .10f); b = (U * -1.f + F * .3f + R * (.15f * std::sin(a))).Normalized(); break; }
    case TK_CARRY: H = at(.15f, -.36f, .36f); T = at(-.15f, -.36f, .36f); break;
    case TK_DIG: { float c = cyc(2.1f), l = c < .5f ? sstep(0, .45f, c) : 1 - sstep(.5f, .72f, c); H = at(.10f + .10f * l, -.46f + .34f * l, .40f - .06f * l); T = at(-.12f + .10f * l, -.34f + .22f * l, .34f); b = (F * .7f + U * (-.7f + .8f * l)).Normalized(); break; }
    case TK_MEND: { float a = t * 2.2f; H = at(.05f + .09f * std::max(0.f, std::sin(a)), -.30f + .05f * std::cos(a), .30f); T = at(-.07f, -.32f, .30f); break; }
    case TK_TEND: { float a = t * 1.1f; H = at(.12f + .05f * std::sin(a), -.44f, .44f + .04f * std::cos(a * 1.3f)); T = at(-.14f, -.44f, .42f); break; }
    case TK_WARM: { float a = std::sin(t * .7f) * .03f; H = at(.14f, -.20f + a, .46f); T = at(-.14f, -.20f - a, .46f); break; }
    case TK_TALK: { float a = std::sin(t * .53f), g = sstep(.1f, .7f, a); H = at(.20f + .05f * std::sin(t * 3.1f) * g, -.50f + .26f * g + .04f * std::sin(t * 4.3f) * g, .06f + .24f * g); T = at(-.22f, -.50f, .04f); break; }
    case TK_WATCH: H = at(.27f, -.26f, .20f); T = at(-.22f, -.48f, .06f); b = (U + F * .06f).Normalized(); break;
    case TK_FOLD: H = at(-.08f, -.22f, .22f); T = at(.08f, -.27f, .19f); break;
    default: { float a = std::sin(f.t * 6.1f) * .20f * v; H = at(.23f, -.53f + .04f * v, .02f + a); T = at(-.23f, -.53f + .04f * v, .02f - a); b = (U * -1.f + F * (.55f + .4f * v)).Normalized(); }
  }
}
void World::arms(Fighter &f, float str) {
  Obj &o = *f.body; const Model &m = *o.model; Rig rg = rigOf(m); Body *ch = o.body[CHEST]; Mat44 cm = o.pose().m[CHEST]; Vec3 F = fwd(f.yaw), Rr = rgt(f.yaw), U(0, 1, 0);
  auto limb = [&](int ua, Vec3 target, Vec3 pole, float hz, float tq) { // two-bone reach
    int fa = ua + 1, ha = ua + 2; if (!o.body[ua] || !o.body[fa] || o.body[ua] == o.body[CHEST]) return; Vec3 S = cm * m.bones[ua].head; float a = (m.bones[ua].tail - m.bones[ua].head).Length(), b = (m.bones[fa].tail - m.bones[fa].head).Length(); Vec3 d = target - S; float L = clampf(d.Length(), .16f, (a + b) * .985f); d = d.NormalizedOr(F); float ca = clampf((a * a + L * L - b * b) / (2 * a * L), -1, 1); Vec3 n = (pole - d * pole.Dot(d)).NormalizedOr(Vec3(0, -1, 0)); Vec3 E = S + d * a * ca + n * a * std::sqrt(1 - ca * ca); Vec3 du = (E - S).Normalized(), df = (S + d * L - E).Normalized(); Vec3 h = du.Cross(df).NormalizedOr(U);
    Quat ru = aim(rg.d[ua], rg.h[ua], du, h), rf = aim(rg.d[fa], rg.h[fa], df, h); motor(f, ua, ch->GetRotation().Conjugated() * ru, hz, tq * f.func[ua] * str); motor(f, fa, o.body[ua]->GetRotation().Conjugated() * rf, hz, tq * .8f * f.func[fa] * str); (void)ha; };
  if (shooting(f, str)) return;
  Vec3 SR = cm * m.bones[UARM_R].head, SL = cm * m.bones[UARM_L].head; V2 p = f.p; f.stuck = std::max(0.f, f.stuck - DT); float sR = str * f.func[UARM_R] * f.func[FARM_R] * f.func[HAND_R] * (f.stuck > 0 ? .16f : f.lodge.k ? .55f : 1.f); bool swinging = f.sw.phase == 2 || (f.sw.phase == 4 && f.pv.len() > 4);
  // ---- sword arm
  float rest = 1 - sstep(.0f, 1.f, f.sw.phase ? 1.f : 0.f); V2 hp = p * .62f; float hl = hp.len(); if (hl > 1.45f) hp = hp * (1.45f / hl); Vec3 H = SR + dirP(hp, f.yaw) * f.ext; if (p.x < 0) H += Rr * (p.x * .11f); H += (U * -.27f + Rr * .05f - F * .02f) * rest * .9f; if (f.weapon && f.weapon->tip > 1) H += U * -.08f;
  Vec3 TL = SL, tb, tpole; const int tk = f.sw.phase || f.hold.b || f.in.guard || f.in.attack ? 0 : f.in.task; if (tk) busy(f, tk, SR, SL, H, TL, tb); /* at work, or at rest */ if (f.load >= 0) { Vec3 s = objs[f.load]->centre; H = s + Rr * .12f - U * .05f; TL = s - Rr * .12f - U * .05f; } else if (f.tipping >= 0 && pots[f.tipping].obj >= 0) { const Pot &q = pots[f.tipping]; Quat r = objs[q.obj]->body[0]->GetRotation(); H = q.at + r * Vec3(-.12f, .06f, -.20f); TL = q.at + r * Vec3(.12f, .06f, -.20f); }
  Vec3 pole = (U * -1.f + Rr * .75f - F * .25f); if (tk == TK_EASE) pole = -F + Rr * .25f; if (p.y > .9f) pole = Rr + U * .1f - F * .3f; if (p.x < -.5f) pole = U * -.6f + Rr * .35f + F * .4f; Body *hr = o.body[HAND_R];
  if (hr && f.weapon && f.weapon->body[0]) { Body *wb = f.weapon->body[0];
    V2 q = p + f.sw.dir * .06f; Vec3 b = dirP(p, f.yaw), e = dirP(q, f.yaw) - b; e = (e - b * e.Dot(b)).NormalizedOr(Rr); if (f.sw.type == 2 || !f.sw.phase) { e = (f.sw.phase ? U * -.4f + Rr * -.9f : U * -1.f + F * .4f); e = (e - b * e.Dot(b)).NormalizedOr(Rr); } if (f.sw.err != 0 && f.sw.phase) e = Quat::sRotation(b, f.sw.err) * e;
    if (tk) { b = tb; e = (std::abs(b.GetY()) > .8f ? F : U * -1.f); e = (e - b * e.Dot(b)).NormalizedOr(Rr); } Vec3 cur = wb->GetRotation() * Vec3(0, 0, 1); (void)cur; /* the true edge leads, always */ f.wantB = b; f.wantE = e; Quat t = Mat44(Vec4(b.Cross(e), 0), Vec4(b, 0), Vec4(e, 0), Vec4(0, 0, 0, 1)).GetQuaternion().Normalized();
    limb(UARM_R, H + t * (f.q0R.Conjugated() * f.wristR), pole, 5.5f, 95); // the wrist goes where the sword needs it
    f.dbgH = H; pull(f, true, H, t, swinging ? 13.f : 7.f, 650 * sR, 130 * sR); }
  else limb(UARM_R, H, pole, 5.5f, 95);
  if (hr) motor(f, HAND_R, Quat::sIdentity(), 1.5f, f.weapon ? -1 : 2.f * str); // a gripping hand goes where the hilt goes
  // ---- shield arm
  float sL = str * f.func[UARM_L] * f.func[FARM_L] * f.func[HAND_L]; Vec3 T; Vec3 poleL = U * -1.f - Rr * .6f - F * .1f;
  if (f.shield && f.shield->body[0]) { bool g = f.in.guard; /* staggered, you can still cover up, only weaker: one cut must not lock you out of the fight */ V2 q = g ? f.in.guardAt : V2(-.35f, -.12f); f.gp = f.gp + (q - f.gp) * std::min(1.f, (g ? 15.f : 6.f) * DT * str); float big = f.shield->model->meta["h"].f(1) > .9f ? 1 : 0; float reach = g ? .42f : .33f; if (f.sw.phase == 2) reach -= .07f; float bash = f.bashT < .16f ? -.12f : f.bashT < .34f ? .30f : 0; reach += bash;
    Vec3 C = (SL + SR) * .5f; Vec3 d = dirP(V2(f.gp.x * .7f, f.gp.y * .62f), f.yaw); T = C + d * reach - Rr * .10f * (1 - sstep(0, .5f, f.gp.x)) + U * (-.16f - .10f * big * (1 - sstep(0, .6f, f.gp.y))); Vec3 z = dirP(V2(f.gp.x * .62f - .12f, f.gp.y * .30f + .06f), f.yaw); Vec3 y = U + Rr * (-.10f + .35f * f.gp.x * (big ? .4f : 1)); y = (y - z * y.Dot(z)).Normalized(); 
    Quat ts = Mat44(Vec4(y.Cross(z), 0), Vec4(y, 0), Vec4(z, 0), Vec4(0, 0, 0, 1)).GetQuaternion().Normalized(); pull(f, false, T, ts, bash > 0 ? 11.f : 6.5f, (bash > 0 ? 950.f : 600.f) * sL, (f.heldHow == 2 && time - f.heldT < .05f ? 24 : 90) * sL); /* one fist round a centre grip cannot stop the rim being turned */ T += ts * (f.q0L.Conjugated() * f.wristL); }
  else T = SL + F * .30f - Rr * .02f + U * (-.20f) + (f.in.guard ? U * .14f + F * .06f : Vec3::sZero());
  float hzL = 5, tqL = 85; if ((tk || f.load >= 0 || f.tipping >= 0 || f.winding >= 0) && !f.shield) { T = TL; if (f.load >= 0 || f.tipping >= 0 || f.winding >= 0) { hzL = 7; tqL = 110; } if (tk == TK_EASE) poleL = -F - Rr * .25f; } else if (!f.shield) { if (f.hold.b || f.hold.reaching) { T = f.hold.to; hzL = f.hold.b ? 4 : 7; tqL = f.hold.b ? 55 : 110; } else if (f.bashT < .34f) { T = SL + Rr * .05f + F * (f.bashT < .14f ? .16f : .62f) + U * .02f; hzL = 9; tqL = 170; } }
  limb(UARM_L, T, poleL, hzL, tqL); motor(f, HAND_L, Quat::sIdentity(), 2, f.shield ? -1 : 3 * str);
}

void World::legs(Fighter &f) {
  Obj &o = *f.body; const Model &m = *o.model; Rig rg = rigOf(m); if (!o.body[PELVIS]) return; Mat44 pm = o.pose().m[PELVIS]; Body *pb = o.body[PELVIS]; Vec3 F = fwd(f.yaw), Rr = rgt(f.yaw), U(0, 1, 0); Vec3 pp = Vec3(pb->GetCenterOfMassPosition()); Vec3 v = pb->GetLinearVelocity(); v.SetY(0); float sp = v.Length(); float gy = floorAt(pp, .1f);
  bool run = f.in.sprint && sp > 2.6f; float wide = run ? .08f : .15f, stag = run ? 0 : .17f; if (f.kickT > .5f && f.kickT < 1) f.kickT = 9;
  for (int s = 0; s < 2; ++s) { auto &q = f.foot[s]; auto &k = f.foot[1 - s]; int th = s ? THIGH_R : THIGH_L, sh = th + 1, ft = th + 2; float sd = s ? 1.f : -1.f; Vec3 home = pp + Rr * sd * wide + F * (s ? -stag : stag) - F * .02f; home.SetY(gy); Vec3 want = home + v * (run ? .15f : .11f);
    if (q.t < 1) { q.t += DT / q.dur; Vec3 ahead = home + v * (q.dur * (1 - q.t) + (run ? .13f : .09f)); q.to = lerp(q.to, ahead, .3f); if (q.t >= 1) { q.t = 1; q.pos = q.to; q.pos.SetY(floorAt(q.pos, .6f)); ev(EV_STEP, q.pos, v, .3f + sp * .3f, f.id, s); } }
    else { Vec3 d = want - q.pos; d.SetY(0); Vec3 d2 = home + v * .11f - k.pos; d2.SetY(0); float lim = .16f + .07f * sp, dl = d.Length(); bool late = dl > .62f; if (dl > lim && (k.t >= 1 || (late && k.t > .55f)) && (dl >= d2.Length() - .02f) && f.kickT > .5f) { q.t = 0; q.from = q.pos; q.to = want; q.dur = clampf(.32f - .045f * sp - .22f * std::max(0.f, dl - .45f), .11f, .32f); } } /* turned about, or shoved: the feet hurry to get back under the hips */
    Vec3 at = q.pos; float roll = 0; if (q.t < 1) { float u = q.t * q.t * (3 - 2 * q.t); at = lerp(q.from, q.to, u) + U * (std::sin(q.t * 3.1416f) * (.07f + .035f * std::min(sp, 4.f))); roll = std::sin(q.t * 3.1416f) * -.35f; }
    at += U * .085f; bool kick = s == 1 && f.kickT < .5f && !f.footDo; if (s == 1 && f.kickT < .5f && f.footDo) { // low: across behind his leg, or straight down with the weight of the body on it
      float u = f.kickT; Vec3 c, e, g(pp.GetX(), gy, pp.GetZ()); if (f.footDo == 1) { c = g + F * .56f + Rr * .36f + U * .13f; e = g + F * .80f - Rr * .30f + U * .12f; } else { float fw = clampf(f.in.centre.x == 0 ? .42f : .42f, .2f, .7f); c = g + F * fw + U * .52f; e = g + F * (fw + .04f) + U * .02f; }
      at = u < .17f ? lerp(q.pos + U * .1f, c, sstep(0, .17f, u)) : u < .32f ? lerp(c, e, sstep(.17f, .27f, u)) : lerp(e, home + U * .08f, sstep(.32f, .5f, u)); roll = f.footDo == 1 ? .2f : -.2f; q.pos = home;
      if (o.body[ft] && u > .02f && u < .34f) { Vec3 fp = Vec3(o.body[ft]->GetCenterOfMassPosition()), fo = pdForce(at - fp, -(o.body[ft]->GetLinearVelocity() - v), f.footDo == 2 ? 12.f : 8.f, 28.f, (f.footDo == 2 && u > .17f ? 1600.f : 900.f) * f.func[th] * f.muscle); o.body[ft]->AddForce(fo); pb->AddForce(-fo * .6f); } }
    if (kick) { float u = f.kickT; Vec3 c = pp + F * .28f + U * .05f, e = pp + F * .98f + U * (.06f + f.in.centre.y * .4f); at = u < .17f ? lerp(q.pos + U * .1f, c, sstep(0, .17f, u)) : u < .30f ? lerp(c, e, sstep(.17f, .25f, u)) : lerp(e, home + U * .1f, sstep(.30f, .5f, u)); roll = -.7f; q.pos = home; if (o.body[ft] && u > .15f && u < .32f) { Vec3 fp = Vec3(o.body[ft]->GetCenterOfMassPosition()); Vec3 fo = pdForce(at - fp, -(o.body[ft]->GetLinearVelocity() - v), 5, 26, 900 * f.func[th]); o.body[ft]->AddForce(fo); pb->AddForce(-fo * .6f); } }
    if (!o.body[th] || !o.body[sh]) continue; Vec3 S = pm * m.bones[th].head; float a = (m.bones[th].tail - m.bones[th].head).Length(), b = (m.bones[sh].tail - m.bones[sh].head).Length(); Vec3 d = at - S; float L = clampf(d.Length(), .25f, (a + b) * .995f); d = d.NormalizedOr(U * -1.f); float ca = clampf((a * a + L * L - b * b) / (2 * a * L), -1, 1); Vec3 pole = F + Rr * sd * .22f; Vec3 n = (pole - d * pole.Dot(d)).NormalizedOr(F); Vec3 E = S + d * a * ca + n * a * std::sqrt(std::max(0.f, 1 - ca * ca)); Vec3 dt = (E - S).Normalized(), ds = (S + d * L - E).Normalized(); Vec3 h = -Rr; // knee hinge
    Quat rt = aim(rg.d[th], rg.h[th], dt, h), rs = aim(rg.d[sh], rg.h[sh], ds, h); float hz = 5 + 4 * sstep(1.2f, 3.5f, sp), str = f.support; /* stiff legs rock the hips of someone standing still, and they sway like a drunk */ motor(f, th, pb->GetRotation().Conjugated() * rt, hz, 420 * f.func[th] * str); motor(f, sh, o.body[th]->GetRotation().Conjugated() * rs, hz, 340 * f.func[sh] * f.func[th] * str);
    if (o.body[ft]) { Quat rf = Quat::sRotation(U, f.yaw + sd * -.22f) * Quat::sRotation(Vec3(1, 0, 0), -roll); motor(f, ft, o.body[sh]->GetRotation().Conjugated() * rf, 9, 90 * f.func[ft] * str); } }
}

void World::drive(Fighter &f) {
  Obj &o = *f.body; f.t += DT; f.kickT += DT; f.bashT += DT; f.stunned = std::max(0.f, f.stunned - DT); f.howlT += DT; f.fear = std::max(0.f, f.fear - DT * .035f); f.shook = std::max(0.f, f.shook - DT * 4); f.lungs += DT * (.28f + .75f * (1 - f.breath)); if (f.lungs >= 1) f.lungs -= 1; if (f.sw.phase == 2 && f.lungs < .5f && f.sw.t < .02f) f.lungs = .5f; /* a blow drives the air out */ Body *pb = o.body[PELVIS], *cb = o.body[CHEST], *ab = o.body[ABDOMEN]; if (!pb || !cb) { if (!f.dead) kill(f, "cut in two", f.killer); return; }
  Vec3 U(0, 1, 0); o.centre = Vec3(cb->GetCenterOfMassPosition()); f.vel = pb->GetLinearVelocity(); f.breath = std::min(1.f, f.breath + DT * (f.climb ? 0 : f.in.sprint && f.in.move.len() > .3f ? -.06f : f.sw.phase ? .02f : .080f) * (.4f + .6f * f.blood) * (1 - .5f * f.fear)); f.balance = std::min(1.f, f.balance + DT * .75f * (.4f + .6f * f.breath) * (1 - .3f * f.fear));
  float legsOk = std::min(1.f, .5f * (f.func[THIGH_L] * f.func[SHIN_L] + f.func[THIGH_R] * f.func[SHIN_R]) + .5f * std::min(f.func[THIGH_L] * f.func[SHIN_L], f.func[THIGH_R] * f.func[SHIN_R])); f.muscle = (.35f + .65f * f.blood) * (1 - .35f * clampf(f.pain, 0, 1));
  auto rest = [&] { release(f); for (auto *k : {f.pullR.GetPtr(), f.pullL.GetPtr()}) if (k) k->SetEnabled(false); };
  if (f.dead) { rest(); f.deadT += DT; float limp = 1 - sstep(0, .5f, f.deadT); for (int i = 1; i < 16; ++i) motor(f, i, Quat::sIdentity(), 1.5f, limp > .02f ? 12 * limp : 0); return; }
  float up = (cb->GetRotation() * U).Dot(U); Vec3 pp = Vec3(pb->GetCenterOfMassPosition()); float gy = floorAt(pp, .1f); if (f.gnd > -90 && !f.climb && !f.down && f.upT > .5f && gy > f.gnd + .52f) gy = f.gnd; else f.gnd = gy; /* a knee's height is a step; a wall is a climb */ float h = pp.GetY() - gy;
  if (std::abs(gy - f.flo) > .9f) f.flo = f.flo0 = gy; f.flo = f.flo + (gy - f.flo) * std::min(1.f, DT * 14); f.gv += ((f.flo - f.flo0) / DT - f.gv) * std::min(1.f, DT * 10); f.flo0 = f.flo; f.gv = clampf(f.gv, -2.4f, 2.4f); f.air = h < f.stand * 1.2f ? 0 : f.air + DT; // stairs: the hips glide with the slope under them
  if (!f.down && f.upT > 1.2f && !f.climb && (f.balance <= .02f || up < .5f || legsOk < .32f || pp.GetY() - f.flo < f.stand * .55f || f.blood < .55f)) fall(f, legsOk < .32f ? "leg" : f.balance <= .02f ? "balance" : "tipped");
  if (f.down) { rest(); f.downT += DT; f.support = 0; f.sw = Swing(); f.pv = V2(); for (int i = 1; i < 16; ++i) motor(f, i, i == HEAD ? Quat::sRotation(Vec3(1, 0, 0), .25f) : i == SHIN_L || i == SHIN_R ? Quat::sRotation(Vec3(1, 0, 0), .5f) : Quat::sIdentity(), 2.2f, (i <= HEAD ? 45.f : 26.f) * f.muscle);
    f.lame = f.blood < .5f || legsOk < .32f; if (f.lame) { f.pain += DT * .02f; return; } float need = .75f + f.pain * 1.1f + (1 - f.breath) * .6f; if (f.downT > need && f.vel.Length() < 1.2f) { f.down = false; f.upT = 0; f.balance = .65f; f.stunned = .5f; ev(EV_GETUP, pp, U, 1, f.id); for (auto &q : f.foot) { q.t = 1; } f.foot[0].pos = pp - rgt(f.yaw) * .15f; f.foot[1].pos = pp + rgt(f.yaw) * .15f; f.foot[0].pos.SetY(gy); f.foot[1].pos.SetY(gy); } return; }
  if (climb(f)) return; f.upT += DT; float rise = sstep(0, 1.0f, f.upT); float dy = f.in.yaw - f.yaw; while (dy > 3.14159f) dy -= 6.28319f; while (dy < -3.14159f) dy += 6.28319f; float turn = (f.sw.phase == 2 ? 3.2f : 8.5f) * DT * f.muscle * legsOk * rise; f.yaw += clampf(dy, -turn, turn);
  float bal = sstep(.0f, .55f, f.balance); f.support = rise * (.35f + .65f * bal) * (.35f + .65f * legsOk); bool grounded = f.air < .3f && h < f.stand * 1.5f; float sup = grounded ? f.support : 0;
  // ---- a leg taken from under him: he has one foot left, and his weight and his own way carry him past it, as in lever()
  float M = f.mass, gone = 0; int left = 0; for (int s = 0; s < 2; ++s) { auto &q = f.foot[s]; if (q.t >= 1) q.gone = 0; if (q.gone > gone) { gone = q.gone; left = 1 - s; } } Vec3 tip = Vec3::sZero();
  if (gone > 0) { auto &k = f.foot[left]; Vec3 q = pp * .45f + Vec3(cb->GetCenterOfMassPosition()) * .55f + f.vel * .30f - (k.t < 1 ? k.to : k.pos); q.SetY(0); float l = q.Length(), past = l - .11f; if (past > 0) { f.balance -= gone * std::min(past / .32f, 3.5f) * .95f * DT; tip = U.Cross(q / l) * (gone * M * 9.81f * std::min(past, .6f)); } }
  float hook = f.footDo == 1 && f.kickT < .42f ? sstep(0, .16f, f.kickT) * (1 - sstep(.30f, .42f, f.kickT)) : 0; /* to hook a leg low and far off he sinks on the one he stands on, and his hip goes after the foot */
  // ---- weight carried by the legs
  float crouch = f.in.crouch ? .78f : 1.f - .30f * clampf(f.in.low, 0, 1); float target = f.stand * crouch * (.42f + .58f * rise) - .09f * hook - (f.sw.phase == 2 ? .03f : 0) - .05f * (1 - legsOk) - .012f * std::sin(f.t * 1.9f); float ey = target - (pp.GetY() - f.flo) + f.gv * .06f; for (int i = 0; i < 16; ++i) if (o.body[i]) o.body[i]->AddForce(U * (9.81f * o.body[i]->GetMotionProperties()->GetInverseMass() > 0 ? 9.81f * sup / o.body[i]->GetMotionProperties()->GetInverseMass() : 0));
  if (f.weapon && f.weapon->body[0]) f.weapon->body[0]->AddForce(U * 9.81f * f.weapon->mass * sup);
  float ay = clampf(ey * 190 - (f.vel.GetY() - f.gv) * 24, -7, 26); pb->AddForce(U * (M * ay * sup));
  // ---- going where you mean to
  Vec3 wish(f.in.move.x, 0, f.in.move.y); float ml = wish.Length(); if (ml > 1) wish /= ml; float fw = wish.Dot(fwd(f.yaw)); float mx = f.in.sprint && fw > .5f ? 5.4f : f.in.crouch ? 1.2f : (fw > -.1f ? 2.7f : 2.0f); if (f.sw.phase == 2 || f.sw.phase == 1) mx = std::min(mx, 2.4f); if (f.in.guard) mx = std::min(mx, 2.0f); if (f.gv < -.45f) mx = std::min(mx, f.in.sprint ? 3.0f : 1.7f); /* nobody marches down a steep stair */ mx *= f.muscle * legsOk * (.75f + .25f * f.breath) * rise * (f.stunned > 0 ? .4f : 1);
  Vec3 vt = wish * mx; if (f.sw.phase == 2 && f.sw.t < .16f) vt += fwd(f.yaw) * 1.1f * f.sw.power; if (f.sw.type == 2 && f.sw.phase == 2) vt += fwd(f.yaw) * 1.3f; if (f.kickT > .15f && f.kickT < .3f) vt += fwd(f.yaw) * .9f; if (f.bashT > .12f && f.bashT < .34f) vt += fwd(f.yaw) * 2.2f; Vec3 dv = vt - f.vel; dv.SetY(0); float amax = (f.in.sprint ? 13.f : 17.f) * (.25f + .75f * bal); Vec3 a = dv * 11; float al = a.Length(); if (al > amax) a *= amax / al; pb->AddForce(a * M * .7f * sup); cb->AddForce(a * M * .3f * sup);
  // ---- staying upright, hips and shoulders into the blow
  float twist = f.in.task ? 0.f : f.shield ? .30f : .12f; float px = clampf(f.p.x, -1.6f, 1.6f); if (f.sw.phase && f.sw.type != 2) twist += px * .42f; if (f.sw.type == 2) twist += f.sw.phase == 2 ? -.75f : .35f; if (f.bashT < .4f) twist += f.bashT < .16f ? -.3f : .55f; if (f.shield && f.shield->use == USE_BOW) twist = 1.15f * f.farUp + (f.in.task ? 0 : .12f); else if (f.whirl > 0) twist = .5f; else if (f.hurl > 0) twist = .75f * sstep(0, .2f, f.hurl); else if (f.hurlT < .3f) twist = .75f - 1.45f * sstep(0, .1f, f.hurlT); Vec3 rel = f.vel; float lf = clampf(rel.Dot(fwd(f.yaw)) * .035f + a.Dot(fwd(f.yaw)) * .006f, -.12f, .3f), ls = clampf(rel.Dot(rgt(f.yaw)) * .025f + a.Dot(rgt(f.yaw)) * .004f, -.12f, .12f); float bend = f.sw.phase == 2 ? .16f + .08f * std::max(0.f, -f.sw.dir.y) : f.sw.phase == 1 ? -.05f : .07f; if (f.kickT < .4f) bend = f.footDo ? -.05f : -.18f; if (f.hold.b) { V2 q = f.in.haul; float l = q.len(); if (l > 1) q = q * (1 / l); lf += clampf(q.y, -1, 1) * .20f; ls += q.x * .16f; } /* he leans into the pull, or a man with his feet set would drag him off them */ bend += .25f * (1 - rise) + (f.in.task == TK_TEND ? .34f : f.in.task == TK_DIG ? .30f : f.in.task == TK_STIR ? .14f : 0);
  auto lean = [&](float yaw, float k) { Vec3 ax = rgt(f.yaw) * -(lf * k + bend * k) + fwd(f.yaw) * (ls * k); return (ax.LengthSq() > 1e-8f ? Quat::sRotation(ax.Normalized(), ax.Length()) : Quat::sIdentity()) * Quat::sRotation(U, yaw); };
  float tw = 20 + 24 * bal, kp = f.support * (grounded ? 1.f : std::max(0.f, 1 - f.air * 1.3f)); /* a jump down is not a fall */ float hip = .5f * hook, firm = 3 - 2 * gone; kp *= 1 - .6f * gone; /* three times their own weight, for the arms, the gear and the pull of the legs hang on them; but that strength is braced against two legs */ pdTorque(pb, lean(f.yaw - twist * .45f + hip, .35f), tw, 900 * kp, 1, nullptr, 1, Vec3::sZero(), firm); pdTorque(cb, lean(f.yaw - twist, 1.f), tw, 800 * kp, 1, nullptr, 1, Vec3::sZero(), firm); if (gone > 0) cb->AddTorque(tip); motor(f, ABDOMEN, Quat::sRotation(U, -twist * .25f - hip * .5f), 9, 300 * sup + 20); motor(f, CHEST, Quat::sRotation(U, -twist * .3f - hip * .5f), 9, 300 * sup + 20); if (o.body[HEAD]) { Quat look = Quat::sRotation(U, f.yaw) * Quat::sRotation(Vec3(1, 0, 0), .06f - clampf(f.in.centre.y, -.5f, .5f) * .5f); motor(f, HEAD, cb->GetRotation().Conjugated() * look, 6, 45 * f.muscle); } (void)ab;
  if ((f.in.kick || f.in.trip || f.in.stomp) && f.kickT > .9f && f.breath > .08f && !f.sw.phase && legsOk > .8f && f.balance > .5f) { f.kickT = 0; f.footDo = f.in.kick ? 0 : f.in.trip ? 1 : 2; f.breath -= .07f; } if (f.in.bash && !f.hold.b && f.func[HAND_L] > .2f && f.bashT > .8f && f.breath > .08f && !f.sw.phase) { f.bashT = 0; f.breath -= .07f; }
  if (f.kickT > .16f && f.kickT < .32f && !f.footDo) shoveLadders(f);
  if (f.in.change) { change(f.id, f.in.change - 1); f.in.change = 0; } if (f.in.cast) { drop(f, f.in.cast == 2); f.in.cast = 0; } if (f.in.howl && f.howlT > 3.5f && f.breath > .3f) { f.howlT = 0; f.breath -= .12f; ev(EV_SHOUT, o.centre, fwd(f.yaw), 1.2f, f.id); for (auto &m : men) if (m->side != f.side && !m->dead) { float r = (m->body->centre - o.centre).Length(); if (r < 12) m->fear = std::min(1.f, m->fear + .30f * (1 - r / 12)); } }
  if (f.in.rattle && f.howlT > .9f && f.weapon && !f.sw.phase) { f.howlT = 0; ev(EV_RATTLE, bladeBase(*f.weapon), U, .5f, f.id); for (auto &m : men) if (m->side != f.side && !m->dead) { float r = (m->body->centre - o.centre).Length(); if (r < 14) m->fear = std::min(.6f, m->fear + .045f * (1 - r / 14)); } } /* the bronze ball on the butt of the spear */
  hands(f); swing(f); arms(f, f.muscle * rise * (f.stunned > 0 ? .45f : 1)); legs(f);
}

void World::fall(Fighter &f, const char *why) { if (f.down) return; (void)why;
#ifdef LAMP_TESTS
  if (getenv("DBG")) printf("    man %d falls: %s, hips %.2f over the floor, balance %.2f, tilt %.2f, speed %.1f\n", f.id, why, f.body->centre.GetY() - f.gnd, f.balance, (f.body->body[CHEST] ? (f.body->body[CHEST]->GetRotation() * Vec3(0, 1, 0)).GetY() : 0), f.vel.Length());
#endif
  if (f.climb || f.slung) { f.climb = 0; f.climbT = 0; stow(f, false); } f.down = true; f.downT = 0; f.balance = 0; if (f.body->body[PELVIS]) ev(EV_FALL, Vec3(f.body->body[PELVIS]->GetCenterOfMassPosition()), f.vel, 1, f.id); }
void World::kill(Fighter &f, const std::string &why, int by) { if (f.dead) return; if (f.climb || f.slung) { f.climb = 0; stow(f, false); } release(f); freeBlade(f); f.dead = true; f.down = true; f.cause = why; f.killer = by; ev(EV_DEATH, f.body->centre, Vec3::sZero(), 1, f.id, by); for (auto &r : rides) if (r.worn && r.onto == f.body->id) objs[r.obj]->owner = -1; /* it hangs there for whoever wants it */ if (rng() % 3) drop(f, true); }
void World::drop(Fighter &f, bool weapon) { Obj *&w = weapon ? f.weapon : f.shield; auto &g = weapon ? f.gripR : f.gripL; letGo(f, weapon); if (weapon) freeBlade(f); if (!w) return; if (g) ps->RemoveConstraint(g); g = nullptr; if (w->body[0]) { ps->GetBodyInterfaceNoLock().SetObjectLayer(w->body[0]->GetID(), L_DEBRIS); w->body[0]->SetAllowSleeping(true); w->body[0]->SetCollisionGroup(CollisionGroup()); } w->owner = -1; ev(EV_DROP, w->centre, Vec3::sZero(), 1, f.id); w = nullptr; }

// ------------------------------------------------------------------ steel meets the world
static float effMass(const Body *b, Vec3 p, Vec3 n) { if (!b || b->IsStatic()) return 1e6f; Vec3 r = p - Vec3(b->GetCenterOfMassPosition()); Vec3 c = r.Cross(n); return 1.f / (b->GetMotionProperties()->GetInverseMass() + c.Dot(b->GetInverseInertia().Multiply3x3(c))); }

void World::carve(const std::vector<Hit> &h, size_t k, Vec3 n, int by, float used, int bone) {
    std::vector<Hit> cut(h.begin(), h.begin() + k); std::vector<int> who; for (auto &q : cut) if (std::find(who.begin(), who.end(), q.obj) == who.end()) who.push_back(q.obj);
    for (int id : who) { Obj &t = *objs[id]; std::vector<Hit> mine; int solid = 0; for (auto &q : cut) if (q.obj == id) mine.push_back(q); size_t fl = 0; Vec3 fp = mine[0].p; int fm = t.model->pal[mine[0].pal].mat;
      if (t.fighter >= 0) wound(*men[t.fighter], t, mine, mine.size(), n, by, used);
      for (auto &q : mine) { Part &P = t.vol.parts[q.part]; Chunk *ch = P.edit(q.vox / CV); int vi = q.vox % CV; const Material &mm = mats.m[t.model->pal[q.pal].mat]; if (!mm.soft) ++solid; if (mm.flesh && !fl) { fl = 1; fp = q.p; fm = t.model->pal[q.pal].mat; } if (ch->pal[vi]) { ch->pal[vi] = 0; --ch->count; } int cx = q.vox / CV % P.c[0], cy = q.vox / CV / P.c[0] % P.c[1], cz = q.vox / CV / P.c[0] / P.c[1]; int x = cx * 16 + (vi & 15), y = cy * 16 + (vi >> 4 & 15), z = cz * 16 + (vi >> 8); t.vol.touch(q.part, x, y, z);
        if ((mm.flesh || mm.bone) && t.kind == 1) for (int j = 0; j < 5; ++j) { uint32_t u = rng(); int R = P.v < .005f ? 7 : 5; int a = x + (int)(u % (2 * R + 1)) - R, b = y + (int)(u / 32 % (2 * R + 1)) - R - 1, c2 = z + (int)(u / 1024 % (2 * R + 1)) - R; if (P.get(a, b, c2)) { Chunk *s = P.edit(P.ci(a >> 4, b >> 4, c2 >> 4)); uint8_t &sv = s->stain[Part::vi(a, b, c2)]; sv = (uint8_t)std::min(255, sv + 150); P.ch[P.ci(a >> 4, b >> 4, c2 >> 4)]->labOk = false; } } }
      float area = 0; for (auto &q : mine) area += t.vol.parts[q.part].v * t.vol.parts[q.part].v; if (area > .00004f) { ev(fl ? EV_CUT : mats.m[fm].sound >= 4 && mats.m[fm].sound <= 5 ? EV_ARMOR : t.kind == 3 ? EV_SHIELD : EV_THUMP, fp, n, area * 1e4f, by, t.fighter >= 0 ? t.fighter : t.kind == 3 && t.owner >= 0 ? t.owner : -1 - t.id, fm, bone); if (fl) ++stats.cuts; if (fl && by >= 0 && t.fighter >= 0 && time - men[by]->bot.withT < .9f) { for (auto &hb : men[by]->habits) if (hb.partner == men[by]->bot.with) { ++hb.worked; break; } men[by]->bot.withT = -9; } }
      if (solid > 6) apart(t, n, by); }
}
void World::strike(Obj &w, const Sweep &sw, bool thrust) {
  auto &h = im->hits; h.clear(); Vec3 c = (sw.a0 + sw.b0 + sw.a1 + sw.b1) * .25f; float r = std::max((sw.b0 - c).Length(), std::max((sw.a0 - c).Length(), (sw.b1 - c).Length())); size_t nobj = objs.size();
  bool meant = w.owner < 0 || men[w.owner]->sw.phase == 2 || men[w.owner]->sw.phase == 4; if (w.owner >= 0 && (men[w.owner]->climb || men[w.owner]->lodge.k)) return;
  for (size_t i = 0; i < nobj; ++i) { Obj &o = *objs[i]; if (o.kind >= 5 && !meant) continue; /* a sword at rest does not saw at gates and ladders */ if (!meant && o.fighter >= 0 && o.fighter < (int)men.size() && men[o.fighter]->side == men[w.owner]->side) continue; /* and people carry a blade with care among their own */ if (!o.alive || &o == &w || o.kind == 2 || o.kind == 4 || o.kind == 9 || !o.body[o.alias[0]]) { if (!(o.alive && o.kind == 1)) continue; } if (w.owner >= 0 && (o.fighter == w.owner || o.owner == w.owner)) continue; if ((o.centre - c).Length() > o.radius + r) continue; if (!o.index) { auto &x = im->index[o.model]; if (!x) x = std::make_unique<SweepIndex>(o.model->vol); o.index = x.get(); } sweepFast(*o.index, o.vol, o.pose(), sw, o.id, h); }
  if (h.empty()) return; std::sort(h.begin(), h.end(), [](const Hit &a, const Hit &b) { return a.s != b.s ? a.s < b.s : a.vox < b.vox; });
  Body *wb = w.body[0]; Hit H0 = h[0]; Obj &o = *objs[H0.obj]; auto boneOf = [&](const Hit &q) { return objs[q.obj]->vol.parts[q.part].ch[q.vox / CV]->bn[q.vox % CV] & 15; }; int bone = boneOf(H0); Body *tb = o.body[o.alias[bone]]; Vec3 p = H0.p; Vec3 v = wb->GetPointVelocity(RVec3(p)) - (tb ? tb->GetPointVelocity(RVec3(p)) : Vec3::sZero()); Vec3 bl = (bladeTip(w) - bladeBase(w)).Normalized(), e = bladeEdge(w); Vec3 vp = thrust ? bl * std::max(0.f, v.Dot(bl)) : v - bl * v.Dot(bl); float sp = vp.Length(); if (sp < .15f) return; Vec3 n = vp / sp;
  float align = thrust ? 1.f : std::abs(n.Dot(e)); Fighter *me = w.owner >= 0 ? men[w.owner].get() : nullptr; Vec3 pax = bladeBase(w) + bl * (p - bladeBase(w)).Dot(bl); float mw0 = effMass(wb, pax, n), mw = mw0 * (me ? 1.7f : 1.f); if (thrust && me) mw = 4.5f; float mt = tb ? effMass(tb, p, n) * (o.fighter >= 0 ? 3.f : 1.f) : 1e6f; float mu = 1 / (1 / mw + 1 / mt); float E = .5f * mu * sp * sp; stats.maxSpeed = std::max(stats.maxSpeed, (double)sp);
  bool live = me && !me->dead && (me->sw.phase == 2 || (me->sw.phase == 4 && sp > 3)); bool inside = H0.s < .06f;
  if (!live && inside) { // drawing the blade out of whatever it went into: it drags, it doesn't saw
    Vec3 tv = tb ? tb->GetPointVelocity(wb->GetCenterOfMassPosition()) : Vec3::sZero(), tw = tb ? tb->GetAngularVelocity() : Vec3::sZero(); wb->SetLinearVelocity(tv + (wb->GetLinearVelocity() - tv) * .80f); wb->SetAngularVelocity(tw + (wb->GetAngularVelocity() - tw) * .80f); return; }
  if (live) E += (thrust ? 420.f : 240.f) * me->muscle * sp * DT; bool sharp = align > .78f && (thrust || w.edges > 0) && sp > (live ? 2.f : 5.f); if (!live) E *= .5f; size_t k = 0; float used = 0; float inv = 1.f / (1.24f * std::max(.35f, align * align * align)); if (thrust) inv = 1.f / 1.24f / w.point;
  if (sharp) for (; k < h.size(); ++k) { const Hit &q = h[k]; const Part &P = objs[q.obj]->vol.parts[q.part]; const Material &m = mats.m[objs[q.obj]->model->pal[q.pal].mat]; float cst = m.cut * P.v * P.v * inv; if (thrust && m.name == "mail") cst *= .45f; if (used + cst > E) break; used += cst; }
  bool blocked = k < h.size(); const Hit &st = blocked ? h[k] : h.back(); const Material &sm = mats.m[objs[st.obj]->model->pal[st.pal].mat]; const Material &m0 = mats.m[o.model->pal[H0.pal].mat]; float left = std::max(0.f, E - used), v1 = blocked ? 0 : std::sqrt(2 * left / mu); if (blocked) v1 = std::max(0.f, sp * .15f * clampf(st.s, 0, 1)); v1 = std::min(v1, sp); float rest = blocked && (sm.sound == 4 || sm.sound == 5 || sm.sound == 6 || !sharp) ? .22f : 0; Vec3 J = n * (mu * (sp - v1) * (1 + rest)); float jm = J.Length(), jcap = 26; if (jm > jcap) J *= jcap / jm; Vec3 bb = bladeBase(w); float share = me ? clampf(mw0 / mw, .1f, 1.f) : 1; wb->AddImpulse(-J * share, RVec3(bb + bl * (p - bb).Dot(bl))); if (me && share < 1) { static const int ARM[3] = {HAND_R, FARM_R, CHEST}; static const float PART[3] = {.12f, .28f, .60f}; for (int i = 0; i < 3; ++i) if (Body *q = me->body->body[ARM[i]]) if (me->body->alias[ARM[i]] == ARM[i]) q->AddImpulse(-J * ((1 - share) * PART[i])); } /* the arm and the body behind the blow stop their share of it */
  if (tb && !tb->IsStatic()) { tb->AddImpulse(J * (o.fighter >= 0 ? 1.f : 1.f), RVec3(p)); ps->GetBodyInterfaceNoLock().ActivateBody(tb->GetID()); }
#ifdef LAMP_TESTS
  if (getenv("DBG")) printf("   strike t=%.3f %s ph=%d te=%.2f al=%.2f sp=%.1f E=%.0f used=%.0f blk=%d first=%s k=%zu/%zu\n", time, thrust ? "T" : "C", me ? me->sw.phase : -1, me ? me->wantE.Dot(e) : 0, align, sp, E, used, blocked, m0.name.c_str(), k, h.size());
#endif
  if (me) me->sw.hit = true; int by = w.owner; float lost = blocked ? left : 0;
  if (k > 0) { // remove exactly what the blade passed through, object by object
    carve(h, k, n, by, used, bone); }
  if (blocked || !sharp) { float be = lost > 0 ? lost : E; if (o.owner >= 0 && o.kind == 3) { Fighter &d = *men[o.owner]; if (live) d.bot.felt = time; d.balance -= clampf(be / 260.f, 0, .3f); if (be > 3 && (time - d.lastTouch > .14f || be > d.lastE * 2)) { ev(EV_SHIELD, p, n, be, by, o.owner, o.model->pal[H0.pal].mat); ++stats.shield; d.lastTouch = time; d.lastE = be; } d.breath = std::max(.05f, d.breath - be * .00025f); if (!live) return; if (be > 14 && me) { me->sw.t += .02f; } }
    else if (o.fighter >= 0 && sp > 1.5f) { bool arm = sm.sound == 4 || sm.sound == 5; Fighter &d = *men[o.fighter]; if (be > 2.5f && (time - d.lastTouch > .12f || be > d.lastE * 2)) { d.lastTouch = time; d.lastE = be; ev(arm ? EV_ARMOR : sharp ? EV_CUT : EV_SLAP, p, n, sharp && !arm ? 1.f : be, by, o.fighter, sharp ? (int)(&sm - &mats.m[0]) : (int)(&m0 - &mats.m[0]), bone); if (arm) ++stats.armor; else if (!sharp) ++stats.slaps; } blunt(*men[o.fighter], bone, be * (arm ? .8f : .6f), p, n, by); }
    else if (o.fighter < 0) { ev(EV_THUMP, p, n, be, by, -1 - o.id, o.model->pal[H0.pal].mat); if (o.kind == 6) hurtGate(o.id, be * 1.5f, p); else if (be > (o.kind == 5 ? 90 : 9) && o.kind != 3 && o.kind != 7 && !o.rooted) smash(o.id, p, n, be); /* a rooted post is hacked away, never shattered */ }
    if (me && blocked && live && sp > 2.5f && (thrust || me->sw.type != 2)) { /* a thrust slides past what its flat brushes against */ me->stuck = used > 8 ? .11f : .05f; me->sw.phase = me->sw.phase == 4 ? 4 : 3; me->sw.t = 0; V2 rp = realP(bl, me->yaw); me->sw.from = rp; if (me->sw.type != 2) me->p = rp; me->pv = V2(); Vec3 tw = tb ? tb->GetAngularVelocity() : Vec3::sZero(); wb->SetAngularVelocity(tw + (wb->GetAngularVelocity() - tw) * .3f);
      if (tb && used > (sm.bone ? 22 : 30) && (sm.bone || sm.name == "wood")) lodge(*me, o, tb, st.p, clampf(used * 4.5f, 90, 900)); } } // stopped in bone or timber, with some way already cut: it stays there
}

void World::clash(Obj &a, Obj &b) {
  Body *A = a.body[0], *C = b.body[0]; if (!A || !C) return; Vec3 p0 = bladeBase(a) - (bladeTip(a) - bladeBase(a)).Normalized() * .05f, p1 = bladeTip(a), q0 = bladeBase(b) - (bladeTip(b) - bladeBase(b)).Normalized() * .05f, q1 = bladeTip(b); if (((p0 + p1) * .5f - (q0 + q1) * .5f).Length() > 2.2f) return;
  auto cl = [](Vec3 p0, Vec3 p1, Vec3 q0, Vec3 q1, float &s, float &t, Vec3 &n) { Vec3 u = p1 - p0, v = q1 - q0, w = p0 - q0; float a = u.Dot(u), b = u.Dot(v), c = v.Dot(v), d = u.Dot(w), e = v.Dot(w), D = a * c - b * b; if (D < 1e-6f) { s = t = -1; return 9.f; } s = (b * e - c * d) / D; t = (a * e - b * d) / D; n = u.Cross(v).Normalized(); return (p0 - q0).Dot(n); };
  float s0, t0, s1, t1; Vec3 n0, n1; float h0 = cl(p0, p1, q0, q1, s0, t0, n0); auto nx = [](Body *x, Vec3 p) { return p + x->GetPointVelocity(RVec3(p)) * DT; }; float h1 = cl(nx(A, p0), nx(A, p1), nx(C, q0), nx(C, q1), s1, t1, n1); if (n1.Dot(n0) < 0) { h1 = -h1; } auto in = [](float s, float t) { return s >= 0 && s <= 1 && t >= 0 && t <= 1; }; if (!in(s0, t0) && !in(s1, t1)) return; const float R = .012f; bool cross = h0 * h1 < 0, touch = std::abs(h1) < R; if (!cross && !touch) return;
  float sg = h0 >= 0 ? 1.f : -1.f; Vec3 n = n0 * sg; Vec3 P = p0 + (p1 - p0) * clampf(s0, 0, 1), Q = q0 + (q1 - q0) * clampf(t0, 0, 1); Vec3 M = (P + Q) * .5f; float vn = (A->GetPointVelocity(RVec3(M)) - C->GetPointVelocity(RVec3(M))).Dot(n); float allow = std::max(0.f, std::abs(h0) - R) / DT; if (vn >= -allow) return; float mu = 1 / (1 / (effMass(A, M, n) * 1.4f) + 1 / (effMass(C, M, n) * 1.4f)); float ap = -vn - allow; float j = mu * ap * (ap > 3 ? 1.28f : 1.f); Vec3 J = n * std::min(j, 22.f); A->AddImpulse(J, RVec3(M)); C->AddImpulse(-J, RVec3(M));
  if (ap > 1.6f) { ev(EV_CLASH, M, n, .5f * mu * ap * ap, a.owner, b.owner); ++stats.clash; for (int o : {a.owner, b.owner}) if (o >= 0 && men[o]->sw.phase == 2 && ap > 5) men[o]->sw.t = std::max(men[o]->sw.t, .22f); }
}

void World::blades() {
  double t0 = now(); std::vector<Obj *> W; size_t n = objs.size(); for (size_t i = 0; i < n; ++i) if (objs[i]->alive && objs[i]->kind == 2 && objs[i]->owner >= 0 && objs[i]->body[0] && objs[i]->use != USE_SLING && men[objs[i]->owner]->weapon == objs[i].get()) W.push_back(objs[i].get());
  for (size_t i = 0; i < W.size(); ++i) for (size_t j = i + 1; j < W.size(); ++j) if (W[i]->owner != W[j]->owner) clash(*W[i], *W[j]);
  for (Obj *w : W) { Vec3 a = bladeBase(*w), b = bladeTip(*w); Body *wb = w->body[0]; w->centre = (a + b) * .5f; Vec3 a1 = a + wb->GetPointVelocity(RVec3(a)) * DT, b1 = b + wb->GetPointVelocity(RVec3(b)) * DT; Vec3 vt = wb->GetPointVelocity(RVec3(b)); Vec3 d = (b - a).Normalized(); float ax = vt.Dot(d), lat = (vt - d * ax).Length(); Vec3 e = bladeEdge(*w) * (w->width * .5f); if (!w->havePrev) { w->pa = a; w->pb = b; w->havePrev = true; }
    if (ax > .6f && ax > lat * .9f) { Sweep s{b - d * .01f - e, b - d * .01f + e, b1 - e, b1 + e, w->thick * .5f}; strike(*w, s, true); }
    if (lat > .35f && lat > ax * .45f && w->owner >= 0 && !(ax > lat * .9f && men[w->owner]->sw.type == 2)) { Sweep s{a, b, a1, b1, w->thick * .5f}; strike(*w, s, false); }
    w->pa = a; w->pb = b; }
  msCut += now() - t0;
}

// ------------------------------------------------------------------ what it does to a person
static const float XSEC[16] = {.055f, .05f, .06f, .0125f, .0085f, .006f, .004f, .0085f, .006f, .004f, .021f, .010f, .005f, .021f, .010f, .005f};
static const char *BNAME[16] = {"hips", "belly", "chest", "head", "left arm", "left forearm", "left hand", "right arm", "right forearm", "right hand", "left thigh", "left shin", "left foot", "right thigh", "right shin", "right foot"};
void World::wound(Fighter &f, Obj &o, const std::vector<Hit> &h, size_t n, Vec3 dir, int by, float energy) {
  float area[16] = {0}, bone[16] = {0}; int ves[16] = {0}; bool heart = false, brain = false, spine = false; float flesh = 0; Vec3 fc = Vec3::sZero(); int fn = 0, fb = 0; const Model &m = *o.model; Vec3 bs = Vec3::sZero();
  for (size_t i = 0; i < n; ++i) { const Hit &q = h[i]; const Material &mt = mats.m[m.pal[q.pal].mat]; if (!mt.flesh && !mt.bone) continue; const Part &P = o.vol.parts[q.part]; int b = P.ch[q.vox / CV]->bn[q.vox % CV] & 15; float a = P.v * P.v / 1.24f; area[b] += a; flesh += a; if (mt.bone) bone[b] += a; if (mt.vessel) ++ves[b]; if (mt.vital) (mt.name == "heart" ? heart : brain) = true; int cx = q.vox / CV % P.c[0], cy = q.vox / CV / P.c[0] % P.c[1], cz = q.vox / CV / P.c[0] / P.c[1], vi = q.vox % CV; Vec3 bp = P.pos(cx * 16 + (vi & 15), cy * 16 + (vi >> 4 & 15), cz * 16 + (vi >> 8)); if (mt.bone && b <= HEAD && std::abs(bp.GetX()) < .022f && bp.GetZ() < .0f && bp.GetY() < 1.68f) spine = true; bs += bp; fc += q.p; ++fn; fb = b; }
  if (!fn) return; bs /= (float)fn; f.killer = by; f.hits += flesh * 1e4f; float mx = 0; for (int b = 0; b < 16; ++b) if (area[b] > mx) { mx = area[b]; fb = b; }
  for (int b = 0; b < 16; ++b) if (area[b] > 0) { float k = area[b] / XSEC[b]; f.func[b] = std::max(0.f, f.func[b] - k * 1.5f - (bone[b] > 1e-4f ? .12f : 0)); f.pain += k * .55f; f.boneOk[b] = std::max(0.f, f.boneOk[b] - bone[b] / (XSEC[b] * .12f)); if (b >= UARM_L && b <= HAND_R && f.boneOk[b] <= .1f) f.func[b] = 0; if (b >= THIGH_L && f.boneOk[b] <= .1f) f.func[b] = 0; }
  bool art = false; for (int b = 0; b < 16; ++b) if (ves[b] > 0) art = true; float flow = flesh * 8.f + (art ? (fb == HEAD || fb <= CHEST ? .10f : .055f) : 0) + (heart ? .3f : 0); bool merged = false; for (auto &w : f.wounds) if (w.bone == fb && (w.bind - bs).Length() < .09f) { w.flow += flow; w.area += flesh; w.artery |= art; merged = true; break; } Vec3 bd = o.body[o.alias[fb]] ? o.body[o.alias[fb]]->GetRotation().Conjugated() * dir : dir; if (!merged) f.wounds.push_back({fb, bs, bd, flow, flesh, art, 0});
  float in = inhaling(f) ? 1.35f : 1; f.balance -= clampf(flesh * 26 + energy / 420.f, 0, .5f) * in; f.stunned = std::max(f.stunned, clampf(flesh * 48, 0, .42f) * in); /* caught drawing breath */ // a deep cut staggers: the opening the next blow needs
  if (brain && flesh > 2e-4f) { kill(f, std::string("a blow through the skull"), by); return; } if (spine) { if (fb == HEAD || fb == CHEST) { kill(f, "the spine cut at the neck", by); return; } f.func[THIGH_L] = f.func[THIGH_R] = 0; } if (heart) { f.blood = std::min(f.blood, .5f); f.cause = "stabbed to the heart"; } if (f.cause.empty() || !f.dead) f.cause = std::string(art ? "bled out from the " : "wounds to the ") + BNAME[fb];
}
void World::blunt(Fighter &f, int b, float E, Vec3 p, Vec3 d, int by) {
  if (E < 2) return; f.killer = by; float k = E / 60.f; f.pain += k * .12f; f.balance -= clampf(E / (b <= HEAD ? 170.f : 300.f), 0, .45f); if (b == HEAD) { f.stunned = std::max(f.stunned, clampf(E / 70.f, 0, 1.2f)); if (E > 85) { fall(f, "head"); f.pain += .4f; } } else if (b >= UARM_L) f.func[b] = std::max(.15f, f.func[b] - E / 420.f); if (b <= CHEST && inhaling(f) && E > 25) { f.stunned = std::max(f.stunned, .25f); f.breath = std::max(.05f, f.breath - .08f); } /* the wind knocked out of him */ f.stunned = std::max(f.stunned, clampf(E / 220.f, 0, .3f)); (void)p; (void)d;
}
void World::health(Fighter &f) {
  if (f.dead) { for (auto &w : f.wounds) w.flow *= 1 - DT * .35f; return; } float loss = 0; for (auto &w : f.wounds) { w.t += DT; loss += w.flow; w.flow *= 1 - DT * (w.artery ? .012f : .05f); } f.blood -= loss * DT * .55f; f.pain = std::max(0.f, f.pain - DT * .025f); if (f.blood < .38f) kill(f, f.cause.empty() ? "blood loss" : f.cause, f.killer);
  // blood runs down whatever it finds
  if (((int)(time * 120) + f.id * 3) % 10 == 0) for (auto &w : f.wounds) { if (w.flow < .002f || w.t > 9) continue; Obj &o = *f.body; Body *b = o.body[o.alias[w.bone]]; if (!b) continue; Vec3 dn = b->GetRotation().Conjugated() * Vec3(0, -1, 0); Vec3 q = w.bind + dn * (w.t * .055f * (.6f + (rng() % 100) * .008f)); for (size_t pi = 0; pi < o.vol.parts.size(); ++pi) { Part &P = o.vol.parts[pi]; int x = (int)std::floor(q.GetX() / P.v) - P.o[0], y = (int)std::floor(q.GetY() / P.v) - P.o[1], z = (int)std::floor(q.GetZ() / P.v) - P.o[2]; int R = P.v < .005f ? 9 : 6; bool any = false; for (int j = 0; j < 40; ++j) { uint32_t u = rng(); int a = x + (int)(u % (2 * R + 1)) - R, c = y + (int)(u / 64 % 7) - 3, d = z + (int)(u / 4096 % (2 * R + 1)) - R; if (!P.get(a, c, d)) continue; Chunk *s = P.edit(P.ci(a >> 4, c >> 4, d >> 4)); uint8_t &sv = s->stain[Part::vi(a, c, d)]; if (sv < 200) { sv = (uint8_t)std::min(255, sv + 170); any = true; } } if (any) o.vol.touch((int)pi, std::max(0, x), std::max(0, y), std::max(0, z)); } }
}

// ------------------------------------------------------------------ coming apart
static int solidNear(const Volume &v, const Model &m, const std::vector<Material> &mats, Vec3 p, float r) { int n = 0; for (auto &P : v.parts) { int R = (int)std::ceil(r / P.v); int x = (int)std::floor(p.GetX() / P.v) - P.o[0], y = (int)std::floor(p.GetY() / P.v) - P.o[1], z = (int)std::floor(p.GetZ() / P.v) - P.o[2]; int w = P.v > .005f ? 8 : 1; for (int c = -R; c <= R; c += 2) for (int b = -R; b <= R; b += 2) for (int a = -R; a <= R; a += 2) { uint8_t q = P.get(x + a, y + b, z + c); if (q && !mats[m.pal[q].mat].soft) n += w; } } return n; }

void World::snapAcross(int id, Vec3 p, Vec3 ax) { // broken over its back: a ragged cut right through, long splinters along the grain
  Obj &o = *objs[id]; Mat44 inv = o.pose().m[0].InversedRotationTranslation(); Vec3 q = inv * p, d = inv.Multiply3x3(ax); int cut = 0; for (size_t pi = 0; pi < o.vol.parts.size(); ++pi) { Part &P = o.vol.parts[pi]; for (int z = 0; z < P.c[2] * 16; ++z) for (int y = 0; y < P.c[1] * 16; ++y) for (int x = 0; x < P.c[0] * 16; ++x) { if (!(x & 15)) { const Chunk *c = P.chunk(x >> 4, y >> 4, z >> 4); if (!c || !c->count) { x += 15; continue; } } if (!P.get(x, y, z)) continue; float s = (P.pos(x, y, z) - q).Dot(d), j = (h01(x, z, id, 5) - .5f) * .22f + (h01(x >> 1, z >> 1, id, 9) - .5f) * .16f; if (std::abs(s - j) < P.v * 1.6f) { P.set(x, y, z, 0); o.vol.touch((int)pi, x, y, z); ++cut; } } } if (cut) apart(o, Vec3(0, -1, 0), -1); }
void World::apart(Obj &o, Vec3 dir, int by) {
  Split s = connect(o.vol, o.model->seams, o.model->pal, mats.m); if (s.comps.size() < 2) return; int main = 0;
  if (o.kind == 1 && o.fighter >= 0) { long best = -1; for (size_t i = 0; i < s.comps.size(); ++i) { long q = s.comps[i].boneCount[CHEST] * 4 + s.comps[i].solid; if (q > best) { best = q; main = (int)i; } } } else for (size_t i = 0; i < s.comps.size(); ++i) if (s.comps[i].solid > s.comps[main].solid) main = (int)i;
  if (o.rooted) { float lo = 1e9; for (size_t i = 0; i < s.comps.size(); ++i) for (int b = 0; b < 16; ++b) if (s.comps[i].boneCount[b] && s.comps[i].solid > 40 && s.comps[i].bmin[b].GetY() < lo) { lo = s.comps[i].bmin[b].GetY(); main = (int)i; } }
  long unit = o.vol.parts.size() > 1 ? 8 : 1; int made = 0;
  for (size_t i = 0; i < s.comps.size(); ++i) { if ((int)i == main) continue; if (s.comps[i].voxels < 26 * unit || made > 9) { extract(o.vol, s, (int)i); continue; } int id = detach(o, s, (int)i, dir); if (id >= 0) { ++made; if (o.kind == 1) ++stats.severed; } }
  if ((o.kind == 6 || o.kind == 5 || o.kind == 7) && made) { for (auto &j : o.joints) if (j) ps->RemoveConstraint(j); o.joints.clear(); int g = o.gate; o.gate = -1; o.kind = 0; for (auto &h : hauls) if (h.obj == o.id) { h.mode = 0; for (int &q : h.man) q = -1; } if (g >= 0) unbar(g, true); }
  (void)by; if (o.kind != 1 && !o.rooted && o.body[0] && made) { // the rest has a new shape and balance
    Body *b = o.body[0]; Vec3 lv = b->GetLinearVelocity(), av = b->GetAngularVelocity(); Quat q = b->GetRotation(); Vec3 org = o.pose().m[0] * Vec3::sZero(); if (o.owner >= 0) return; for (auto &j : o.joints) if (j) ps->RemoveConstraint(j); o.joints.clear(); /* broken off whatever it hung from */ forget(o.id); auto &bi = ps->GetBodyInterfaceNoLock(); bi.RemoveBody(b->GetID()); bi.DestroyBody(b->GetID()); o.body[0] = nullptr; bodyFromVoxels(o, org, q, L_DEBRIS, -1, 0, false); o.body[0]->SetLinearVelocity(lv); o.body[0]->SetAngularVelocity(av); }
}
static void alias(Obj &q) { for (int b = 0; b < 16; ++b) { int a = b; if (!q.body[a]) { a = PAR[b]; while (a >= 0 && !q.body[a]) a = PAR[a]; if (a < 0) { for (int c = 0; c < 16 && a < 0; ++c) if (q.body[c] && PAR[c] == b) a = c; if (a < 0) for (int c = 0; c < 16 && a < 0; ++c) if (q.body[c]) a = c; } } q.alias[b] = std::max(0, a); } } // a bone that is not there follows the nearest one that is
int World::detach(Obj &o, const Split &s, int comp, Vec3 dir) {
  Vec3 jp = Vec3::sZero(); Volume v = extract(o.vol, s, comp); Obj *n = newObj(o.model); n->vol = std::move(v); n->parentObj = o.id; n->name = o.name; for (size_t pi = 0; pi < n->vol.parts.size(); ++pi) { auto &P = n->vol.parts[pi]; for (int z = 0; z < P.c[2]; ++z) for (int y = 0; y < P.c[1]; ++y) for (int x = 0; x < P.c[0]; ++x) if (auto &c = P.ch[P.ci(x, y, z)]) if (c->count) n->vol.touch((int)pi, x * 16 + 8, y * 16 + 8, z * 16 + 8); }
  if (o.kind != 1) { Body *b = o.body[0]; Vec3 org = o.pose().m[0] * Vec3::sZero(); n->kind = 0; bodyFromVoxels(*n, org, b->GetRotation(), L_DEBRIS, -1, 0, false); if (!b->IsStatic()) { n->body[0]->SetLinearVelocity(b->GetPointVelocity(n->body[0]->GetCenterOfMassPosition())); n->body[0]->SetAngularVelocity(b->GetAngularVelocity()); } n->body[0]->AddImpulse(dir * std::min(6.f, n->mass * 1.4f)); return n->id; }
  { uint32_t in[16] = {0}; for (auto &q : s.comps) for (int b = 0; b < 16; ++b) in[b] += q.boneCount[b]; int big = 0; bool limb = false; for (int b = 0; b < 16; ++b) { const uint32_t mine = s.comps[comp].boneCount[b]; if (mine > s.comps[comp].boneCount[big]) big = b; limb |= o.body[b] && o.alias[b] == b && mine > in[b] * .1f; }
    Body *b = o.body[o.alias[big]]; if (!limb && b) { /* a strap, a buckle, a shaving: it drops, and he goes on living */ Vec3 org = o.pose().m[big] * Vec3::sZero(); n->kind = 0; bodyFromVoxels(*n, org, b->GetRotation(), L_DEBRIS, -1, 0, false); n->body[0]->SetLinearVelocity(b->GetPointVelocity(n->body[0]->GetCenterOfMassPosition())); n->body[0]->AddImpulse(dir * std::min(1.f, n->mass)); return n->id; } }
  // a piece of a person: it keeps its bones, its joints and whatever its hand was holding
  n->kind = 1; n->radius = 1.3f; n->nb = 16; const Comp &C = s.comps[comp]; uint32_t mainN[16] = {0}; for (size_t i = 0; i < s.comps.size(); ++i) if ((int)i != comp) for (int b = 0; b < 16; ++b) mainN[b] += s.comps[i].boneCount[b]; bool has[16] = {false}, split[16] = {false}; Fighter *f = o.fighter >= 0 ? men[o.fighter].get() : nullptr; int grp = im->nextGroup++; int big = 0; uint32_t bc = 0; for (int b = 0; b < 16; ++b) if (C.boneCount[b] > bc) { bc = C.boneCount[b]; big = b; }
  for (int b = 0; b < 16; ++b) { n->body[b] = nullptr; if (!C.boneCount[b] || !o.body[b] || o.alias[b] != b) continue; float fr = C.boneCount[b] / (float)(C.boneCount[b] + mainN[b]); if (fr > .86f) { n->body[b] = o.body[b]; n->com[b] = o.com[b]; has[b] = true; o.body[b] = nullptr; }
    else if (fr > .1f || b == big) { split[b] = true; Vec3 a = o.model->bones[b].head, d = (o.model->bones[b].tail - a).Normalized(); float lo = 1e9, hi = -1e9; Vec3 c = C.sum[b] / (float)C.boneCount[b]; Vec3 mn = C.bmin[b], mx = C.bmax[b]; for (int k = 0; k < 8; ++k) { Vec3 q(k & 1 ? mn.GetX() : mx.GetX(), k & 2 ? mn.GetY() : mx.GetY(), k & 4 ? mn.GetZ() : mx.GetZ()); (void)q; } float half = (mx - mn).Length() * .5f; float ct = (c - a).Dot(d); lo = ct - half * .8f; hi = ct + half * .8f; float r = clampf(o.model->bones[b].radius * .85f, .02f, .11f); float hl = std::max(.012f, (hi - lo) * .5f - r); RefConst<Shape> sh = new RotatedTranslatedShape(Vec3::sZero(), Quat::sFromTo(Vec3(0, 1, 0), d), new CapsuleShape(hl, r)); Mat44 M = o.pose().m[b]; Body *nb = makeBody(sh, M * c, o.body[b]->GetRotation(), L_LIMB, std::max(.3f, MASS[b] * fr), grp); nb->SetLinearVelocity(o.body[b]->GetPointVelocity(RVec3(M * c))); nb->SetAngularVelocity(o.body[b]->GetAngularVelocity()); nb->SetUserData((uint64)n->id << 8 | b); n->body[b] = nb; n->com[b] = c; has[b] = true; jp = M * c; } }
  int first = -1; for (int b = 0; b < 16; ++b) if (has[b]) { first = b; break; } if (first < 0) { n->alive = false; return -1; }
  for (int b = 0; b < 16; ++b) if (has[b]) { n->body[b]->SetCollisionGroup(CollisionGroup(im->grp, grp, 0)); n->body[b]->SetUserData((uint64)n->id << 8 | b); n->body[b]->SetAllowSleeping(true); }
  alias(*n); alias(o); n->joints.resize(16);
  for (int c = 1; c < 16; ++c) { int p = PAR[c]; bool touch = has[c] || has[p]; if (!touch || c >= (int)o.joints.size()) continue; Vec3 j = o.model->bones[c].head; int inP = solidNear(n->vol, *o.model, mats.m, j, .045f), inM = solidNear(o.vol, *o.model, mats.m, j, .045f); if (o.joints[c]) { ps->RemoveConstraint(o.joints[c]); o.joints[c] = nullptr; } if (inP >= inM && inP > 0 && n->body[c] && n->body[p]) n->joints[c] = joint(*n, c, n->body[p], n->com[p], n->body[c], n->com[c], true); else if (inM > 0 && o.body[c] && o.body[p]) o.joints[c] = joint(o, c, o.body[p], o.com[p], o.body[c], o.com[c], !f || f->dead); }
  if (f) { if (has[HAND_R] || has[FARM_R] || has[UARM_R]) letGo(*f, true); if (has[HAND_L] || has[FARM_L] || has[UARM_L]) letGo(*f, false); for (int b = 0; b < 16; ++b) if (has[b]) { f->func[b] = 0; f->boneOk[b] = 0; for (int c = b + 1; c < 16; ++c) if (PAR[c] == b) f->func[c] = 0; } if (has[HAND_R] || has[FARM_R] || has[UARM_R]) { if (f->weapon) f->weapon->owner = -1; if (f->weapon && has[HAND_R] && f->weapon->body[0]) { ps->GetBodyInterfaceNoLock().SetObjectLayer(f->weapon->body[0]->GetID(), L_DEBRIS); f->weapon->body[0]->SetCollisionGroup(CollisionGroup(im->grp, grp, 0)); } f->weapon = nullptr; f->gripR = nullptr; } if (has[HAND_L] || has[FARM_L] || has[UARM_L]) { if (f->shield) { f->shield->owner = -1; if (f->shield->body[0]) f->shield->body[0]->SetCollisionGroup(CollisionGroup(im->grp, grp, 0)); } f->shield = nullptr; f->gripL = nullptr; }
    f->pain += .5f; f->balance -= .4f; std::string why = has[HEAD] ? "beheaded" : has[PELVIS] || has[ABDOMEN] ? "cut in two" : ""; ev(EV_SEVER, jp, dir, (float)C.voxels, f->killer, f->id, 0, first); if (!why.empty()) kill(*f, why, f->killer); else { f->wounds.push_back({PAR[first] >= 0 && !split[first] ? PAR[first] : first, o.model->bones[first].head * (split[first] ? .5f : 1.f) + (split[first] ? o.model->bones[first].tail * .5f : Vec3::sZero()), Vec3(0, -1, 0), .05f, XSEC[first], true, 0}); f->cause = std::string("bled out from a severed ") + BNAME[first]; } }
  if (n->body[first]) n->body[first]->AddImpulse(dir * std::min(5.f, 1.2f / std::max(.05f, n->body[first]->GetMotionProperties()->GetInverseMass())) + Vec3(0, 1.0f, 0)); n->centre = Vec3(n->body[first]->GetCenterOfMassPosition()); return n->id;
}
void World::smash(int id, Vec3 p, Vec3 dir, float E) {
#ifdef LAMP_TESTS
  if (getenv("DBG")) printf("   smash %d %s E=%.0f rooted %d\n", id, objs[id]->name.c_str(), E, objs[id]->rooted);
#endif
 // brittle things crack along rough planes through the blow
  Obj &o = *objs[id]; if (!o.alive || o.kind == 1 || o.kind == 4 || o.kind == 2 || !o.body[0]) return; Mat44 inv = o.pose().m[0].InversedRotationTranslation(); Vec3 q = inv * p, d = inv.Multiply3x3(dir); float tough = 0; int nn = 0; for (auto &e : o.model->pal) if (e.mat) { tough += mats.m[e.mat].blunt; ++nn; } tough /= std::max(1, nn); float R = std::sqrt(E / tough) * 9.f; if (R < .06f) return; R = std::min(R, 1.2f); int K = 3 + (int)(rng() % 3); Vec3 N[6]; float D[6]; for (int k = 0; k < K; ++k) { Vec3 r((rng() % 200) / 100.f - 1, (rng() % 200) / 100.f - 1, (rng() % 200) / 100.f - 1); N[k] = (r - d * (r.Dot(d) * .8f)).NormalizedOr(Vec3(1, 0, 0)); D[k] = N[k].Dot(q) + ((rng() % 100) / 100.f - .5f) * R * .5f; }
  int cut = 0; for (size_t pi = 0; pi < o.vol.parts.size(); ++pi) { Part &P = o.vol.parts[pi]; for (int z = 0; z < P.c[2] * 16; ++z) for (int y = 0; y < P.c[1] * 16; ++y) for (int x = 0; x < P.c[0] * 16; ++x) { if (!(x & 15)) { const Chunk *c = P.chunk(x >> 4, y >> 4, z >> 4); if (!c || !c->count) { x += 15; continue; } } if (!P.get(x, y, z)) continue; Vec3 w = P.pos(x, y, z); float rr = (w - q).Length(); if (rr > R) continue; float j = (h01(x >> 2, y >> 2, z >> 2, id) - .5f) * P.v * 1.6f; bool k = rr < R * .10f; for (int i = 0; i < K && !k; ++i) k = std::abs(N[i].Dot(w) - D[i] + j) < P.v * 1.25f; if (k) { P.set(x, y, z, 0); o.vol.touch((int)pi, x, y, z); ++cut; } } }
  if (cut) { ev(EV_BREAK, p, dir, E, -1, -1 - id, o.model->pal[1].mat); apart(o, dir, -1); }
}

void World::step() {
  double t0 = now(); time += DT; ++tickN; if (evFrom > events.size()) evFrom = events.size(); for (auto &o : objs) if (o->alive && o->kind != 4) { for (int i = 0; i < 16; ++i) if (o->body[i]) { o->pp[i] = Vec3(o->body[i]->GetCenterOfMassPosition()); o->pq[i] = o->body[i]->GetRotation(); } o->hasPrev = true; }
  for (auto &f : men) think(*f); if (minds) minds(); if (labour) labour();
  for (auto &q : men) if (q->taking >= 0) { Fighter &f = *q; Obj &o = *objs[f.taking]; f.takeT += DT; f.in.crouch = true; f.in.attack = 0; if (f.dead || f.down || f.climb || !o.alive || o.owner >= 0) { f.taking = -1; continue; } if (f.takeT < .45f) continue; f.taking = -1; const bool right = o.kind == 2; if ((Vec3(o.body[0]->GetCenterOfMassPosition()) - f.body->centre).Length() > 2.f) continue; if (o.kind == 9) { ++f.shots; remove(o.id); ev(EV_DROP, f.body->centre, Vec3::sZero(), .2f, f.id); continue; } if (right && f.weapon && o.use == USE_JAVELIN) { wear(f, o); ev(EV_DROP, o.centre, Vec3::sZero(), .4f, f.id); continue; } if (right ? f.weapon : f.shield) drop(f, right); Obj *h = grip(f, -1, right, &o); if (!h) continue; (right ? f.weapon : f.shield) = h; if (!right) f.mass += h->mass; ev(EV_DROP, h->centre, Vec3::sZero(), .4f, f.id); } /* picking something up takes a bent back and half a second */
  for (auto &o : objs) if (o->alive && (o->kind == 0 || o->kind == 8) && !o->rooted && o->body[0] && !o->body[0]->IsStatic()) o->ran = o->body[0]->IsActive() ? o->body[0]->GetLinearVelocity().Length() : 0; /* how fast it was going before anything met it */
  for (auto &f : men) if (f->body->alive) drive(*f); if (!hauls.empty()) haul(); loads(); if (!pots.empty() || !water.empty()) boil(); if (!traps.empty()) snares(); blades(); im->lis.t.clear(); ps->Update(DT, 1, im->tmp.get(), im->jobs.get()); for (auto &f : men) if (f->nocked >= 0 && (f->down || f->dead || f->climb || f->slung || !f->shield || f->shield->use != USE_BOW)) unnock(*f, !f->down && !f->dead); if (!rides.empty()) riding(); if (!air.empty()) flights();
  for (auto &t : im->lis.t) { int oa = t.a == ~0ull ? -1 : (int)(t.a >> 8), ob = t.b == ~0ull ? -1 : (int)(t.b >> 8); int ba = t.a & 255, bb = t.b & 255; for (int k = 0; k < 2; ++k) { Obj *A = oa >= 0 ? objs[oa].get() : nullptr, *Bb = ob >= 0 ? objs[ob].get() : nullptr; float sg = k ? -1.f : 1.f;
      if (A && A->kind == 1 && A->fighter >= 0) { Fighter &f = *men[A->fighter]; bool foot = ba == FOOT_R || ba == SHIN_R; if (foot && f.footDo && f.kickT > .15f && f.kickT < .34f && Bb && Bb->fighter != f.id) footwork(f, *Bb, bb & 15, t.p, t.v); else if (foot && f.kickT > .15f && f.kickT < .32f && Bb && Bb->fighter != f.id && Bb->id != (f.shield ? f.shield->id : -1) && std::abs(t.n.GetY()) < .75f) { /* not the ground he kicks off from, nor his own shield */ if (f.lodge.k && Bb->kind == 1) freeBlade(f); /* a boot against him, and the blade comes free */ Vec3 d = fwd(f.yaw) + Vec3(0, .12f, 0); f.kickT = .32f; float j = 62 * f.muscle; Body *tb = Bb->body[Bb->alias[bb & 15]]; if (tb && !tb->IsStatic()) { if (Bb->kind == 1) { for (int q : {PELVIS, ABDOMEN, CHEST}) if (Bb->body[q]) Bb->body[q]->AddImpulse(d * (j * .4f)); } else tb->AddImpulse(d * std::min(j, 6 / std::max(.02f, tb->GetMotionProperties()->GetInverseMass())), RVec3(t.p)); ps->GetBodyInterfaceNoLock().ActivateBody(tb->GetID()); } if (Bb->fighter >= 0) { Fighter &v = *men[Bb->fighter]; v.lastPush = time; v.pushedBy = f.id; v.balance -= .62f - .2f * (v.in.guard ? 1 : 0); v.stunned = std::max(v.stunned, .35f); blunt(v, bb & 15, 45, t.p, d, f.id); } else if (Bb->owner >= 0) { Fighter &v = *men[Bb->owner]; v.balance -= .35f; if (v.body->body[CHEST]) v.body->body[CHEST]->AddImpulse(d * j * .8f); } ev(EV_KICK, t.p, d, j, f.id, Bb->fighter); if (Bb->kind == 0) smash(Bb->id, t.p, d, 55); if (Bb->kind == 6) hurtGate(Bb->id, 90 * f.muscle, t.p); }
        if ((ba == HAND_L || ba == FARM_L) && !f.shield && f.bashT > .12f && f.bashT < .4f && Bb && Bb->fighter >= 0 && Bb->fighter != f.id) shove(f, *men[Bb->fighter], t.p);
        if (!Bb || Bb->kind == 4) landed(f, ba & 15, t.p, t.v);
        if (!foot && t.v > 2.2f && !Bb && f.down && ba <= HEAD) ev(EV_THUMP, t.p, t.n, t.v, f.id, -1); }
      if (A && A->kind == 3 && A->owner >= 0 && Bb && (Bb->fighter >= 0 || (Bb->owner >= 0 && Bb->owner != A->owner))) { Fighter &f = *men[A->owner]; if (f.bashT > .12f && f.bashT < .4f) { int vi = Bb->fighter >= 0 ? Bb->fighter : Bb->owner; if (vi != f.id) { Fighter &v = *men[vi]; Vec3 d = fwd(f.yaw); f.bashT = .4f; if (v.body->body[CHEST]) v.body->body[CHEST]->AddImpulse(d * 60 * f.muscle, RVec3(t.p)); v.lastPush = time; v.pushedBy = f.id; v.balance -= Bb->fighter >= 0 ? .5f : .28f; v.stunned = std::max(v.stunned, .3f); if (v.sw.phase == 1) v.sw = Swing(); ev(EV_SHIELD, t.p, d, 60, f.id, v.id, 0, 1); } } }
      if (struck && Bb && Bb->kind == 8 && Bb->rooted && t.v > 1.2f && (!A || A->kind != 2)) struck(Bb->id, t.p, t.n * sg, .5f * (A ? std::min(A->mass, 160.f) : 20.f) * t.v * t.v * .5f, A ? A->id : -1);
      if (A && Bb && (A->kind == 0 || A->kind == 8) && !A->rooted && A->body[0] && !A->body[0]->IsStatic() && A->mass > 1.2f && t.v > 1.8f && A->ran > 1.2f) { const float v_ = std::min(t.v, A->ran + .6f), E = .5f * std::min(A->mass, 26.f) * v_ * v_; /* walking into a stack of timber is not being hit by it */ Vec3 d = (t.p - A->centre).NormalizedOr(Vec3(0, -1, 0)); if (Bb->fighter >= 0 && Bb->kind == 1) crush(*men[Bb->fighter], bb & 15, E, t.p, d, *A); else if (Bb->kind == 3 && Bb->owner >= 0) { Fighter &v = *men[Bb->owner]; if (E > 8 && time - v.crushT > .2f) { v.crushT = time; v.crushE = E; ev(EV_SHIELD, t.p, d, std::min(E, 160.f), A->from, v.id, 0, 1); v.balance -= clampf(E / 260.f, 0, .7f); v.breath = std::max(.05f, v.breath - E * .0004f); if (E > 170) v.func[FARM_L] = std::min(v.func[FARM_L], .5f); if (v.climb && E > 90) letGoWall(v, true); } } }
      if (A && A->kind == 7 && Bb && Bb->kind == 6 && t.v > .9f) hurtGate(Bb->id, .5f * A->mass * t.v * t.v, t.p);
      if (A && A->kind == 0 && t.v > 3.4f && A->parentObj < 0 && A->body[0] && !A->rooted) { float mm = std::min(A->mass, 40.f), hard = A->joints.empty() ? .12f : .02f; /* made to be swung, and bound with iron */ smash(A->id, t.p, t.n * sg, hard * mm * t.v * t.v); } if (A && A->kind == 0 && t.v > 1.2f) ev(EV_THUMP, t.p, t.n, t.v * std::min(4.f, A->mass), -1, -1 - A->id, A->model->pal.size() > 1 ? A->model->pal[1].mat : 0);
      std::swap(oa, ob); std::swap(ba, bb); } }
  poise(); for (auto &f : men) health(*f); for (auto &o : objs) if (o->alive && o->kind != 4 && o->fighter < 0) { Body *b = o->body[o->alias[0]]; if (b) o->centre = Vec3(b->GetCenterOfMassPosition()); }
  if (events.size() > 4096) { events.erase(events.begin(), events.begin() + 2048); evFrom = events.size(); } msStep += now() - t0;
}
#include "nerve.inl"
#include "mind.inl"
#ifdef LAMP_TESTS
#include "old_mind.inl"
#endif
#include "hands.inl"
#include "missile.inl"
#include "heave.inl"
#include "pot.inl"
#include "snare.inl"
#include "siege.inl"
#include "works.inl"
#include "scars.inl"
} // namespace lamp
