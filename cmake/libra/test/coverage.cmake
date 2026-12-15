#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#

include(libra/messaging)
include(libra/defaults)
include(libra/utils)

set(COVERAGE_DIR ${PROJECT_BINARY_DIR}/coverage)

#[[.rst:
.. cmake:command:: _libra_detect_gcov_tool

  Try to find a suitable gcov tool for coverage calculations. For GNU compilers,
  this looks for gcov-XX, where XX is the compiler version. For clang compilers,
  this looks for llvm-cov-XX, where XX is the compiler version.

  :param OUTPUT_VAR: The output variable to set if a suitable tool is found.
]]
function(_libra_detect_gcov_tool OUTPUT_VAR)
  if(CMAKE_CXX_COMPILER_ID MATCHES "Clang" OR CMAKE_C_COMPILER_ID MATCHES
                                              "Clang")

    # Use whichever compiler IS actually clang for version detection
    if(CMAKE_C_COMPILER_ID MATCHES "Clang")
      set(_detect_compiler ${CMAKE_C_COMPILER})
    else()
      set(_detect_compiler ${CMAKE_CXX_COMPILER})
    endif()

    execute_process(
      COMMAND ${_detect_compiler} --version
      OUTPUT_VARIABLE _clang_stdout
      ERROR_VARIABLE _clang_stderr)
    set(CLANG_VERSION_OUTPUT "${_clang_stdout}${_clang_stderr}")
    string(REGEX MATCH "version ([0-9]+)" _ "${CLANG_VERSION_OUTPUT}")
    set(CLANG_MAJOR ${CMAKE_MATCH_1})

    find_program(LLVM_COV NAMES llvm-cov-${CLANG_MAJOR} llvm-cov)
    if(NOT LLVM_COV)
      set(${OUTPUT_VAR}
          ""
          PARENT_SCOPE)
      return()
    endif()
    # lcov's --gcov-tool takes one executable, so "llvm-cov gcov" becomes a
    # wrapper script that lcov and gcovr can both call.
    set(_wrapper "${CMAKE_BINARY_DIR}/libra-llvm-cov-gcov")
    file(WRITE "${_wrapper}" "#!/bin/sh\nexec \"${LLVM_COV}\" gcov \"$@\"\n")
    file(
      CHMOD
      "${_wrapper}"
      PERMISSIONS
      OWNER_READ
      OWNER_WRITE
      OWNER_EXECUTE
      GROUP_READ
      GROUP_EXECUTE
      WORLD_READ
      WORLD_EXECUTE)
    set(${OUTPUT_VAR}
        "${_wrapper}"
        PARENT_SCOPE)
    libra_message(STATUS "Using clang coverage for GNU format: ${LLVM_COV}")

  elseif(CMAKE_CXX_COMPILER_ID MATCHES "GNU" OR CMAKE_C_COMPILER_ID MATCHES
                                                "GNU")
    # Use whichever compiler IS actually GNU
    #
    # The compiler may point to a symlink (e.g. /usr/bin/cc -> gcc-12).
    # get_filename_component() does not follow symlinks, so COMPILER_NAME would
    # be "cc", causing the gcc->gcov substitution below to silently no-op and
    # find_program() to locate "cc" instead of the real gcov binary.
    # file(REAL_PATH) resolves the full symlink chain first.
    if(CMAKE_C_COMPILER_ID MATCHES "GNU")
      file(REAL_PATH ${CMAKE_C_COMPILER} _real_compiler)
      get_filename_component(COMPILER_NAME ${_real_compiler} NAME)
    else()
      file(REAL_PATH ${CMAKE_CXX_COMPILER} _real_compiler)
      get_filename_component(COMPILER_NAME ${_real_compiler} NAME)
    endif()

    string(REPLACE "g++" "gcov" GCOV_NAME ${COMPILER_NAME})
    string(REPLACE "gcc" "gcov" GCOV_NAME ${GCOV_NAME})

    find_program(GCOV_TOOL NAMES ${GCOV_NAME} gcov)
    if(NOT GCOV_TOOL)
      set(${OUTPUT_VAR}
          ""
          PARENT_SCOPE)
      return()
    endif()
    set(${OUTPUT_VAR}
        ${GCOV_TOOL}
        PARENT_SCOPE)
    libra_message(STATUS "Using GCC coverage for GNU format: ${GCOV_TOOL}")

  else()
    libra_error("Unsupported compiler for coverage: ${CMAKE_CXX_COMPILER_ID}")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_detect_llvm_tools

  Detect llvm-cov and llvm-profdata for native Clang coverage.

  :param LLVM_COV_VAR: The output variable to set if a suitable llvm-cov tool is
   found.

  :param LLVM_PROFDATA_VAR: The output variable to set if a suitable
   llvm-profdata tool is found.
]]
function(_libra_detect_llvm_tools LLVM_COV_VAR LLVM_PROFDATA_VAR)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  # Use whichever compiler IS actually clang for version detection
  if(CMAKE_C_COMPILER_ID MATCHES "Clang")
    set(_detect_compiler ${CMAKE_C_COMPILER})
  else()
    set(_detect_compiler ${CMAKE_CXX_COMPILER})
  endif()

  execute_process(
    COMMAND ${_detect_compiler} --version
    OUTPUT_VARIABLE _clang_stdout
    ERROR_VARIABLE _clang_stderr)
  set(CLANG_VERSION_OUTPUT "${_clang_stdout}${_clang_stderr}")
  string(REGEX MATCH "version ([0-9]+)" _ "${CLANG_VERSION_OUTPUT}")
  set(CLANG_MAJOR ${CMAKE_MATCH_1})

  # Cache variables, so the target registry at directory scope sees them.
  find_program(LLVM_COV NAMES llvm-cov-${CLANG_MAJOR} llvm-cov)
  find_program(LLVM_PROFDATA NAMES llvm-profdata-${CLANG_MAJOR} llvm-profdata)

  set(${LLVM_COV_VAR}
      ${LLVM_COV}
      PARENT_SCOPE)
  set(${LLVM_PROFDATA_VAR}
      ${LLVM_PROFDATA}
      PARENT_SCOPE)

  libra_message(STATUS "Using llvm-cov=${LLVM_COV}")
  libra_message(STATUS "Using llvm-profdata=${LLVM_PROFDATA}")
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_get_test_executables

  Get the project's executable targets (tests, the test harness's users and
  any other executables), whose binaries llvm-cov reads coverage mappings
  from.

  :param OUTPUT_VAR: The output variable to set to the list of target names.
]]
function(_libra_get_test_executables OUTPUT_VAR)
  set(test_executables "")

  _libra_all_targets(all_targets ${CMAKE_CURRENT_SOURCE_DIR})

  foreach(target ${all_targets})
    get_target_property(target_type ${target} TYPE)
    if(target_type STREQUAL "EXECUTABLE")
      list(APPEND test_executables ${target})
    endif()
  endforeach()

  set(${OUTPUT_VAR}
      ${test_executables}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_coverage_register_lcov

  Register lcov for covareg (GNU compatible format).
]]
function(_libra_coverage_register_lcov)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  find_program(lcov_EXECUTABLE NAMES lcov)
  find_program(GENHTML_EXECUTABLE NAMES genhtml)
  _libra_detect_gcov_tool(_gcov_tool)

  # Missing tools make the targets unavailable rather than failing configure;
  # the target registry names the missing ones. lcov-preinfo needs lcov and a
  # gcov tool; lcov-report needs genhtml too.
  if(NOT lcov_EXECUTABLE OR NOT _gcov_tool)
    libra_message(STATUS "lcov [disabled=notfound]")
    list(POP_BACK CMAKE_MESSAGE_INDENT)
    return()
  endif()

  libra_message(STATUS "Using lcov=${lcov_EXECUTABLE}")

  # 2026-02-23 [JRH]: The geninfo_intermediate=on is required to get things to
  # work with newer versions of lcov/gcov/gcovr.
  set(LCOV_COMMON_FLAGS
      --gcov-tool
      ${_gcov_tool}
      --rc
      branch_coverage=1
      --rc
      geninfo_intermediate=1
      --directory
      ${PROJECT_BINARY_DIR}
      --quiet)

  # Directories to exclude from coverage
  set(EXCLUDE_PATTERNS /usr/* ${PROJECT_BINARY_DIR}/_deps/*)
  if("${LIBRA_DRIVER}" STREQUAL "CONAN")
    list(APPEND EXCLUDE_PATTERNS */.conan2/*)
  endif()

  if(NOT TARGET lcov-preinfo)
    # Pre-coverage: Capture baseline before running tests
    add_custom_target(
      lcov-preinfo
      COMMAND ${lcov_EXECUTABLE} ${LCOV_COMMON_FLAGS} --capture --initial
              --output-file ${COVERAGE_DIR}/pre.info
      COMMENT "Capturing baseline coverage for ${PROJECT_NAME}"
      VERBATIM)
    set_target_properties(lcov-preinfo PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                  EXCLUDE_FROM_ALL 1)
  endif()

  if(NOT GENHTML_EXECUTABLE)
    libra_message(STATUS "lcov-report [disabled=notfound: genhtml]")
  elseif(NOT TARGET lcov-report)
    libra_message(STATUS "Using genhtml=${GENHTML_EXECUTABLE}")
    # Post-coverage: Capture after running tests, merge with baseline, strip,
    # generate HTML
    add_custom_target(
      lcov-report
      # Capture post-test coverage
      COMMAND ${lcov_EXECUTABLE} ${LCOV_COMMON_FLAGS} --capture --output-file
              ${COVERAGE_DIR}/post.info
      # Merge pre/post if pre.info exists, otherwise use post.info
      COMMAND
        test -e ${COVERAGE_DIR}/pre.info && ${lcov_EXECUTABLE}
        ${LCOV_COMMON_FLAGS} -a ${COVERAGE_DIR}/pre.info -a
        ${COVERAGE_DIR}/post.info --output-file ${COVERAGE_DIR}/coverage.info ||
        cp ${COVERAGE_DIR}/post.info ${COVERAGE_DIR}/coverage.info
      # Strip excluded directories
      COMMAND
        ${lcov_EXECUTABLE} ${LCOV_COMMON_FLAGS} --remove
        ${COVERAGE_DIR}/coverage.info ${EXCLUDE_PATTERNS} --ignore-errors unused
        --output-file ${COVERAGE_DIR}/coverage-stripped.info
      # Generate HTML report
      COMMAND ${GENHTML_EXECUTABLE} ${COVERAGE_DIR}/coverage-stripped.info
              --output-directory ${COVERAGE_DIR} --branch-coverage --legend
      COMMENT "Generating HTML coverage report in ${COVERAGE_DIR}"
      VERBATIM)
    set_target_properties(lcov-report PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                 EXCLUDE_FROM_ALL 1)
    libra_message(STATUS "Created lcov coverage targets")
  endif()
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_coverage_register_gcovr

  Register gcovr for coverage (GNU compatible format).
]]
function(_libra_coverage_register_gcovr)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  find_program(gcovr_EXECUTABLE NAMES gcovr)
  _libra_detect_gcov_tool(_gcov_tool)
  if(NOT gcovr_EXECUTABLE OR NOT _gcov_tool)
    libra_message(STATUS "gcovr [disabled=notfound]")
    list(POP_BACK CMAKE_MESSAGE_INDENT)
    return()
  endif()
  libra_message(STATUS "Using gcovr=${gcovr_EXECUTABLE}")

  # Base gcovr command
  set(GCOVR_BASE_CMD
      ${gcovr_EXECUTABLE}
      --gcov-executable=${_gcov_tool}
      --root=${PROJECT_SOURCE_DIR}
      --object-directory=${PROJECT_BINARY_DIR}
      --decisions
      --filter=src
      --filter=include
      --exclude=tests
      --print-summary)

  # Set default thresholds if not provided
  set(THRESHOLDS LINES FUNCTIONS BRANCHES DECISIONS)
  foreach(THRESH ${THRESHOLDS})
    if(NOT DEFINED LIBRA_GCOVR_${THRESH}_THRESH)
      set(LIBRA_GCOVR_${THRESH}_THRESH
          ${LIBRA_GCOVR_${THRESH}_THRESH_DEFAULT}
          CACHE STRING "" FORCE)
    endif()

  endforeach()

  if(NOT TARGET gcovr-check)
    add_custom_target(
      gcovr-check
      COMMAND
        ${GCOVR_BASE_CMD} --fail-under-line=${LIBRA_GCOVR_LINES_THRESH}
        --fail-under-function=${LIBRA_GCOVR_FUNCTIONS_THRESH}
        --fail-under-branch=${LIBRA_GCOVR_BRANCHES_THRESH}
        --fail-under-decision=${LIBRA_GCOVR_DECISIONS_THRESH}
      WORKING_DIRECTORY ${PROJECT_SOURCE_DIR}
      COMMENT "Checking coverage thresholds"
      VERBATIM)
    set_target_properties(gcovr-check PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                 EXCLUDE_FROM_ALL 1)
    # HTML report target
    add_custom_target(
      gcovr-report
      COMMAND ${GCOVR_BASE_CMD} --html=${COVERAGE_DIR}/index.html --html-details
      WORKING_DIRECTORY ${PROJECT_SOURCE_DIR}
      COMMENT "Generating HTML coverage report in ${COVERAGE_DIR}/index.html"
      VERBATIM)
    set_target_properties(gcovr-report PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                  EXCLUDE_FROM_ALL 1)
    libra_message(STATUS "Created gcovr coverage targets")
  endif()
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_coverage_register_llvm

  Register llvm-cov for coverage. Requires clang compiler.
]]
function(_libra_coverage_register_llvm)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  if(NOT (CMAKE_C_COMPILER_ID MATCHES "Clang" OR CMAKE_CXX_COMPILER_ID MATCHES
                                                 "Clang"))
    libra_error("llvm-cov coverage requires clang compiler")
  endif()

  _libra_detect_llvm_tools(LLVM_COV LLVM_PROFDATA)

  # Missing tools make the targets unavailable rather than failing configure;
  # the target registry names the missing ones. Every target needs llvm-profdata
  # (to merge the raw profiles); all but llvm-profdata need llvm-cov too.
  if(NOT LLVM_PROFDATA)
    libra_message(STATUS "llvm-cov [disabled=notfound]")
    list(POP_BACK CMAKE_MESSAGE_INDENT)
    return()
  endif()

  # Merge raw profile data
  add_custom_target(
    llvm-profdata
    COMMAND ${CMAKE_COMMAND} -E make_directory ${COVERAGE_DIR}
    COMMAND
      bash -c
      "find ${PROJECT_BINARY_DIR} -name '*.profraw' -exec ${LLVM_PROFDATA} merge -sparse -o ${COVERAGE_DIR}/coverage.profdata {} +"
    COMMENT "Merging LLVM profile data"
    WORKING_DIRECTORY ${PROJECT_BINARY_DIR})

  if(NOT LLVM_COV)
    libra_message(STATUS "llvm-cov [disabled=notfound: llvm-cov]")
    list(POP_BACK CMAKE_MESSAGE_INDENT)
    return()
  endif()

  # The executables llvm-cov reads coverage mappings from. The report targets
  # depend on them, so they are built (tests are EXCLUDE_FROM_ALL).
  _libra_get_test_executables(_executables)
  if(NOT _executables)
    libra_message(
      WARNING
      "No executables found for llvm-cov coverage. Targets will be created but will fail when run."
    )
  endif()
  set(_objects "")
  foreach(_exe IN LISTS _executables)
    list(APPEND _objects -object $<TARGET_FILE:${_exe}>)
  endforeach()

  set(_profile -instr-profile=${COVERAGE_DIR}/coverage.profdata)
  # Unquoted: under VERBATIM, quotes would become part of the regex.
  set(_ignore -ignore-filename-regex=tests/.*)
  set(_demangle -Xdemangler c++filt -Xdemangler -n)

  # Text coverage summary
  add_custom_target(
    llvm-summary
    COMMAND ${LLVM_COV} report ${_objects} ${_profile} ${_ignore} -use-color
    COMMENT "Generating coverage summary"
    VERBATIM)

  # Detailed text coverage report
  add_custom_target(
    llvm-show
    COMMAND
      ${LLVM_COV} show ${_objects} ${_profile} ${_ignore}
      -show-line-counts-or-regions -show-instantiations -use-color ${_demangle}
    COMMENT "Generating detailed coverage report"
    VERBATIM)

  # HTML coverage report
  add_custom_target(
    llvm-report
    COMMAND
      ${LLVM_COV} show ${_objects} ${_profile} -format=html
      -output-dir=${COVERAGE_DIR} ${_ignore} -show-line-counts-or-regions
      -show-instantiations -show-branches=count ${_demangle}
    COMMENT "Generating HTML coverage report in ${COVERAGE_DIR}"
    VERBATIM)

  # Coverage in lcov format (for compatibility with other tools). llvm-cov
  # export writes to stdout, so the shell redirects it.
  add_custom_target(
    llvm-export-lcov
    COMMAND ${LLVM_COV} export ${_objects} ${_profile} -format=lcov ${_ignore} >
            ${COVERAGE_DIR}/coverage.lcov
    COMMENT "Exporting coverage in lcov format"
    VERBATIM)

  foreach(_target llvm-summary llvm-show llvm-report llvm-export-lcov)
    add_dependencies(${_target} llvm-profdata)
    if(_executables)
      add_dependencies(${_target} ${_executables})
    endif()
    set_target_properties(${_target} PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                EXCLUDE_FROM_ALL 1)
  endforeach()

  # All-in-one target: merge + report + summary
  add_custom_target(
    llvm-coverage
    DEPENDS llvm-profdata llvm-report llvm-summary
    COMMENT "Generating complete LLVM coverage report")
  set_target_properties(llvm-coverage PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                                 EXCLUDE_FROM_ALL 1)
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

if(LIBRA_COVERAGE AND CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  # Only with coverage on: the report directory, and object files named foo.o
  # rather than foo.c.o so gcov finds foo.gcno/foo.gcda next to them. (The
  # extension variables are read at generate time, so setting them here covers
  # targets created earlier too.)
  file(MAKE_DIRECTORY ${COVERAGE_DIR})
  set(CMAKE_CXX_OUTPUT_EXTENSION_REPLACE ON)
  set(CMAKE_C_OUTPUT_EXTENSION_REPLACE ON)
  libra_message(STATUS "Configuring code coverage")

  if("${CMAKE_C_COMPILER_ID}" MATCHES "Clang" OR "${CMAKE_CXX_COMPILER_ID}"
                                                 MATCHES "Clang")
    if(LIBRA_COVERAGE_NATIVE)
      _libra_coverage_register_llvm()
    else()
      _libra_coverage_register_lcov()
      _libra_coverage_register_gcovr()
    endif()
  elseif("${CMAKE_C_COMPILER_ID}" MATCHES "GNU" OR "${CMAKE_CXX_COMPILER_ID}"
                                                   MATCHES "GNU")
    _libra_coverage_register_lcov()
    _libra_coverage_register_gcovr()
  else()
    libra_error("Unsupported compiler for coverage")
  endif()
  # Which coverage family this configuration uses. The other family's targets
  # are reported unavailable with the reason, not as missing tools.
  if("${CMAKE_C_COMPILER_ID}" MATCHES "Clang" OR "${CMAKE_CXX_COMPILER_ID}"
                                                 MATCHES "Clang")
    # The gcov tool lcov and gcovr use: llvm-cov, behind a wrapper.
    set(_gcov_var LLVM_COV)
    if(LIBRA_COVERAGE_NATIVE)
      set(_gnu_unavailable "LIBRA_COVERAGE_NATIVE=ON (llvm-cov coverage)")
      set(_llvm_unavailable "")
    else()
      set(_gnu_unavailable "")
      set(_llvm_unavailable "LIBRA_COVERAGE_NATIVE=OFF (gcov coverage)")
    endif()
  else()
    set(_gcov_var GCOV_TOOL)
    set(_gnu_unavailable "")
    set(_llvm_unavailable "needs Clang (GCC uses gcov coverage)")
  endif()
  _libra_register_custom_target(
    lcov-preinfo
    LIBRA_COVERAGE
    "lcov_EXECUTABLE;${_gcov_var}"
    UNAVAILABLE
    "${_gnu_unavailable}")
  _libra_register_custom_target(
    lcov-report
    LIBRA_COVERAGE
    "lcov_EXECUTABLE;GENHTML_EXECUTABLE;${_gcov_var}"
    UNAVAILABLE
    "${_gnu_unavailable}")
  foreach(_target gcovr-check gcovr-report)
    _libra_register_custom_target(
      ${_target}
      LIBRA_COVERAGE
      "gcovr_EXECUTABLE;${_gcov_var}"
      UNAVAILABLE
      "${_gnu_unavailable}")
  endforeach()
  _libra_register_custom_target(
    llvm-profdata
    LIBRA_COVERAGE
    LLVM_PROFDATA
    UNAVAILABLE
    "${_llvm_unavailable}")
  foreach(
    _target
    llvm-summary
    llvm-show
    llvm-report
    llvm-export-lcov
    llvm-coverage)
    _libra_register_custom_target(
      ${_target}
      LIBRA_COVERAGE
      "LLVM_PROFDATA;LLVM_COV"
      UNAVAILABLE
      "${_llvm_unavailable}")
  endforeach()
endif()
