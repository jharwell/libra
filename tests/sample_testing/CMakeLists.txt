#
# Copyright 2025 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# sample_testing — minimal LIBRA project used by LIBRA_TESTS.bats.
#
# Purpose: provide a project with real test source files so that
# testing.cmake can discover them via GLOB_RECURSE, register them with
# CTest, and create the umbrella Makefile targets.  Positive test stubs are
# trivial (int main(){return 0;}) and must build and pass under ctest.
# Negative compile tests use the LIBRA naming convention (*.neg.c /
# *.neg.cpp) and must FAIL to compile; see neg_cpp_alpha-utest.expected.
#
# Both C and C++ are enabled because the fixture contains tests in both
# languages; LIBRA_TESTS.bats derives a C-only variant from it at test time.
#
cmake_minimum_required(VERSION 3.16 FATAL_ERROR)
project(sample_testing LANGUAGES C CXX)

# Wire up LIBRA via the same mechanism all other sample projects use.
include(${CMAKE_CURRENT_SOURCE_DIR}/../consume/libra_consume.cmake)

include(libra/project)
