#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
using namespace godot;
extern "C" int lamp_probe();
class LampProbe : public RefCounted { GDCLASS(LampProbe, RefCounted)
protected: static void _bind_methods() { ClassDB::bind_method(D_METHOD("probe"), &LampProbe::probe); }
public: int probe() { return lamp_probe(); } };
static void init(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(LampProbe); }
static void fini(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT lamp_init(GDExtensionInterfaceGetProcAddress a, GDExtensionClassLibraryPtr b, GDExtensionInitialization *c) {
  GDExtensionBinding::InitObject o(a, b, c); o.register_initializer(init); o.register_terminator(fini);
  o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return o.init(); }
