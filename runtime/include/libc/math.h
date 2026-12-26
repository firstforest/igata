#pragma once
#define isnan(x) __builtin_isnan(x)
#define isinf(x) __builtin_isinf(x)
#define isfinite(x) __builtin_isfinite(x)
#define INFINITY __builtin_inff()
#define NAN __builtin_nanf("")
#define M1(f) double f(double); float f##f(float);
#define M2(f) double f(double, double); float f##f(float, float);
M1(sin) M1(cos) M1(tan) M1(asin) M1(acos) M1(atan) M1(sinh) M1(cosh) M1(tanh) M1(asinh) M1(acosh) M1(atanh)
M1(exp) M1(exp2) M1(log) M1(log2) M1(log10) M1(sqrt) M1(cbrt) M1(ceil) M1(floor) M1(round) M1(trunc) M1(fabs) M1(rint) M1(nearbyint)
M2(pow) M2(atan2) M2(fmod) M2(fmin) M2(fmax)
#undef M1
#undef M2
