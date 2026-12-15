#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# This file applies the compiler/linker options the LIBRA features map to: to
# each LIBRA-registered target of the project, and with LIBRA_GLOBAL_*_FLAGS to
# every target. Options are applied for all build types, and keyed by language
# so that C options never reach C++ sources or vice versa.
# ##############################################################################
# Common Bits
# ##############################################################################
set(_LIBRA_COMMON_COMPILE_OPTIONS
    ${_LIBRA_OPT_COMPILE_OPTIONS}
    ${_LIBRA_BUILD_PROF_OPTIONS}
    ${_LIBRA_PGO_GEN_COMPILE_OPTIONS}
    ${_LIBRA_PGO_USE_COMPILE_OPTIONS}
    ${_LIBRA_VALGRIND_COMPAT_OPTIONS}
    ${_LIBRA_SAN_COMPILE_OPTIONS}
    ${_LIBRA_OPT_REPORT_COMPILE_OPTIONS}
    ${_LIBRA_COVERAGE_COMPILE_OPTIONS})
set(_LIBRA_C_COMPILE_OPTIONS
    ${_LIBRA_COMMON_COMPILE_OPTIONS} ${_LIBRA_C_DIAG_OPTIONS}
    ${_LIBRA_C_REPORT_OPTIONS} ${_LIBRA_C_STDLIB_COMPILE_OPTIONS})

set(_LIBRA_CXX_COMPILE_OPTIONS
    ${_LIBRA_COMMON_COMPILE_OPTIONS} ${_LIBRA_CXX_ONLY_COMPILE_OPTIONS}
    ${_LIBRA_CXX_DIAG_OPTIONS} ${_LIBRA_CXX_REPORT_OPTIONS}
    ${_LIBRA_CXX_STDLIB_COMPILE_OPTIONS})
set(_LIBRA_COMMON_LINK_OPTIONS
    ${_LIBRA_OPT_LINK_OPTIONS}
    ${_LIBRA_PGO_GEN_LINK_OPTIONS}
    ${_LIBRA_PGO_USE_LINK_OPTIONS}
    ${_LIBRA_SAN_LINK_OPTIONS}
    ${_LIBRA_COVERAGE_LINK_OPTIONS}
    ${_LIBRA_OPT_REPORT_LINK_OPTIONS})

set(_LIBRA_C_LINK_OPTIONS ${_LIBRA_COMMON_LINK_OPTIONS}
                          ${_LIBRA_C_STDLIB_LINK_OPTIONS})
set(_LIBRA_CXX_LINK_OPTIONS ${_LIBRA_COMMON_LINK_OPTIONS}
                            ${_LIBRA_CXX_STDLIB_LINK_OPTIONS})

get_property(LANGUAGES_LIST GLOBAL PROPERTY ENABLED_LANGUAGES)

libra_message(STATUS "Using C ar=${CMAKE_C_COMPILER_AR}")
libra_message(STATUS "Using CXX ar=${CMAKE_CXX_COMPILER_AR}")
libra_message(STATUS "Using C ranlib=${CMAKE_C_COMPILER_RANLIB}")
libra_message(STATUS "Using CXX ranlib=${CMAKE_CXX_COMPILER_RANLIB}")
libra_message(STATUS "Using nm=${CMAKE_NM}")
# The -O level of each build type, for the link step (see below). Keyed by
# link language, so it's right for C and C++ targets alike.
set(_libra_link_opt_genex "")
foreach(_lang C CXX)
  if(NOT _lang IN_LIST LANGUAGES_LIST)
    continue()
  endif()
  foreach(_config DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
    string(REGEX MATCH "-O[0-9sgz]?" _opt_flag "${CMAKE_${_lang}_FLAGS_${_config}}")
    if(_opt_flag)
      list(APPEND _libra_link_opt_genex
           "$<$<AND:$<CONFIG:${_config}>,$<LINK_LANGUAGE:${_lang}>>:${_opt_flag}>")
    endif()
  endforeach()
endforeach()

# We have to do this by target, because setting
# CMAKE_INTERPROCEDURAL_OPTIMIZATION in the per-compiler .cmake files only
# affects targets created AFTER that, and since that stuff is currently included
# AFTER project-local.cmake, it has no effect.
foreach(target ${_LIBRA_TARGETS})
  if(NOT TARGET ${target})
    continue()
  endif()
  get_target_property(_imported ${target} IMPORTED)

  if(_imported OR NOT "${_LIBRA_TARGET_OWNER_${target}}" STREQUAL
                  "${PROJECT_NAME}")
    libra_message(
      STATUS
      "Skipping ${target} for build type configuration - not owned by ${PROJECT_NAME}"
    )
    continue()
  endif()

  # A header-only (INTERFACE) library has nothing to compile, and can only
  # carry INTERFACE properties: compile/link options would land on every
  # consumer instead. Only the exported FPC/ERL definitions apply.
  get_target_property(_type ${target} TYPE)
  if(_type STREQUAL "INTERFACE_LIBRARY")
    target_compile_definitions(${target} INTERFACE ${_LIBRA_PUBLIC_DEFS})
    continue()
  endif()

  if(LIBRA_LTO)
    set_target_properties(${target} PROPERTIES INTERPROCEDURAL_OPTIMIZATION
                                               TRUE)
  endif()
  foreach(_opt IN LISTS _LIBRA_C_COMPILE_OPTIONS)
    target_compile_options(${target} PRIVATE $<$<COMPILE_LANGUAGE:C>:${_opt}>)
  endforeach()
  foreach(_opt IN LISTS _LIBRA_CXX_COMPILE_OPTIONS)
    target_compile_options(${target} PRIVATE $<$<COMPILE_LANGUAGE:CXX>:${_opt}>)
  endforeach()

  # Link options (sanitizer/coverage/PGO runtimes, --gc-sections, ...) are
  # PUBLIC only for static and object libraries, whose final link happens in
  # the consumer and needs them. A shared or module library is linked here,
  # runtimes included, and an executable has no consumers: PUBLIC would only
  # export the options, so an installed shared library built with e.g. ASAN
  # would force ASAN onto everything linking it.
  if(_type MATCHES "^(STATIC|OBJECT)_LIBRARY$")
    set(_libra_link_scope PUBLIC)
  else()
    set(_libra_link_scope PRIVATE)
  endif()
  foreach(_opt IN LISTS _LIBRA_C_LINK_OPTIONS)
    target_link_options(${target} ${_libra_link_scope}
                        $<$<LINK_LANGUAGE:C>:${_opt}>)
  endforeach()
  foreach(_opt IN LISTS _LIBRA_CXX_LINK_OPTIONS)
    target_link_options(${target} ${_libra_link_scope}
                        $<$<LINK_LANGUAGE:CXX>:${_opt}>)
  endforeach()

  target_compile_definitions(${target} PRIVATE ${_LIBRA_PRIVATE_DEFS})
  target_compile_definitions(${target} PUBLIC ${_LIBRA_PUBLIC_DEFS})

  # 2026-02-18 [JRH]: CMake doesn't set the link-time optimization level by
  # build type the same way it does for compile-time optimization level. This
  # only matters for IPO, and we want to maximize effectiveness. We do this in
  # general for consistency.
  #
  # We don't modify the CMAKE_C_FLAGS_XX or CMAKE_CXX_FLAGS_XX variables because
  # that's a global change, and changes the definition of those built-in build
  # types, which others may rely on.
  if(_libra_link_opt_genex)
    target_link_options(${target} ${_libra_link_scope} ${_libra_link_opt_genex})
  endif()
endforeach()

# ##############################################################################
# Link options for the project's own executables that LIBRA doesn't register
# (tests, the test harness). They link the project's libraries, and since a
# shared library's link options are PRIVATE, they wouldn't otherwise get e.g.
# the sanitizer runtime, which must come first in the executable. Never
# installed or exported.
# ##############################################################################
set(_LIBRA_LINK_OPTS_TARGET _libra_${PROJECT_NAME}_link_opts)
if(NOT TARGET ${_LIBRA_LINK_OPTS_TARGET})
  add_library(${_LIBRA_LINK_OPTS_TARGET} INTERFACE)
  foreach(_opt IN LISTS _LIBRA_C_LINK_OPTIONS)
    target_link_options(${_LIBRA_LINK_OPTS_TARGET} INTERFACE
                        $<$<LINK_LANGUAGE:C>:${_opt}>)
  endforeach()
  foreach(_opt IN LISTS _LIBRA_CXX_LINK_OPTIONS)
    target_link_options(${_LIBRA_LINK_OPTS_TARGET} INTERFACE
                        $<$<LINK_LANGUAGE:CXX>:${_opt}>)
  endforeach()
  if(_libra_link_opt_genex)
    target_link_options(${_LIBRA_LINK_OPTS_TARGET} INTERFACE
                        ${_libra_link_opt_genex})
  endif()
endif()

# ##############################################################################
# Global Application
#
# LIBRA_GLOBAL_{C,CXX}_FLAGS apply the same options to every target in the
# build, LIBRA-registered or not, for all build types: the targets that exist
# now (including dependencies added in project-local.cmake) and, through the
# directory properties, ones created later (tests, harnesses). Each option is
# restricted to its language, at compile and at link time.
# ##############################################################################
set(_libra_global_compile)
set(_libra_global_link)
foreach(_lang C CXX)
  if(NOT LIBRA_GLOBAL_${_lang}_FLAGS OR NOT _lang IN_LIST LANGUAGES_LIST)
    continue()
  endif()
  foreach(_opt IN LISTS _LIBRA_${_lang}_COMPILE_OPTIONS _LIBRA_PUBLIC_DEFS
                        _LIBRA_PRIVATE_DEFS)
    list(APPEND _libra_global_compile "$<$<COMPILE_LANGUAGE:${_lang}>:${_opt}>")
  endforeach()
  foreach(_opt IN LISTS _LIBRA_${_lang}_LINK_OPTIONS)
    list(APPEND _libra_global_link "$<$<LINK_LANGUAGE:${_lang}>:${_opt}>")
  endforeach()
endforeach()
if(_libra_global_compile OR _libra_global_link)
  list(APPEND _libra_global_link ${_libra_link_opt_genex})
  _libra_all_targets(_libra_global_targets ${CMAKE_SOURCE_DIR})
  foreach(_t ${_libra_global_targets})
    get_target_property(_type ${_t} TYPE)
    if(_type MATCHES "^(EXECUTABLE|STATIC_LIBRARY|SHARED_LIBRARY|MODULE_LIBRARY|OBJECT_LIBRARY)$")
      target_compile_options(${_t} PRIVATE ${_libra_global_compile})
      target_link_options(${_t} PRIVATE ${_libra_global_link})
    endif()
  endforeach()
  add_compile_options(${_libra_global_compile})
  add_link_options(${_libra_global_link})
endif()

# ##############################################################################
# LIBRA_GLOBAL_32BIT
#
# Every non-imported target in the build, dependencies included (32- and 64-bit
# objects can't be linked together), plus targets created later in this
# directory (tests, harnesses). Never written to the cache, so turning the
# option off takes it away again.
#
# This runs after project(), so CMake's compiler checks and any
# check_*_compiler_flag() probes before it ran 64-bit. To make those 32-bit
# too, use a toolchain file or CMAKE_<LANG>_FLAGS=-m32 instead.
# ##############################################################################
if(_LIBRA_GLOBAL_32BIT_OPTIONS)
  _libra_all_targets(_libra_32bit_targets ${CMAKE_SOURCE_DIR})
  foreach(_t ${_libra_32bit_targets})
    get_target_property(_type ${_t} TYPE)
    if(_type MATCHES "^(EXECUTABLE|STATIC_LIBRARY|SHARED_LIBRARY|MODULE_LIBRARY|OBJECT_LIBRARY)$")
      target_compile_options(${_t} PRIVATE ${_LIBRA_GLOBAL_32BIT_OPTIONS})
      target_link_options(${_t} PRIVATE ${_LIBRA_GLOBAL_32BIT_OPTIONS})
    endif()
  endforeach()
  add_compile_options(${_LIBRA_GLOBAL_32BIT_OPTIONS})
  add_link_options(${_LIBRA_GLOBAL_32BIT_OPTIONS})
  string(APPEND CMAKE_REQUIRED_FLAGS " -m32")
endif()
