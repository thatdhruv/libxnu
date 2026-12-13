/* libxnu: stand-in for libsyscall's mach/vm_page_size.h, which the host SETUP tools only need to parse. */
#ifndef _MACH_VM_PAGE_SIZE_H_
#define _MACH_VM_PAGE_SIZE_H_
#include <mach/vm_types.h>
extern vm_size_t vm_page_size;
extern vm_size_t vm_page_mask;
extern int vm_page_shift;
#endif
