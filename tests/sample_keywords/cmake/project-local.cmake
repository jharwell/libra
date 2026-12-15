#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
file(WRITE ${CMAKE_BINARY_DIR}/a.cpp "int f(){return 0;}")
file(WRITE ${CMAKE_BINARY_DIR}/b.cpp "int main(){return 0;}")

file(MAKE_DIRECTORY ${CMAKE_BINARY_DIR}/include)
file(WRITE ${CMAKE_BINARY_DIR}/include/test.h "#pragma once")

file(MAKE_DIRECTORY ${CMAKE_BINARY_DIR}/cmake)
file(WRITE ${CMAKE_BINARY_DIR}/cmake/foo.cmake "set(X 1)")

# Error paths for the keyword form (LIBRA_TARGETS.bats): NAME given without a
# value must be a hard error, not a target named after the first source.
if(LIBRA_TEST_MISSING_NAME STREQUAL "LIBRARY")
  libra_add_library(NAME)
elseif(LIBRA_TEST_MISSING_NAME STREQUAL "EXECUTABLE")
  libra_add_executable(NAME)
endif()

libra_add_library(NAME mylib ${CMAKE_BINARY_DIR}/a.cpp)
libra_add_executable(NAME myexe ${CMAKE_BINARY_DIR}/b.cpp)

# Target registry queries (LIBRA_TARGETS.bats)
if(LIBRA_TEST_TARGET_QUERIES)
  libra_get_targets(_all)
  list(FIND _all mylib _idx_lib)
  list(FIND _all myexe _idx_exe)
  if(_idx_lib EQUAL -1 OR _idx_exe EQUAL -1)
    message(FATAL_ERROR "libra_get_targets() missing mylib/myexe: '${_all}'")
  endif()

  libra_target_registered(mylib _is_registered)
  assert_true(_is_registered)

  libra_target_registered(libra_no_such_target _not_registered)
  if(_not_registered)
    message(FATAL_ERROR "libra_target_registered() true for unknown target")
  endif()
endif()

# libra_install_files / libra_install_dir (LIBRA_INSTALL.bats)
file(WRITE ${CMAKE_BINARY_DIR}/extra/one.txt "one")
file(WRITE ${CMAKE_BINARY_DIR}/extra/two.txt "two")
file(WRITE ${CMAKE_BINARY_DIR}/extra/sub/three.txt "three")
if(LIBRA_TEST_INSTALL_FILES STREQUAL "PLAIN")
  libra_install_files(
    DESTINATION share/libra-test FILES ${CMAKE_BINARY_DIR}/extra/one.txt
    ${CMAKE_BINARY_DIR}/extra/two.txt)
elseif(LIBRA_TEST_INSTALL_FILES STREQUAL "RENAME")
  libra_install_files(
    DESTINATION share/libra-test RENAME renamed.txt FILES
    ${CMAKE_BINARY_DIR}/extra/one.txt)
elseif(LIBRA_TEST_INSTALL_FILES STREQUAL "RENAME_MULTI")
  libra_install_files(
    DESTINATION share/libra-test RENAME renamed.txt FILES
    ${CMAKE_BINARY_DIR}/extra/one.txt ${CMAKE_BINARY_DIR}/extra/two.txt)
elseif(LIBRA_TEST_INSTALL_FILES STREQUAL "FILES_GIVEN_DIR")
  libra_install_files(DESTINATION share/libra-test FILES
                      ${CMAKE_BINARY_DIR}/extra/sub)
elseif(LIBRA_TEST_INSTALL_FILES STREQUAL "DIR")
  libra_install_dir(DESTINATION share/libra-test DIRS
                    ${CMAKE_BINARY_DIR}/extra/sub)
elseif(LIBRA_TEST_INSTALL_FILES STREQUAL "DIR_GIVEN_FILE")
  libra_install_dir(DESTINATION share/libra-test DIRS
                    ${CMAKE_BINARY_DIR}/extra/one.txt)
endif()

# Extra summary row (LIBRA_SUMMARY.bats)
if(LIBRA_TEST_SUMMARY_ROW)
  libra_config_summary_row(LABEL "Libra test custom row" STATUS ON VARIABLE
                           LIBRA_TEST_SUMMARY_ROW)
endif()

libra_configure_exports(mylib)
if(LIBRA_TEST_INSTALL_BAD_TARGET)
  libra_install_target(nonexistent)
else()
  libra_install_headers(${CMAKE_BINARY_DIR}/include)
  libra_install_target(mylib)
  libra_install_cmake_modules(TARGET mylib FILES_OR_DIRS
                              ${CMAKE_BINARY_DIR}/cmake/foo.cmake)
endif()
if(LIBRA_TEST_CPACK_LICENSE_TYPE)
  set(CPACK_RPM_PACKAGE_LICENSE ${LIBRA_TEST_CPACK_LICENSE_TYPE})
endif()

if(LIBRA_TEST_CPACK_GENERATORS)
  libra_configure_cpack(
    "${LIBRA_TEST_CPACK_GENERATORS}"
    "Short summary"
    "Long description"
    "A sample vendor"
    "https://sample.com"
    "sample@sample.com")
else()
  libra_configure_cpack(
    "TGZ;DEB;RPM"
    "Short summary"
    "Long description"
    "A sample vendor"
    "https://sample.com"
    "sample@sample.com")

endif()

assert_target_exists(mylib)
assert_target_exists(myexe)

libra_target_count(COUNT)
assert_equal(${COUNT} 2)
