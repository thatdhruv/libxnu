/* libxnu: 64-bit division helpers for i386 (libgcc replacements; the old gcc-built Chameleon linked libgcc). Shift-subtract only. */
typedef unsigned long long u64;
typedef long long s64;

static u64 udivmod(u64 n, u64 d, u64 *rem)
{
	u64 q = 0, r = 0;
	int i;
	if (d == 0) { if (rem) *rem = n; return ~0ULL; }
	for (i = 63; i >= 0; i--) {
		r = (r << 1) | ((n >> i) & 1);
		if (r >= d) { r -= d; q |= 1ULL << i; }
	}
	if (rem) *rem = r;
	return q;
}
u64 __udivdi3(u64 n, u64 d) { return udivmod(n, d, 0); }
u64 __umoddi3(u64 n, u64 d) { u64 r; udivmod(n, d, &r); return r; }
s64 __divdi3(s64 n, s64 d)
{
	int neg = (n < 0) ^ (d < 0);
	u64 q = udivmod(n < 0 ? -(u64)n : (u64)n, d < 0 ? -(u64)d : (u64)d, 0);
	return neg ? -(s64)q : (s64)q;
}
