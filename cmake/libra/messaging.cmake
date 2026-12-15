#
# Copyright 2024 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
#[[.rst:
.. cmake:command:: libra_message

  ``message()`` with LIBRA's prefix. Prints ``[LIBRA] <message>``, or, inside
  a ``list(APPEND CMAKE_MESSAGE_INDENT ...)`` block, the indent instead of the
  prefix.

  .. code-block:: cmake

     libra_message(<mode> <message>...)

  :param mode: Any ``message()`` mode: ``STATUS``, ``WARNING``,
   ``FATAL_ERROR``, ``DEPRECATION``, etc.

  :param message: One or more strings, joined with spaces.
]]
function(libra_message _type)
  list(JOIN CMAKE_MESSAGE_INDENT "" indent)
  list(JOIN ARGN " " _msg)
  if(indent STREQUAL "")
    message(${_type} "[LIBRA] ${_msg}")
  else()
    message(${_type} "${indent}${_msg}")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: libra_error

  Stop configuring with a ``FATAL_ERROR`` through
  :cmake:command:`libra_message`, adding the current source directory and the
  directory of the calling file to the message.

  .. code-block:: cmake

     libra_error(<message>...)
]]
function(libra_error)
  list(JOIN ARGN " " _msg)
  libra_message(
    FATAL_ERROR "${_msg}\n" "  Source dir: ${CMAKE_CURRENT_SOURCE_DIR}\n"
    "  Called from: ${CMAKE_CURRENT_LIST_DIR}")
endfunction()
