#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
# ##############################################################################
# Custom messaging
# ##############################################################################
include(libra/messaging)

include(libra/utils)

#[[.rst:
.. cmake:command:: libra_add_component_library

  Define a component of TARGET by building a separate library from matching
  sources, for use with :cmake:command:`find_package` COMPONENTS.

  Creates a library target named ``<TARGET>_<COMPONENT>`` (included in the
  default build) and sets ``<TARGET>_<COMPONENT>_FOUND=1`` in both the current
  and parent scope.

  :param TARGET: The main target this component belongs to.

  :param COMPONENT: Component name. Used to name the created library target
   (``<TARGET>_<COMPONENT>``), set ``<TARGET>_<COMPONENT>_FOUND``, and
   identify the component in :cmake:command:`libra_check_components`.

  :param SOURCES: Full list of candidate source files to filter.

  :param REGEX: Regular expression selecting sources for this component.

  **Example:**

  .. code-block:: cmake

    libra_add_component_library(
      TARGET    mylib
      COMPONENT networking
      SOURCES   ${ALL_SOURCES}
      REGEX     "src/net/.*\\.cpp")
]]
function(libra_add_component_library)
  cmake_parse_arguments(
    ARG
    ""
    "TARGET;COMPONENT;REGEX"
    "SOURCES"
    ${ARGN})

  if(NOT ARG_TARGET)
    libra_error("libra_add_component_library: TARGET is required")
  endif()
  if(NOT ARG_COMPONENT)
    libra_error("libra_add_component_library: COMPONENT is required")
  endif()
  if(NOT ARG_SOURCES)
    libra_error("libra_add_component_library: SOURCES is required")
  endif()
  if(NOT ARG_REGEX)
    libra_error("libra_add_component_library: REGEX is required")
  endif()

  _libra_list_extract(_component_src "${ARG_REGEX}" "${ARG_SOURCES}")

  if(NOT _component_src)
    libra_message(
      WARNING
      "libra_add_component_library: No sources matched REGEX '${ARG_REGEX}' for component '${ARG_COMPONENT}'"
    )
  endif()

  set(_lib_name ${ARG_TARGET}_${ARG_COMPONENT})

  if(TARGET ${ARG_TARGET})
    get_target_property(target_type ${ARG_TARGET} TYPE)

    # A component is built like its parent where that makes sense; an
    # INTERFACE or MODULE parent gets a STATIC component (a component has
    # sources, and MODULE libraries can't be linked).
    if(target_type STREQUAL SHARED_LIBRARY)
      set(_libra_component_type SHARED)
    elseif(target_type STREQUAL OBJECT_LIBRARY)
      set(_libra_component_type OBJECT)
    else()
      set(_libra_component_type STATIC)
    endif()
    libra_message(
      STATUS
      "Component ${_lib_name}: ${_libra_component_type} (parent ${ARG_TARGET} is ${target_type})"
    )
    libra_add_library(${_lib_name} ${_libra_component_type} ${_component_src})
  else()
    libra_add_library(${_lib_name} SHARED ${_component_src})
    libra_message(
      WARNING
      "Cannot infer libtype from non-existing target ${ARG_TARGET}--assuming SHARED"
    )
  endif()
  _libra_dual_scope_set(${ARG_TARGET}_${ARG_COMPONENT}_FOUND 1)

  list(LENGTH _component_src LEN)
  libra_message(
    STATUS
    "Defined component '${ARG_COMPONENT}' for ${ARG_TARGET} (${target_type} target: ${_lib_name}, ${LEN} files)"
  )
endfunction()

#[[.rst:
.. cmake:command:: libra_check_components

  Verify that all components requested via :cmake:command:`find_package` COMPONENTS have
  been found for TARGET.

  Reads ``<TARGET>_FIND_COMPONENTS`` and ``<TARGET>_FIND_REQUIRED_<component>``
  as set by CMake's :cmake:command:`find_package` machinery. Reports missing optional
  components as a configure-time check failure; raises a fatal error for any
  missing required component.

  :param TARGET: The target whose requested components should be verified.

  **Example:**

  .. code-block:: cmake

    # At the end of mylib-config.cmake:
    libra_check_components(mylib)
]]
function(libra_check_components)
  cmake_parse_arguments(
    ARG
    ""
    "TARGET"
    ""
    ${ARGN})

  if(NOT ARG_TARGET AND ARG_UNPARSED_ARGUMENTS)
    list(GET ARG_UNPARSED_ARGUMENTS 0 ARG_TARGET)
  endif()

  if(NOT ARG_TARGET)
    libra_error("libra_check_components: TARGET is required")
  endif()

  message(CHECK_START "Finding ${ARG_TARGET} components")

  set(_missing "")
  set(_missing_required "")

  foreach(_component ${${ARG_TARGET}_FIND_COMPONENTS})
    if(NOT ${ARG_TARGET}_${_component}_FOUND)
      list(APPEND _missing ${_component})
      if(${ARG_TARGET}_FIND_REQUIRED_${_component})
        list(APPEND _missing_required ${_component})
      endif()
    endif()
  endforeach()

  if(_missing)
    message(CHECK_FAIL "Missing: ${_missing}")
    if(_missing_required)
      libra_error(
        "libra_check_components: Required components not found for ${ARG_TARGET}: ${_missing_required}"
      )
    endif()
  else()
    message(CHECK_PASS "All components found: ${${ARG_TARGET}_FIND_COMPONENTS}")
  endif()
endfunction()
