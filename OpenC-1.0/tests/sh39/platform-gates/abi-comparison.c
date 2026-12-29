#include <stddef.h>
#include <stdint.h>

typedef unsigned long long u64;
typedef u64 (*variadic_target)(int, ...);
struct LayoutProbe { unsigned char tag; void* next; long flags; };
union UnionProbe { uint32_t small; uint64_t large; };
struct ExplicitProbe { unsigned char tag; unsigned char pad[3]; uint32_t value; };
struct BitProbe { unsigned int a:3; unsigned int b:5; unsigned int c:10; };

__declspec(dllexport) u64 sh15_call_variadic(void* target) {
    return ((variadic_target)target)(7, 3.5);
}
__declspec(dllexport) u64 sh15_layout_value(unsigned int selector) {
    if (selector == 0) return sizeof(void*);
    if (selector == 1) return sizeof(long);
    if (selector == 2) return sizeof(struct LayoutProbe);
    if (selector == 3) return offsetof(struct LayoutProbe, next);
    if (selector == 4) return offsetof(struct LayoutProbe, flags);
    if (selector == 5) return sizeof(union UnionProbe);
    if (selector == 6) return sizeof(struct ExplicitProbe);
    if (selector == 7) return offsetof(struct ExplicitProbe, value);
    if (selector == 8) return sizeof(struct BitProbe);
    return ~0ULL;
}
__declspec(dllexport) u64 sh15_bitfield_value(void) {
    union { struct BitProbe bits; uint32_t raw; } value = {0};
    value.bits.a = 5; value.bits.b = 17; value.bits.c = 341;
    return value.raw;
}
__declspec(dllexport) u64 sh39_float_adapter(void* target) {
    return ((double (*)(double, double, double, double))target)(1.25, 2.5, 3.75, 4.0) == 11.5;
}
