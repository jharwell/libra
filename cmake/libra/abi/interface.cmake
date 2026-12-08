#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License Identifier: MIT
#
# ##############################################################################
# Library Interface
#
# Settings which change what consumers of this project's libraries link against:
# symbol visibility, SONAME, and whether shared libraries may have undefined
# symbols. They are applied as target properties to this project's own library
# targets only; executables are unaffected. Like build-types.cmake, only
# included for the top-level project.
#
# Included after project-local.cmake, so it sees every target the project
# declared and every variable it set.
# ##############################################################################
include(libra/messaging)

# ##############################################################################
# Collect this project's library targets
# ##############################################################################
set(_libra_iface_libs)
set(_libra_iface_shared)

foreach(_target ${_LIBRA_TARGETS})
  if(NOT TARGET ${_target})
    continue()
  endif()
  get_target_property(_imported ${_target} IMPORTED)
  if(_imported OR NOT "${_LIBRA_TARGET_OWNER_${_target}}" STREQUAL
                  "${PROJECT_NAME}")
    continue()
  endif()

  get_target_property(_type ${_target} TYPE)
  if(_type MATCHES "^(STATIC|SHARED|MODULE|OBJECT)_LIBRARY$")
    list(APPEND _libra_iface_libs ${_target})
  endif()
  if(_type STREQUAL "SHARED_LIBRARY")
    list(APPEND _libra_iface_shared ${_target})
  endif()
endforeach()

# ##############################################################################
# Symbol visibility
# ##############################################################################
if(DEFINED LIBRA_VISIBILITY)
  string(TOUPPER "${LIBRA_VISIBILITY}" _libra_visibility)
else()
  set(_libra_visibility DEFAULT)
endif()

if(NOT _libra_visibility MATCHES "^(DEFAULT|HIDDEN)$")
  libra_error(
    "Bad LIBRA_VISIBILITY '${LIBRA_VISIBILITY}'. Must be {DEFAULT,HIDDEN}.")
endif()

if(_libra_visibility STREQUAL "HIDDEN")
  foreach(_target ${_libra_iface_libs})
    foreach(_prop C_VISIBILITY_PRESET CXX_VISIBILITY_PRESET)
      get_target_property(_val ${_target} ${_prop})
      if(NOT _val)
        set_target_properties(${_target} PROPERTIES ${_prop} hidden)
      endif()
    endforeach()
    get_target_property(_val ${_target} VISIBILITY_INLINES_HIDDEN)
    if("${_val}" STREQUAL "_val-NOTFOUND" OR "${_val}" STREQUAL "")
      set_target_properties(${_target} PROPERTIES VISIBILITY_INLINES_HIDDEN ON)
    endif()
  endforeach()
endif()

# ##############################################################################
# SONAME
# ##############################################################################

# LIBRA_SOVERSION; see reference/project-local.rst.
if(DEFINED LIBRA_SOVERSION
   AND NOT "${LIBRA_SOVERSION}" STREQUAL ""
   AND NOT "${LIBRA_SOVERSION}" MATCHES "^[0-9]+(\\.[0-9]+)*$")
  libra_error("Bad LIBRA_SOVERSION '${LIBRA_SOVERSION}'. Must be a version"
              "number, e.g. 1 or 0.3.")
endif()

foreach(_target ${_libra_iface_shared})
  get_target_property(_version ${_target} VERSION)
  get_target_property(_soversion ${_target} SOVERSION)

  if(NOT _soversion AND NOT "${LIBRA_SOVERSION}" STREQUAL "")
    set_target_properties(${_target} PROPERTIES SOVERSION ${LIBRA_SOVERSION})
    set(_soversion ${LIBRA_SOVERSION})
  endif()

  if(_soversion
     AND NOT _version
     AND NOT "${PROJECT_VERSION}" STREQUAL "")
    set_target_properties(${_target} PROPERTIES VERSION ${PROJECT_VERSION})
  endif()

  if(_soversion OR (DEFINED LIBRA_SOVERSION AND NOT _version))
    continue()
  endif()

  if(_version)
    libra_message(
      WARNING
      "Shared library ${_target} has VERSION=${_version} but no SOVERSION, so"
      "CMake uses ${_version} as the ABI version and its SONAME changes every"
      "release. Set LIBRA_SOVERSION in project-local.cmake, or the SOVERSION"
      "property on ${_target}.")
  else()
    libra_message(
      AUTHOR_WARNING
      "Shared library ${_target} has no SOVERSION, so its SONAME is"
      "unversioned. Set LIBRA_SOVERSION in project-local.cmake (or to \"\" to"
      "accept an unversioned SONAME).")
  endif()
endforeach()

# ##############################################################################
# Undefined symbols
# ##############################################################################

# LIBRA_NO_UNDEFINED: -Wl,-z,defs on shared libraries. GNU ld, gold, lld and
# mold all support it.
if(LIBRA_NO_UNDEFINED AND _libra_iface_shared)
  if(LIBRA_SAN AND NOT "${LIBRA_SAN}" STREQUAL "NONE")
    # Sanitizer runtimes are linked into the final executable, not into shared
    # libraries (always with clang), so their symbols are undefined in the
    # library by design.
    libra_message(
      STATUS
      "LIBRA_NO_UNDEFINED: skipping -z defs because LIBRA_SAN=${LIBRA_SAN}")
  else()
    foreach(_target ${_libra_iface_shared})
      target_link_options(${_target} PRIVATE "LINKER:-z,defs")
    endforeach()
  endif()
endif()

# For the configuration summary
set(LIBRA_VISIBILITY ${_libra_visibility})
