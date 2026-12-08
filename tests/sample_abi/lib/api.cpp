/*
 * Copyright 2026 John Harwell, All rights reserved.
 *
 * SPDX-License-Identifier: MIT
 */
#include "sample_abi/api.hpp"

#if defined(SAMPLE_ABI_UNDEFINED)
/* Declared but never defined anywhere: an undefined symbol in the library. */
int sample_abi_missing();
#endif

int sample_abi_internal() { return 42; }

#if SAMPLE_ABI_VARIANT != 3
int sample_abi_area(const point& p) {
#if defined(SAMPLE_ABI_UNDEFINED)
  return p.x * p.y + sample_abi_missing();
#else
  return p.x * p.y + sample_abi_internal() - 42;
#endif
}
#endif

#if SAMPLE_ABI_VARIANT == 1
int sample_abi_extra() { return 1; }
#endif
