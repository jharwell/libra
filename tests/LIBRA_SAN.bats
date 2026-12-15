#!/usr/bin/env bats
#
# BATS tests for LIBRA_SAN (Sanitizers)
#
# LIBRA_SAN selects one or more sanitizers ('+'-separated for combinations):
#   - NONE:      No sanitizer (default)
#   - MSAN:      Memory/leak sanitizer
#   - ASAN:      Address sanitizer
#   - SSAN:      Stack sanitizer (stack-protector flags)
#   - UBSAN:     Undefined behaviour sanitizer
#   - TSAN:      Thread sanitizer
#   - ASAN;UBSAN: Combination example
#
# Sanitizer flags appear in BOTH COMPILE_FLAGS and LINK_FLAGS.
# Build type: Debug (matches the shell test).
#
# Per-compiler flag sets:
#
#   GNU MSAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#              -fsanitize=leak -fsanitize-recover=all
#   GNU ASAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#              -fsanitize=address -fsanitize-address-use-after-scope
#              -fsanitize=pointer-compare -fsanitize=pointer-subtract
#              -fsanitize-recover=all
#   GNU SSAN:  -fno-omit-frame-pointer -fstack-protector-all
#              -fstack-protector-strong -fsanitize-recover=all
#   GNU UBSAN: -fno-omit-frame-pointer -fsanitize=undefined
#              -fsanitize=float-divide-by-zero -fsanitize=float-cast-overflow
#              -fsanitize=null -fsanitize=signed-integer-overflow
#              -fsanitize=bool -fsanitize=enum -fsanitize=builtin
#              -fsanitize=bounds -fsanitize=vptr -fsanitize=pointer-overflow
#              -fsanitize-recover=all
#   GNU TSAN:  -fno-omit-frame-pointer -fsanitize=thread -fsanitize-recover=all
#
#   Clang MSAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#                -fsanitize=memory -fsanitize-memory-track-origins
#   Clang ASAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#                -fsanitize=address
#   Clang SSAN:  -fno-omit-frame-pointer -fstack-protector-all
#                -fstack-protector-strong
#   Clang UBSAN: -fno-omit-frame-pointer -fsanitize=undefined
#                -fsanitize=float-divide-by-zero
#                -fsanitize=unsigned-integer-overflow -fsanitize=local-bounds
#                -fsanitize=nullability
#   Clang TSAN:  -fno-omit-frame-pointer -fsanitize=thread
#
#   Intel MSAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#                -fsanitize=memory -fsanitize-memory-track-origins
#   Intel ASAN:  -fno-omit-frame-pointer -fno-optimize-sibling-calls
#                -fsanitize=address
#   Intel SSAN:  -fno-omit-frame-pointer -fstack-protector-all
#                -fstack-protector-strong
#   Intel UBSAN: -fno-omit-frame-pointer -fsanitize=undefined
#   Intel TSAN:  -fsanitize=thread
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
}

# ==============================================================================
# NONE — no sanitizer flags
# ==============================================================================

@test "SAN: GNU/C NONE does not add -fsanitize=leak" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=leak"
}

@test "SAN: GNU/C NONE does not add -fsanitize=address" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=address"
}

@test "SAN: GNU/C NONE does not add -fsanitize=thread" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=thread"
}

@test "SAN: GNU/C NONE does not add -fstack-protector-all" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fstack-protector-all"
}

# ==============================================================================
# GNU - MSAN (leak sanitizer on GNU)
# ==============================================================================

@test "SAN: GNU/C MSAN adds -fsanitize=leak in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=leak"
}

@test "SAN: GNU/C MSAN adds -fno-omit-frame-pointer" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fno-omit-frame-pointer"
}

@test "SAN: GNU/C MSAN adds -fno-optimize-sibling-calls" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fno-optimize-sibling-calls"
}

@test "SAN: GNU/C MSAN adds -fsanitize-recover=all" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize-recover=all"
}

@test "SAN: GNU/C++ MSAN adds -fsanitize=leak in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=leak"
}

# ==============================================================================
# GNU - ASAN
# ==============================================================================

@test "SAN: GNU/C ASAN adds -fsanitize=address in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=address"
}

@test "SAN: GNU/C ASAN adds -fsanitize-address-use-after-scope" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize-address-use-after-scope"
}

@test "SAN: GNU/C ASAN adds -fsanitize=pointer-compare" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=pointer-compare"
}

@test "SAN: GNU/C ASAN adds -fsanitize=pointer-subtract" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=pointer-subtract"
}

@test "SAN: GNU/C++ ASAN adds -fsanitize=address in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=address"
}

# ==============================================================================
# GNU - SSAN
# ==============================================================================

@test "SAN: GNU/C SSAN adds -fstack-protector-all in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fstack-protector-all"
}

@test "SAN: GNU/C SSAN adds -fstack-protector-strong" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fstack-protector-strong"
}

@test "SAN: GNU/C++ SSAN adds -fstack-protector-all in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fstack-protector-all"
}

# ==============================================================================
# GNU - UBSAN
# ==============================================================================

@test "SAN: GNU/C UBSAN adds -fsanitize=undefined in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=undefined"
}

@test "SAN: GNU/C UBSAN adds -fsanitize=float-divide-by-zero" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=float-divide-by-zero"
}

@test "SAN: GNU/C UBSAN adds -fsanitize=bool" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=bool"
}

@test "SAN: GNU/C UBSAN adds -fsanitize=vptr" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=vptr"
}

@test "SAN: GNU/C++ UBSAN adds -fsanitize=undefined in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=undefined"
}

# ==============================================================================
# GNU - TSAN
# ==============================================================================

@test "SAN: GNU/C TSAN adds -fsanitize=thread in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=thread"
}

@test "SAN: GNU/C++ TSAN adds -fsanitize=thread in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=thread"
}

# ==============================================================================
# Clang - MSAN (true memory sanitizer on Clang)
# ==============================================================================

@test "SAN: Clang/C MSAN adds -fsanitize=memory in compile and link flags" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=memory"
}

@test "SAN: Clang/C MSAN adds -fsanitize-memory-track-origins" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize-memory-track-origins"
}

@test "SAN: Clang/C++ MSAN adds -fsanitize=memory in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=memory"
}

# ==============================================================================
# Clang - ASAN
# ==============================================================================

@test "SAN: Clang/C ASAN adds -fsanitize=address in compile and link flags" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=address"
}

@test "SAN: Clang/C++ ASAN adds -fsanitize=address in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=address"
}

# ==============================================================================
# Clang - SSAN
# ==============================================================================

@test "SAN: Clang/C SSAN adds -fstack-protector-all in compile and link flags" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fstack-protector-all"
}

@test "SAN: Clang/C++ SSAN adds -fstack-protector-all in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fstack-protector-all"
}

# ==============================================================================
# Clang - UBSAN
# ==============================================================================

@test "SAN: Clang/C UBSAN adds -fsanitize=undefined in compile and link flags" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=undefined"
}

@test "SAN: Clang/C UBSAN adds -fsanitize=unsigned-integer-overflow" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=unsigned-integer-overflow"
}

@test "SAN: Clang/C UBSAN adds -fsanitize=local-bounds" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=local-bounds"
}

@test "SAN: Clang/C++ UBSAN adds -fsanitize=undefined in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=undefined"
}

# ==============================================================================
# Clang - TSAN
# ==============================================================================

@test "SAN: Clang/C TSAN adds -fsanitize=thread in compile and link flags" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=thread"
}

@test "SAN: Clang/C++ TSAN adds -fsanitize=thread in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=thread"
}

# ==============================================================================
# Intel - MSAN
# ==============================================================================

@test "SAN: Intel/C MSAN adds -fsanitize=memory in compile and link flags" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=memory"
}

@test "SAN: Intel/C++ MSAN adds -fsanitize=memory in compile and link flags" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=MSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=memory"
}

# ==============================================================================
# Intel - ASAN
# ==============================================================================

@test "SAN: Intel/C ASAN adds -fsanitize=address in compile and link flags" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=address"
}

@test "SAN: Intel/C++ ASAN adds -fsanitize=address in compile and link flags" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=ASAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=address"
}

# ==============================================================================
# Intel - SSAN
# ==============================================================================

@test "SAN: Intel/C SSAN adds -fstack-protector-all in compile and link flags" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fstack-protector-all"
}

@test "SAN: Intel/C++ SSAN adds -fstack-protector-all in compile and link flags" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=SSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fstack-protector-all"
}

# ==============================================================================
# Intel - UBSAN
# ==============================================================================

@test "SAN: Intel/C UBSAN adds -fsanitize=undefined in compile and link flags" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=undefined"
}

@test "SAN: Intel/C++ UBSAN adds -fsanitize=undefined in compile and link flags" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=UBSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=undefined"
}

# ==============================================================================
# Intel - TSAN
# ==============================================================================

@test "SAN: Intel/C TSAN adds -fsanitize=thread in compile and link flags" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "c" "-fsanitize=thread"
}

@test "SAN: Intel/C++ TSAN adds -fsanitize=thread in compile and link flags" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=TSAN)

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=thread"
}

@test "SAN: Intel/C TSAN does not add GNU -fsanitize-recover=all" {
    # Intel TSAN: -fno-omit-frame-pointer -fsanitize=thread (no -fsanitize-recover=all)
    # GNU  TSAN: -fno-omit-frame-pointer -fsanitize=thread -fsanitize-recover=all
    # This guards against the Intel compiler accidentally inheriting the GNU flag set.
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=TSAN)

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize-recover=all"
    assert_link_flag_absent    "$test_dir" "c" "-fsanitize-recover=all"
}

@test "SAN: Intel/C++ TSAN does not add GNU -fsanitize-recover=all" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=TSAN)

    assert_compile_flag_absent "$test_dir" "cxx" "-fsanitize-recover=all"
    assert_link_flag_absent    "$test_dir" "cxx" "-fsanitize-recover=all"
}

# ==============================================================================
# Combined sanitizers
# ==============================================================================

@test "SAN: GNU/C++ ASAN;UBSAN adds both sanitizer flags in compile and link flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" "-DLIBRA_SAN=ASAN;UBSAN")

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=address"
    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=undefined"
}

@test "SAN: Clang/C++ ASAN;UBSAN adds both sanitizer flags in compile and link flags" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" "-DLIBRA_SAN=ASAN;UBSAN")

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=address"
    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fsanitize=undefined"
}

@test "SAN: clang/C++ MSAN+ASAN is rejected at configure time" {
    # MemorySanitizer and AddressSanitizer cannot be combined; clang refuses
    # the flags at compile time. LIBRA should catch this at configure time
    # with a clear message instead of producing an unbuildable tree. (Under
    # GCC, MSAN maps to LeakSanitizer, which IS compatible with ASAN, so this
    # is a Clang-only check.)
    COMPILER_TYPE=clang
    skip_if_compiler_missing clang cxx

    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        "-DLIBRA_SAN=MSAN;ASAN"
    assert_failure
    assert_output --partial "LIBRA_SAN"
}

@test "SAN: unknown sanitizer name is rejected at configure time" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SAN=NOTASAN
    assert_failure
    assert_output --partial "LIBRA_SAN"
}

# ==============================================================================
# Cross-compiler flag isolation
#
# GNU MSAN adds -fsanitize=leak; Clang MSAN does not (it uses -fsanitize=memory
# instead).  Clang ASAN must not pick up the GNU leak flag.
# ==============================================================================

@test "SAN: Clang/C ASAN does not add GNU -fsanitize=leak" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=leak"
    assert_link_flag_absent    "$test_dir" "c" "-fsanitize=leak"
}

@test "SAN: Clang/C++ ASAN does not add GNU -fsanitize=leak" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_SAN=ASAN)

    assert_compile_flag_absent "$test_dir" "cxx" "-fsanitize=leak"
    assert_link_flag_absent    "$test_dir" "cxx" "-fsanitize=leak"
}

# ==============================================================================
# Default behaviour
# ==============================================================================

@test "SAN: Default (unset) does not add sanitizer flags" {
    # LIBRA_SAN defaults to NONE
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c")

    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=leak"
    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=address"
    assert_compile_flag_absent "$test_dir" "c" "-fsanitize=thread"
    assert_compile_flag_absent "$test_dir" "c" "-fstack-protector-all"
}

@test "SAN: Cache variable persists across reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_cache_value "$test_dir" "LIBRA_SAN" "ASAN"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_SAN" "ASAN"
}

@test "SAN: Can change value on reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_SAN=ASAN)

    assert_cache_value "$test_dir" "LIBRA_SAN" "ASAN"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_SAN=UBSAN --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_SAN" "UBSAN"
}

# ==============================================================================
# Value parsing (Pass 5)
# ==============================================================================
@test "SAN: GNU/C++ comma- and semicolon-separated lists are both accepted" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        "-DLIBRA_SAN=ASAN,UBSAN"
    assert_success
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        "-DLIBRA_SAN=ASAN;UBSAN"
    assert_success
}

@test "SAN: GNU/C++ TSAN+ASAN is rejected at configure time" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        "-DLIBRA_SAN=TSAN,ASAN"
    assert_failure
    assert_output --partial "TSAN can't be combined"
}

@test "SAN: NONE mixed with a sanitizer is rejected" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        "-DLIBRA_SAN=NONE,ASAN"
    assert_failure
    assert_output --partial "LIBRA_SAN"
}

@test "SAN: a name that merely contains a sanitizer name is rejected" {
    # Old substring matching took XASANX as ASAN.
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SAN=XASANX
    assert_failure
    assert_output --partial "'XASANX' is not valid"
}

@test "SAN: GNU MSAN warns that GCC uses LeakSanitizer instead" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SAN=MSAN
    assert_success
    assert_output --partial "GCC has no MemorySanitizer"
}

# ==============================================================================
# Shared libraries don't export sanitizer link options (Pass 6)
# ==============================================================================
# sample_header_only turned into a SHARED library with one compiled source.
_shared_sample() {
    local src
    src=$(libra_copy_sample sample_header_only)
    mkdir -p "$src/src"
    printf '#include "sample_header_only/add.hpp"\nint sample_header_only_shared() { return sample_header_only::add(1, 1); }\n' \
        > "$src/src/shared.cpp"
    cat > "$src/cmake/project-local.cmake" <<'CMAKE'
libra_add_library(NAME ${PROJECT_NAME} SHARED ${PROJECT_SOURCE_DIR}/src/shared.cpp)
libra_configure_exports(TARGET ${PROJECT_NAME} COMPATIBILITY SameMajorVersion)
libra_install_headers(${PROJECT_SOURCE_DIR}/include/)
libra_install_target(${PROJECT_NAME})
CMAKE
    libra_strip_packaging_for_conan "$src"
    echo "$src"
}

@test "SAN: an installed ASAN shared library doesn't export -fsanitize" {
    # Installs with LIBRA's packaging, which Conan builds don't use.
    skip_if_conan_driver
    COMPILER_TYPE=gnu
    src=$(_shared_sample)
    local prefix="$BATS_TEST_TMPDIR/install"
    run libra_try_configure "$src" cxx -DLIBRA_SAN=ASAN -DCMAKE_INSTALL_PREFIX="$prefix"
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run cmake --build "$test_dir"
    assert_success
    run cmake --install "$test_dir"
    assert_success

    # The library itself was linked with ASAN...
    run get_link_flags "$test_dir" cxx
    assert_output --partial "-fsanitize=address"
    # ...but the exported target doesn't pass it on.
    run bash -c "cat '$prefix'/lib*/cmake/*/*.cmake"
    assert_success
    refute_output --partial "-fsanitize"
}

@test "SAN: tests of an ASAN shared library still link and run with ASAN" {
    COMPILER_TYPE=gnu
    src=$(_shared_sample)
    run libra_try_configure "$src" cxx -DLIBRA_SAN=ASAN -DLIBRA_TESTS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run build_target "$test_dir" all-tests
    assert_success
    run run_ctest "$test_dir"
    assert_success
}

@test "SAN: Clang tests of an ASAN shared library link and run" {
    # Clang leaves the ASAN runtime out of shared libraries, so the test
    # executable must get the sanitizer link options itself.
    skip_if_compiler_missing clang cxx
    skip_if_clang_sanitizer_runtime_broken
    COMPILER_TYPE=clang
    src=$(_shared_sample)
    run libra_try_configure "$src" cxx -DLIBRA_SAN=ASAN -DLIBRA_TESTS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run build_target "$test_dir" all-tests
    assert_success
    run run_ctest "$test_dir"
    assert_success
}
