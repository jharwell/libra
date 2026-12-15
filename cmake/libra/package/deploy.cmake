#
# Copyright 2023 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT

# ##############################################################################
# Custom messaging
# ##############################################################################
include(libra/messaging)
include(libra/package/deploy-impl)

#[[.rst:
.. cmake:command:: libra_configure_cpack

  Configure CPack to generate packages via ``make package``.

  Implemented as a ``macro`` (not a function) so that all ``CPACK_*`` variables
  propagate to the calling scope as required by CPack's ``include(CPack)``
  machinery.

  Requires ``project(... VERSION x.y.z)`` to have been called so that
  ``PROJECT_VERSION_MAJOR/MINOR/PATCH`` are defined.

  :param GENERATORS: Semicolon-separated list of CPack generators. Valid values:
   ``DEB``, ``RPM``, ``TGZ``, ``ZIP``, ``STGZ``, ``TBZ2``, ``TXZ``.

  :param SUMMARY: One-line package summary.

  :param DESCRIPTION: Detailed package description.

  :param VENDOR: Package vendor or maintainer organisation.

  :param HOMEPAGE: Project home page URL.

  :param CONTACT: Package contact. Email address for DEB; name for RPM.

  Any ``CPACK_*`` variable set before calling this macro is preserved; see
  :ref:`cookbook/packaging/cpack` for the full list of overridable defaults.

  **Example:**

  .. code-block:: cmake

    libra_configure_cpack(
      "DEB;RPM;TGZ"
      "One-line summary"
      "Full description."
      "Your Organisation"
      "https://example.com/mylib"
      "maintainer@example.com")
]]
macro(
  libra_configure_cpack
  GENERATORS # One or more CPack generators, separated by ';' (e.g.,
             # "DEB;RPM;TGZ")
  SUMMARY # Summary of the package
  DESCRIPTION # Description of the package
  VENDOR # Package vendor/maintainer organization
  HOMEPAGE # Project home page URL
  CONTACT # Project contact (email for DEB, name for RPM)
)
  # Validate required arguments
  if(ARGC LESS 6)
    libra_error(
      "libra_configure_cpack: Requires 6 arguments: GENERATORS SUMMARY DESCRIPTION VENDOR HOMEPAGE CONTACT\n"
      "  Usage: libra_configure_cpack(<generators> <summary> <description> <vendor> <homepage> <contact>)"
    )
  endif()

  # Validate that PROJECT_VERSION is set
  if(NOT DEFINED PROJECT_VERSION_MAJOR
     OR NOT DEFINED PROJECT_VERSION_MINOR
     OR NOT DEFINED PROJECT_VERSION_PATCH)
    libra_error(
      "libra_configure_cpack: PROJECT_VERSION variables not set\n"
      "  Set version in project() command: project(${PROJECT_NAME} VERSION x.y.z)"
    )
  endif()

  # Validate generators
  string(REPLACE ";" "|" VALID_GENERATORS_REGEX "DEB|RPM|TGZ|ZIP|STGZ|TBZ2|TXZ")
  foreach(GENERATOR ${GENERATORS})
    if(NOT "${GENERATOR}" MATCHES "^(${VALID_GENERATORS_REGEX})$")
      string(CONCAT _msg
                    "libra_configure_cpack: Invalid GENERATOR '${GENERATOR}'."
                    "Valid options: DEB, RPM, TGZ, ZIP, STGZ, TBZ2, TXZ")
      libra_error("${_msg}")
    endif()
  endforeach()

  # Find common package files. A glob can match several files (LICENSE and
  # LICENSE.md, say), and CPACK_RESOURCE_FILE_* take exactly one, so use the
  # first match.
  file(GLOB _libra_cpack_licenses "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE*"
       "${CMAKE_CURRENT_SOURCE_DIR}/COPYING*")
  file(GLOB _libra_cpack_readmes "${CMAKE_CURRENT_SOURCE_DIR}/README*")
  list(SORT _libra_cpack_licenses)
  list(SORT _libra_cpack_readmes)
  set(LICENSE "")
  set(README "")
  if(_libra_cpack_licenses)
    list(GET _libra_cpack_licenses 0 LICENSE)
  endif()
  if(_libra_cpack_readmes)
    list(GET _libra_cpack_readmes 0 README)
  endif()

  if(NOT LICENSE)
    libra_message(
      WARNING
      "libra_configure_cpack: No LICENSE file found (tried LICENSE*, COPYING*)\n"
      "  A LICENSE file is recommended for package generation")
  endif()
  if(NOT README)
    libra_message(
      WARNING "libra_configure_cpack: No README file found (tried README*)\n"
      "  A README file is recommended for package generation.")
  endif()

  # Every setting below is a default: a CPACK_* variable already set by the
  # caller is left alone, since include(CPack) at the end would otherwise
  # package whatever LIBRA picked. Only settings that differ from CPack's own
  # defaults, or that come from this function's arguments, are set; CPack fills
  # in the rest (package name and version from the project, DEB
  # section/priority/description, RPM release/vendor/summary, ...).

  # ============================================================================
  # Common CPack settings (all generators)
  # ============================================================================
  _libra_cpack_default(CPACK_PACKAGE_VENDOR "${VENDOR}")
  _libra_cpack_default(CPACK_PACKAGE_CONTACT "${CONTACT}")
  _libra_cpack_default(CPACK_PACKAGE_DESCRIPTION_SUMMARY "${SUMMARY}")
  _libra_cpack_default(CPACK_PACKAGE_DESCRIPTION "${DESCRIPTION}")
  _libra_cpack_default(CPACK_PACKAGE_HOMEPAGE_URL "${HOMEPAGE}")

  # Resource files
  if(LICENSE)
    _libra_cpack_default(CPACK_RESOURCE_FILE_LICENSE "${LICENSE}")
  endif()
  if(README)
    _libra_cpack_default(CPACK_RESOURCE_FILE_README "${README}")
  endif()

  # Set generators
  _libra_cpack_default(CPACK_GENERATOR "${GENERATORS}")

  # Default directory permissions (quiets lintian/rpmlint warnings)
  _libra_cpack_default(
    CPACK_INSTALL_DEFAULT_DIRECTORY_PERMISSIONS
    OWNER_READ
    OWNER_WRITE
    OWNER_EXECUTE
    GROUP_READ
    GROUP_EXECUTE
    WORLD_READ
    WORLD_EXECUTE)

  # ============================================================================
  # DEB-specific settings
  # ============================================================================
  if("DEB" IN_LIST CPACK_GENERATOR)
    libra_message(STATUS
                  "Configuring DEB package generator for ${PROJECT_NAME}")

    # Use default naming (includes architecture)
    _libra_cpack_default(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)

    # Automatic dependency detection
    _libra_cpack_default(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
    _libra_cpack_default(CPACK_DEBIAN_PACKAGE_GENERATE_SHLIBS ON)

    # Strict permission checking for control files
    _libra_cpack_default(CPACK_DEBIAN_PACKAGE_CONTROL_STRICT_PERMISSION TRUE)
  endif()

  # ============================================================================
  # RPM-specific settings
  # ============================================================================
  if("RPM" IN_LIST CPACK_GENERATOR)
    libra_message(STATUS
                  "Configuring RPM package generator for ${PROJECT_NAME}")

    # Use default naming (includes version, release, architecture)
    _libra_cpack_default(CPACK_RPM_FILE_NAME RPM-DEFAULT)

    # Package group (required for older RPM versions)
    _libra_cpack_default(CPACK_RPM_PACKAGE_GROUP "Development/Libraries")

    # License (required for RPM)
    if(NOT CPACK_RPM_PACKAGE_LICENSE)
      _libra_cpack_detect_license("${LICENSE}" CPACK_RPM_PACKAGE_LICENSE)
      if(CPACK_RPM_PACKAGE_LICENSE STREQUAL "Unknown")
        libra_message(
          WARNING
          "libra_configure_cpack: Could not detect license type from LICENSE file\n"
          "  Set CPACK_RPM_PACKAGE_LICENSE manually before calling this function"
        )
      endif()
    endif()

    # Don't let the package own /usr/local directories (CPack already excludes
    # /usr, /usr/bin, /usr/lib, ...).
    _libra_cpack_default(
      CPACK_RPM_EXCLUDE_FROM_AUTO_FILELIST_ADDITION
      /usr/local
      /usr/local/bin
      /usr/local/lib
      /usr/local/lib64
      /usr/local/include)

    # CPack's defaults come from project(HOMEPAGE_URL) and
    # CPACK_PACKAGE_DESCRIPTION_FILE, not from this function's HOMEPAGE and
    # DESCRIPTION.
    _libra_cpack_default(CPACK_RPM_PACKAGE_URL "${HOMEPAGE}")
    _libra_cpack_default(CPACK_RPM_PACKAGE_DESCRIPTION
                         "${CPACK_PACKAGE_DESCRIPTION}")

    libra_message(
      STATUS
      "  RPM: Group=${CPACK_RPM_PACKAGE_GROUP}, License=${CPACK_RPM_PACKAGE_LICENSE}"
    )
  endif()

  include(CPack)

  # Status message
  libra_message(STATUS
                "Configured CPack for ${PROJECT_NAME} ${CPACK_PACKAGE_VERSION}")
  libra_message(STATUS "  Generators: ${GENERATORS}")
  libra_message(STATUS
                "  Install directory: ${CPACK_PACKAGE_INSTALL_DIRECTORY}")

endmacro()
