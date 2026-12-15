#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# ##############################################################################
# Modules
# ##############################################################################
include(libra/compile/standard)
include(libra/messaging)
include(libra/defaults)

# ##############################################################################
# Diagnostic Options
# ##############################################################################
set(_LIBRA_BASE_DIAG_CANDIDATES
    -fdiagnostics-color=always
    -W
    -Wall
    -Wextra
    # 2026-02-23 [JRH]: This one is usually more noise than it's worth
    # -Wconversion
    -Wcast-align
    -Wcast-qual
    -Wdisabled-optimization
    -Wformat=2
    -Winit-self
    -Wlogical-op
    -Wmissing-declarations
    -Wmissing-include-dirs
    -Wstrict-overflow=2
    -Wsuggest-attribute=pure
    -Wsuggest-attribute=const
    -Wsuggest-attribute=format
    -Wsuggest-attribute=cold
    -Wsuggest-final-types
    -Wsuggest-final-methods
    -Wfloat-equal
    -Wshadow
    -Wmisleading-indentation
    -Wduplicated-branches
    -Wduplicated-cond
    -Wredundant-decls
    -Wswitch-default
    -Wundef
    -Wpointer-arith
    -Wno-unknown-pragmas
    -Wstack-protector
    -Wmissing-format-attribute
    -Wfloat-conversion
    -Wnarrowing
    -Wmultistatement-macros
    -Wnull-dereference
    -Wdouble-promotion
    -Wtrampolines
    -Wvla)

if(LIBRA_WERROR)
  list(APPEND _LIBRA_BASE_DIAG_CANDIDATES -Werror)
endif()

if(NOT DEFINED LIBRA_C_DIAG_CANDIDATES)
  libra_message(STATUS "Checking LIBRA diagnostic candidates for C compiler")
  set(LIBRA_C_DIAG_CANDIDATES
      ${_LIBRA_BASE_DIAG_CANDIDATES}
      -Wstrict-prototypes
      -Wmissing-prototypes
      -Wbad-function-cast
      -Wnested-externs
      -Wnull-dereference)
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
      -Weffc++
      -Wunused-macros
      -Wsuggest-override
      -Wstrict-null-sentinel
      -Wclass-memaccess
      -Wsign-promo
      -Wnoexcept
      -Wold-style-cast
      -Woverloaded-virtual
      -Wnon-virtual-dtor
      -Wctor-dtor-privacy
      -Wdelete-non-virtual-dtor
      -Wuseless-cast)
  if(LIBRA_ANALYSIS)
    string(
      CONCAT
        _msg
        "Skip adding -f{diagnostics-all-candidates,concepts-diagnostics-depth} for g++"
        "--analysis enabled")
    libra_message(STATUS "${_msg}")
  else()
    list(APPEND LIBRA_CXX_DIAG_CANDIDATES -fconcepts-diagnostics-depth=10)
  endif()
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
.. cmake:variable:: LIBRA_BUILD_PROF_GNU

If enabled: ``-ftime-report``.
]]
if(LIBRA_BUILD_PROF)
  set(_LIBRA_BUILD_PROF_OPTIONS -ftime-report)
else()
  set(_LIBRA_BUILD_PROF_OPTIONS)
endif()

# ##############################################################################
# Optimization Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_OPT_NATIVE_GNU

If enabled: ``-march=native -mtune=native``.
]]
if(LIBRA_OPT_NATIVE)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -march=native -mtune=native)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_NO_GUARDS_GNU

If enabled: ``-fomit-frame-pointer -fno-stack-protector``.
]]
if(LIBRA_OPT_NO_GUARDS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fomit-frame-pointer
       -fno-stack-protector)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_INLINE_GNU

If enabled: ``-fno-semantic-interposition``.

.. versionchanged:: 0.13.19
   No longer adds ``-fvisibility=hidden -fvisibility-inlines-hidden``; symbol
   visibility is set by :cmake:variable:`LIBRA_VISIBILITY`.
]]
if(LIBRA_OPT_INLINE)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-semantic-interposition)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_LINKER_GNU

If enabled:

``-ffunction-sections, -fdata-sections`` compile flags.

``-Wl,--gc-sections`` link flags.

]]
if(LIBRA_OPT_LINKER)
  list(APPEND _LIBRA_OPT_LINK_OPTIONS -Wl,--gc-sections)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffunction-sections -fdata-sections)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_EXCEPTIONS_GNU

If enabled: ``-fno-exceptions``. C++ only.
]]
if(LIBRA_NO_EXCEPTIONS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-exceptions)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_RTTI_GNU

If enabled: ``-fno-rtti``. C++ only.
]]
if(LIBRA_NO_RTTI)
  list(APPEND _LIBRA_CXX_ONLY_COMPILE_OPTIONS -fno-rtti)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_FAST_MATH_GNU

If enabled: ``-ffast-math``.
]]
if(LIBRA_OPT_FAST_MATH)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffast-math)
endif()

# In optimized builds GCC suggests attributes that are already present. Turn
# those warnings off there. This must come after the -Wsuggest-attribute=*
# options on the command line, so it goes at the end of the diagnostic lists,
# and is keyed on the configuration (not CMAKE_BUILD_TYPE) so that multi-config
# generators get it too. It is only added if the diagnostic was enabled in the
# first place.
foreach(_lang C CXX)
  foreach(_attr pure const cold)
    if("-Wsuggest-attribute=${_attr}" IN_LIST _LIBRA_${_lang}_DIAG_OPTIONS)
      list(
        APPEND _LIBRA_${_lang}_DIAG_OPTIONS
        "$<$<CONFIG:Release,RelWithDebInfo>:-Wno-suggest-attribute=${_attr}>")
    endif()
  endforeach()
endforeach()

# ##############################################################################
# Sanitizer Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_SAN_GNU

If MSAN enabled::

  -fno-omit-frame-pointer
  -fno-optimize-sibling-calls
  -fsanitize=leak
  -fsanitize-recover=all

If ASAN is enabled::

  -fno-omit-frame-pointer
  -fno-optimize-sibling-calls
  -fsanitize=address
  -fsanitize-address-use-after-scope
  -fsanitize=pointer-compare
  -fsanitize=pointer-subtract
  -fsanitize-recover=all

If SSAN is enabled::

  -fno-omit-frame-pointer
  -fstack-protector-all
  -fstack-protector-strong
  -fsanitize-recover=all.

If UBSAN is enabled::

  -fno-omit-frame-pointer
  -fsanitize=undefined
  -fsanitize=float-divide-by-zero
  -fsanitize=float-cast-overflow
  -fsanitize=null
  -fsanitize=signed-integer-overflow
  -fsanitize=bool
  -fsanitize=enum
  -fsanitize=builtin
  -fsanitize=bounds
  -fsanitize=vptr
  -fsanitize=pointer-overflow
  -fsanitize-recover=all

If TSAN is enabled::

  -fno-omit-frame-pointer
  -fsanitize=thread
  -fsanitize-recover=all

]]

set(_LIBRA_MSAN_FLAGS -fno-omit-frame-pointer -fno-optimize-sibling-calls
                      -fsanitize=leak -fsanitize-recover=all)
set(_LIBRA_ASAN_FLAGS
    -fno-omit-frame-pointer
    -fno-optimize-sibling-calls
    -fsanitize=address
    -fsanitize-address-use-after-scope
    -fsanitize=pointer-compare
    -fsanitize=pointer-subtract
    -fsanitize-recover=all)
set(_LIBRA_SSAN_FLAGS -fno-omit-frame-pointer -fstack-protector-all
                      -fstack-protector-strong -fsanitize-recover=all)
set(_LIBRA_UBSAN_FLAGS
    -fno-omit-frame-pointer
    -fsanitize=undefined
    -fsanitize=float-divide-by-zero
    -fsanitize=float-cast-overflow
    -fsanitize=null
    -fsanitize=signed-integer-overflow
    -fsanitize=bool
    -fsanitize=enum
    -fsanitize=builtin
    -fsanitize=bounds
    -fsanitize=vptr
    -fsanitize=pointer-overflow
    -fsanitize-recover=all)
set(_LIBRA_TSAN_FLAGS -fno-omit-frame-pointer -fsanitize=thread
                      -fsanitize-recover=all)

set(_LIBRA_SAN_COMPILE_OPTIONS)
set(_LIBRA_SAN_LINK_OPTIONS)
set(_LIBRA_SAN_MATCH NO)

if("MSAN" IN_LIST _LIBRA_SAN_LIST)
  libra_message(
    WARNING "LIBRA_SAN=MSAN: GCC has no MemorySanitizer; using LeakSanitizer "
    "(-fsanitize=leak) instead. Use Clang for MemorySanitizer.")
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
.. cmake:variable:: LIBRA_PGO_GNU

If GEN: ``-fprofile-generate=<build>/pgo -fprofile-update=atomic
-fprofile-prefix-path=<build>`` to compiler, ``-fprofile-generate=<build>/pgo``
to linker.

If USE: ``-fprofile-use=<dir> -fprofile-prefix-path=<build>`` to compiler,
``-fprofile-use=<dir>`` to linker, where ``<dir>`` is
:cmake:variable:`LIBRA_PGO_PROFILE_PATH` or ``<build>/pgo``.

``-fprofile-prefix-path`` (GCC 11+) names the ``.gcda`` files after the object
path *relative to the build directory*, so a USE build in another directory
finds the GEN build's profiles.
]]

if("${LIBRA_PGO}" STREQUAL "GEN" OR "${LIBRA_PGO}" STREQUAL "USE")
  include(CheckCompilerFlag)
  get_property(_libra_langs GLOBAL PROPERTY ENABLED_LANGUAGES)
  if("C" IN_LIST _libra_langs)
    set(_libra_check_lang C)
  else()
    set(_libra_check_lang CXX)
  endif()
  check_compiler_flag(${_libra_check_lang} -fprofile-prefix-path=/
                      _LIBRA_GNU_HAS_PROFILE_PREFIX_PATH)
  set(_libra_pgo_prefix "")
  if(_LIBRA_GNU_HAS_PROFILE_PREFIX_PATH)
    set(_libra_pgo_prefix -fprofile-prefix-path=${CMAKE_BINARY_DIR})
  elseif(LIBRA_PGO_PROFILE_PATH)
    libra_message(
      WARNING
      "This GCC has no -fprofile-prefix-path, so profiles from another build "
      "directory (LIBRA_PGO_PROFILE_PATH) won't match; use GCC 11+ or one build "
      "directory for GEN and USE")
  endif()
endif()

if("${LIBRA_PGO}" STREQUAL "GEN")
  set(_LIBRA_PGO_GEN_COMPILE_OPTIONS
      -fprofile-generate=${_LIBRA_PGO_GEN_DIR} -fprofile-update=atomic
      ${_libra_pgo_prefix})
  set(_LIBRA_PGO_GEN_LINK_OPTIONS -fprofile-generate=${_LIBRA_PGO_GEN_DIR})
endif()

if("${LIBRA_PGO}" STREQUAL "USE")
  set(_LIBRA_PGO_USE_COMPILE_OPTIONS -fprofile-use=${_LIBRA_PGO_USE_DIR}
                                     ${_libra_pgo_prefix})
  set(_LIBRA_PGO_USE_LINK_OPTIONS -fprofile-use=${_LIBRA_PGO_USE_DIR})
endif()

# ##############################################################################
# Code Coverage Options
#
# We don't use the --coverage alias, because while that works for both compiling
# and linking, additional warning options like -fno-inline fail when linking
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_COVERAGE_GNU

If enabled: ``-fprofile-arcs -ftest-coverage -fno-inline
-fprofile-update=atomic`` to compiler, and ``-fprofile-arcs`` to linker.
]]
if(LIBRA_COVERAGE)
  if(NOT LIBRA_COVERAGE_NATIVE)
    libra_message(
      WARNING
      "Non-native code coverage instrumentation format selected for GNU; LIBRA's common format is GNU. Configuration error?"
    )
  endif()
  set(_LIBRA_COVERAGE_COMPILE_OPTIONS
      -fprofile-arcs
      -ftest-coverage
      # Suppress template inlining for more accurate coverage reports
      -fno-inline
      # Thread-safe updates to coverage counters
      -fprofile-update=atomic)

  set(_LIBRA_COVERAGE_LINK_OPTIONS -fprofile-arcs)
endif()

# ##############################################################################
# Valgrind Compatibility Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_VALGRIND_COMPAT_GNU

If enabled: ``-mno-sse3`` to compiler.
]]
if(LIBRA_VALGRIND_COMPAT)
  set(_LIBRA_VALGRIND_COMPAT_OPTIONS -mno-sse3)
endif()

# ##############################################################################
# Stdlib options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_STDLIB_GNU

If NONE: ``-nostdlib`` at link, both C/C++.
]]

if(NOT LIBRA_STDLIB)
  set(LIBRA_STDLIB ${LIBRA_STDLIB_DEFAULT})
endif()

set(_LIBRA_STDLIB_LINK_OPTIONS)
set(_LIBRA_STDLIB_MATCH NO)

if("${LIBRA_STDLIB}" STREQUAL "NONE")
  set(_LIBRA_STDLIB_MATCH YES)
  set(_LIBRA_C_STDLIB_LINK_OPTIONS -nostdlib)
  set(_LIBRA_CXX_STDLIB_LINK_OPTIONS -nostdlib)
endif()

if(NOT ${_LIBRA_STDLIB_MATCH} AND NOT "${LIBRA_STDLIB}" STREQUAL "UNDEFINED")
  libra_message(
    WARNING
    "LIBRA_STDLIB=${LIBRA_STDLIB} isn't supported with GCC (no -stdlib option); "
    "ignored. Only NONE applies to GCC.")
endif()

# ##############################################################################
# 32 bit build options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_GLOBAL_32BIT_GNU

If enabled: ``-m32`` at compile/link, both C/C++.
]]
if(LIBRA_GLOBAL_32BIT)
  # Applied to targets in build-types.cmake; never written to the cache.
  set(_LIBRA_GLOBAL_32BIT_OPTIONS -m32)
endif()
