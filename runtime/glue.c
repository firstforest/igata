#include <lean/lean.h>
#define X(n) __attribute__((export_name(#n)))
typedef lean_object *O;
extern O game_init(uint32_t), game_step(O, O, O), game_draw(O, O), game_hear(O), game_dump(O), game_tuning(O), game_actions(O), igata_input(uint32_t, uint32_t, double, double);
extern void game_modules(void);

#define COMPILE_TIME_ONLY(n) lean_object *n(uint8_t b) { return lean_io_result_mk_ok(lean_box(0)); }
COMPILE_TIME_ONLY(initialize_Igata_Trait) COMPILE_TIME_ONLY(initialize_Igata_Model) COMPILE_TIME_ONLY(initialize_Igata_Stage) COMPILE_TIME_ONLY(initialize_Igata_Tuning) COMPILE_TIME_ONLY(initialize_Igata_Actions) COMPILE_TIME_ONLY(initialize_Igata_Saves) COMPILE_TIME_ONLY(initialize_Igata_Palette) COMPILE_TIME_ONLY(initialize_Igata_Pictures) COMPILE_TIME_ONLY(initialize_Igata_Plays) COMPILE_TIME_ONLY(initialize_Igata_Readable)
extern void lean_initialize_runtime_module(void);
void lean_initialize(void) { lean_initialize_runtime_module(); }

static O tuning, numbers, cues, flat;
static O keep(O *slot, O v) { if (*slot) lean_dec(*slot); *slot = v; return v; }

X(boot) void boot(void) { game_modules(); numbers = lean_mk_empty_float_array(lean_box(0)); }
X(push) void push(double v) { numbers = lean_float_array_push(numbers, v); }
X(count) uint32_t count(void) { return flat ? lean_sarray_size(flat) : 0; }

X(tune) uint32_t tune(void) {
  O r = game_tuning(numbers); numbers = lean_mk_empty_float_array(lean_box(0));
  if (lean_is_scalar(r)) return 0;
  O v = lean_ctor_get(r, 0); lean_inc(v); lean_dec(r); keep(&tuning, v); return 1;
}
X(retain) void retain(O s) { lean_inc(s); }
X(release) void release(O s) { lean_dec(s); }
X(init) O init(uint32_t seed) { return game_init(seed); }

X(step) O step(O s, uint32_t held, uint32_t fresh, double px, double py) {
  O in = igata_input(held, fresh, px, py);
  lean_inc(tuning);
  O r = game_step(tuning, s, in);
  O next = lean_ctor_get(r, 0), c = lean_ctor_get(r, 1);
  lean_inc(next); lean_inc(c); lean_dec(r); keep(&cues, c);
  return next;
}
X(forgetCues) void forgetCues(void) { if (cues) lean_dec(cues); cues = 0; }
X(cueCount) uint32_t cueCount(void) { return cues ? lean_unbox(lean_array_get_size(cues)) : 0; }
X(draw) double *draw(O s) { lean_inc(s); lean_inc(tuning); return lean_float_array_cptr(keep(&flat, game_draw(tuning, s))); }
X(hear) double *hear(void) { lean_inc(cues); return lean_float_array_cptr(keep(&flat, game_hear(cues))); }
#define ABSENT_UNLESS_GAME_PLAYS extern
ABSENT_UNLESS_GAME_PLAYS O game_music(O, O);
X(music) double *music(O s) { lean_inc(s); lean_inc(tuning); return lean_float_array_cptr(keep(&flat, game_music(tuning, s))); }
#define ABSENT_UNLESS_GAME_HAS_PICTURES extern
ABSENT_UNLESS_GAME_HAS_PICTURES O game_pictures(O);
X(pictures) double *pictures(void) { return lean_float_array_cptr(keep(&flat, game_pictures(lean_box(0)))); }
#define ABSENT_OUTSIDE_TEST extern
ABSENT_OUTSIDE_TEST O test_scenario(O, uint32_t), test_broken(O, O, O, O);
static O words;
X(actions) const char *actions(void) { return lean_string_cstr(keep(&words, game_actions(lean_box(0)))); }
X(dump) const char *dump(O s) { lean_inc(s); return lean_string_cstr(keep(&words, game_dump(s))); }
#define ABSENT_UNLESS_GAME_SAVES extern
ABSENT_UNLESS_GAME_SAVES O game_saved(O), game_restore(O, O);
X(saved) const char *saved(O s) { lean_inc(s); return lean_string_cstr(keep(&words, game_saved(s))); }
X(restore) O restore(O s, const char *text) {
  lean_inc(s); O r = game_restore(s, lean_mk_string(text));
  if (lean_is_scalar(r)) return s;
  O next = lean_ctor_get(r, 0); lean_inc(next); lean_dec(r); lean_dec(s); return next;
}
X(scenario) const char *scenario(uint32_t k) { lean_inc(tuning); return lean_string_cstr(keep(&words, test_scenario(tuning, k))); }
X(broken) const char *broken(O before, O after) { lean_inc(tuning); lean_inc(before); lean_inc(after); lean_inc(cues); return lean_string_cstr(keep(&words, test_broken(tuning, before, after, cues))); }
