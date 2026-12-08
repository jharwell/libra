/*
 * Copyright 2026 John Harwell, All rights reserved.
 *
 * SPDX-License-Identifier: MIT
 */
#pragma once

#if defined(SAMPLE_ABI_EXPORTS)
#define SAMPLE_ABI_API __attribute__((visibility("default")))
#else
#define SAMPLE_ABI_API
#endif

/*
 * SAMPLE_ABI_VARIANT selects a version of the API, to exercise abi-check:
 *
 * 0 - Baseline.
 * 1 - Adds a function (compatible).
 * 2 - Adds a member to point (layout change).
 * 3 - Removes sample_abi_area() (incompatible).
 */
#if !defined(SAMPLE_ABI_VARIANT)
#define SAMPLE_ABI_VARIANT 0
#endif

struct point {
  int x;
  int y;
#if SAMPLE_ABI_VARIANT == 2
  int z;
#endif
};

#if SAMPLE_ABI_VARIANT != 3
SAMPLE_ABI_API int sample_abi_area(const point& p);
#endif

#if SAMPLE_ABI_VARIANT == 1
SAMPLE_ABI_API int sample_abi_extra();
#endif

/* Not marked for export: hidden with LIBRA_VISIBILITY=HIDDEN. */
int sample_abi_internal();
