#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# ##############################################################################
# ABI Dump/Check Targets
#
# With LIBRA_ABI, each of the project's shared libraries gets:
#
# * abi-dump-<target>: write <target>.abi under abi/ with abidw. The baseline is
#   meant to be committed. It keeps source locations: abidiff needs them to tell
#   public types (declared under the headers dir) from private ones, and drops
#   changes to types it can't place.
#
# * abi-check-<target>: compare the built library against its baseline with
#   abidiff, failing on incompatible changes unless the SONAME was bumped.
#
# plus abi-dump and abi-check umbrella targets. Debug info is required for
# libabigail to see types, so the libraries are compiled with -g regardless of
# build type; -g does not change the generated code.
# ##############################################################################
include(libra/messaging)
include(libra/utils)

#[[.rst:
.. cmake:command:: _libra_abi_libs_calc

  Set ``_libra_abi_libs`` to the project's own (non-imported) shared libraries.
]]
macro(_libra_abi_libs_calc)
  set(_libra_abi_libs)
  foreach(_target ${_LIBRA_TARGETS})
    if(NOT TARGET ${_target})
      continue()
    endif()
    get_target_property(_imported ${_target} IMPORTED)
    get_target_property(_type ${_target} TYPE)
    if(_imported
       OR NOT _type STREQUAL "SHARED_LIBRARY"
       OR NOT "${_LIBRA_TARGET_OWNER_${_target}}" STREQUAL "${PROJECT_NAME}")
      continue()
    endif()
    list(APPEND _libra_abi_libs ${_target})
  endforeach()
endmacro()

#[[.rst:
.. cmake:command:: _libra_abi_suppr_args

  Suppression-file arguments for abidw/abidiff, from
  :cmake:variable:`LIBRA_ABI_SUPPRESSIONS` (relative paths are relative to
  :cmake:variable:`PROJECT_SOURCE_DIR`).
]]
function(_libra_abi_suppr_args RET)
  set(_args)
  foreach(_file ${LIBRA_ABI_SUPPRESSIONS})
    if(NOT IS_ABSOLUTE "${_file}")
      set(_file "${PROJECT_SOURCE_DIR}/${_file}")
    endif()
    list(APPEND _args --suppressions ${_file})
  endforeach()
  set(${RET}
      ${_args}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_abi_dump_configure

  Both umbrella targets are created whenever their tool is found, so they
  succeed (doing nothing) in a project with no shared libraries.
]]
function(_libra_abi_dump_configure)
  find_program(
    abidw_EXECUTABLE
    NAMES abidw
    PATHS "${abidw_DIR}")
  if(NOT abidw_EXECUTABLE)
    libra_message(STATUS "abidw [disabled=notfound]")
    return()
  endif()

  _libra_abi_suppr_args(_libra_abi_suppr_args)

  add_custom_target(abi-dump)
  set_target_properties(abi-dump PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                            EXCLUDE_FROM_ALL 1)

  _libra_abi_libs_calc()
  if(NOT _libra_abi_libs)
    libra_message(STATUS "No shared libraries to dump")
    return()
  endif()

  foreach(_target ${_libra_abi_libs})
    target_compile_options(${_target} PRIVATE $<$<COMPILE_LANGUAGE:C,CXX>:-g>)
  endforeach()

  foreach(_target ${_libra_abi_libs})
    get_target_property(_srcdir ${_target} SOURCE_DIR)
    set(_headers "${_srcdir}/include")

    add_custom_target(
      abi-dump-${_target}
      COMMAND ${CMAKE_COMMAND} -E make_directory "${LIBRA_ABI_BASELINE_DIR}"
      COMMAND
        ${abidw_EXECUTABLE} --headers-dir ${_headers} --drop-private-types
        --no-corpus-path --no-comp-dir-path ${_libra_abi_suppr_args} --out-file
        ${LIBRA_ABI_BASELINE_DIR}/${_target}-v${PROJECT_VERSION_MAJOR}.abi
        $<TARGET_FILE:${_target}>
      DEPENDS ${_target}
      COMMENT
        "Writing ABI baseline ${LIBRA_ABI_BASELINE_DIR}/${_target}-v${PROJECT_VERSION_MAJOR}.abi"
      VERBATIM)
    add_dependencies(abi-dump abi-dump-${_target})
  endforeach()
endfunction()

#[[.rst:
.. cmake:command:: _libra_abi_check_configure

  Create ``abi-check`` and an ``abi-check-<lib>`` target per shared library, which compare the built library against its baseline with abidiff (when abidiff is found).
]]
function(_libra_abi_check_configure)
  find_program(
    abidiff_EXECUTABLE
    NAMES abidiff
    PATHS "${abidiff_DIR}")
  if(NOT abidiff_EXECUTABLE)
    libra_message(STATUS "abidiff [disabled=notfound]")
    return()
  endif()

  _libra_abi_suppr_args(_libra_abi_suppr_args)

  add_custom_target(abi-check)
  set_target_properties(abi-check PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                             EXCLUDE_FROM_ALL 1)

  _libra_abi_libs_calc()
  if(NOT _libra_abi_libs)
    libra_message(STATUS "No shared libraries to check")
    return()
  endif()

  foreach(_target ${_libra_abi_libs})
    get_target_property(_srcdir ${_target} SOURCE_DIR)
    set(_headers "${_srcdir}/include")

    # Lists don't survive the -D round trip, so pass suppressions |-separated.
    string(REPLACE ";" "|" _suppr "${_libra_abi_suppr_args}")
    add_custom_target(
      abi-check-${_target}
      COMMAND
        ${CMAKE_COMMAND} -DABIDIFF=${abidiff_EXECUTABLE} -DTARGET=${_target}
        -DBASELINE=${LIBRA_ABI_BASELINE_DIR}/${_target}-v${PROJECT_VERSION_MAJOR}.abi
        -DLIBRARY=$<TARGET_FILE:${_target}>
        -DSONAME=$<TARGET_SONAME_FILE_NAME:${_target}> -DHEADERS=${_headers}
        -DSUPPRESSIONS=${_suppr} -P ${CMAKE_CURRENT_LIST_DIR}/abidiff.cmake
      DEPENDS ${_target}
      COMMENT "Checking ABI of ${_target}-v${PROJECT_VERSION_MAJOR}"
      VERBATIM)
    add_dependencies(abi-check abi-check-${_target})
  endforeach()
  list(LENGTH _libra_abi_libs _len)
  libra_message(STATUS "Registered ${_len} shared libraries for ABI checking")
endfunction()

if(LIBRA_ABI AND CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  _libra_abi_dump_configure()
  _libra_register_custom_target(abi-dump LIBRA_ABI abidw_EXECUTABLE)

  _libra_abi_check_configure()
  _libra_register_custom_target(abi-check LIBRA_ABI abidiff_EXECUTABLE)
endif()
