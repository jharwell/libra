.. _design/compilers:

=================================
Compiler Support: All The Details
=================================

Each LIBRA feature variable states an *intent* (e.g. "enable ASAN"); the
compiler module for GCC, Clang or Intel LLVM turns it into that compiler's
flags. This table shows which compilers implement each feature. A feature a
compiler doesn't implement is silently ignored for that compiler.

.. list-table::
   :header-rows: 1
   :widths: 34 22 22 22

   * - Variable
     - GCC
     - Clang
     - Intel LLVM
   * - :cmake:variable:`LIBRA_SAN`
     - Yes (``MSAN`` gives LeakSanitizer; GCC has no MemorySanitizer)
     - Yes
     - Yes
   * - :cmake:variable:`LIBRA_COVERAGE`
     - Yes
     - Yes
     - No
   * - :cmake:variable:`LIBRA_BUILD_PROF`
     - Yes
     - Yes
     - No
   * - :cmake:variable:`LIBRA_VALGRIND_COMPAT`
     - Yes
     - Yes
     - No
   * - :cmake:variable:`LIBRA_GLOBAL_32BIT`
     - Yes
     - Yes
     - No
   * - :cmake:variable:`LIBRA_OPT_REPORT`
     - No
     - Yes
     - Yes
   * - :cmake:variable:`LIBRA_PGO`, :cmake:variable:`LIBRA_STDLIB`,
       :cmake:variable:`LIBRA_NO_RTTI`, :cmake:variable:`LIBRA_NO_EXCEPTIONS`,
       :cmake:variable:`LIBRA_OPT_FAST_MATH`,
       :cmake:variable:`LIBRA_OPT_INLINE`, :cmake:variable:`LIBRA_OPT_LINKER`,
       :cmake:variable:`LIBRA_OPT_NATIVE`,
       :cmake:variable:`LIBRA_OPT_NO_GUARDS`
     - Yes
     - Yes
     - Yes

The ``LIBRA_*`` variables documented below are an attempt at a polymorphic
interface for supporting different compilers, cmake style. In the compiler-specific sections
that follow, the shown variables have suffixes (``{_GNU,_CLANG,_INTEL}``) which
are purely to get the docs to link unambiguously and are not present in the code.

.. NOTE:: The Intel compilers are less feature-complete than others by design:
          they are targeted to working with optimized builds/codebases *later*
          in the development cycle.

GNU (gcc/g++)
==============

.. cmake-module:: ../../../cmake/libra/compile/gnu.cmake

.. NOTE:: :cmake:variable:`LIBRA_OPT_REPORT` isn't supported for GNU
   compilers because there is not a clean/easy way to get per-file optimization
   reports without name collisions.

clang (clang/clang++)
=====================

.. cmake-module:: ../../../cmake/libra/compile/clang.cmake

Intel LLVM (icx/icpx)
=====================

.. cmake-module:: ../../../cmake/libra/compile/intel.cmake
