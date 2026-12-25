#include "lamp.h"
#include <godot_cpp/godot.hpp>
using namespace godot;
static void init(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(LampWorld); }
static void fini(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT lamp_init(GDExtensionInterfaceGetProcAddress a, GDExtensionClassLibraryPtr b, GDExtensionInitialization *c) {
  GDExtensionBinding::InitObject o(a, b, c); o.register_initializer(init); o.register_terminator(fini);
  o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return o.init(); }
