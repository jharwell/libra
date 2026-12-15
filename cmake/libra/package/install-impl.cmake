#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Internal helpers for install.cmake. Not public API.

#[[.rst:
.. cmake:command:: _libra_add_header_file_set

  Give TARGET a public HEADERS file set made of every header under its own
  public/interface include directories, if it doesn't already declare one.

  Only the target's own INTERFACE_INCLUDE_DIRECTORIES are used (not those of
  libraries it links), and only directories inside the project's source or
  binary tree: build-time paths from $<BUILD_INTERFACE:...> and plain absolute
  paths are globbed; $<INSTALL_INTERFACE:...> and other generator expressions
  are skipped, as are directories outside the project (system/third-party).
]]
function(_libra_add_header_file_set TARGET)
  # Only libraries that are built here have headers to install.
  get_target_property(_imported ${TARGET} IMPORTED)
  get_target_property(_type ${TARGET} TYPE)
  if(_imported OR NOT _type MATCHES
                  "^(STATIC|SHARED|MODULE|INTERFACE)_LIBRARY$")
    return()
  endif()

  # A file set the project declared itself wins.
  get_target_property(_existing ${TARGET} INTERFACE_HEADER_SETS)
  if(_existing)
    libra_message(DEBUG
                  "Skip generating header file set for ${TARGET}: self-defined")
    return()
  endif()

  get_target_property(_dirs ${TARGET} INTERFACE_INCLUDE_DIRECTORIES)
  if(NOT _dirs)
    libra_message(
      DEBUG
      "Skip generating header file set for ${TARGET}: no interface include dirs"
    )
    return()
  endif()

  set(_base_dirs)
  set(_headers)
  foreach(_dir IN LISTS _dirs)
    if(_dir MATCHES "^\\$<BUILD_INTERFACE:(.*)>$")
      set(_dir "${CMAKE_MATCH_1}")
    endif()
    if(_dir MATCHES "\\$<" OR NOT IS_ABSOLUTE "${_dir}")
      continue()
    endif()

    cmake_path(
      IS_PREFIX
      PROJECT_SOURCE_DIR
      "${_dir}"
      NORMALIZE
      _in_src)
    cmake_path(
      IS_PREFIX
      PROJECT_BINARY_DIR
      "${_dir}"
      NORMALIZE
      _in_bin)
    if(NOT (_in_src OR _in_bin) OR NOT IS_DIRECTORY "${_dir}")
      continue()
    endif()

    file(
      GLOB_RECURSE
      _found
      "${_dir}/*.h"
      "${_dir}/*.hh"
      "${_dir}/*.hpp"
      "${_dir}/*.hxx")
    if(_found)
      list(APPEND _base_dirs "${_dir}")
      list(APPEND _headers ${_found})
    endif()
  endforeach()

  if(NOT _headers)
    return()
  endif()

  list(REMOVE_DUPLICATES _base_dirs)
  list(REMOVE_DUPLICATES _headers)

  if(_type STREQUAL "INTERFACE_LIBRARY")
    set(_scope INTERFACE)
  else()
    set(_scope PUBLIC)
  endif()
  target_sources(
    ${TARGET}
    ${_scope}
    FILE_SET
    HEADERS
    BASE_DIRS
    ${_base_dirs}
    FILES
    ${_headers})

  list(LENGTH _headers _count)
  libra_message(STATUS "Collected ${_count} public headers for ${TARGET}")
endfunction()

#[[.rst:
.. cmake:command:: _libra_install_items

  Internal implementation shared by libra_install_cmake_modules,
  libra_install_files, and libra_install_dir.

  Parameters::

    DESTINATION    - install destination relative to CMAKE_INSTALL_PREFIX
    ITEMS          - list of files and/or directories to install
    GLOB_PATTERN   - (optional) glob pattern applied when scanning directories
                     and used to validate individual files (e.g. "*.cmake").
                     If omitted, all files are accepted.
    FILES_ONLY     - (flag) error if any item is a directory
    DIRS_ONLY      - (flag) error if any item is a plain file
    CALLER         - calling function name, used in error/warning messages
    RESULT_COUNT   - output variable receiving the number of files installed
]]
function(_libra_install_items)
  cmake_parse_arguments(
    ARG
    "FILES_ONLY;DIRS_ONLY"
    "DESTINATION;GLOB_PATTERN;CALLER;RESULT_COUNT"
    "ITEMS"
    ${ARGN})

  set(_count 0)

  foreach(_item ${ARG_ITEMS})
    if(NOT IS_ABSOLUTE "${_item}")
      set(_item "${CMAKE_CURRENT_SOURCE_DIR}/${_item}")
    endif()

    if(NOT EXISTS "${_item}")
      # Files produced at build time (OUTPUT of add_custom_command) don't exist
      # yet at configure time; install() only needs them at install time.
      get_source_file_property(_generated "${_item}" GENERATED)
      if(_generated AND NOT ARG_DIRS_ONLY)
        install(FILES "${_item}" DESTINATION "${ARG_DESTINATION}")
        math(EXPR _count "${_count} + 1")
        continue()
      endif()
      libra_error(
        "${ARG_CALLER}: '${_item}' does not exist\n"
        "  Verify the path is correct and the file/directory exists.\n"
        "  If it is produced at build time, declare it as an OUTPUT of\n"
        "  add_custom_command() before this call.")
    endif()

    if(IS_DIRECTORY "${_item}")
      if(ARG_FILES_ONLY)
        libra_error(
          "${ARG_CALLER}: '${_item}' is a directory -- only files are accepted\n"
          "  Use libra_install_dir() to install directories")
      endif()

      if(ARG_GLOB_PATTERN)
        file(
          GLOB_RECURSE _dir_files
          RELATIVE "${_item}"
          "${_item}/${ARG_GLOB_PATTERN}")
      else()
        file(
          GLOB_RECURSE _dir_files
          RELATIVE "${_item}"
          "${_item}/*")
      endif()

      foreach(_rel_file ${_dir_files})
        get_filename_component(_rel_dir "${_rel_file}" DIRECTORY)
        if(_rel_dir)
          install(FILES "${_item}/${_rel_file}"
                  DESTINATION "${ARG_DESTINATION}/${_rel_dir}")
        else()
          install(FILES "${_item}/${_rel_file}"
                  DESTINATION "${ARG_DESTINATION}")
        endif()
        math(EXPR _count "${_count} + 1")
      endforeach()

    else()
      if(ARG_DIRS_ONLY)
        libra_error(
          "${ARG_CALLER}: '${_item}' is a file -- only directories are accepted\n"
          "  Use libra_install_files() to install individual files")
      endif()

      if(ARG_GLOB_PATTERN)
        # Convert the glob pattern to a regex suffix check.
        string(REPLACE "." "\\." _pat_re "${ARG_GLOB_PATTERN}")
        string(REPLACE "*" ".*" _pat_re "${_pat_re}")
        if(NOT _item MATCHES "${_pat_re}$")
          libra_message(
            WARNING
            "${ARG_CALLER}: '${_item}' does not match '${ARG_GLOB_PATTERN}' -- skipping"
          )
          continue()
        endif()
      endif()

      install(FILES "${_item}" DESTINATION "${ARG_DESTINATION}")
      math(EXPR _count "${_count} + 1")
    endif()
  endforeach()

  set(${ARG_RESULT_COUNT}
      ${_count}
      PARENT_SCOPE)
endfunction()
