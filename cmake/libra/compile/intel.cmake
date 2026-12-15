#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#

# ##############################################################################
# Modules
# ##############################################################################
include(libra/compile/standard)
include(libra/defaults)
include(libra/messaging)

# ##############################################################################
# Diagnostic Options
# ##############################################################################
set(_LIBRA_BASE_DIAG_CANDIDATES
    -Wabi
    -Wshadow
    -Wremarks
    -Wcomment
    -Wall
    -Wintrinsic-promote
    -Wdeprecated
    -Wformat
    -Wunknown-pragmas
    -Wrecommended-option
    -Wreorder
    -Wshadow
    -Wextra-tokens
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
# Optimization Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_OPT_NATIVE_INTEL

If enabled, the first of these that every enabled language's compiler accepts
on the build host:

#. ``-xHost``
#. ``-march=native``
#. ``-march=x86-64-v2``

``-xHost`` targets Intel processors; on hosts the compiler can't identify
(e.g., AMD, or Intel CPUs newer than the compiler), it resolves to an invalid
CPU name and compilation fails, hence the fallbacks.
]]

#[[.rst:
.. cmake:command:: _libra_intel_check_flag_all_langs

  Check a flag against every loaded language (C, C++, or both). The result is
  TRUE only if all loaded compilers accept it, because
  _LIBRA_OPT_COMPILE_OPTIONS is applied to C and C++ sources alike.
]]
function(_libra_intel_check_flag_all_langs flag outvar)
  string(REGEX REPLACE "[-=]" "_" checked_flag_output ${flag})
  set(_ok FALSE)

  if(CMAKE_C_COMPILER_LOADED)
    include(CheckCCompilerFlag)
    check_c_compiler_flag(${flag}
                          _LIBRA_C_COMPILER_SUPPORTS_${checked_flag_output})
    if(NOT _LIBRA_C_COMPILER_SUPPORTS_${checked_flag_output})
      set(${outvar}
          FALSE
          PARENT_SCOPE)
      return()
    endif()
    set(_ok TRUE)
  endif()

  if(CMAKE_CXX_COMPILER_LOADED)
    include(CheckCXXCompilerFlag)
    check_cxx_compiler_flag(${flag}
                            _LIBRA_CXX_COMPILER_SUPPORTS_${checked_flag_output})
    if(NOT _LIBRA_CXX_COMPILER_SUPPORTS_${checked_flag_output})
      set(${outvar}
          FALSE
          PARENT_SCOPE)
      return()
    endif()
    set(_ok TRUE)
  endif()

  set(${outvar}
      ${_ok}
      PARENT_SCOPE)
endfunction()

set(LIBRA_OPT_NATIVE_FLAG_INTEL "")
if(LIBRA_OPT_NATIVE)
  foreach(flag -xHost -march=native -march=x86-64-v2)
    _libra_intel_check_flag_all_langs(${flag} _LIBRA_INTEL_NATIVE_OK)
    if(_LIBRA_INTEL_NATIVE_OK)
      set(LIBRA_OPT_NATIVE_FLAG_INTEL ${flag})
      break()
    endif()
  endforeach()

  if(LIBRA_OPT_NATIVE_FLAG_INTEL)
    libra_message(STATUS
                  "LIBRA_OPT_NATIVE: using ${LIBRA_OPT_NATIVE_FLAG_INTEL}")
    list(APPEND _LIBRA_OPT_COMPILE_OPTIONS ${LIBRA_OPT_NATIVE_FLAG_INTEL})
  else()
    libra_message(
      WARNING
      "LIBRA_OPT_NATIVE: no native CPU flag accepted on this host; skipping")
  endif()
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_NO_GUARDS_INTEL

If enabled: ``-fomit-frame-pointer -fno-stack-protector``.
]]
if(LIBRA_OPT_NO_GUARDS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fomit-frame-pointer
       -fno-stack-protector)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_INLINE_INTEL

If enabled: ``-fno-semantic-interposition``.

.. versionchanged:: 0.13.19
   No longer adds ``-fvisibility=hidden -fvisibility-inlines-hidden``; symbol
   visibility is set by :cmake:variable:`LIBRA_VISIBILITY`.
]]
if(LIBRA_OPT_INLINE)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-semantic-interposition)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_LINKER_INTEL

If enabled:

``-ffunction-sections, -fdata-sections`` compile flags.

``-Wl,--gc-sections`` link flags.

]]
if(LIBRA_OPT_LINKER)
  list(APPEND _LIBRA_OPT_LINK_OPTIONS -Wl,--gc-sections)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffunction-sections -fdata-sections)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_EXCEPTIONS_INTEL

If enabled: ``-fno-exceptions``. C++ only.
]]
if(LIBRA_NO_EXCEPTIONS)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -fno-exceptions)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_NO_RTTI_INTEL

If enabled: ``-fno-rtti``. C++ only.
]]
if(LIBRA_NO_RTTI)
  list(APPEND _LIBRA_CXX_ONLY_COMPILE_OPTIONS -fno-rtti)
endif()

#[[.rst:
.. cmake:variable:: LIBRA_OPT_FAST_MATH_INTEL

If enabled: ``-ffast-math``.
]]
if(LIBRA_OPT_FAST_MATH)
  list(APPEND _LIBRA_OPT_COMPILE_OPTIONS -ffast-math)
endif()

# ##############################################################################
# Checking Options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_SAN_INTEL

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
  -fstack-security-check

If UBSAN is enabled::

  -fno-omit-frame-pointer
  -fsanitize=undefined

If TSAN is enabled::

  -fno-omit-frame-pointer
  -fsanitize=thread

]]

set(_LIBRA_MSAN_FLAGS -fno-omit-frame-pointer -fno-optimize-sibling-calls
                 -fsanitize=memory -fsanitize-memory-track-origins)
set(_LIBRA_ASAN_FLAGS -fno-omit-frame-pointer -fno-optimize-sibling-calls
                 -fsanitize=address,leak)
set(_LIBRA_SSAN_FLAGS -fno-omit-frame-pointer -fstack-protector-all
                 -fstack-protector-strong -fstack-security-check)
set(_LIBRA_UBSAN_FLAGS -fno-omit-frame-pointer -fsanitize=undefined)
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
.. cmake:variable:: LIBRA_PGO_INTEL

If GEN: ``-fprofile-generate=<build>/pgo`` to compiler and linker. The
``.profraw`` files written there must be merged into ``default.profdata`` with
``llvm-profdata merge`` before the USE build.

If USE: ``-fprofile-use=<dir>`` to compiler and linker, where ``<dir>`` is
:cmake:variable:`LIBRA_PGO_PROFILE_PATH` or ``<build>/pgo``; the compiler reads
``<dir>/default.profdata``.

This is software PGO. Intel also supports HWPGO experimentally, but it isn't
ready for prime time yet.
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
# Stdlib options
# ##############################################################################
#[[.rst:
.. cmake:variable:: LIBRA_STDLIB_INTEL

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
  set(_LIBRA_CXX_STDLIB_COMPILE_OPTIONS -stdlib=libstdc++)
  set(_LIBRA_CXX_STDLIB_LINK_OPTIONS -stdlib=libstdc++)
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
.. cmake:variable:: LIBRA_OPT_REPORT_INTEL

If enabled: ``-qopt-report=3 -qopt-report-phase=all`` at compile.

]]
if(LIBRA_OPT_REPORT)
  set(_LIBRA_OPT_REPORT_COMPILE_OPTIONS -qopt-report=3 -qopt-report-phase=all)
  if(LIBRA_LTO)
    set(_LIBRA_OPT_REPORT_LINK_OPTIONS -qopt-report=3 -qopt-report-phase=all)
  endif()
endif()

# ##############################################################################
# 32 bit build options
# ##############################################################################
if(LIBRA_GLOBAL_32BIT)
  libra_message(FATAL_ERROR "Intel LLVM does not support 32-bit builds")
endif()
