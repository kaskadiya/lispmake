#ifndef FAREWELL_HPP
#define FAREWELL_HPP

/* The Microsoft linker exports a symbol only where a source declares it, while
   the GNU linker on this system exports every symbol of a shared library. A
   header that states its own exports is therefore what a project built by either
   family carries. */

#if defined(_MSC_VER)
#define FAREWELL_API __declspec(dllexport)
#else
#define FAREWELL_API
#endif

FAREWELL_API void farewell_print();

#endif
