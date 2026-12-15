#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# sample_header_only -- LIBRA project whose only library is an INTERFACE
# (header-only) target. Used by LIBRA_HEADER_ONLY.bats to check that the
# LIBRA features which iterate over registered targets (compiler flags,
# tests, analysis, install/export) handle a target with no sources.
#
cmake_minimum_required(VERSION 3.16 FATAL_ERROR)
project(
  sample_header_only
  LANGUAGES CXX
  VERSION 1.0.0)

include(${CMAKE_CURRENT_SOURCE_DIR}/../consume/libra_consume.cmake)
include(libra/project)
