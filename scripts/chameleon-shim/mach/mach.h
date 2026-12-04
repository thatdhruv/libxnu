/* libxnu: Linux stand-ins for the few Mach VM calls Chameleon's host tools use (see mach_shim.c) */
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
typedef uintptr_t vm_address_t;
#ifndef KERN_SUCCESS
#define KERN_SUCCESS 0
#endif
typedef int kern_return_t;
static inline int mach_task_self(void) { return 0; }
static inline kern_return_t vm_allocate(int t, vm_address_t *a, size_t n, int any) { (void)t; (void)any; void *p = calloc(1, n); *a = (vm_address_t)p; return p ? 0 : 1; }
static inline kern_return_t vm_deallocate(int t, vm_address_t a, size_t n) { (void)t; (void)n; free((void *)a); return 0; }
static inline void mach_error(const char *s, int r) { fprintf(stderr, "%s: %d\n", s, r); }
