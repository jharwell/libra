#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# A LIBRA dependency of sample_abi, added with add_subdirectory() when
# LIBRA_TEST_WITH_DEP is ON. Its shared library has an undefined symbol and an
# unmarked function, so it shows whether the top-level project's
# LIBRA_NO_UNDEFINED, LIBRA_VISIBILITY, and LIBRA_SOVERSION leak into it.
file(
  WRITE ${CMAKE_CURRENT_BINARY_DIR}/dep.cpp
  "int sample_abi_dep_missing();
int sample_abi_dep_fn() { return sample_abi_dep_missing(); }
")
libra_add_library(sample_abi_dep SHARED ${CMAKE_CURRENT_BINARY_DIR}/dep.cpp)
