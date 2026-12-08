#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License Identifier: MIT
#
# cmake-format: off
# ##############################################################################
# abi-check-<target> driver, run with cmake -P.
#
# Compares a shared library against its committed baseline with abidiff and
# interprets the result:
#
# * No changes: pass.
#
# * Added functions/variables only: pass, show the report.
#
# * Anything else: fail, unless the library's SONAME differs from the
#   baseline's, i.e., SOVERSION was bumped. abidiff only flags removed symbols
#   as definitely incompatible (exit bit 8); changed types, e.g. a struct
#   gaining a member, set only the "changed" bit (4), since it can't prove
#   whether they break consumers. Those are treated as breaks too, since for a
#   C++ library they usually are; suppress known-harmless ones with
#   LIBRA_ABI_SUPPRESSIONS.
#
# Inputs (-D):
#
# ABIDIFF      - Path to abidiff.
# TARGET       - Target name, for messages.
# BASELINE     - Baseline .abi file written by abidw.
# LIBRARY      - The built library.
# SONAME       - The built library's SONAME.
# HEADERS      - Public header directory for the built library.
# SUPPRESSIONS - abidiff suppression arguments, |-separated.
# ##############################################################################
# cmake-format: on

foreach(
  _var
  ABIDIFF
  TARGET
  BASELINE
  LIBRARY
  HEADERS)
  if(NOT DEFINED ${_var})
    message(FATAL_ERROR "abidiff.cmake: ${_var} not defined")
  endif()
endforeach()

if(NOT EXISTS "${BASELINE}")
  message(
    FATAL_ERROR
      "No ABI baseline for ${TARGET}: ${BASELINE} does not exist.\n"
      "Build 'abi-dump-${TARGET}' (or 'abi-dump') to create it, then commit it."
  )
endif()

string(REPLACE "|" ";" _suppr "${SUPPRESSIONS}")

# Decide on everything except additions, which are compatible.
execute_process(
  COMMAND ${ABIDIFF} --no-added-syms --headers-dir2 ${HEADERS}
          --drop-private-types ${_suppr} ${BASELINE} ${LIBRARY}
  RESULT_VARIABLE _rc
  OUTPUT_VARIABLE _report
  ERROR_VARIABLE _stderr)

if(NOT _rc MATCHES "^[0-9]+$")
  message(FATAL_ERROR "Failed to run ${ABIDIFF}: ${_rc}\n${_stderr}")
endif()

# abidiff's exit status is a bit field:
#
# 1 = error, 2 = usage error, 4 = ABI change, 8 = incompatible ABI change.
math(EXPR _error "${_rc} & 3")
math(EXPR _change "${_rc} & 12")

if(_error)
  message(
    FATAL_ERROR
      "abidiff failed for ${TARGET} (exit ${_rc}):\n${_stderr}${_report}")
endif()

if(_stderr)
  message("${_stderr}")
endif()

if(_change)
  # The baseline records the SONAME it was dumped from.
  file(
    STRINGS "${BASELINE}" _corpus
    REGEX "<abi-corpus "
    LIMIT_COUNT 1)
  string(REGEX MATCH "soname='([^']*)'" _ "${_corpus}")
  set(_baseline_soname "${CMAKE_MATCH_1}")

  if(_baseline_soname AND NOT "${_baseline_soname}" STREQUAL "${SONAME}")
    message("${_report}")
    message(
      STATUS "${TARGET}: ABI changed, with SONAME bumped ${_baseline_soname} ->"
             " ${SONAME}. Refresh the baseline with 'abi-dump-${TARGET}' when"
             " releasing.")
    return()
  endif()

  message(
    FATAL_ERROR
      "${TARGET}: ABI changes against ${BASELINE}:\n\n${_report}\n"
      "Either undo them, or bump the library's SOVERSION (LIBRA_SOVERSION) so"
      " its SONAME (${SONAME}) changes. If a change is known to be harmless,"
      " suppress it with LIBRA_ABI_SUPPRESSIONS.")
endif()

# Only additions, if anything; report them.
execute_process(
  COMMAND ${ABIDIFF} --headers-dir2 ${HEADERS} --drop-private-types ${_suppr}
          ${BASELINE} ${LIBRARY}
  RESULT_VARIABLE _rc
  OUTPUT_VARIABLE _report
  ERROR_QUIET)

if(_rc MATCHES "^[0-9]+$" AND NOT _rc EQUAL 0)
  message("${_report}")
  message(
    STATUS "${TARGET}: compatible ABI additions only. Refresh the baseline with"
           " 'abi-dump-${TARGET}' to record them.")
  return()
endif()

message(STATUS "${TARGET}: no ABI changes")
