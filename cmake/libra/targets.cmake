#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# ##############################################################################
# Target Configuration
# ##############################################################################
include(libra/compile/standard)
include(libra/targets-impl)

#[[.rst:
.. cmake:command:: libra_add_library

   Register a library target.

   Thin wrapper around :cmake:command:`add_library()` which forwards all
   arguments to the built in function, and adds the target name to
   the list of targets to apply the LIBRA magic to.

   It also adds the ``include/`` directory as a public include directory
   (``INTERFACE`` for an ``INTERFACE`` library), and ``src/`` as a private one
   for libraries with sources. Both are relative to the directory the library
   is declared in, and both are always added: the LIBRA project layout has
   them.

   When the library is SHARED or MODULE, its sources are also compiled with
   :cmake:variable:`LIBRA_EXPORT_SYMBOL` defined (default
   ``<PROJECT_NAME>_EXPORTS``, uppercased), so the project's export macro
   works in every library it builds, components included. CMake's own
   per-target ``<target>_EXPORTS`` is still defined too. If
   :cmake:variable:`LIBRA_SOVERSION` is defined for the SHARED/MODULE library,
   then the :cmake:prop_tgt:`SOVERSION` property is defined for the library, so that
   installation/deployment w.r.t. API/ABI versioning works properly.

   .. versionchanged:: 0.13.4
      Defines :cmake:variable:`LIBRA_EXPORT_SYMBOL` for shared libraries.
]]
function(libra_add_library)
  # Keyword form: NAME <name> ...
  if(ARGV0 STREQUAL "NAME")
    cmake_parse_arguments(
      ARG
      ""
      "NAME"
      ""
      ${ARGV})

    if(NOT DEFINED ARG_NAME)
      libra_error("libra_add_library: NAME missing")
    endif()

    set(NAME ${ARG_NAME})
    set(_rest ${ARG_UNPARSED_ARGUMENTS})
    # Positional form: <name> ...
  else()
    set(NAME ${ARGV0})
    set(_rest ${ARGV})
    list(REMOVE_AT _rest 0)
  endif()

  if(NOT ${NAME} IN_LIST _LIBRA_TARGETS)
    list(APPEND _LIBRA_TARGETS ${NAME})

    set(_LIBRA_TARGETS
        "${_LIBRA_TARGETS}"
        CACHE INTERNAL "")
    libra_message(STATUS "Added library target ${NAME}")

  endif()
  add_library(${NAME} ${_rest})
  get_target_property(_type ${NAME} TYPE)

  # By convention every LIBRA project has include/, and src/ for libraries
  # with sources, so both are always added.
  if(_type MATCHES "^INTERFACE_LIBRARY$")
    target_include_directories(
      ${NAME} INTERFACE $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
                        $<INSTALL_INTERFACE:include>)
  else()
    target_include_directories(
      ${NAME} PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
                     $<INSTALL_INTERFACE:include>)
    target_include_directories(
      ${NAME} PRIVATE $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src>)
  endif()

  set(_LIBRA_TARGET_OWNER_${NAME}
      "${PROJECT_NAME}"
      CACHE INTERNAL "")

  if(_type MATCHES "^(SHARED|MODULE)_LIBRARY$")
    # LIBRA_SOVERSION; see reference/project-local.rst.
    if(DEFINED LIBRA_SOVERSION
       AND NOT "${LIBRA_SOVERSION}" STREQUAL ""
       AND NOT "${LIBRA_SOVERSION}" MATCHES "^[0-9]+(\\.[0-9]+)*$")
      libra_error("Bad LIBRA_SOVERSION '${LIBRA_SOVERSION}'. Must be a version"
                  "number, e.g. 1 or 0.3.")
    endif()
    if(NOT "${LIBRA_SOVERSION}" STREQUAL "")
      set_target_properties(${NAME} PROPERTIES SOVERSION ${LIBRA_SOVERSION}
                                               VERSION ${PROJECT_VERSION})
    endif()
  endif()
  _libra_configure_standard(${NAME})
  _libra_define_export_symbol(${NAME})
endfunction()

#[[.rst:
.. cmake:command:: libra_add_executable

   Register an executable target.

   Thin wrapper around :cmake:command:`add_executable()` which forwards all
   arguments to the built in function, and adds the target name to
   the list of targets to apply the LIBRA magic to.

]]
function(libra_add_executable)
  # Keyword form: NAME <name> ...
  if(ARGV0 STREQUAL "NAME")
    cmake_parse_arguments(
      ARG
      ""
      "NAME"
      ""
      ${ARGV})

    if(NOT DEFINED ARG_NAME)
      libra_error("libra_add_executable: NAME missing")
    endif()

    set(NAME ${ARG_NAME})
    set(_rest ${ARG_UNPARSED_ARGUMENTS})

    # Positional form: <name> ...
  else()
    set(NAME ${ARGV0})
    set(_rest ${ARGV})
    list(REMOVE_AT _rest 0)
  endif()

  if(NOT ${NAME} IN_LIST _LIBRA_TARGETS)
    list(APPEND _LIBRA_TARGETS ${NAME})
    set(_LIBRA_TARGETS
        "${_LIBRA_TARGETS}"
        CACHE INTERNAL "")
    libra_message(STATUS "Added executable target ${NAME}")
  endif()
  add_executable(${NAME} ${_rest})
  set(_LIBRA_TARGET_OWNER_${NAME}
      "${PROJECT_NAME}"
      CACHE INTERNAL "")
  _libra_configure_standard(${NAME})
endfunction()

#[[.rst:
.. cmake:command:: libra_get_targets

  Get the targets registered so far with :cmake:command:`libra_add_library`
  and :cmake:command:`libra_add_executable`, in declaration order. Targets
  created with plain :cmake:command:`add_library`/:cmake:command:`add_executable` are not included.

  :param OUT_VAR: Variable set in the caller's scope to the list of target
   names.
]]
function(libra_get_targets OUT_VAR)
  set(${OUT_VAR}
      "${_LIBRA_TARGETS}"
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: libra_target_registered

  Check whether a target was registered with :cmake:command:`libra_add_library`
  or :cmake:command:`libra_add_executable`.

  :param TARGET: Target name.

  :param OUT_VAR: Variable set in the caller's scope to ``TRUE`` or ``FALSE``.
]]
function(libra_target_registered TARGET OUT_VAR)
  list(FIND _LIBRA_TARGETS ${TARGET} _idx)

  if(_idx EQUAL -1)
    set(${OUT_VAR}
        FALSE
        PARENT_SCOPE)
  else()
    set(${OUT_VAR}
        TRUE
        PARENT_SCOPE)
  endif()
endfunction()

#[[.rst:
.. cmake:command:: libra_target_count

  Count the targets registered with :cmake:command:`libra_add_library` and
  :cmake:command:`libra_add_executable`.

  :param OUT_VAR: Variable set in the caller's scope to the count.
]]
function(libra_target_count OUT_VAR)
  list(LENGTH _LIBRA_TARGETS _len)
  set(${OUT_VAR}
      ${_len}
      PARENT_SCOPE)
endfunction()

