/* Host SETUP tools only: tree headers use xnu's enum macros, which the Linux <sys/cdefs.h> lacks. */
#include <sys/cdefs.h>
#ifndef __enum_decl
#define __enum_decl(_name, _type, ...)           typedef _type _name; enum __VA_ARGS__
#define __enum_closed_decl(_name, _type, ...)    typedef _type _name; enum __VA_ARGS__
#define __options_decl(_name, _type, ...)        typedef _type _name; enum __VA_ARGS__
#define __options_closed_decl(_name, _type, ...) typedef _type _name; enum __VA_ARGS__
#endif
