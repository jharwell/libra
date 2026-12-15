#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Internal helpers for summary.cmake. Not public API.

#[[.rst:
.. cmake:command:: _libra_summary_row

  Print one row of the configuration summary: ``FEATURE_LABEL`` padded to the
  feature column, the value of the variable named ``STATUS_VAR``, and
  ``VARIABLE_NAME``.
]]
function(_libra_summary_row FEATURE_LABEL STATUS_VAR VARIABLE_NAME)
  # Pad feature label to _LIBRA_SUMMARY_COL_FEATURE
  set(_feat "${FEATURE_LABEL}")
  string(LENGTH "${_feat}" _len)
  math(EXPR _pad "${_LIBRA_SUMMARY_COL_FEATURE} - ${_len}")
  if(_pad GREATER 0)
    foreach(_s RANGE ${_pad})
      string(APPEND _feat " ")
    endforeach()
  endif()

  # Status is already padded/colorized via EMIT_ variable
  set(_stat "${${STATUS_VAR}}")

  # Pad variable name to _LIBRA_SUMMARY_COL_VARIABLE
  set(_var "${VARIABLE_NAME}")
  string(LENGTH "${_var}" _vlen)
  math(EXPR _vpad "${_LIBRA_SUMMARY_COL_VARIABLE} - ${_vlen}")
  if(_vpad GREATER 0)
    foreach(_s RANGE ${_vpad})
      string(APPEND _var " ")
    endforeach()
  endif()

  message("${_feat} ${_stat} ${_var}")
endfunction()
