// What Godot sees of the simulation. Everything here copies data across; no rules live in this file.
#pragma once
#include "../sim/bits.h"
#include "../sim/build.h"
#include "../sim/night.h"
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>
class LampWorld : public godot::RefCounted { GDCLASS(LampWorld, godot::RefCounted)
  std::unique_ptr<lamp::World> w; std::unique_ptr<lamp::Night> night; lamp::Json things; size_t saidAt = 0; lamp::Bits bits; std::map<int, godot::Ref<godot::ArrayMesh>> bases; std::map<int, std::map<uint64_t, int>> blockIds; size_t evAt = 0, evBits = 0; float accum = 0, alpha = 1; int askedOf = -1; double askedAt = -1; int seen = 0; lamp::Vec3 wind{0, 0, 0};
  godot::Ref<godot::ArrayMesh> toMesh(const lamp::MeshOut &m, const std::vector<int> *ids); const std::map<uint64_t, int> &ids(int model); int modelOf(int obj) const;
protected: static void _bind_methods();
public:
  LampWorld(); ~LampWorld();
  godot::String make_site(int seed, const godot::String &kind);
  godot::PackedByteArray scars_keep(int place, int hour, const godot::Dictionary &who); godot::Dictionary scars_lay(int place, const godot::PackedByteArray &d, int hour, const godot::PackedInt32Array &lying, int gates, const godot::Callable &model); void place_mend(int place, float much, int seed); float roof(int place, const godot::Array &box, float whole, int seed); int thing(const godot::String &name);
  void works_start(const godot::String &json, bool stock); godot::Dictionary gate(int i); void gate_fit(int i, float k); godot::Dictionary works_parts(); godot::Vector3 works_snap(const godot::Vector3 &p, float reach); godot::Dictionary works_try(int kind, const godot::Vector3 &a, const godot::Vector3 &b, float roll, int tie); godot::Dictionary works_aim(const godot::Vector3 &a, const godot::Vector3 &b); int works_unpick(int obj, int side); int works_task_of(int man); int works_plan(int kind, const godot::Vector3 &a, const godot::Vector3 &b, float roll, int tie, int side); bool works_join(int task, int man); void works_leave(int man); void works_drop(int task); godot::Array works_tasks(); godot::Array works_timbers(); bool works_pull(int obj); int pots_hang(const godot::String &place, int pot, int fork, int n); float pots_left(const godot::String &place); int trap_set(const godot::String &place, int log, int frame); float trap_left(const godot::String &place); int works_stand(const godot::String &shape, const godot::String &place, int from, int to, bool night); float works_standing(const godot::String &shape, const godot::String &place, int level, bool clear); void works_dusk_off(); int works_raise(int kind, const godot::Vector3 &a, const godot::Vector3 &b, float roll, int tie);
  void reset(); void load_materials(const godot::String &json); int add_model(const godot::String &name, const godot::PackedByteArray &b); int build_place(const godot::String &json, const godot::Vector3 &pos); void ground(float half); void touch_all(int obj); void clear_all(); godot::Ref<godot::ArrayMesh> make_mesh(const godot::String &json); godot::String probe(int obj, const godot::Vector3 &p);
  int spawn_man(int model, int side, const godot::Vector3 &pos, float yaw, int weapon, int shield, const godot::String &name); int spawn_prop(int model, const godot::Vector3 &pos, float yaw, bool rooted);
  void bot(int man, float skill, float aggression, int target); void bot_passive(int man, bool p); void bot_off(int man);
  void intent(int man, const godot::Dictionary &d);
  int night_start(const godot::String &place, const godot::String &things, int placeObj, int seed, const godot::Dictionary &opts, const godot::Dictionary &people, const godot::Dictionary &props); godot::Dictionary night_state(); godot::String night_use(int man); void night_order(int man, int kind); int night_next(int man); void arm(int man, int weapon, int shield); void equip(int man, const godot::PackedInt32Array &things, int shot, int n); float body_ray(const godot::Vector3 &a, const godot::Vector3 &b, int me); godot::PackedVector3Array strings(); int day_fetch(int side, int i, const godot::Dictionary &chore, bool here); void day_send(int man, const godot::Dictionary &chore); godot::Dictionary day_of(int man); godot::Dictionary night_who(int man); bool night_take(int man); void night_stop(); void night_auto(); lamp::Vec3 G2(int man);
  int advance(float dt, float speed); void step(int n); void helpers(int n) { hands_ = n; w->helpers(n); } int hands_ = 0; godot::String way_out(int man) const; void way_in(int man, const godot::String &s); void gate_swing(int i) { if (i >= 0 && i < (int)w->gates.size()) { w->unbar(i, false); w->swingGate(i, -1, 900.f / 40); } } void watch(int man) { w->watched = man; }
  godot::Dictionary man(int id); int men(); godot::Array new_objects(); godot::Dictionary object(int id); bool alive(int id);
  godot::Ref<godot::ArrayMesh> base_mesh(int obj, int lod); godot::Array dirty(int obj, int max); int dirty_count(int obj);
  godot::Transform3D xform(int obj); godot::PackedVector4Array bones(int obj, const godot::Vector3 &origin); godot::Transform3D bone(int obj, int b);
  godot::Array events(); godot::Dictionary bits_draw(int cap); void set_gore(float g); void set_wind(const godot::Vector3 &v); void ember(const godot::Vector3 &p, int n);
  void smash(int obj, const godot::Vector3 &p, const godot::Vector3 &d, float e); void remove(int obj); void load_styles(const godot::String &j); void manner(int man, const godot::String &style); void put_man(int man, const godot::Vector3 &p); float floor_at(const godot::Vector3 &p); godot::Dictionary stats(); float ray(const godot::Vector3 &from, const godot::Vector3 &to);
};
