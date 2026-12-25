// Builds places out of voxels from data: stone courses, planks, logs, tiled roofs, trodden ground.
#pragma once
#include "vox.h"
namespace lamp {
std::unique_ptr<Model> buildPlace(const Json &plan, const Materials &mats);   // one static model
}
