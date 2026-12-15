#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Negative compile test extensions. Files with these extensions are expected to
# FAIL compilation and are registered as a fourth test category distinct from
# unit/integration/regression tests.
set(_LIBRA_NEGATIVE_EXTENSIONS neg.cpp neg.c)

# Script that runs one negative compile test; see negative-check.cmake.
set(_LIBRA_NEGATIVE_CHECK_SCRIPT
    "${CMAKE_CURRENT_LIST_DIR}/negative-check.cmake")
