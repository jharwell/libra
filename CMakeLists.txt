#
# Copyright 2025 John Harwell, All rights reserved.
#
# SPDX-License Identifier: MIT
#
# ##############################################################################
# Basic Setup
# ##############################################################################

cmake_minimum_required(VERSION 3.31 FATAL_ERROR)

cmake_policy(SET CMP0177 NEW) # Normalize paths

list(APPEND CMAKE_MODULE_PATH ${CMAKE_CURRENT_SOURCE_DIR}/cmake)

include(cmake/libra/version.cmake)
libra_extract_version()

# No language detection needed or wanted since LIBRA is pure cmake.
project(
  libra
  VERSION ${LIBRA_PROJECT_VERSION_NUMERIC}
  LANGUAGES NONE)

include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/libra/package/install.cmake)
include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/libra/package/deploy.cmake)

# Configure cmake config export for install, but only when running in THIS repo.
# Consumer projects using LIBRA don't need to install it in order for THEIR
# consumers to work.
if(PROJECT_IS_TOP_LEVEL)
  libra_configure_exports(TARGET ${PROJECT_NAME} COMPATIBILITY SameMinorVersion)

  libra_install_cmake_modules(TARGET ${PROJECT_NAME} FILES_OR_DIRS
                              ${CMAKE_CURRENT_SOURCE_DIR}/cmake/libra)

  # The ../ is necessary to get the dotfiles to be found in the various places.
  # Easier to make the change here than to try and figure out how to get conan
  # to conform to what cmake does by default.
  install(DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/dots DESTINATION lib/cmake/..)
endif()

# ##############################################################################
# Deployment
# ##############################################################################
set(CMAKE_PACKAGE_VERSION "${LIBRA_VERSION}")
set(LIBRA_DESCRIPTION
    "Reusable CMake build automation, to reduce boilerplate/copy-paste across
CMake projects. Features:

* Polymorphic compiler flag plumbing to enable features such as sanitizers, code
  coverage, optimization, etc. across compilers.
* Simple package generation via CPack.
* Automatic API documentation generation and checking.
* Automatic source file registration with various static analyzers, code
  formatting tools, etc.,  and checking.
* Automatic {unit, regression, integration} test registration and execution.
")
libra_configure_cpack(
  "DEB;RPM"
  "Reusable CMake build automation layer"
  ${LIBRA_DESCRIPTION}
  "John Harwell"
  "https://jharwell.github.io/libra"
  "John Harwell <john.r.harwell@gmail.com>")
