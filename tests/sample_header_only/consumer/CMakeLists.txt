#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Plain-CMake consumer of an installed sample_header_only. Configured by
# LIBRA_HEADER_ONLY.bats with CMAKE_PREFIX_PATH pointing at the install.
#
cmake_minimum_required(VERSION 3.16 FATAL_ERROR)
project(sample_header_only_consumer LANGUAGES CXX)

find_package(sample_header_only REQUIRED)

add_executable(consumer main.cpp)
target_link_libraries(consumer PRIVATE sample_header_only::sample_header_only)

get_target_property(_features sample_header_only::sample_header_only
                    INTERFACE_COMPILE_FEATURES)
message(STATUS "sample_header_only features: ${_features}")
