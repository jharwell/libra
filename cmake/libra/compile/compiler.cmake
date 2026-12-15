#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
include(libra/messaging)
include(libra/defaults)

set(CMAKE_REQUIRED_QUIET ON) # Don't emit diagnostics for EVERY flag tested...

# Options only valid for C++ (e.g. -fno-rtti), filled in by the compiler
# modules. Kept apart so they never reach C sources.
set(_LIBRA_CXX_ONLY_COMPILE_OPTIONS "")
set(_LIBRA_GLOBAL_32BIT_OPTIONS "")

# ##############################################################################
# ccache
# ##############################################################################
if(NOT LIBRA_NO_CCACHE)
  # Configure CCache if available
  find_program(CCACHE_EXECUTABLE ccache)

  if(CCACHE_EXECUTABLE)
    # 2026-02-20 [JRH]: You can't set CMAKE_{C,CXX}_COMPILER_LAUNCHER set,
    # because for those to work they have to be set BEFORE project(), and this
    # file is included after that. Also, using those launcher variables can
    # result in the LINKER_LANGUAGE not being correctly detected in some cases,
    # so this is a much better way of doing it.
    set_property(GLOBAL PROPERTY RULE_LAUNCH_COMPILE ${CCACHE_EXECUTABLE})
    set_property(GLOBAL PROPERTY RULE_LAUNCH_LINK ${CCACHE_EXECUTABLE})

    libra_message(STATUS "Using ccache=${CCACHE_EXECUTABLE}")
  else()
    libra_message(STATUS "Not using ccache [disabled=notfound]")
  endif()
else()
  libra_message(STATUS "Disabling ccache by request")
endif()

# ##############################################################################
# Profile-Guided Optimization (PGO)
# ##############################################################################
set(_LIBRA_PGO_MODES NONE GEN USE)

# Where GEN writes profile data, and where USE reads it from. USE reads from
# LIBRA_PGO_PROFILE_PATH when it's set, so the optimized build can live in a
# different build directory from the instrumented one.
set(LIBRA_PGO_PROFILE_PATH
    ""
    CACHE PATH "Directory of profile data for LIBRA_PGO=USE (default: <build>/pgo)")
set(_LIBRA_PGO_GEN_DIR "${CMAKE_BINARY_DIR}/pgo")
if(LIBRA_PGO_PROFILE_PATH)
  set(_LIBRA_PGO_USE_DIR "${LIBRA_PGO_PROFILE_PATH}")
else()
  set(_LIBRA_PGO_USE_DIR "${_LIBRA_PGO_GEN_DIR}")
endif()

# ##############################################################################
# Option validation
#
# Values are compared as whole words (not substrings), and any bad value stops
# configure with an error naming the variable.
# ##############################################################################
_libra_validate_choice(LIBRA_PGO ${_LIBRA_PGO_MODES})
_libra_validate_choice(LIBRA_FPC NONE RETURN ABORT INHERIT)
_libra_validate_choice(
  LIBRA_ERL
  NONE
  FATAL
  ERROR
  WARN
  INFO
  DEBUG
  TRACE
  ALL
  INHERIT)
_libra_validate_choice(LIBRA_STDLIB UNDEFINED NONE CXX STDCXX)
_libra_validate_list(LIBRA_SAN _LIBRA_SAN_LIST NONE MSAN ASAN SSAN UBSAN TSAN)

# Sanitizers that can't share a binary.
if("MSAN" IN_LIST _LIBRA_SAN_LIST AND "ASAN" IN_LIST _LIBRA_SAN_LIST)
  libra_error("LIBRA_SAN='${LIBRA_SAN}': MSAN and ASAN can't be combined")
endif()
if("TSAN" IN_LIST _LIBRA_SAN_LIST AND ("ASAN" IN_LIST _LIBRA_SAN_LIST
                                       OR "MSAN" IN_LIST _LIBRA_SAN_LIST))
  libra_error(
    "LIBRA_SAN='${LIBRA_SAN}': TSAN can't be combined with ASAN or MSAN")
endif()

# ##############################################################################
# GNU Compiler Options
# ##############################################################################
if("${CMAKE_C_COMPILER_ID}" MATCHES "GNU" OR "${CMAKE_CXX_COMPILER_ID}" MATCHES
                                             "GNU")
  include(libra/compile/gnu)
  set(_SUPPORTED_COMPILER YES)
endif()

# ##############################################################################
# clang Compiler Options
# ##############################################################################
if("${CMAKE_C_COMPILER_ID}" MATCHES "Clang" OR "${CMAKE_CXX_COMPILER_ID}"
                                               MATCHES "Clang")
  include(libra/compile/clang)
  set(_SUPPORTED_COMPILER YES)
endif()

# ##############################################################################
# Intel Compiler Options
# ##############################################################################
if(("${CMAKE_C_COMPILER_ID}" MATCHES "Intel" OR "${CMAKE_CXX_COMPILER_ID}"
                                                MATCHES "Intel")
   AND NOT ("${CMAKE_C_COMPILER_ID}" MATCHES "IntelLLVM"
            OR "${CMAKE_CXX_COMPILER_ID}" MATCHES "IntelLLVM"))
  libra_message(
    WARNING
    "Support for the classic Intel compilers icc/icpc is deprecated and may break without warning"
  )
endif()

if("${CMAKE_C_COMPILER_ID}" MATCHES "Intel"
   OR "${CMAKE_CXX_COMPILER_ID}" MATCHES "Intel"
   OR "${CMAKE_C_COMPILER_ID}" MATCHES "IntelLLVM"
   OR "${CMAKE_CXX_COMPILER_ID}" MATCHES "IntelLLVM")
  set(_SUPPORTED_COMPILER YES)

  include(libra/compile/intel)
endif()

if(NOT _SUPPORTED_COMPILER)
  libra_error(
    "C/C++ compiler ${CMAKE_C_COMPILER_ID}/${CMAKE_CXX_COMPILER_ID} not supported"
  )
endif()

# ##############################################################################
# Definitions
#
# Needs to be after including compilers, in case some of the defs depending on
# LIBRA_ variables being set.
# ##############################################################################
macro(_gen_fpc_defs DEFS)
  if("${LIBRA_FPC}" STREQUAL "NONE")
    list(APPEND ${DEFS} -DLIBRA_FPC=LIBRA_FPC_NONE)
  elseif("${LIBRA_FPC}" STREQUAL "RETURN")
    list(APPEND ${DEFS} -DLIBRA_FPC=LIBRA_FPC_RETURN)
  elseif("${LIBRA_FPC}" STREQUAL "ABORT")
    list(APPEND ${DEFS} -DLIBRA_FPC=LIBRA_FPC_ABORT)
  elseif("${LIBRA_FPC}" STREQUAL "INHERIT")

  else()
    libra_error("Bad Function Precondition Checking (FPC) specification
    '${LIBRA_FPC}'. Must be {NONE,ABORT,RETURN,INHERIT}")
  endif()
endmacro()

macro(_gen_erl_defs DEFS)
  if("${LIBRA_ERL}" STREQUAL "NONE")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_NONE)
  elseif("${LIBRA_ERL}" STREQUAL "FATAL")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_FATAL)
  elseif("${LIBRA_ERL}" STREQUAL "ERROR")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_ERROR)
  elseif("${LIBRA_ERL}" STREQUAL "WARN")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_WARN)
  elseif("${LIBRA_ERL}" STREQUAL "INFO")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_INFO)
  elseif("${LIBRA_ERL}" STREQUAL "DEBUG")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_DEBUG)
  elseif("${LIBRA_ERL}" STREQUAL "TRACE")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_TRACE)
  elseif("${LIBRA_ERL}" STREQUAL "ALL")
    list(APPEND ${DEFS} -DLIBRA_ERL=LIBRA_ERL_ALL)
  elseif("${LIBRA_ERL}" STREQUAL "INHERIT")

  else()
    libra_error("Bad Event Reporting (ER) specification '${LIBRA_ERL}'.
    Must be {ALL,FATAL,ERROR,WARN,INFO,DEBUG,TRACE,NONE,INHERIT}")
  endif()

endmacro()

set(_LIBRA_PUBLIC_DEFS)
set(_LIBRA_PRIVATE_DEFS)

if(LIBRA_FPC_EXPORT)
  _gen_fpc_defs(_LIBRA_PUBLIC_DEFS)
else()
  _gen_fpc_defs(_LIBRA_PRIVATE_DEFS)
endif()

if(LIBRA_ERL_EXPORT)
  _gen_erl_defs(_LIBRA_PUBLIC_DEFS)
else()
  _gen_erl_defs(_LIBRA_PRIVATE_DEFS)
endif()

if("${LIBRA_STDLIB}" STREQUAL "NONE")
  list(APPEND _LIBRA_PUBLIC_DEFS -DLIBRA_NOSTDLIB)
endif()
