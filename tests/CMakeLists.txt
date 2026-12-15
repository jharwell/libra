cmake_minimum_required(VERSION 3.30 FATAL_ERROR)
project(LibraSmokeTests NONE)

# LIBRA source root is one level above this file
set(LIBRA_SOURCE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/..")
set(CMAKE_MODULE_PATH "${LIBRA_SOURCE_ROOT}/cmake")
message(STATUS "CMAKE_MODULE_PATH: ${CMAKE_MODULE_PATH}")

enable_testing()

# ##############################################################################
# CMake Function Tests
#
# These invoke cmake directly on each sample project to verify that LIBRA's
# CMake API functions work correctly.  Each sample now uses libra_consume.cmake
# so we must pass -DLIBRA_SOURCE_ROOT to provide the in_situ fallback path.
# ##############################################################################

# Common args passed to every sample cmake invocation
set(SAMPLE_CMAKE_ARGS -DLIBRA_SOURCE_ROOT=${LIBRA_SOURCE_ROOT})

add_test(NAME libra.sample_basic
         COMMAND ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_basic -B
                 ${CMAKE_BINARY_DIR}/sample_basic ${SAMPLE_CMAKE_ARGS})

add_test(NAME libra.sample_keywords
         COMMAND ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_keywords
                 -B ${CMAKE_BINARY_DIR}/sample_keywords ${SAMPLE_CMAKE_ARGS})

add_test(NAME libra.sample_export
         COMMAND ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_export -B
                 ${CMAKE_BINARY_DIR}/sample_export ${SAMPLE_CMAKE_ARGS})

add_test(NAME libra.sample_abi
         COMMAND ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_abi -B
                 ${CMAKE_BINARY_DIR}/sample_abi ${SAMPLE_CMAKE_ARGS})

add_test(NAME libra.sample_consumer
         COMMAND ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_consumer
                 -B ${CMAKE_BINARY_DIR}/sample_consumer ${SAMPLE_CMAKE_ARGS})

# Error-path tests. These must fail for the RIGHT reason, so they match
# LIBRA's error text with PASS_REGULAR_EXPRESSION instead of WILL_FAIL (which
# passes on any failure, including a missing source directory).
add_test(
  NAME libra.error.missing_name
  COMMAND
    ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_keywords -B
    ${CMAKE_BINARY_DIR}/err_missing_name ${SAMPLE_CMAKE_ARGS}
    -DLIBRA_TEST_MISSING_NAME=LIBRARY)
set_tests_properties(
  libra.error.missing_name PROPERTIES PASS_REGULAR_EXPRESSION
                                      "libra_add_library: NAME missing")

add_test(
  NAME libra.error.bad_target
  COMMAND
    ${CMAKE_COMMAND} -S ${CMAKE_CURRENT_LIST_DIR}/sample_keywords -B
    ${CMAKE_BINARY_DIR}/err_bad_target ${SAMPLE_CMAKE_ARGS}
    -DLIBRA_TEST_INSTALL_BAD_TARGET=ON)
set_tests_properties(
  libra.error.bad_target
  PROPERTIES PASS_REGULAR_EXPRESSION
             "libra_install_target: Target 'nonexistent' does not exist")
