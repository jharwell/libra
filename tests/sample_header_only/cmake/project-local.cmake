#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
libra_add_library(NAME ${PROJECT_NAME} INTERFACE)
target_compile_features(${PROJECT_NAME} INTERFACE cxx_std_17)

libra_configure_exports(TARGET ${PROJECT_NAME} COMPATIBILITY SameMajorVersion)
libra_install_headers(${PROJECT_SOURCE_DIR}/include/)
libra_install_target(${PROJECT_NAME})
