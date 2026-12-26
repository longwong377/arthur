// Makes a place from a seed (master prompt 14.1): Roman planning first, then bent by ground, repairs, collapse and shortage.
#pragma once
#include <cstdint>
#include <string>
namespace lamp {
std::string makeSite(uint32_t seed, const std::string &kind = ""); // the plan, as the text the place builder reads. kind: turf, ruin, stone, or empty to let the seed choose; "village:turf" and so on for the houses outside its south gate; "home" or "home:turf" and so on for the Britons' home across the valley from that fort
}
