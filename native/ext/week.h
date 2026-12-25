#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <memory>
namespace lamp::days { struct Lore; class Week; }
// The eight days, for Godot. Everything that decides anything is in native/sim/week.*; this only carries words across.
class LampWeek : public godot::RefCounted {
  GDCLASS(LampWeek, godot::RefCounted)
  std::unique_ptr<lamp::days::Lore> lore; std::unique_ptr<lamp::days::Week> w; godot::String trouble;
public:
  LampWeek(); ~LampWeek();
  bool load(const godot::Dictionary &texts); godot::String begin(const godot::String &setup); godot::String onward(const godot::String &setup, const godot::Dictionary &how); void step(); bool over() const; bool waiting() const;
  godot::Variant read(const godot::String &what, int side, int n); godot::String order(const godot::String &what, const godot::Array &args); godot::Dictionary info() const;
  godot::Variant due(); godot::String settle(const godot::String &out); godot::String settle_fast(); godot::String quick(); void by_hand(int how); /* 0 none, 1 those the player is in, 2 all */
  godot::String save(); bool restore(const godot::String &text); godot::PackedInt32Array heirs() const; void set_player(int id);
protected: static void _bind_methods();
};
