#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# Run with cmake -DMANIFEST=<install_manifest.txt> -P: removes every file listed
# in the install manifest. One path per line; paths may contain spaces.
if(NOT EXISTS "${MANIFEST}")
  message(STATUS "Nothing to uninstall: ${MANIFEST} not found")
  return()
endif()

file(STRINGS "${MANIFEST}" _files)
foreach(_f IN LISTS _files)
  if(IS_SYMLINK "${_f}" OR EXISTS "${_f}")
    message(STATUS "Uninstalling ${_f}")
    file(REMOVE "${_f}")
  endif()
endforeach()
