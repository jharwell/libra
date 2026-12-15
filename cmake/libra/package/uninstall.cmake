#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# The uninstall target removes the files listed in install_manifest.txt.

# Don't clash with an uninstall target the project (or a dependency added
# before LIBRA) already defines.
if(TARGET uninstall)
  libra_message(STATUS "Not creating uninstall target: one already exists")
  return()
endif()

add_custom_target(
  uninstall
  COMMAND ${CMAKE_COMMAND} -DMANIFEST=${CMAKE_BINARY_DIR}/install_manifest.txt
          -P ${CMAKE_CURRENT_LIST_DIR}/uninstall-run.cmake
  COMMENT "Uninstall files listed in install_manifest.txt"
  VERBATIM)
