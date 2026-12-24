// Small JSON reader. Enough for the game's data files; no exceptions, no dependencies.
#pragma once
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
namespace lamp {
struct Json {
  enum T { Null, Bool, Num, Str, Arr, Obj } t = Null;
  double n = 0; std::string s; std::vector<Json> a; std::vector<std::pair<std::string, Json>> o;
  const Json &operator[](const char *k) const { for (auto &p : o) if (p.first == k) return p.second; static Json z; return z; }
  const Json &operator[](size_t i) const { static Json z; return i < a.size() ? a[i] : z; }
  const Json &operator[](int i) const { return (*this)[(size_t)i]; }
  bool has(const char *k) const { for (auto &p : o) if (p.first == k) return true; return false; }
  float f(float d = 0) const { return t == Num || t == Bool ? (float)n : d; }
  int i(int d = 0) const { return t == Num || t == Bool ? (int)n : d; }
  const std::string &str() const { return s; }
  size_t size() const { return t == Obj ? o.size() : a.size(); }
  static Json parse(const char *b, size_t len) { P p{b, b + len}; Json j; p.val(j); return j; }
  static Json parse(const std::string &x) { return parse(x.data(), x.size()); }
private:
  struct P {
    const char *c, *e;
    void ws() { while (c < e && (*c == ' ' || *c == '\n' || *c == '\t' || *c == '\r' || *c == ',' || *c == ':')) ++c; }
    void str(std::string &r) { ++c; while (c < e && *c != '"') { if (*c == '\\' && c + 1 < e) { ++c; r += *c == 'n' ? '\n' : *c == 't' ? '\t' : *c; } else r += *c; ++c; } ++c; }
    void val(Json &j) {
      ws(); if (c >= e) return;
      if (*c == '{') { j.t = Obj; ++c; for (ws(); c < e && *c != '}'; ws()) { std::string k; str(k); j.o.emplace_back(k, Json()); val(j.o.back().second); } ++c; }
      else if (*c == '[') { j.t = Arr; ++c; for (ws(); c < e && *c != ']'; ws()) { j.a.emplace_back(); val(j.a.back()); } ++c; }
      else if (*c == '"') { j.t = Str; str(j.s); }
      else if (!strncmp(c, "true", 4)) { j.t = Bool; j.n = 1; c += 4; }
      else if (!strncmp(c, "false", 5)) { j.t = Bool; c += 5; }
      else if (!strncmp(c, "null", 4)) c += 4;
      else { char *q; j.t = Num; j.n = strtod(c, &q); c = q == c ? c + 1 : q; }
    }
  };
};
} // namespace lamp
