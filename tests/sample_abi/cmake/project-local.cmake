#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# A shared library with a public header, plus an executable, for exercising
# LIBRA_VISIBILITY, LIBRA_SOVERSION, LIBRA_NO_UNDEFINED, and LIBRA_ABI. Test
# inputs:
#
# LIBRA_TEST_LIBTYPE        SHARED (default), STATIC, or MODULE.
# LIBRA_TEST_ABI_VARIANT    API version; see include/sample_abi/api.hpp.
# LIBRA_TEST_UNDEFINED      If ON, the library uses a symbol nothing defines.
# LIBRA_TEST_VERSION_PROP   If defined, set the VERSION property to it.
# LIBRA_TEST_SOVERSION_PROP If defined, set the SOVERSION property to it.
# LIBRA_TEST_CXX_PRESET     If defined, set CXX_VISIBILITY_PRESET to it.
# LIBRA_TEST_WITH_DEP       If ON, add dep/ as a LIBRA subproject.
#
# LIBRA_VISIBILITY, LIBRA_SOVERSION, etc. are passed with -D directly.
if(LIBRA_TEST_WITH_DEP)
  add_subdirectory(dep)
endif()

if(NOT DEFINED LIBRA_TEST_LIBTYPE)
  set(LIBRA_TEST_LIBTYPE SHARED)
endif()
if(NOT DEFINED LIBRA_TEST_ABI_VARIANT)
  set(LIBRA_TEST_ABI_VARIANT 0)
endif()

libra_add_library(NAME sample_abi ${LIBRA_TEST_LIBTYPE}
                  ${CMAKE_CURRENT_SOURCE_DIR}/lib/api.cpp)
target_compile_definitions(sample_abi
                           PUBLIC SAMPLE_ABI_VARIANT=${LIBRA_TEST_ABI_VARIANT})
if(LIBRA_TEST_UNDEFINED)
  target_compile_definitions(sample_abi PRIVATE SAMPLE_ABI_UNDEFINED)
endif()
if(DEFINED LIBRA_TEST_VERSION_PROP)
  set_target_properties(sample_abi PROPERTIES VERSION
                                              ${LIBRA_TEST_VERSION_PROP})
endif()
if(DEFINED LIBRA_TEST_SOVERSION_PROP)
  set_target_properties(sample_abi PROPERTIES SOVERSION
                                              ${LIBRA_TEST_SOVERSION_PROP})
endif()
if(DEFINED LIBRA_TEST_CXX_PRESET)
  set_target_properties(sample_abi PROPERTIES CXX_VISIBILITY_PRESET
                                              ${LIBRA_TEST_CXX_PRESET})
endif()

libra_add_executable(NAME sample_abi_app
                     ${CMAKE_CURRENT_SOURCE_DIR}/app/main.cpp)
