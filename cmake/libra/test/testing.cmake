#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# ##############################################################################
# Testing Options
# ##############################################################################
include(libra/messaging)
include(libra/defaults)
include(libra/test/negative)
include(libra/utils)

# ##############################################################################
# Test sources
# ##############################################################################
set(${PROJECT_NAME}_TEST_PATH ${CMAKE_CURRENT_SOURCE_DIR}/tests)

# Matcher variables: set in project-local.cmake to encode the project's
# file-naming convention.  Non-cache: they are a structural property of the
# project, not a per-build knob.  All guards use if(NOT DEFINED ...) so that any
# project-local value, including an unusual one, is always respected.
if(NOT DEFINED LIBRA_UNIT_TEST_MATCHER)
  set(LIBRA_UNIT_TEST_MATCHER ${LIBRA_UNIT_TEST_MATCHER_DEFAULT})
endif()

if(NOT DEFINED LIBRA_INTEGRATION_TEST_MATCHER)
  set(LIBRA_INTEGRATION_TEST_MATCHER ${LIBRA_INTEGRATION_TEST_MATCHER_DEFAULT})
endif()

if(NOT DEFINED LIBRA_REGRESSION_TEST_MATCHER)
  set(LIBRA_REGRESSION_TEST_MATCHER ${LIBRA_REGRESSION_TEST_MATCHER_DEFAULT})
endif()

if(NOT DEFINED LIBRA_TEST_HARNESS_MATCHER)
  set(LIBRA_TEST_HARNESS_MATCHER ${LIBRA_TEST_HARNESS_MATCHER_DEFAULT})
endif()

# ##############################################################################
# Extension classification
# ##############################################################################

# Extensions compiled into test executables via add_executable/linking.
set(_LIBRA_COMPILED_EXTENSIONS c cpp)

# Extensions run via an interpreter.
set(_LIBRA_INTERPRETED_EXTENSIONS bats py sh)

# Map interpreted extensions to their interpreter executable.
if(NOT LIBRA_bats_INTERPRETER)
  set(LIBRA_bats_INTERPRETER ${LIBRA_bats_INTERPRETER_DEFAULT})
endif()
if(NOT LIBRA_py_INTERPRETER)
  set(LIBRA_py_INTERPRETER ${LIBRA_py_INTERPRETER_DEFAULT})
endif()
if(NOT LIBRA_sh_INTERPRETER)
  set(LIBRA_sh_INTERPRETER ${LIBRA_sh_INTERPRETER_DEFAULT})
endif()

# ##############################################################################
# Glob for all test sources
#
# Four categories, each with three types (unit / integration / regression):
#
# LIBRA_<ext>_utests / itests / rtests   compiled and interpreted tests
# LIBRA_neg_utests / neg_itests / neg_rtests  negative compile tests
#
# Negative tests are globbed separately (*.neg.cpp, *.neg.c) to populate their
# own lists. They are naturally excluded from the compiled extension lists
# because *-utest.cpp does not match *-utest.neg.cpp.
# ##############################################################################

# --- Compiled and interpreted extensions -------------------------------------
foreach(ext ${_LIBRA_COMPILED_EXTENSIONS} ${_LIBRA_INTERPRETED_EXTENSIONS})
  string(REPLACE "." "_" ext_var ${ext})
  file(GLOB_RECURSE LIBRA_${ext_var}_utests
       ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_UNIT_TEST_MATCHER}.${ext})
  file(GLOB_RECURSE LIBRA_${ext_var}_itests
       ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_INTEGRATION_TEST_MATCHER}.${ext})
  file(GLOB_RECURSE LIBRA_${ext_var}_rtests
       ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_REGRESSION_TEST_MATCHER}.${ext})
endforeach()

# --- Negative compile tests --------------------------------------------------

set(LIBRA_neg_utests "")
set(LIBRA_neg_itests "")
set(LIBRA_neg_rtests "")

foreach(neg_ext ${_LIBRA_NEGATIVE_EXTENSIONS})
  file(GLOB_RECURSE _neg_candidates ${${PROJECT_NAME}_TEST_PATH}/*.${neg_ext})

  foreach(f ${_neg_candidates})
    get_filename_component(_fname ${f} NAME)
    if(_fname MATCHES "${LIBRA_UNIT_TEST_MATCHER}\\.${neg_ext}$")
      list(APPEND LIBRA_neg_utests ${f})
    elseif(_fname MATCHES "${LIBRA_INTEGRATION_TEST_MATCHER}\\.${neg_ext}$")
      list(APPEND LIBRA_neg_itests ${f})
    elseif(_fname MATCHES "${LIBRA_REGRESSION_TEST_MATCHER}\\.${neg_ext}$")
      list(APPEND LIBRA_neg_rtests ${f})
    endif()
  endforeach()
endforeach()

# --- Test harness sources -----------------------------------------------------
file(GLOB_RECURSE LIBRA_c_test_harness
     ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_TEST_HARNESS_MATCHER}.c
     ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_TEST_HARNESS_MATCHER}.h)

file(GLOB_RECURSE LIBRA_cxx_test_harness
     ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_TEST_HARNESS_MATCHER}.cpp
     ${${PROJECT_NAME}_TEST_PATH}/*${LIBRA_TEST_HARNESS_MATCHER}.hpp)

set(LIBRA_test_harness)

if(LIBRA_cxx_test_harness)
  set(LIBRA_HAVE_cxx_test_harness YES)
  set(LIBRA_test_harness "${LIBRA_test_harness};${PROJECT_NAME}-cxx-harness")
endif()

if(LIBRA_c_test_harness)
  set(LIBRA_HAVE_c_test_harness YES)
  set(LIBRA_test_harness "${LIBRA_test_harness};${PROJECT_NAME}-c-harness")
endif()

#[[.rst:
.. cmake:command:: _libra_check_test_name

  Fail with a clear message if a test's name is already a target: two test
  files with the same stem (in different directories, or x-utest.cpp next to
  x-utest.neg.cpp), or a test named like a project target.
]]
function(_libra_check_test_name test_name file)
  if(TARGET ${test_name})
    libra_error(
      "Test ${file} would create target '${test_name}', which already exists "
      "(another test with the same file name, or a project target). Test "
      "names come from the file name without directory or extension, so "
      "rename one of them.")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_enable_single_compiled_test

  Enable a single compiled test (C/C++)
]]
function(_libra_enable_single_compiled_test t UMBRELLA_TARGET INCLUDE_IN_CTEST)
  # Tests are named the same thing as their source file, sans extension, in the
  # spirit of the Principle of Least Surprise. Directory structure w.r.t. tests
  # is preserved.
  get_filename_component(test_name ${t} NAME_WE)
  get_filename_component(test_file ${t} NAME)
  get_filename_component(test_dir ${t} DIRECTORY)
  file(RELATIVE_PATH test_parent ${CMAKE_CURRENT_SOURCE_DIR}/tests ${test_dir})
  set(test_path ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${test_parent}/${test_name})
  _libra_check_test_name(${test_name} ${t})

  # Define the test executable
  add_executable(${test_name} EXCLUDE_FROM_ALL ${t})
  # Test might depend on headers under <repo root>/tests
  target_include_directories(${test_name} PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

  _libra_configure_standard(${test_name})
  # The linker language comes from the test's own source and what it links (a
  # C test linking a C++ static library still links as C++). Forcing CXX broke
  # every C test in C-only projects, where there is no C++ link rule.
  set_target_properties(
    ${test_name} PROPERTIES RUNTIME_OUTPUT_DIRECTORY
                            ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${test_parent})

  # Tests depend on the project library, test harness, and any declared test
  # harness libs. Order is intentional: the test harness must come last, because
  # there may be e.g. weak symbols in the test harness static libs which need to
  # be resolved by the test harness.
  target_link_libraries(
    ${test_name} PUBLIC ${_LIBRA_MAIN_USAGE} ${LIBRA_TEST_HARNESS_LIBS}
                        ${LIBRA_test_harness})
  # LIBRA's link options (sanitizer runtimes etc.), which a shared main
  # library doesn't pass on.
  if(TARGET "${_LIBRA_LINK_OPTS_TARGET}")
    target_link_libraries(${test_name} PRIVATE ${_LIBRA_LINK_OPTS_TARGET})
  endif()

  # If the project is a C project, then we will probably be casting in the C
  # way, so turn off the usual compile warnings about this.
  #
  # This will only work with GCC/clang compilers, but that's OK for now, as I'm
  # not doing anything that requires running unit tests on strange platforms
  # requiring more exotic compilers.
  get_property(LANGUAGES_LIST GLOBAL PROPERTY ENABLED_LANGUAGES)
  if("C" IN_LIST LANGUAGES_LIST)
    target_compile_options(
      ${test_name}
      PUBLIC $<$<COMPILE_LANGUAGE:CXX>:-Wno-old-style-cast>
             $<$<COMPILE_LANGUAGE:CXX>:-Wno-useless-cast>)
  endif()

  # Add the test executable to CTest
  if(INCLUDE_IN_CTEST)
    add_test(${test_name} ${test_path})
    # Set target properties:
    #
    # * Add the {unit,regression,integration} label for more convenient ctest
    #   usage.
    #
    # BLESS (and any other variable) set on the ctest/clibra invocation reaches
    # tests through normal environment inheritance; setting it here would bake
    # in its configure-time value and override the runtime one.
    #
    # Derive label from umbrella target name: "unit-tests" -> "unit"
    string(REPLACE "-tests" "" test_label ${UMBRELLA_TARGET})
    set_tests_properties(
      ${test_name} PROPERTIES LABELS ${test_label} WORKING_DIRECTORY
                              ${CMAKE_SOURCE_DIR})

  endif()

  # Add to global umbrella target
  add_dependencies(${UMBRELLA_TARGET} ${test_name})

  # Add to global "build-and-test" target to build library+test harness+unit
  # tests and then run the unit tests
  add_dependencies(build-and-test ${test_name})
endfunction()

#[[.rst:
.. cmake:command:: _libra_enable_single_interpreted_test

  Enable a single interpreted test (BATS, Python, shell, etc.)
]]
function(_libra_enable_single_interpreted_test t UMBRELLA_TARGET INCLUDE_IN_CTEST)
  get_filename_component(test_name ${t} NAME_WE)
  get_filename_component(test_ext ${t} EXT)

  # Strip the leading dot from the extension to get the key
  string(SUBSTRING ${test_ext} 1 -1 ext_key)

  # Look up the interpreter for this extension
  if(NOT DEFINED LIBRA_${ext_key}_INTERPRETER)
    libra_message(
      WARNING
      "No interpreter registered for extension '${ext_key}' (file: ${t}) -- skipping"
    )
    return()
  endif()

  # NO_CACHE: a later change to LIBRA_<ext>_INTERPRETER takes effect.
  find_program(_LIBRA_${ext_key}_INTERP_EXE ${LIBRA_${ext_key}_INTERPRETER}
               NO_CACHE)
  if(NOT _LIBRA_${ext_key}_INTERP_EXE)
    string(CONCAT _msg "Interpreter '${LIBRA_${ext_key}_INTERPRETER}' for "
                  "extension '${ext_key}' not found -- skipping ${test_name}")
    libra_message(WARNING "${_msg}")
    return()
  endif()

  _libra_check_test_name(${test_name} ${t})

  # Interpreted tests have nothing to compile, so register with ctest directly.
  # Like compiled tests they run from the project's source directory (set
  # below).
  if(INCLUDE_IN_CTEST)
    add_test(
      NAME ${test_name}
      COMMAND ${_LIBRA_${ext_key}_INTERP_EXE}
              ${LIBRA_${ext_key}_INTERPRETER_ARGS} ${t})

    # Set target properties:
    #
    # * Add the {unit,regression,integration} label for more convenient ctest
    #   usage.
    #
    # BLESS (and any other variable) set on the ctest/clibra invocation reaches
    # tests through normal environment inheritance; setting it here would bake
    # in its configure-time value and override the runtime one.
    #
    # Derive label from umbrella target name: "unit-tests" -> "unit"
    string(REPLACE "-tests" "" test_label ${UMBRELLA_TARGET})
    set_tests_properties(
      ${test_name} PROPERTIES LABELS ${test_label} WORKING_DIRECTORY
                              ${CMAKE_SOURCE_DIR})

  endif()

  # No-op target — named handle for build-and-test only
  add_custom_target(${test_name})

  # NOT added to umbrella (unit-tests/integration-tests/regression-tests) since
  # there's nothing to build -- only build-and-test runs them via ctest
  add_dependencies(build-and-test ${test_name})
endfunction()

#[[.rst:
.. cmake:command:: _libra_enable_single_negative_compile_test

  Enable a single negative compilation test (.neg.c / .neg.cpp)

  The source file is expected to FAIL compilation. The custom target invokes the
  compiler directly and inverts the exit code so that:

  * compiler rejects the file  → target succeeds → ctest passes
  * compiler accepts the file → target fails → ctest fails

  If a companion <name>.expected file exists alongside the source, its contents
  are treated as a string that must appear somewhere in the compiler's stderr
  output. This lets tests assert not just that compilation failed, but that it
  failed with the right message.
]]
function(_libra_enable_single_negative_compile_test t UMBRELLA_TARGET INCLUDE_IN_CTEST)
  get_filename_component(test_name ${t} NAME_WE)
  _libra_check_test_name(${test_name} ${t})
  get_filename_component(test_dir ${t} DIRECTORY)
  get_filename_component(test_file ${t} NAME)

  # ------------------------------------------------------------------
  # Select compiler and language standard based on file extension.
  # ------------------------------------------------------------------
  get_property(_languages GLOBAL PROPERTY ENABLED_LANGUAGES)
  if(test_file MATCHES "\\.neg\\.cpp$")
    set(_lang CXX)
    set(_std_flag "-std=c++${LIBRA_CXX_STANDARD}")
  else()
    set(_lang C)
    set(_std_flag "-std=c${LIBRA_C_STANDARD}")
  endif()
  if(NOT _lang IN_LIST _languages)
    libra_message(WARNING "Skipping negative test ${test_file}: language "
                  "${_lang} is not enabled in project ${PROJECT_NAME}")
    return()
  endif()
  set(_compiler ${CMAKE_${_lang}_COMPILER})

  # ------------------------------------------------------------------
  # Response file of flags, written at generate time so generator expressions
  # resolve: the project's include directories, definitions and options come
  # from the aggregate main target, transitively (libraries it links included).
  # Warning flags are left out; they don't matter for these tests.
  # ------------------------------------------------------------------
  set(_rsp_file "${CMAKE_CURRENT_BINARY_DIR}/${test_name}.rsp")
  set(_rsp_lines)
  if(_LIBRA_MAIN_USAGE)
    set(_m ${_LIBRA_MAIN_USAGE})
    foreach(
      _pair IN
      ITEMS "INTERFACE_INCLUDE_DIRECTORIES|-I"
            "INTERFACE_SYSTEM_INCLUDE_DIRECTORIES|-isystem"
            "INTERFACE_COMPILE_DEFINITIONS|-D")
      string(REPLACE "|" ";" _pair "${_pair}")
      list(GET _pair 0 _prop)
      list(GET _pair 1 _flag)
      set(_vals "$<FILTER:$<TARGET_PROPERTY:${_m},${_prop}>,EXCLUDE,^$>")
      list(APPEND _rsp_lines
           "$<$<BOOL:${_vals}>:${_flag}\"$<JOIN:${_vals},\"\n${_flag}\">\">")
    endforeach()
    set(_opts
        "$<FILTER:$<TARGET_PROPERTY:${_m},INTERFACE_COMPILE_OPTIONS>,EXCLUDE,^(-W.*)?$>"
    )
    list(APPEND _rsp_lines "$<$<BOOL:${_opts}>:$<JOIN:${_opts},\n>>")
  endif()

  # Escape-hatch: anything the targets don't carry.
  foreach(d ${LIBRA_NEGATIVE_TEST_INCLUDE_DIRS})
    list(APPEND _rsp_lines "-I\"${d}\"")
  endforeach()
  foreach(f ${LIBRA_NEGATIVE_TEST_COMPILE_FLAGS})
    list(APPEND _rsp_lines "${f}")
  endforeach()

  list(JOIN _rsp_lines "\n" _rsp_content)
  file(
    GENERATE
    OUTPUT "${_rsp_file}"
    CONTENT "${_rsp_content}\n")

  # ------------------------------------------------------------------
  # Companion .expected file. NAME_WE strips only the final extension (.cpp /
  # .c), leaving .neg in the stem; strip it to get the true stem. The file is
  # read when the test runs, so editing it needs no reconfigure.
  # ------------------------------------------------------------------
  string(REGEX REPLACE "\\.neg$" "" _stem "${test_name}")
  set(_expected_file "${test_dir}/${_stem}.expected")

  add_custom_target(
    ${test_name}
    COMMAND
      ${CMAKE_COMMAND} -DCOMPILER=${_compiler} -DSTD=${_std_flag}
      -DRSP=${_rsp_file} -DSOURCE=${t} -DEXPECTED=${_expected_file} -P
      ${_LIBRA_NEGATIVE_CHECK_SCRIPT}
    COMMENT "Negative compile test: ${test_name}"
    VERBATIM)

  if(INCLUDE_IN_CTEST)
    add_test(NAME ${test_name}
             COMMAND ${CMAKE_COMMAND} --build ${CMAKE_BINARY_DIR} --target
                     ${test_name})

    string(REPLACE "-tests" "" test_label ${UMBRELLA_TARGET})

    set_tests_properties(
      ${test_name} PROPERTIES LABELS "${test_label}" WORKING_DIRECTORY
                              ${CMAKE_SOURCE_DIR})
  endif()

  # Negative tests participate in the umbrella target so "make unit-tests"
  # builds and validates them alongside positive tests.
  add_dependencies(${UMBRELLA_TARGET} ${test_name})
  add_dependencies(build-and-test ${test_name})
endfunction()

#[[.rst:
.. cmake:command:: _libra_dispatch_enable_single_test

  Dispatch: compiled vs interpreted (Negative compile tests are registered
  directly, never reach this function)
]]
function(_libra_dispatch_enable_single_test t UMBRELLA_TARGET INCLUDE_IN_CTEST)
  get_filename_component(test_ext ${t} EXT)
  string(SUBSTRING ${test_ext} 1 -1 ext_key)

  if(ext_key IN_LIST _LIBRA_COMPILED_EXTENSIONS)
    _libra_enable_single_compiled_test(${t} ${UMBRELLA_TARGET}
                                       "${INCLUDE_IN_CTEST}")
  else()
    _libra_enable_single_interpreted_test(${t} ${UMBRELLA_TARGET}
                                          "${INCLUDE_IN_CTEST}")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_configure_test_harness

  Configure test harness (C/C++ only)
]]
function(_libra_configure_test_harness)
  foreach(pkg ${LIBRA_TEST_HARNESS_PACKAGES})
    find_package(${pkg} CONFIG REQUIRED)
  endforeach()

  if(NOT TARGET ${PROJECT_NAME}-c-harness AND "${LIBRA_HAVE_c_test_harness}"
                                              MATCHES "YES")
    add_library(${PROJECT_NAME}-c-harness STATIC EXCLUDE_FROM_ALL
                ${LIBRA_c_test_harness})
    _libra_configure_standard(${PROJECT_NAME}-c-harness)

    set_target_properties(${PROJECT_NAME}-c-harness PROPERTIES LINKER_LANGUAGE
                                                               C)
    # Harness might depend on headers under <repo root>/tests
    target_include_directories(${PROJECT_NAME}-c-harness
                               PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

    # Have to link with the main project to propagate includes, defines, etc.
    target_link_libraries(${PROJECT_NAME}-c-harness
                          PUBLIC ${_LIBRA_MAIN_USAGE} ${LIBRA_TEST_HARNESS_LIBS})
  endif()

  # Create C++ test harness
  if(NOT TARGET ${PROJECT_NAME}-cxx-harness AND "${LIBRA_HAVE_cxx_test_harness}"
                                                MATCHES "YES")
    add_library(${PROJECT_NAME}-cxx-harness STATIC EXCLUDE_FROM_ALL
                ${LIBRA_cxx_test_harness})
    _libra_configure_standard(${PROJECT_NAME}-cxx-harness)

    set_target_properties(${PROJECT_NAME}-cxx-harness PROPERTIES LINKER_LANGUAGE
                                                                 CXX)

    # Harness might depend on headers under <repo root>/tests
    target_include_directories(${PROJECT_NAME}-cxx-harness
                               PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

    # Have to link with the main project to propagate includes, defines, etc.
    target_link_libraries(${PROJECT_NAME}-cxx-harness
                          PUBLIC ${_LIBRA_MAIN_USAGE} ${LIBRA_TEST_HARNESS_LIBS})

    # If the project is a C project, then we will probably be casting in the C
    # way, so turn off the usual compile warnings about this.
    #
    # This will only work with GCC/clang compilers, but that's OK for now, as
    # I'm not doing anything that requires running unit tests on strange
    # platforms requiring more exotic compilers.
    get_property(LANGUAGES_LIST GLOBAL PROPERTY ENABLED_LANGUAGES)
    if("C" IN_LIST LANGUAGES_LIST)
      target_compile_options(
        ${PROJECT_NAME}-cxx-harness
        PUBLIC $<$<COMPILE_LANGUAGE:CXX>:-Wno-old-style-cast>
               $<$<COMPILE_LANGUAGE:CXX>:-Wno-useless-cast>)
    endif()

  endif()
endfunction()

# ##############################################################################
# Helper: register all tests of one category (unit/integration/regression)
#
# Arguments: CATEGORY_LABEL   -- "unit", "integration", or "regression"
# UMBRELLA_TARGET  -- CMake target name, e.g. "unit-tests" CTEST_FLAG       --
# value of LIBRA_CTEST_INCLUDE_<X>_TESTS LIST_SUFFIX      -- suffix used in
# LIBRA_<ext>_<suffix> glob vars ("utests", "itests", "rtests") Sets in parent
# scope: _libra_n_<LIST_SUFFIX>  -- total count registered
# ##############################################################################
function(
  _libra_register_tests
  CATEGORY_LABEL
  UMBRELLA_TARGET
  CTEST_FLAG
  LIST_SUFFIX)
  set(_total 0)
  set(_breakdown "")
  foreach(ext ${_LIBRA_COMPILED_EXTENSIONS} ${_LIBRA_INTERPRETED_EXTENSIONS})
    string(REPLACE "." "_" ext_var ${ext})

    foreach(t ${LIBRA_${ext_var}_${LIST_SUFFIX}})
      string(FIND "${t}" ".#" _pos)
      if(NOT _pos EQUAL -1)
        continue()
      endif()
      _libra_dispatch_enable_single_test(${t} ${UMBRELLA_TARGET} "${CTEST_FLAG}")
    endforeach()

    list(LENGTH LIBRA_${ext_var}_${LIST_SUFFIX} _n)
    math(EXPR _total "${_total} + ${_n}")
    if(_n GREATER 0)
      if(_breakdown STREQUAL "")
        set(_breakdown "${_n} .${ext}")
      else()
        string(APPEND _breakdown ", ${_n} .${ext}")
      endif()
    endif()
  endforeach()

  set(_libra_n_${LIST_SUFFIX}
      ${_total}
      PARENT_SCOPE)
  set(_libra_breakdown_${LIST_SUFFIX}
      "${_breakdown}"
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_register_neg_tests

  Register the negative compile tests for one category.

  :param NEG_LIST: Name of the list variable holding the tests, e.g.
   ``LIBRA_neg_utests``.

  :param UMBRELLA_TARGET: The category's umbrella build target.

  :param CTEST_FLAG: The value of the category's
   :cmake:variable:`LIBRA_CTEST_INCLUDE_UNIT_TESTS`,
   :cmake:variable:`LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS` or
   :cmake:variable:`LIBRA_CTEST_INCLUDE_REGRESSION_TESTS`.
]]
function(_libra_register_neg_tests NEG_LIST UMBRELLA_TARGET CTEST_FLAG)
  foreach(t ${${NEG_LIST}})
    string(FIND "${t}" ".#" _pos)
    if(NOT _pos EQUAL -1)
      continue()
    endif()
    _libra_enable_single_negative_compile_test(${t} ${UMBRELLA_TARGET}
                                                "${CTEST_FLAG}")
  endforeach()
endfunction()

# ##############################################################################
# Register all tests
# ##############################################################################
if(LIBRA_TESTS AND CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  libra_message(STATUS "Configuring testing")
  # This also does enable_testing(), but also configures the
  # DartConfiguration.tcl file needed to run tests under valgrind
  include(CTest)

  # Basic test setup
  _libra_configure_test_harness()

  # Target for building and running all tests
  add_custom_target(
    build-and-test COMMAND ${CMAKE_CTEST_COMMAND} --test-dir
                           ${CMAKE_CURRENT_BINARY_DIR} --output-on-failure)

  # Target for building all unit tests
  add_custom_target(unit-tests)
  set_target_properties(unit-tests PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                              EXCLUDE_FROM_ALL 1)
  # Target for building all integration tests
  add_custom_target(integration-tests)
  set_target_properties(integration-tests PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD
                                                     1 EXCLUDE_FROM_ALL 1)

  # Target for building all regression tests
  add_custom_target(regression-tests)
  set_target_properties(regression-tests PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                    EXCLUDE_FROM_ALL 1)
  add_custom_target(all-tests)
  set_target_properties(all-tests PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                             EXCLUDE_FROM_ALL 1)

  add_dependencies(all-tests unit-tests integration-tests regression-tests)

  list(APPEND CMAKE_MESSAGE_INDENT " ")

  # Quoted: an empty LIBRA_CTEST_INCLUDE_* must still be one argument.
  _libra_register_tests(unit unit-tests "${LIBRA_CTEST_INCLUDE_UNIT_TESTS}"
                        utests)
  _libra_register_tests(integration integration-tests
                        "${LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS}" itests)
  _libra_register_tests(regression regression-tests
                        "${LIBRA_CTEST_INCLUDE_REGRESSION_TESTS}" rtests)

  _libra_register_neg_tests(LIBRA_neg_utests unit-tests
                            "${LIBRA_CTEST_INCLUDE_UNIT_TESTS}")
  _libra_register_neg_tests(LIBRA_neg_itests integration-tests
                            "${LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS}")
  _libra_register_neg_tests(LIBRA_neg_rtests regression-tests
                            "${LIBRA_CTEST_INCLUDE_REGRESSION_TESTS}")

  list(LENGTH LIBRA_neg_utests _n_neg_u)
  list(LENGTH LIBRA_neg_itests _n_neg_i)
  list(LENGTH LIBRA_neg_rtests _n_neg_r)
  math(EXPR _n_neg_total "${_n_neg_u} + ${_n_neg_i} + ${_n_neg_r}")

  # Format each line as "N (breakdown)" or just "0" when empty
  foreach(_suffix utests itests rtests)
    if(_libra_breakdown_${_suffix} STREQUAL "")
      set(_libra_summary_${_suffix} "${_libra_n_${_suffix}}")
    else()
      set(_libra_summary_${_suffix}
          "${_libra_n_${_suffix}} (${_libra_breakdown_${_suffix}})")
    endif()
  endforeach()

  libra_message(STATUS "unit:        ${_libra_summary_utests}")
  libra_message(STATUS "integration: ${_libra_summary_itests}")
  libra_message(STATUS "regression:  ${_libra_summary_rtests}")
  libra_message(STATUS "negative:    ${_n_neg_total}")

  list(POP_BACK CMAKE_MESSAGE_INDENT)
  _libra_register_custom_target(unit-tests LIBRA_TESTS NONE)
  _libra_register_custom_target(integration-tests LIBRA_TESTS NONE)
  _libra_register_custom_target(regression-tests LIBRA_TESTS NONE)
  _libra_register_custom_target(all-tests LIBRA_TESTS NONE)
endif()
