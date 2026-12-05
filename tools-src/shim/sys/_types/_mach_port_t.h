/* libxnu: bsd/sys/_types/_mach_port_t.h stand-in so osfmk/mach/port.h compiles in the host SETUP tools */
#ifndef _LIBXNU_MACH_PORT_T
#define _LIBXNU_MACH_PORT_T
typedef unsigned int __darwin_mach_port_t;
typedef __darwin_mach_port_t mach_port_t;
#endif
