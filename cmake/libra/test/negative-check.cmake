#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Run one negative compile test (cmake -P). Passes when the compiler rejects the
# source and, if an .expected file exists, its text appears in the compiler's
# output.
#
# Inputs (-D): COMPILER, STD, RSP (response file of flags), SOURCE, EXPECTED
# (path of the .expected file; it need not exist).
#
# Running the compiler from CMake rather than sh avoids two problems of the old
# "! cc ... | grep" pipeline: '!' negated grep's status instead of the
# compiler's, and fragments containing quotes broke the shell command.
execute_process(
  COMMAND "${COMPILER}" ${STD} -fsyntax-only "@${RSP}" "${SOURCE}"
  RESULT_VARIABLE _rc
  OUTPUT_VARIABLE _out
  ERROR_VARIABLE _err)
set(_all "${_out}${_err}")

if(_rc EQUAL 0)
  message(FATAL_ERROR "Negative compile test ${SOURCE}: it compiled, "
                      "but it must fail to compile.")
endif()

if(EXISTS "${EXPECTED}")
  file(READ "${EXPECTED}" _fragment)
  string(STRIP "${_fragment}" _fragment)
  string(FIND "${_all}" "${_fragment}" _pos)
  if(_pos EQUAL -1)
    message("${_all}")
    message(FATAL_ERROR "Negative compile test ${SOURCE}: compilation failed, "
                        "but the compiler output above doesn't contain the "
                        "text in ${EXPECTED}:\n  ${_fragment}")
  endif()
else()
  # Without an .expected file any error passes, so at least don't let a missing
  # header (e.g. include paths not set up) count as the intended failure.
  if(_all MATCHES "fatal error: [^\n]*(No such file or directory|file not found)")
    message("${_all}")
    message(
      FATAL_ERROR
        "Negative compile test ${SOURCE}: it failed because a header wasn't "
        "found, not because of the code under test. Fix the include paths "
        "(LIBRA_NEGATIVE_TEST_INCLUDE_DIRS) or add an .expected file.")
  endif()
endif()
