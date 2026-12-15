#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#

# ##############################################################################
# Modules
# ##############################################################################
include(libra/messaging)
include(libra/defaults)
include(libra/compile/standard)

# ##############################################################################
# Diagnostic Options
# ##############################################################################
set(_LIBRA_BASE_DIAG_CANDIDATES
    -Weverything
    -fdiagnostics-color=always
    -Wno-reserved-id-macro
    -Wno-padded
    -Wno-packed
    -Wno-gnu-zero-variadic-macro-arguments
    -Wno-language-extension-token
    -Wno-gnu-statement-expression
    -Wshorten-64-to-32
    -Wno-cast-align
    -Wno-weak-vtables
    -Wno-documentation
    -Wno-extra-semi-stmt
    -Wno-extra-semi
    -Wno-global-constructors
    -Wno-exit-time-destructors
    -fcomment-block-commands=internal,endinternal)

if(LIBRA_WERROR)
  list(APPEND _LIBRA_BASE_DIAG_CANDIDATES -Werror)
endif()

if(NOT DEFINED LIBRA_C_DIAG_CANDIDATES)
  libra_message(STATUS "Checking LIBRA diagnostic candidates for C compiler")
  set(LIBRA_C_DIAG_CANDIDATES ${_LIBRA_BASE_DIAG_CANDIDATES})
else()
  libra_message(STATUS "Checking provided diagnostic candidates for C compiler")
endif()

set(_LIBRA_C_DIAG_OPTIONS)
foreach(flag ${LIBRA_C_DIAG_CANDIDATES})
  # Options of the form -foption=value confuse the cmake flag checker and result
  # in multiple flags being checked on each invocation. So change the variable
  # name that the result of the check is assigned to.
  string(REGEX REPLACE "[-=]" "_" checked_flag_output ${flag})

  # A project can be C/C++ only
  if(CMAKE_C_COMPILER_LOADED)
    check_c_compiler_flag(${flag}
                          _LIBRA_C_COMPILER_SUPPORTS_${checked_flag_output})
  endif()
  if(_LIBRA_C_COMPILER_SUPPORTS_${checked_flag_output})
    libra_message(DEBUG "${CMAKE_C_COMPILER} supports ${flag}")
    list(APPEND _LIBRA_C_DIAG_OPTIONS ${flag})
  endif()
endforeach()

if(NOT DEFINED LIBRA_CXX_DIAG_CANDIDATES)
  libra_message(STATUS "Checking LIBRA diagnostic candidates for C++ compiler")
  set(LIBRA_CXX_DIAG_CANDIDATES
      ${_LIBRA_BASE_DIAG_CANDIDATES}
      -fdiagnostics-show-template-tree
      -Wno-c++98-compat
      -Wno-c++98-compat-pedantic
      -Weffc++
      -Wno-c99-extensions)
else()
  libra_message(STATUS
                "Checking provided diagnostic candidates for C++ compiler")
endif()

set(_LIBRA_CXX_DIAG_OPTIONS)
foreach(flag ${LIBRA_CXX_DIAG_CANDIDATES})
  # Options of the form -foption=value confuse the cmake flag checker and result
  # in multiple flags being checked on each invocation. So change the variable
  # name that the result of the check is assigned to.
  string(REGEX REPLACE "[-=]" "_" checked_flag_output ${flag})

  # A project can be C/C++ only
  if(CMAKE_CXX_COMPILER_LOADED)
    check_cxx_compiler_flag(${flag}
                            _LIBRA_CXX_COMPILER_SUPPORTS_${checked_flag_output})
  endif()

  if(_LIBRA_CXX_COMPILER_SUPPORTS_${checked_flag_output})
    libra_message(DEBUG "${CMAKE_CXX_COMPILER} supports ${flag}")
    list(APPEND _LIBRA_CXX_DIAG_OPTIONS ${flag})
  endif()
endforeach()

# ##############################################################################
# Build-time Profiling Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_BUILD_PROF_CLANG

If enabled: ``-ftime-trace``.
]]
if(LIBRA_BUILD_PROF)
  set(_LIBRA_BUILD_PROF_OPTIONS "-ftime-trace")
else()
  set(_LIBRA_BUILD_PROF_OPTIONS)
endif()

# ##############################################################################
# Optimization Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_OPT_NATIVE_CLANG

If enabled: ``-march=native -mtune=native``.
]]
if(LIBRA_OPT_NATIVE)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -march=native -mtune=native)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_NO_GUARDS_CLANG

If enabled: ``-fomit-frame-pointer -fno-stack-protector``.
]]
if(LIBRA_OPT_NO_GUARDS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fomit-frame-pointer
       -fno-stack-protector)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_INLINE_CLANG

If enabled: ``-fno-semantic-interposition``.

.. versionchanged:: 0.13.19
   No longer adds ``-fvisibility=hidden -fvisibility-inlines-hidden``; symbol
   visibility is set by :cmake:variable:`LIBRA_VISIBILITY`.
]]
if(LIBRA_OPT_INLINE)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-semantic-interposition)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_LINKER_CLANG

If enabled:

``-ffunction-sections, -fdata-sections`` compile flags.

``-Wl,--gc-sections`` link flags.

]]
if(LIBRA_OPT_LINKER)
  list(APPEND _LIBRA_OPT_LINK_OPTIONS -Wl,--gc-sections)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffunction-sections -fdata-sections)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_EXCEPTIONS_CLANG

If enabled: ``-fno-exceptions``. C++ only.
]]
if(LIBRA_NO_EXCEPTIONS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-exceptions)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_RTTI_CLANG

If enabled: ``-fno-rtti``. C++ only.
]]
if(LIBRA_NO_RTTI)
  list(APPEND _LIBRA_CXX_ONLY_COMPILE_OPTIONS -fno-rtti)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_FAST_MATH_CLANG

If enabled: ``-ffast-math``.
]]
if(LIBRA_OPT_FAST_MATH)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffast-math)
endif()

# ##############################################################################
# Sanitizer Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_SAN_CLANG

If MSAN enabled::

  -fno-omit-frame-pointer
  -fno-optimize-sibling-calls
  -fsanitize=memory
  -fsanitize-memory-track-origins

If ASAN is enabled::

  -fno-omit-frame-pointer
  -fno-optimize-sibling-calls
  -fsanitize=address,leak

If SSAN is enabled::

  -fno-omit-frame-pointer
  -fstack-protector-all
  -fstack-protector-strong
  -fsanitize=safe-stack

If UBSAN is enabled::

  -fno-omit-frame-pointer
  -fsanitize=undefined
  -fsanitize=float-divide-by-zero
  -fsanitize=unsigned-integer-overflow
  -fsanitize=local-bounds
  -fsanitize=nullability

If TSAN is enabled::

  -fno-omit-frame-pointer -fsanitize=thread

]]

set(_LIBRA_MSAN_FLAGS -fno-omit-frame-pointer -fno-optimize-sibling-calls
                 -fsanitize=memory -fsanitize-memory-track-origins)
set(_LIBRA_ASAN_FLAGS -fno-omit-frame-pointer -fno-optimize-sibling-calls
                 -fsanitize=address,leak)
set(_LIBRA_SSAN_FLAGS -fno-omit-frame-pointer -fstack-protector-all
                 -fstack-protector-strong -fsanitize=safe-stack)
set(_LIBRA_UBSAN_FLAGS
    -fno-omit-frame-pointer
    -fsanitize=undefined
    -fsanitize=float-divide-by-zero
    -fsanitize=unsigned-integer-overflow
    -fsanitize=local-bounds
    -fsanitize=nullability)
set(_LIBRA_TSAN_FLAGS -fno-omit-frame-pointer -fsanitize=thread)

set(_LIBRA_SAN_COMPILE_OPTIONS)
set(_LIBRA_SAN_LINK_OPTIONS)
set(_LIBRA_SAN_MATCH NO)

if("MSAN" IN_LIST _LIBRA_SAN_LIST)
  set(_LIBRA_SAN_MATCH YES)
  list(APPEND _LIBRA_SAN_COMPILE_OPTIONS ${_LIBRA_MSAN_FLAGS})
  list(APPEND _LIBRA_SAN_LINK_OPTIONS ${_LIBRA_MSAN_FLAGS})
endif()

if("ASAN" IN_LIST _LIBRA_SAN_LIST)
  set(_LIBRA_SAN_MATCH YES)
  list(APPEND _LIBRA_SAN_COMPILE_OPTIONS ${_LIBRA_ASAN_FLAGS})
  list(APPEND _LIBRA_SAN_LINK_OPTIONS ${_LIBRA_ASAN_FLAGS})
endif()

if("SSAN" IN_LIST _LIBRA_SAN_LIST)
  set(_LIBRA_SAN_MATCH YES)
  list(APPEND _LIBRA_SAN_COMPILE_OPTIONS ${_LIBRA_SSAN_FLAGS})
  list(APPEND _LIBRA_SAN_LINK_OPTIONS ${_LIBRA_SSAN_FLAGS})
endif()

if("UBSAN" IN_LIST _LIBRA_SAN_LIST)
  set(_LIBRA_SAN_MATCH YES)
  list(APPEND _LIBRA_SAN_COMPILE_OPTIONS ${_LIBRA_UBSAN_FLAGS})
  list(APPEND _LIBRA_SAN_LINK_OPTIONS ${_LIBRA_UBSAN_FLAGS})
endif()

if("TSAN" IN_LIST _LIBRA_SAN_LIST)
  set(_LIBRA_SAN_MATCH YES)
  list(APPEND _LIBRA_SAN_COMPILE_OPTIONS ${_LIBRA_TSAN_FLAGS})
  list(APPEND _LIBRA_SAN_LINK_OPTIONS ${_LIBRA_TSAN_FLAGS})
endif()


# ##############################################################################
# Profiling Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_PGO_CLANG

If GEN: ``-fprofile-generate=<build>/pgo`` to compiler and linker. The
``.profraw`` files written there must be merged into ``default.profdata`` with
``llvm-profdata merge`` before the USE build.

If USE: ``-fprofile-use=<dir>`` to compiler and linker, where ``<dir>`` is
:cmake:variable:`LIBRA_PGO_PROFILE_PATH` or ``<build>/pgo``; the compiler reads
``<dir>/default.profdata``..
]]

if("${LIBRA_PGO}" STREQUAL "GEN")
  set(_LIBRA_PGO_GEN_COMPILE_OPTIONS -fprofile-generate=${_LIBRA_PGO_GEN_DIR})
  set(_LIBRA_PGO_GEN_LINK_OPTIONS -fprofile-generate=${_LIBRA_PGO_GEN_DIR})
endif()

if("${LIBRA_PGO}" STREQUAL "USE")
  set(_LIBRA_PGO_USE_COMPILE_OPTIONS -fprofile-use=${_LIBRA_PGO_USE_DIR})
  set(_LIBRA_PGO_USE_LINK_OPTIONS -fprofile-use=${_LIBRA_PGO_USE_DIR})
endif()

# ##############################################################################
# Code Coverage Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_COVERAGE_CLANG

If enabled and :cmake:variable:`LIBRA_COVERAGE_NATIVE` is true:
``-fprofile-instr-generate -fcoverage-mapping -fno-inline`` to compiler,
-fprofile-instr-generate`` to linker. This makes clang use its native code
coverage format, and enables processing with LLVM tools and the various
``llvm-`` targets. Because of the nature of llvm-profdata merging, *all*
executables which have been defined as targets in
:cmake:variable:`CMAKE_CURRENT_SOURCE_DIR` (recursively) are included for
merging.

If enabled and :cmake:variable:`LIBRA_COVERAGE_NATIVE` is false:
``--coverage`` to compiler and linker. This makes clang emit .gcno
files which are compatible with ``gcovr``, and therefore with the various
``gcovr-`` targets.

]]

if(LIBRA_COVERAGE)
  if(LIBRA_COVERAGE_NATIVE)
    set(_LIBRA_COVERAGE_COMPILE_OPTIONS -fprofile-instr-generate
                                        -fcoverage-mapping -fno-inline)
    set(_LIBRA_COVERAGE_LINK_OPTIONS -fprofile-instr-generate)
    libra_message(
      STATUS "Clang will generate code coverage instrumentation in LLVM format")
  else()
    libra_message(
      STATUS "Clang will generate code coverage instrumentation in GNU format")
    set(_LIBRA_COVERAGE_COMPILE_OPTIONS --coverage)
    set(_LIBRA_COVERAGE_LINK_OPTIONS --coverage)
  endif()
endif()

# ##############################################################################
# Valgrind Compatibility Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_VALGRIND_COMPAT_CLANG

If enabled: ``-mno-sse3`` to compiler.
]]

if(LIBRA_VALGRIND_COMPAT)
  set(_LIBRA_VALGRIND_COMPAT_OPTIONS "-mno-sse3")
endif()

# ##############################################################################
# Stdlib options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_STDLIB_CLANG

If NONE: ``-nostdlib`` at link, both C/C++.

If STDCXX: ``-stdlib=libstdc++`` at link, C++ only.

If CXX: ``-stdlib=libc++`` at link, C++ only.
]]
if(NOT LIBRA_STDLIB)
  set(LIBRA_STDLIB ${LIBRA_STDLIB_DEFAULT})
endif()

set(_LIBRA_STDLIB_LINK_OPTIONS)
set(_LIBRA_STDLIB_MATCH NO)

if("${LIBRA_STDLIB}" STREQUAL "NONE")
  set(_LIBRA_C_STDLIB_LINK_OPTIONS -nostdlib)
  set(_LIBRA_CXX_STDLIB_LINK_OPTIONS -nostdlib)
  set(_LIBRA_STDLIB_MATCH YES)
elseif("${LIBRA_STDLIB}" STREQUAL "STDCXX")
  set(_LIBRA_CXX_STDLIB_LINK_OPTIONS -stdlib=libstdc++)
  set(_LIBRA_CXX_STDLIB_COMPILE_OPTIONS -stdlib=libstdc++)
  set(_LIBRA_STDLIB_MATCH YES)
elseif("${LIBRA_STDLIB}" STREQUAL "CXX")
  set(_LIBRA_CXX_STDLIB_COMPILE_OPTIONS -stdlib=libc++)
  set(_LIBRA_CXX_STDLIB_LINK_OPTIONS -stdlib=libc++)
  set(_LIBRA_STDLIB_MATCH YES)
endif()

if(NOT ${_LIBRA_STDLIB_MATCH} AND NOT "${LIBRA_STDLIB}" STREQUAL "UNDEFINED")
  libra_message(
    WARNING
    "Bad LIBRA_STDLIB setting '${LIBRA_STDLIB}': Must be one of {NONE,STDCXX,CXX}"
  )
endif()

# ##############################################################################
# Reporting Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_OPT_REPORT_CLANG

If enabled: ``-Rpass=.* -Rpass-missed=.* -Rpass-analysis=.* -fsave-optimization-record`` at compile.

]]
if(LIBRA_OPT_REPORT)
  set(_LIBRA_OPT_REPORT_COMPILE_OPTIONS
      -Rpass=.* -Rpass-missed=.* -Rpass-analysis=.* -fsave-optimization-record)
  if(LIBRA_LTO)
    set(_LIBRA_OPT_REPORT_LINK_OPTIONS -Rpass=.* -Rpass-missed=.*
                                       -Rpass-analysis=.*)
  endif()
endif()

# ##############################################################################
# 32 bit build options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_GLOBAL_32BIT_CLANG

If enabled: ``-m32`` at compile/link, both C/C++.
]]
if(LIBRA_GLOBAL_32BIT)
  # Applied to targets in build-types.cmake; never written to the cache.
  set(_LIBRA_GLOBAL_32BIT_OPTIONS -m32)
endif()
