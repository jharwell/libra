# ##############################################################################
# CMake Configuration
# ##############################################################################
# CMake version
cmake_minimum_required(VERSION 3.31 FATAL_ERROR)
include(libra/version)

# This will be set when LIBRA is used as a conan backend (we can't test directly
# for that at this point in the file, because that option isn't defined yet).
if(NOT PROJECT_NAME)
  # Extract project version from git before project() so the numeric component
  # is available for project(VERSION ...).
  libra_extract_version()

  # I define the current target as the same as the directory that the
  # CMakeLists.txt resides in--simpler that way.
  get_filename_component(LIBRA_TARGET ${CMAKE_CURRENT_LIST_DIR} NAME)
  project(
    ${LIBRA_TARGET}
    VERSION ${LIBRA_PROJECT_VERSION_NUMERIC}
    LANGUAGES C CXX)
endif()

# This should generally be set undconditionally.
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# This makes ninja add stuff for C++20 modules, which confuses clang-tidy.
set(CMAKE_CXX_SCAN_FOR_MODULES OFF)

_libra_resolve_self_version()

# ##############################################################################
# Cmake Environment
# ##############################################################################
include(libra/messaging)
include(libra/colorize)
include(libra/utils)
include(libra/build_meta)
include(libra/targets)
include(libra/defaults)
include(libra/compile/require) # To be available in project-local.cmake

# 2026-02-26 [JRH]: Some of the variables used in here are undefined at this
# point, but that's OK because libra_config_summary() isn't called until the end
# of this file. It needs to be here so libra_config_summary_prepare_fields() is
# available in project-local.cmake.
include(libra/summary)
include(libra/help)

# Set policies
include(libra/policies)

libra_message(STATUS "This is LIBRA v${LIBRA_VERSION}")

# ##############################################################################
# Project Cmdline Configuration
# ##############################################################################
option(LIBRA_TESTS "Build tests." OFF)
# Removed names are an error rather than silently ignored (see
# _libra_reject_removed_variable; checked again after project-local.cmake).
_libra_reject_removed_variable(LIBRA_CODE_COV LIBRA_COVERAGE)
_libra_reject_removed_variable(LIBRA_CODE_COV_NATIVE LIBRA_COVERAGE_NATIVE)
option(LIBRA_COVERAGE "Compile with code coverage instrumentation" OFF)

option(LIBRA_DOCS "Enable documentation build" OFF)
option(
  LIBRA_VALGRIND_COMPAT
  "Disable some compiler instructions so 64-bit code can robustly be run under valgrind"
  OFF)
option(LIBRA_ANALYSIS "Enable static analysis checkers" OFF)
option(LIBRA_FORMAT "Enable format checking/application" OFF)
option(LIBRA_SUMMARY "Show a configuration summary" OFF)
option(LIBRA_LTO "Enable Link-Time Optimization" OFF)
option(LIBRA_OPT_NATIVE "Enable native optimization options" OFF)
option(LIBRA_OPT_NO_GUARDS "Disable compiler function safety scaffolding" OFF)
option(LIBRA_OPT_INLINE "Improve cross-{TU,shared lib} optimization" OFF)
option(LIBRA_OPT_LINKER "Eliminate dead code at link time" OFF)
option(LIBRA_OPT_REPORT "Emit-generated reports related to optimizations" OFF)
option(LIBRA_OPT_FAST_MATH "Enable fast (non IEEE-754 compliant) math" OFF)
option(LIBRA_NO_CCACHE "Disable usage of ccache, even if found" OFF)
option(LIBRA_BUILD_PROF "Enable build profiling" OFF)
option(LIBRA_GLOBAL_C_FLAGS "Should LIBRA set C flags globally?" OFF)
option(LIBRA_GLOBAL_CXX_FLAGS "Should LIBRA set C++ flags globally" OFF)
option(LIBRA_FPC_EXPORT "Should LIBRA_FPC be visible downstream?" OFF)
option(LIBRA_ERL_EXPORT "Should LIBRA_ERL be visible downstream?" OFF)
option(LIBRA_LINK_COMPDB
       "Symlink compile_commands.json from the build dir into the source dir"
       ON)

# Library interface/ABI. These change what consumers link against, so they are
# normally set once in project-local.cmake rather than toggled per build.
_libra_reject_removed_variable(LIBRA_OPT_NO_EXCEPTIONS LIBRA_NO_EXCEPTIONS)
_libra_reject_removed_variable(LIBRA_OPT_NO_RTTI LIBRA_NO_RTTI)
_libra_reject_removed_variable(LIBRA_FORTIFY "")
option(LIBRA_NO_EXCEPTIONS "Disable exceptions (C++ only)" OFF)
option(LIBRA_NO_RTTI "Disable RTTI (C++ only)" OFF)
option(LIBRA_GLOBAL_32BIT "Build everything 32 bit instead of platform native"
       OFF)

# Quality gates for shared libraries
option(LIBRA_NO_UNDEFINED
       "Fail linking shared libraries which have undefined symbols" OFF)
option(LIBRA_ABI "Enable ABI dump/check targets for shared libraries" OFF)
option(LIBRA_NO_PACKAGING
       "Disable LIBRA's packaging capabilities for non-conan systems." OFF)

option(LIBRA_COVERAGE_NATIVE
       "Should code coverage be emitted in the compiler's native format?" YES)
option(LIBRA_USE_COMPDB "Should analysis tools use a compilation database?" YES)
option(LIBRA_WERROR "Add -Werror to the list of compiler options" NO)

# 2026-02-02 [JRH]: All of these are cache variables, because option() does not
# support non-boolean things.

set(LIBRA_DRIVER
    "SELF"
    CACHE STRING "{SELF,CONAN} Set the user front end for the build process")

set(LIBRA_PGO
    "NONE"
    CACHE STRING "{NONE,GEN,USE} Compiler PGO generation/use ")

set(LIBRA_FPC
    "INHERIT"
    CACHE STRING
          "{RETURN,ABORT,NONE,INHERIT} Function Precondition Checking (FPC)")

set(LIBRA_ERL
    "INHERIT"
    CACHE
      STRING
      "{NONE, ERROR, WARN, INFO, DEBUG, TRACE, ALL, INHERIT} Set the logging level"
)
set(LIBRA_ABI_BASELINE_DIR
    "${PROJECT_SOURCE_DIR}/abi"
    CACHE STRING "The location of project ABI info")
set(LIBRA_SAN
    ${LIBRA_SAN_DEFAULT}
    CACHE STRING "{NONE,MSAN,ASAN,SSAN,UBSAN,TSAN}")
set(LIBRA_STDLIB
    ${LIBRA_STDLIB_DEFAULT}
    CACHE STRING "{NONE, CXX, STDCXX}")

# Unlike the MATCHER variables (which encode naming conventions and belong in
# project-local.cmake), these control whether tests are registered with CTest
# and are legitimate per-build knobs — e.g. a CI job that wants to skip slow
# integration tests can pass -DLIBRA_CTEST_INCLUDE_INTEGRATION_TESTS=NO.
set(LIBRA_CTEST_INCLUDE_UNIT_TESTS
    ${LIBRA_CTEST_INCLUDE_UNIT_TESTS_DEFAULT}
    CACHE STRING "Register discovered unit tests with CTest (YES/NO)")
set(LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS
    ${LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS_DEFAULT}
    CACHE STRING "Register discovered integration tests with CTest (YES/NO)")
set(LIBRA_CTEST_INCLUDE_REGRESSION_TESTS
    ${LIBRA_CTEST_INCLUDE_REGRESSION_TESTS_DEFAULT}
    CACHE STRING "Register discovered regression tests with CTest (YES/NO)")
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  set(_LIBRA_TARGETS
      ""
      CACHE INTERNAL "List of target to apply LIBRA magic to" FORCE)
endif()

# Point <source>/compile_commands.json at this build's database, replacing any
# existing link, so it follows the build dir configured last. A failure is only
# a warning: it's a convenience for editors, not part of the build.
if(PROJECT_IS_TOP_LEVEL
   AND LIBRA_LINK_COMPDB
   AND NOT CMAKE_SOURCE_DIR STREQUAL CMAKE_BINARY_DIR)
  file(REMOVE ${CMAKE_SOURCE_DIR}/compile_commands.json)
  file(
    CREATE_LINK ${CMAKE_BINARY_DIR}/compile_commands.json
    ${CMAKE_SOURCE_DIR}/compile_commands.json
    RESULT _libra_compdb_result
    SYMBOLIC)
  if(NOT _libra_compdb_result EQUAL 0)
    libra_message(
      WARNING
      "Could not link compile_commands.json into the source dir: ${_libra_compdb_result}"
    )
  endif()
endif()

# ##############################################################################
# Conan Configuration
#
# Disable all packaging stuff, connect to conan's cmake interface.
#
# We attempt to automatically detect if LIBRA is running under conan by checking
# for some variables that conan defines. This is not guaranteed to work, but
# heuristically seems to work pretty well.
#
# IMPORTANT! On x64, conan defines a number of flag variables with -m64, but
# doesn't do anything analogous for e.g. arm. So those flags will be unset.
# However, CONAN_RUNTIME_LIB_DIRS is defined in both cases, but hinging conan
# detection for arm on a single variable is rather brittle, so we add a check
# for the toolchain file matching a specific substring to help with that.
# ##############################################################################
set(_libra_conan_var_check_list
    CONAN_EXPORTED
    CONAN_CMAKE_TOOLCHAIN_FILE
    CONAN_C_FLAGS
    CONAN_CXX_FLAGS
    CONAN_RUNTIME_LIB_DIRS
    CONAN_EXE_LINKER_FLAGS
    CONAN_SHARED_LINKER_FLAGS)
foreach(var ${_libra_conan_var_check_list})
  if(DEFINED ${var})
    libra_message(STATUS "${var} defined, probably a conan-based environment")
    set(LIBRA_DRIVER "CONAN")
    break()
  endif()
endforeach()

string(FIND "${CMAKE_TOOLCHAIN_FILE}" "generators/conan_toolchain.cmake"
            string_position)
if(string_position GREATER -1)
  libra_message(
    STATUS
    "CMAKE_TOOLCHAIN_FILE matches conan conventions; probably a conan-based environment"
  )
  set(LIBRA_DRIVER "CONAN")
endif()

set(_LIBRA_CREATE_UNINSTALL NO)
if("${LIBRA_DRIVER}" MATCHES "CONAN")
  libra_message(STATUS "Conan detected--using LIBRA_DRIVER=CONAN")

  # This is how the conan docs show to test this variable; testing any other way
  # didn't work.
  if(NOT BUILD_TESTING STREQUAL OFF)
    set(LIBRA_TESTS ON)
  else()
    set(LIBRA_TESTS OFF)
  endif()

else()
  if(PROJECT_IS_TOP_LEVEL)
    if(NOT LIBRA_NO_PACKAGING)
      include(libra/package/components)
      include(libra/package/install)
      include(libra/package/deploy)
      # Created after project-local.cmake, so a project's own uninstall target
      # takes precedence.
      set(_LIBRA_CREATE_UNINSTALL YES)
    else()
      libra_message(STATUS "Disable packaging capabilities by request")
    endif()
  endif()
endif()

# # 2026-09-24 [JRH]: GNUInstallDirs must be included at directory scope here:
# the output dirs below depend on CMAKE_INSTALL_{LIB,BIN}DIR. It used to be
# pulled in as a side effect of including libra/package/install at module scope,
# but that include now lives inside the install functions (to avoid the "no
# architecture" warning when LIBRA itself is configured with LANGUAGES NONE).
# Including it here is safe: LIBRA's own project.cmake only runs in consuming
# projects, which have already enabled a language.
include(GNUInstallDirs)

# We do this even under conan, because a conan-specific flat layout is
# unnecessary — conan doesn't care where the build outputs land, it only cares
# about the install layout (what goes where after cmake --install). The build
# output directory is purely a developer convenience.
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/${CMAKE_INSTALL_BINDIR})

# ##############################################################################
# Source Definitions
# ##############################################################################
# Project name is set via CMAKE_CURRENT_SOURCE_DIR to get the name of the
# directory that LIBRA is used in, not the name of the directory where LIBRA
# resides (which can be anywhere).
#
# <project>_DIR is kept for compatibility and is always the source dir. (It used
# to be guarded by a test that was always true; a pre-set value can't be trusted
# anyway, since <Pkg>_DIR is also find_package()'s config-dir variable.)
set(${PROJECT_NAME}_DIR ${CMAKE_CURRENT_SOURCE_DIR})

set(${PROJECT_NAME}_SRC_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src)
set(${PROJECT_NAME}_INC_PATH ${CMAKE_CURRENT_SOURCE_DIR}/include)
set(${PROJECT_NAME}_TESTS_PATH ${CMAKE_CURRENT_SOURCE_DIR}/tests)

# 2024-11-18 [JRH]: See the docs for the rationale behind using globbing in
# LIBRA.
file(GLOB_RECURSE ${PROJECT_NAME}_C_SRC ${${PROJECT_NAME}_SRC_PATH}/*.c)
file(GLOB_RECURSE ${PROJECT_NAME}_CXX_SRC ${${PROJECT_NAME}_SRC_PATH}/*.cpp)
file(GLOB_RECURSE ${PROJECT_NAME}_C_HEADERS ${${PROJECT_NAME}_INC_PATH}/*.h)
file(GLOB_RECURSE ${PROJECT_NAME}_CXX_HEADERS ${${PROJECT_NAME}_INC_PATH}/*.hpp
     ${${PROJECT_NAME}_SRC_PATH}/*.hpp)
file(GLOB_RECURSE ${PROJECT_NAME}_CXX_TESTS_SRC
     ${${PROJECT_NAME}_TESTS_PATH}/*.cpp)
file(GLOB_RECURSE ${PROJECT_NAME}_CXX_TESTS_HEADERS
     ${${PROJECT_NAME}_TESTS_PATH}/*.hpp)
file(GLOB_RECURSE ${PROJECT_NAME}_C_TESTS_SRC ${${PROJECT_NAME}_TESTS_PATH}/*.c)
file(GLOB_RECURSE ${PROJECT_NAME}_C_TESTS_HEADERS
     ${${PROJECT_NAME}_TESTS_PATH}/*.h)

# The top-level CMakeLists.txt, anything under cmake/, and the CMakeLists.txt
# files in src/ and tests/.
file(GLOB ${PROJECT_NAME}_CMAKE_SRC ${PROJECT_SOURCE_DIR}/CMakeLists.txt)
file(
  GLOB_RECURSE
  _libra_cmake_src_nested
  ${PROJECT_SOURCE_DIR}/cmake/*.cmake
  ${PROJECT_SOURCE_DIR}/src/CMakeLists.txt
  ${PROJECT_SOURCE_DIR}/tests/CMakeLists.txt)
list(APPEND ${PROJECT_NAME}_CMAKE_SRC ${_libra_cmake_src_nested})

# Should not be needed because cmake-format picks up cmake files in the .conan2
# directory when we use recursive globbing, but we specifically DON'T use that
# here. But just for safety.
if("${LIBRA_DRIVER}" MATCHES "CONAN")
  list(
    FILTER
    ${PROJECT_NAME}_CMAKE_SRC
    EXCLUDE
    REGEX
    "\.conan2")
endif()

set(${PROJECT_NAME}_SRC ${${PROJECT_NAME}_C_SRC} ${${PROJECT_NAME}_CXX_SRC})

# ##############################################################################
# Target Definitions
# ##############################################################################
# Add project-local config.
include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/project-local.cmake)

# Defaults for project-local variables that more than one module reads. Only
# when undefined, so -D, a preset or project-local.cmake (even setting NO) wins.
if(NOT DEFINED LIBRA_CLANG_TOOLS_USE_FIXED_DB)
  set(LIBRA_CLANG_TOOLS_USE_FIXED_DB ${LIBRA_CLANG_TOOLS_USE_FIXED_DB_DEFAULT})
endif()

# Catch removed names set as normal variables in project-local.cmake.
_libra_reject_removed_variable(LIBRA_OPT_NO_EXCEPTIONS LIBRA_NO_EXCEPTIONS)
_libra_reject_removed_variable(LIBRA_OPT_NO_RTTI LIBRA_NO_RTTI)
_libra_reject_removed_variable(LIBRA_CODE_COV LIBRA_COVERAGE)
_libra_reject_removed_variable(LIBRA_CODE_COV_NATIVE LIBRA_COVERAGE_NATIVE)
_libra_reject_removed_variable(LIBRA_FORTIFY "")

if(_LIBRA_CREATE_UNINSTALL)
  include(libra/package/uninstall)
endif()

# What tests, analysis, header stubs and negative tests use as "the project's
# code".
if(NOT DEFINED LIBRA_MAIN_TARGET)
  set(LIBRA_MAIN_TARGET ${PROJECT_NAME})
endif()
set(_LIBRA_MAIN_USAGE "")
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  _libra_create_main_target()
endif()

# Analysis/stub language: C++ when the project enables it, else C (a C-only
# project has no C++ sources to analyze).
if(NOT LIBRA_ANALYSIS_LANGUAGE)
  get_property(_libra_langs GLOBAL PROPERTY ENABLED_LANGUAGES)
  if("CXX" IN_LIST _libra_langs)
    set(LIBRA_ANALYSIS_LANGUAGE CXX)
  else()
    set(LIBRA_ANALYSIS_LANGUAGE C)
  endif()
endif()

# ##############################################################################
# Build/Compiler Configuration
# ##############################################################################
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE "Release")
endif()
libra_message(STATUS
              "Configuring ${PROJECT_NAME} for ${CMAKE_BUILD_TYPE} build")

# Must be before build types to populate options
include(libra/compile/compiler)
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  include(libra/compile/build-types)
endif()

# Library interface: visibility, SONAME, undefined symbol checking.
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  include(libra/abi/interface)
endif()

# Must be after compile options are populated
include(libra/build_meta_finalize)

# ##############################################################################
# Code Checking/Analysis Options
# ##############################################################################
include(libra/analyze/analyze)
include(libra/format/format)
include(libra/abi/check)

# ##############################################################################
# Documentation Options
# ##############################################################################
include(libra/docs/docs)

# ##############################################################################
# Testing Options
#
# Code coverage is included here because the way you get coverage info is
# (presumably) by running some tests. Fits better here than in analyze/.
# ##############################################################################
include(libra/test/testing)
include(libra/test/coverage)

# ##############################################################################
# Config Summary
# ##############################################################################
set(_json_output "${CMAKE_BINARY_DIR}/libra_targets.json")
_libra_create_targets_json(${_json_output})

if(NOT TARGET help-targets)
  set(_this_script "${CMAKE_CURRENT_LIST_DIR}/help_targets.cmake")
  add_custom_target(
    help-targets
    COMMAND
      ${CMAKE_COMMAND} -DLIBRA_JSON_FILE=${_json_output}
      -D_LIBRA_SUMMARY_COL_TARGET=${_LIBRA_SUMMARY_COL_TARGET}
      -D_LIBRA_SUMMARY_SEP_WIDTH=${_LIBRA_SUMMARY_SEP_WIDTH} -P${_this_script}
    VERBATIM
    COMMENT "LIBRA target availability"
    USES_TERMINAL)
endif()

if(${LIBRA_SUMMARY})
  if(NOT ${_LIBRA_SHOWED_SUMMARY})
    libra_config_summary()
  endif()
else()
  libra_message(
    STATUS
    "Configuration complete for ${PROJECT_NAME}. To see a detailed configuration summary, re-run with -DLIBRA_SUMMARY=YES."
  )

endif()

get_filename_component(MAKE_NAME ${CMAKE_MAKE_PROGRAM} NAME)

libra_message(STATUS
              "Run '${MAKE_NAME} help-targets' to see available build targets.")
