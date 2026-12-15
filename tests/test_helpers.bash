#!/usr/bin/env bash
#
# LIBRA Test Common Library for BATS
# Provides shared infrastructure for all LIBRA BATS tests
#
# Usage: load test_helpers
#

################################################################################
# Stable path anchor
#
# LIBRA_TESTS_DIR always points to the tests/ directory regardless of where
# the currently-running .bats file lives (top-level tests/ or suites/).
# It is derived from the location of this file itself (BASH_SOURCE[0]).
################################################################################
LIBRA_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LIBRA_TESTS_DIR

# LIBRA repository root: one level above tests/
LIBRA_SOURCE_ROOT_DEFAULT="$(cd "${LIBRA_TESTS_DIR}/.." && pwd)"

export CLI_CMAKE_DEFINES="-DLIBRA_TESTS_DIR=$LIBRA_TESTS_DIR -DLIBRA_SOURCE_ROOT=$LIBRA_SOURCE_ROOT_DEFAULT"

################################################################################
# Assertion libraries
#
# bats-support, bats-assert and bats-file are vendored as git submodules under
# tests/lib/. Test files get assert_success, assert_output, assert_equal,
# assert_file_exists, etc. by loading this file.
################################################################################
if [[ ! -f "${LIBRA_TESTS_DIR}/lib/bats-assert/load.bash" ]]; then
    printf '%s\n' \
        "ERROR: bats helper libraries not found under ${LIBRA_TESTS_DIR}/lib" \
        "Run: git submodule update --init --recursive" >&2
    return 1
fi

# Order matters: bats-assert and bats-file both depend on bats-support.
load "${LIBRA_TESTS_DIR}/lib/bats-support/load"
load "${LIBRA_TESTS_DIR}/lib/bats-assert/load"
load "${LIBRA_TESTS_DIR}/lib/bats-file/load"

# Fail the current test with a titled key/value report in the same format
# bats-assert uses, e.g.
#
#   -- compile flag missing --
#   flag          : -fno-rtti
#   lang          : cxx
#   compile flags : -g -O0
#   --
#
# Usage: libra_fail TITLE KEY VALUE [KEY VALUE ...]
# Returns: 1 (always)
libra_fail() {
    local title="$1"
    shift
    batslib_print_kv_single_or_multi \
        "$(batslib_get_max_single_line_key_width "$@")" "$@" \
        | batslib_decorate "$title" \
        | fail
}

# Print a failed `run` to stderr without failing the caller. For runner
# functions whose stdout is captured with $(...) by the test, where the
# caller decides what the failure means.
# Usage: libra_print_run_failure WHAT
libra_print_run_failure() {
    batslib_print_kv_single_or_multi 6 status "$status" output "$output" \
        | batslib_decorate "$1 failed" >&2
}

################################################################################
# Compiler Configuration
################################################################################

# Map compiler types to actual compiler executables
declare -gA C_COMPILER_EXEC=(
    ["gnu"]="gcc"
    ["clang"]="clang"
    ["intel"]="icx"
)

declare -gA CXX_COMPILER_EXEC=(
    ["gnu"]="g++"
    ["clang"]="clang++"
    ["intel"]="icpx"
)

# Compiler family names (for display)
declare -gA COMPILER_NAMES=(
    ["gnu"]="GCC/G++"
    ["clang"]="Clang/Clang++"
    ["intel"]="Intel oneAPI"
)

################################################################################
# Environment Setup
################################################################################

# Setup function called before each test
# Creates isolated test directory and sets up environment
setup_libra_test() {
    # Set default compiler and language if not already set
    export COMPILER_TYPE="${COMPILER_TYPE:-gnu}"
    export LANGUAGE="${LANGUAGE:-both}"
    export LOGLEVEL="${LOGLEVEL:-STATUS}"

    # Consumption mode: one of in_situ | add_subdirectory | installed_package | cpm | conan
    export LIBRA_CONSUME_MODE="${LIBRA_CONSUME_MODE:-in_situ}"

    # Allow callers to override the repo root; default to auto-detected value
    export LIBRA_SOURCE_ROOT="${LIBRA_SOURCE_ROOT:-$LIBRA_SOURCE_ROOT_DEFAULT}"

    # Create unique test directory in BATS temp space
    export TEST_BUILD_DIR="$BATS_TEST_TMPDIR/build"
    mkdir -p "$TEST_BUILD_DIR"

    # Run mode-specific one-time setup
    case "$LIBRA_CONSUME_MODE" in
        in_situ)           ;;  # nothing extra needed
        add_subdirectory)  ;;  # nothing extra needed - source root already set
        installed_package) _libra_setup_installed_package ;;
        cpm)               _libra_setup_cpm ;;
        conan)             _libra_setup_conan ;;
        *)
            echo "ERROR: Unknown LIBRA_CONSUME_MODE: $LIBRA_CONSUME_MODE" >&2
            return 1
            ;;
    esac
}

################################################################################
# Consumption Mode: One-time setup helpers
#
# Each function is called from setup_libra_test() for the matching mode.
# They use BATS_RUN_TMPDIR (shared across all tests in a single `bats` run)
# so expensive operations (cmake install, conan create) happen at most once.
################################################################################

# installed_package mode: build and install LIBRA into a shared prefix once.
# Sets LIBRA_INSTALL_PREFIX.
_libra_setup_installed_package() {
    export LIBRA_INSTALL_PREFIX="${BATS_RUN_TMPDIR}/libra_install"
    local stamp="${LIBRA_INSTALL_PREFIX}/.installed"
    local build_dir="${BATS_RUN_TMPDIR}/libra_install_build"
    local lockfile="${BATS_RUN_TMPDIR}/libra_install.lock"

    # Use a file lock to prevent parallel workers from racing
    (
        flock -x 200

        # Re-check stamp inside the lock in case another worker just finished
        [[ -f "$stamp" ]] && exit 0

        mkdir -p "$build_dir"
        cmake -S "$LIBRA_SOURCE_ROOT" \
              -B "$build_dir" \
              -DCMAKE_INSTALL_PREFIX="$LIBRA_INSTALL_PREFIX" \
              --log-level=ERROR \
            || { echo "ERROR: cmake configure failed for installed_package setup" >&2; exit 1; }

        cmake --install "$build_dir" \
            || { echo "ERROR: cmake install failed for installed_package setup" >&2; exit 1; }

        # An install that installed nothing "succeeds"; say so plainly rather
        # than failing on the stamp.
        if [[ -z "$(find "$LIBRA_INSTALL_PREFIX" -name 'libra-config.cmake' 2>/dev/null)" ]]; then
            echo "ERROR: installing LIBRA to $LIBRA_INSTALL_PREFIX produced no libra-config.cmake" >&2
            exit 1
        fi

        touch "$stamp"
    ) 200>"$lockfile"

    # Propagate subshell failure
    return $?
}

# cpm mode: resolve the path to the vendored CPM.cmake.
# Sets LIBRA_CPM_CMAKE.
_libra_setup_cpm() {
    export LIBRA_CPM_CMAKE="${LIBRA_TESTS_DIR}/consume/cpm/CPM.cmake"
    if [[ ! -f "$LIBRA_CPM_CMAKE" ]]; then
        echo "ERROR: CPM.cmake not found at $LIBRA_CPM_CMAKE" >&2
        return 1
    fi
}

# conan mode: run `conan create` once to populate the local cache.
# Sets LIBRA_CONAN_VERSION.
_libra_setup_conan() {
    skip_if_conan_missing

    # Read version from the file written by run_suite_conan.sh.
    # Fall back to environment variable for cases where the suite runner
    # set it directly (e.g. single-file invocation without -j).
    local version_file="${TMPDIR:-/tmp}/libra_conan_version"
    if [[ -z "${LIBRA_CONAN_VERSION:-}" ]]; then
        if [[ -f "$version_file" ]]; then
            LIBRA_CONAN_VERSION="$(cat "$version_file")"
            export LIBRA_CONAN_VERSION
        else
            echo "ERROR: LIBRA_CONAN_VERSION not set and $version_file not found" \
                 "- was run_suite_conan.sh used?" >&2
            return 1
        fi
    fi
}

################################################################################
# Consumption Mode: cmake argument injection
#
# Returns (via echo) the list of -D flags that run_libra_cmake_test() and
# reconfigure_libra_test() must pass to cmake for the active mode.
################################################################################
_consume_mode_cmake_args() {
    # Samples are configured in place, so LIBRA_LINK_COMPDB's default would
    # put compile_commands.json links into tests/sample_*/ (and parallel tests
    # would keep repointing them). LIBRA_LINK_COMPDB.bats turns it back on in
    # copies of the samples.
    echo "-DLIBRA_LINK_COMPDB=OFF"
    case "$LIBRA_CONSUME_MODE" in
        in_situ)
            # Pass source root so libra_consume.cmake can use it even in in_situ
            echo "-DLIBRA_SOURCE_ROOT=${LIBRA_SOURCE_ROOT}"
            ;;
        add_subdirectory)
            echo "-DLIBRA_CONSUME_MODE=add_subdirectory"
            echo "-DLIBRA_SOURCE_ROOT=${LIBRA_SOURCE_ROOT}"
            ;;
        installed_package)
            echo "-DLIBRA_CONSUME_MODE=installed_package"
            echo "-DCMAKE_PREFIX_PATH=${LIBRA_INSTALL_PREFIX}"
            ;;
        cpm)
            echo "-DLIBRA_CONSUME_MODE=cpm"
            echo "-DLIBRA_CPM_CMAKE=${LIBRA_CPM_CMAKE}"
            echo "-DLIBRA_SOURCE_ROOT=${LIBRA_SOURCE_ROOT}"
            ;;
        conan)
            # Signal the mode; the toolchain path is injected separately in
            # run_libra_cmake_test/reconfigure_libra_test where test_dir is
            # in scope, since CMAKE_TOOLCHAIN_FILE must include the per-test
            # build directory path.
            echo "-DLIBRA_CONSUME_MODE=conan"
            echo "-DLIBRA_CONAN_VERSION=${LIBRA_CONAN_VERSION}"
            ;;
        # Unknown modes are caught in setup_libra_test; nothing to do here
    esac
}

################################################################################
# Generator selection
#
# LIBRA_TEST_GENERATOR (optional) selects the CMake generator for the helpers
# that configure+build sample projects. Unset means CMake's default (Unix
# Makefiles on Linux), which is what the flags.make/make -qp based assertions
# expect. LIBRA_NINJA.bats sets it to "Ninja" and sticks to
# generator-agnostic assertions (compile_commands.json, *_target_exists via
# build_target_exists, build_command_for).
################################################################################
_libra_generator_args() {
    if [[ -n "${LIBRA_TEST_GENERATOR:-}" ]]; then
        echo "-G"
        echo "${LIBRA_TEST_GENERATOR}"
    fi
}

################################################################################
# Compiler Utilities
################################################################################

# Get compiler executable for a language
# Usage: get_compiler COMPILER_TYPE LANGUAGE
get_compiler() {
    local compiler_type="$1"
    local lang="$2"

    local lang_upper=$(echo "$lang" | tr '[:lower:]' '[:upper:]')
    local compiler_var="${lang_upper}_COMPILER_EXEC[$compiler_type]"

    echo "${!compiler_var}"
}

# Check if compiler exists
# Usage: compiler_exists COMPILER_TYPE LANGUAGE
compiler_exists() {
    local compiler_type="$1"
    local lang="$2"

    local compiler=$(get_compiler "$compiler_type" "$lang")
    command -v "$compiler" &> /dev/null
}

# Skip test if compiler is missing
# Usage: skip_if_compiler_missing COMPILER_TYPE LANGUAGE
skip_if_compiler_missing() {
    local compiler_type="${1:-$COMPILER_TYPE}"
    local lang="${2:-cxx}"

    if ! compiler_exists "$compiler_type" "$lang"; then
        local compiler=$(get_compiler "$compiler_type" "$lang")
        skip "Compiler not found: $compiler"
    fi
}

# Skip test if clang version too old (inclusive)
# Usage: skip_if_clang_older_than VERSION
skip_if_clang_older_than() {
    local version="$1"
    CLANG_VERSION=$(${CXX_COMPILER_EXEC["clang"]} -dumpversion | cut -d. -f1)
    if [ "$CLANG_VERSION" -le "$version" ]; then
        skip "clang version $CLANG_VERSION <= $version"
    fi
}
# Skip test if g++ version too old (inclusive)
# Usage: skip_if_gcc_older_than VERSION
skip_if_gcc_older_than() {
    local version="$1"
    GCC_VERSION=$(${CXX_COMPILER_EXEC["gnu"]} -dumpversion | cut -d. -f1)
    if [ "$GCC_VERSION" -le "$version" ]; then
        skip "g++ version $GCC_VERSION <= $version"
    fi
}

# Skip a test that runs a Clang-sanitized binary where that can't work: the
# sanitizer runtimes before LLVM 18 crash at startup, intermittently, on kernels
# with more than 28 bits of mmap ASLR entropy (vm.mmap_rnd_bits, 32 on recent
# Ubuntu). Nothing LIBRA does can fix that.
# Usage: skip_if_clang_sanitizer_runtime_broken
skip_if_clang_sanitizer_runtime_broken() {
    local bits
    bits=$(cat /proc/sys/vm/mmap_rnd_bits 2>/dev/null || echo 0)
    local v
    v=$(${CXX_COMPILER_EXEC["clang"]} -dumpversion | cut -d. -f1)
    if [[ "$bits" -gt 28 && "$v" -lt 18 ]]; then
        skip "clang $v sanitizer runtimes crash with vm.mmap_rnd_bits=$bits (fixed in LLVM 18)"
    fi
}

# Skip test if conan is not installed or not on PATH
# Usage: skip_if_conan_missing
skip_if_conan_missing() {
    if ! command -v conan &>/dev/null; then
        skip "conan not found on PATH - install conan to run conan consumption tests"
    fi
}

# Skip test if conan is the LIBRA driver
# Usage: skip_if_conan_driver
skip_if_conan_driver () {
    if [ "$LIBRA_CONSUME_MODE" = "conan" ]; then
        skip "Test not applicable when conan is the driver"
    fi
}

################################################################################
# CMake Test Runner
################################################################################
# Run a CMake test with LIBRA
# Usage: run_libra_cmake_test LANG [CMAKE_OPTIONS...]
# Returns: Path to build directory
run_libra_cmake_test() {
    local lang="$1"
    shift
    local cmake_options=("$@")
    local lang_upper=$(echo "$lang" | tr '[:lower:]' '[:upper:]')
    local compiler=$(get_compiler "$COMPILER_TYPE" "$lang")

    # Create unique test directory for this invocation
    local test_dir="$TEST_BUILD_DIR/${lang}_${RANDOM}"
    mkdir -p "$test_dir"

    # Build cmake arguments
    local cmake_args=(
        "$LIBRA_TESTS_DIR/sample_build_info"
        -DCMAKE_INSTALL_PREFIX="$test_dir/install"
        -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Debug}"
        -DLIBRA_TEST_LANGUAGE="$lang_upper"
        --log-level="$LOGLEVEL"
    )

    # Add compiler argument
    if [ "$lang" = "c" ]; then
        cmake_args+=(-DCMAKE_C_COMPILER="$compiler")
    else
        cmake_args+=(-DCMAKE_CXX_COMPILER="$compiler")
    fi

    # Inject consumption-mode wiring (-D flags for the active LIBRA_CONSUME_MODE)
    local _mode_args
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)

    # For conan mode: run `conan install` to generate conan_toolchain.cmake
    # in the build dir before cmake runs.
    # We use --requires rather than pointing at the source tree -- the latter
    # treats LIBRA's conanfile.py as a consumer recipe and tries to install
    # *its* dependencies (including tool_requires like cmake) rather than
    # installing libra itself.
    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"

        # Write a throwaway consumer conanfile into the per-test dir so conan
        # has no reason to touch the source tree. CMakeUserPresets.json will
        # be written here alongside it, isolated per test.
        cat > "$test_dir/conanfile.txt" << EOF
[requires]
libra/${LIBRA_CONAN_VERSION}

[generators]
CMakeToolchain
EOF

        conan install "$test_dir/conanfile.txt" \
              --output-folder="$test_dir/conan" \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
        cmake_args+=("-DCMAKE_RUNTIME_OUTPUT_DIRECTORY=$test_dir/bin")
    fi

    # Optional generator override (see LIBRA_TEST_GENERATOR above)
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_libra_generator_args)

    # Add user-provided cmake options
    cmake_args+=("${cmake_options[@]}")

    # Run cmake
    cd "$test_dir"

    run cmake "${cmake_args[@]}"
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "cmake"
        return 1
    fi
    # Echo unconditionally on success to make debugging odd things in
    # CI quicker.
    [ -n "$GITHUB_ACTIONS" ] && echo "$output" >&3

    run cmake --build .
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "build"
        return 1
    fi
    # Echo unconditionally on success to make debugging odd things in
    # CI quicker.
    [ -n "$GITHUB_ACTIONS" ] && echo "$output" >&3

    # Return to original directory and output test dir path
    cd - > /dev/null
    echo "$test_dir"
}


# Reconfigure an existing build dir without --fresh
# Usage: reconfigure_libra_test TEST_DIR LANG [CMAKE_OPTIONS...]
# Returns: 0 on success, 1 on failure
reconfigure_libra_test() {
    local test_dir="$1"
    local lang="$2"
    shift 2
    local cmake_options=("$@")
    local lang_upper=$(echo "$lang" | tr '[:lower:]' '[:upper:]')
    local compiler=$(get_compiler "$COMPILER_TYPE" "$lang")

    local cmake_args=(
        "$LIBRA_TESTS_DIR/sample_build_info"
        -DLIBRA_TEST_LANGUAGE="$lang_upper"
        --log-level="$LOGLEVEL"
    )

    if [ "$lang" = "c" ]; then
        cmake_args+=(-DCMAKE_C_COMPILER="$compiler")
    else
        cmake_args+=(-DCMAKE_CXX_COMPILER="$compiler")
    fi

    # Inject consumption-mode wiring so reconfiguration stays consistent
    local _mode_args
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)

    # conan install is idempotent; re-run to refresh the toolchain if needed
    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        conan install \
              --requires="libra/${LIBRA_CONAN_VERSION}" \
              --output-folder="$test_dir/conan" \
              --generator=CMakeToolchain \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing \
            &>/dev/null
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
    fi

    cmake_args+=("${cmake_options[@]}")

    cd "$test_dir"
    cmake "${cmake_args[@]}" &> /dev/null
}

################################################################################
# CMake Test Runner: Root + Dependency
#
################################################################################
# CMake Test Runner: generic named sample
#
# Like run_libra_cmake_test but configures a named sample directory instead of
# sample_build_info.  Used for samples that are always C++ and do not require
# the LIBRA_TEST_LANGUAGE variable (e.g. sample_consumer, sample_export,
# sample_keywords).
#
# Usage: run_libra_cmake_sample_test SAMPLE_DIR [CMAKE_OPTIONS...]
# Returns: Path to build directory
################################################################################
run_libra_cmake_sample_test() {
    local sample_dir="$1"
    shift
    local cmake_options=("$@")

    local compiler
    compiler=$(get_compiler "${COMPILER_TYPE:-gnu}" "cxx")

    local test_dir
    test_dir="$(mktemp -d "$TEST_BUILD_DIR/sample_XXXXXX")"

    local cmake_args=(
        "$LIBRA_TESTS_DIR/${sample_dir}"
        -DCMAKE_INSTALL_PREFIX="$test_dir/install"
        -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Debug}"
        -DCMAKE_CXX_COMPILER="$compiler"
        --log-level="$LOGLEVEL"
    )

    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_libra_generator_args)

    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        cat > "$test_dir/conanfile.txt" << EOF
[requires]
libra/${LIBRA_CONAN_VERSION}

[generators]
CMakeToolchain
EOF
        conan install "$test_dir/conanfile.txt" \
              --output-folder="$test_dir/conan" \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
    fi

    cmake_args+=("${cmake_options[@]}")

    pushd "$test_dir" > /dev/null

    run cmake "${cmake_args[@]}"
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "cmake"
        popd > /dev/null
        return 1
    fi
    [ -n "$GITHUB_ACTIONS" ] && echo "$output" >&3

    popd > /dev/null
    echo "$test_dir"
}

# Like run_libra_cmake_test but configures sample_dep_isolation/root instead
# of sample_build_info.  The root project pulls in sample_dep_isolation/dep
# via add_subdirectory, giving a two-level LIBRA project tree.
#
# Usage: run_libra_cmake_dep_test LANG [CMAKE_OPTIONS...]
# Returns: Path to build directory (the root build dir)
################################################################################
run_libra_cmake_dep_test() {
    local lang="$1"
    shift
    local cmake_options=("$@")
    local lang_upper=$(echo "$lang" | tr '[:lower:]' '[:upper:]')
    local compiler=$(get_compiler "$COMPILER_TYPE" "$lang")

    local test_dir
    test_dir="$(mktemp -d "$TEST_BUILD_DIR/${lang}_XXXXXX")"

    local cmake_args=(
        "$LIBRA_TESTS_DIR/sample_dep_isolation/root"
        -DCMAKE_INSTALL_PREFIX="$test_dir/install"
        -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Debug}"
        -DLIBRA_TEST_LANGUAGE="$lang_upper"
        --log-level="$LOGLEVEL"
    )

    if [ "$lang" = "c" ]; then
        cmake_args+=(-DCMAKE_C_COMPILER="$compiler")
    else
        cmake_args+=(-DCMAKE_CXX_COMPILER="$compiler")
    fi

    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)

    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        cat > "$test_dir/conanfile.txt" << EOF
[requires]
libra/${LIBRA_CONAN_VERSION}

[generators]
CMakeToolchain
EOF
        conan install "$test_dir/conanfile.txt" \
              --output-folder="$test_dir/conan" \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
        cmake_args+=("-DCMAKE_RUNTIME_OUTPUT_DIRECTORY=$test_dir/bin")
    fi

    cmake_args+=("${cmake_options[@]}")

    pushd "$test_dir" > /dev/null

    run cmake "${cmake_args[@]}"
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "cmake"
        popd > /dev/null
        return 1
    fi
    # Echo unconditionally on success to make debugging odd things in
    # CI quicker.
    [ -n "$GITHUB_ACTIONS" ] && echo "$output" >&3

    run make
    popd > /dev/null
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "make"
        return 1
    fi
    # Echo unconditionally on success to make debugging odd things in
    # CI quicker.
    [ -n "$GITHUB_ACTIONS" ] && echo "$output" >&3
    echo "$test_dir"
}

################################################################################
# File Verification Utilities
################################################################################

# Get build info file path
# Usage: get_build_info_file TEST_DIR LANG
get_build_info_file() {
    local test_dir="$1"
    local lang="$2"

    if [ "$lang" = "c" ]; then
        echo "$test_dir/build_info.c"
    else
        echo "$test_dir/build_info.cpp"
    fi
}

# Get C/C++ standard from build info
# Usage: get_standard TEST_DIR LANG
get_standard() {
    local test_dir="$1"
    local lang="$2"

    # Debug: Show what we received
    if [ -n "$BATS_DEBUG" ]; then
        echo "DEBUG get_standard: test_dir='$test_dir'" >&3
        echo "DEBUG get_standard: lang='$lang'" >&3
    fi

    local build_info=$(get_build_info_file "$test_dir" "$lang")

    if [ "$lang" = "c" ]; then
        grep 'C_STANDARD = ' "$build_info" | sed 's/.*C_STANDARD = "\(.*\)";/\1/'
    else
        grep 'CXX_STANDARD = ' "$build_info" | sed 's/.*CXX_STANDARD = "\(.*\)";/\1/'
    fi
}

# The project's main target in a configured build dir (CMAKE_PROJECT_NAME:
# sample_build_info, sample_dep_isolation's root, ...).
_flags_target() {
    grep '^CMAKE_PROJECT_NAME:' "$1/CMakeCache.txt" | cut -d= -f2
}

# Get the compile flags (options and -D definitions) the build actually uses
# for the main target's LANG sources, from the generated build system. These
# used to be read from the build_info file written by
# libra_configure_source_file(), but that only records flags that change the
# generated code (no -W... diagnostics), so it can't show what LIBRA passes.
# Usage: get_compile_flags TEST_DIR LANG
get_compile_flags() {
    local test_dir="$1" lang="$2" target
    target=$(_flags_target "$test_dir")
    local L=C; [[ "$lang" == "cxx" ]] && L=CXX
    if [[ -f "$test_dir/build.ninja" ]]; then
        # FLAGS/DEFINES lines follow the first object's build statement for
        # a LANG compile rule.
        awk -v t="CMakeFiles/${target}.dir/" -v r="^${L}_COMPILER__" '
            $1 == "build" && index($2, t) == 1 && $3 ~ r { inb = 1; next }
            inb && /^  (FLAGS|DEFINES) = / { sub(/^  [A-Z]+ = /, ""); printf "%s ", $0; next }
            inb && !/^  / { exit }
        ' "$test_dir/build.ninja"
        echo
    else
        local f="$test_dir/CMakeFiles/${target}.dir/flags.make"
        [[ -f "$f" ]] || return 0
        sed -n "s/^${L}_FLAGS = //p; s/^${L}_DEFINES = //p" "$f" | tr '\n' ' '
        echo
    fi
}

# Get the main target's link command line (with its flags).
# Usage: get_link_flags TEST_DIR LANG
get_link_flags() {
    local test_dir="$1" target
    target=$(_flags_target "$test_dir")
    if [[ -f "$test_dir/build.ninja" ]]; then
        awk -v t="$target" '
            $1 == "build" && $2 ~ ("(^|/)(lib)?" t "(\\.[a-z.0-9]+)?:$") && $3 ~ /LINKER/ { inb = 1; next }
            inb && /^  LINK_FLAGS = / { sub(/^  LINK_FLAGS = /, ""); print; exit }
            inb && !/^  / { inb = 0 }
        ' "$test_dir/build.ninja"
    else
        local f="$test_dir/CMakeFiles/${target}.dir/link.txt"
        [[ -f "$f" ]] && cat "$f"
    fi
}
# Check if a flag is present in compile flags
# Usage: has_compile_flag TEST_DIR LANG FLAG
has_compile_flag() {
    local test_dir="$1"
    local lang="$2"
    local flag="$3"

    local flags=$(get_compile_flags "$test_dir" "$lang")
    echo "$flags" | grep -q -- "$flag"
}

# Check if a flag is present in link flags
# Usage: has_link_flag TEST_DIR LANG FLAG
has_link_flag() {
    local test_dir="$1"
    local lang="$2"
    local flag="$3"

    local flags=$(get_link_flags "$test_dir" "$lang")
    echo "$flags" | grep -q -- "$flag"
}


# Check if a flag is present in compile_commands.json
# Usage: has_compile_command_flag TEST_DIR FLAG
has_compile_command_flag() {
    local test_dir="$1"
    local flag="$2"

    if [ ! -f "$test_dir/compile_commands.json" ]; then
        echo "ERROR: compile_commands.json not found in $test_dir" >&2
        return 1
    fi

    grep -q -- "$flag" "$test_dir/compile_commands.json"
}

# Assert that a flag appears in compile_commands.json
# Usage: assert_compile_command_flag_present TEST_DIR FLAG
assert_compile_command_flag_present() {
    has_compile_command_flag "$1" "$2" && return 0
    libra_fail "flag missing from compile_commands.json" \
        flag "$2" file "$1/compile_commands.json"
}

# Assert that a flag does NOT appear in compile_commands.json
# Usage: assert_compile_command_flag_absent TEST_DIR FLAG
assert_compile_command_flag_absent() {
    has_compile_command_flag "$1" "$2" || return 0
    libra_fail "unexpected flag in compile_commands.json" \
        flag "$2" \
        file "$1/compile_commands.json" \
        'first match' "$(grep -m1 -- "$2" "$1/compile_commands.json")"
}

# Check if a define is present in build info
# Usage: has_define TEST_DIR LANG DEFINE
has_define() {
    local test_dir="$1"
    local lang="$2"
    local define="$3"

    local build_info=$(get_build_info_file "$test_dir" "$lang")
    grep -q "$define" "$build_info"
}

# Return 0 if any LTO/IPO flag (-flto or -ipo) is present in flags.make for
# the sample_build_info target in the given build directory.
# Usage: has_lto_flag TEST_DIR
has_lto_flag() {
    local test_dir="$1"
    local flags_file="$test_dir/CMakeFiles/sample_build_info.dir/flags.make"

    if [ ! -f "$flags_file" ]; then
        return 1
    fi

    grep -qE -- '-flto|-ipo' "$flags_file"
}


################################################################################
# Makefile Target Utilities
################################################################################

# Check if a Makefile target exists
# Usage: makefile_target_exists TEST_DIR TARGET
makefile_target_exists() {
    local test_dir="$1"
    local target="$2"

    if [ ! -f "$test_dir/Makefile" ]; then
        return 1
    fi

    cd "$test_dir"
    make -qp 2>/dev/null | grep -q "^${target}:"
    local result=$?
    cd - > /dev/null
    return $result
}

################################################################################
# BATS Assertion Helpers
################################################################################

# Flag and define arguments are grep basic regexes, matched as substrings of
# the recorded flags. Most flags are effectively literal; patterns such as
# "-Rpass=.*" rely on the regex matching.

# Assert that a compile flag is present
# Usage: assert_compile_flag_present TEST_DIR LANG FLAG
assert_compile_flag_present() {
    local test_dir="$1" lang="$2" flag="$3"

    has_compile_flag "$test_dir" "$lang" "$flag" && return 0
    libra_fail "compile flag missing" \
        flag "$flag" \
        lang "$lang" \
        'compile flags' "$(get_compile_flags "$test_dir" "$lang")"
}

# Assert that a compile flag is absent
# Usage: assert_compile_flag_absent TEST_DIR LANG FLAG
assert_compile_flag_absent() {
    local test_dir="$1" lang="$2" flag="$3"

    has_compile_flag "$test_dir" "$lang" "$flag" || return 0
    libra_fail "unexpected compile flag" \
        flag "$flag" \
        lang "$lang" \
        'compile flags' "$(get_compile_flags "$test_dir" "$lang")"
}

# Assert that a link flag is present
# Usage: assert_link_flag_present TEST_DIR LANG FLAG
assert_link_flag_present() {
    local test_dir="$1" lang="$2" flag="$3"

    has_link_flag "$test_dir" "$lang" "$flag" && return 0
    libra_fail "link flag missing" \
        flag "$flag" \
        lang "$lang" \
        'link flags' "$(get_link_flags "$test_dir" "$lang")"
}

# Assert that a link flag is absent
# Usage: assert_link_flag_absent TEST_DIR LANG FLAG
assert_link_flag_absent() {
    local test_dir="$1" lang="$2" flag="$3"

    has_link_flag "$test_dir" "$lang" "$flag" || return 0
    libra_fail "unexpected link flag" \
        flag "$flag" \
        lang "$lang" \
        'link flags' "$(get_link_flags "$test_dir" "$lang")"
}

# Assert that a flag is present in both the compile and the link flags
# (sanitizers, coverage, PGO instrumentation).
# Usage: assert_compile_and_link_flag_present TEST_DIR LANG FLAG
assert_compile_and_link_flag_present() {
    assert_compile_flag_present "$@"
    assert_link_flag_present "$@"
}

# Assert that a define is present
# Usage: assert_define_present TEST_DIR LANG DEFINE
assert_define_present() {
    local test_dir="$1" lang="$2" define="$3"

    has_define "$test_dir" "$lang" "$define" && return 0
    libra_fail "define missing" \
        define "$define" \
        lang "$lang" \
        'build info' "$(get_build_info_file "$test_dir" "$lang")"
}

# Assert that a define is absent
# Usage: assert_define_absent TEST_DIR LANG DEFINE
assert_define_absent() {
    local test_dir="$1" lang="$2" define="$3"
    local build_info
    build_info=$(get_build_info_file "$test_dir" "$lang")

    has_define "$test_dir" "$lang" "$define" || return 0
    libra_fail "unexpected define" \
        define "$define" \
        lang "$lang" \
        'build info' "$build_info" \
        'matching lines' "$(grep -- "$define" "$build_info")"
}

# Assert that LTO/IPO is enabled for the sample_build_info target
# Usage: assert_lto_flag_present TEST_DIR
assert_lto_flag_present() {
    has_lto_flag "$1" && return 0
    libra_fail "no LTO/IPO flag (-flto or -ipo)" \
        'flags.make' "$1/CMakeFiles/sample_build_info.dir/flags.make"
}

# Assert that LTO/IPO is NOT enabled for the sample_build_info target
# Usage: assert_lto_flag_absent TEST_DIR
assert_lto_flag_absent() {
    local flags_file="$1/CMakeFiles/sample_build_info.dir/flags.make"

    has_lto_flag "$1" || return 0
    libra_fail "unexpected LTO/IPO flag" \
        'flags.make' "$flags_file" \
        'matching lines' "$(grep -E -- '-flto|-ipo' "$flags_file")"
}

# Assert that a build target exists (Makefiles or Ninja; see
# build_target_exists).
# Usage: assert_target_exists TEST_DIR TARGET
assert_target_exists() {
    build_target_exists "$1" "$2" && return 0
    libra_fail "build target missing" target "$2" 'build dir' "$1"
}

# Assert that a build target does not exist (Makefiles or Ninja).
# Usage: assert_target_absent TEST_DIR TARGET
assert_target_absent() {
    build_target_exists "$1" "$2" || return 0
    libra_fail "unexpected build target" target "$2" 'build dir' "$1"
}

# Assert standard equals expected value
# Usage: assert_standard_equals TEST_DIR LANG EXPECTED
assert_standard_equals() {
    local actual
    actual=$(get_standard "$1" "$2")

    [[ "$actual" == "$3" ]] && return 0
    libra_fail "language standard differs" \
        lang "$2" expected "$3" actual "$actual"
}

################################################################################
# CMake Test Runner: sample_testing
#
# Like run_libra_cmake_test but configures sample_testing instead of
# sample_build_info.  sample_testing is a project that contains real test stub
# sources under its tests/ subdirectory, allowing LIBRA_TESTS.bats to verify
# that testing.cmake actually discovers, registers, and labels tests rather
# than just checking cache values.
#
# The project is always C++; LIBRA_TEST_LANGUAGE is not injected.
#
# Usage: run_libra_testing_cmake_test [CMAKE_OPTIONS...]
# Returns: Path to build directory
################################################################################
run_libra_testing_cmake_test() {
    local cmake_options=("$@")
    local compiler
    compiler=$(get_compiler "${COMPILER_TYPE:-gnu}" "cxx")

    local test_dir="$TEST_BUILD_DIR/testing_${RANDOM}"
    mkdir -p "$test_dir"

    local cmake_args=(
        "$LIBRA_TESTS_DIR/sample_testing"
        -DCMAKE_INSTALL_PREFIX="$test_dir/install"
        -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Debug}"
        -DCMAKE_CXX_COMPILER="$compiler"
        --log-level="$LOGLEVEL"
    )

    local _mode_args
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)

    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        cat > "$test_dir/conanfile.txt" << EOF
[requires]
libra/${LIBRA_CONAN_VERSION}

[generators]
CMakeToolchain
EOF
        conan install "$test_dir/conanfile.txt" \
              --output-folder="$test_dir/conan" \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
        cmake_args+=("-DCMAKE_RUNTIME_OUTPUT_DIRECTORY=$test_dir/bin")
    fi

    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_libra_generator_args)

    cmake_args+=("${cmake_options[@]}")

    cd "$test_dir"

    run cmake "${cmake_args[@]}"
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "cmake"
        cd - > /dev/null
        return 1
    fi

    run cmake --build .
    if [ "$status" -ne 0 ]; then
        libra_print_run_failure "build"
        cd - > /dev/null
        return 1
    fi

    cd - > /dev/null
    echo "$test_dir"
}

################################################################################
# Reconfigure helper for sample_testing builds
#
# Like reconfigure_libra_test but points at sample_testing instead of
# sample_build_info.  Must be used when the build directory was originally
# configured by run_libra_testing_cmake_test, because cmake enforces that the
# source directory passed on reconfiguration matches the one in the cache.
#
# Usage: reconfigure_libra_testing_test TEST_DIR [CMAKE_OPTIONS...]
# Returns: 0 on success, 1 on failure
################################################################################
reconfigure_libra_testing_test() {
    local test_dir="$1"
    shift
    local cmake_options=("$@")
    local compiler
    compiler=$(get_compiler "${COMPILER_TYPE:-gnu}" "cxx")

    local cmake_args=(
        "$LIBRA_TESTS_DIR/sample_testing"
        --log-level="$LOGLEVEL"
        -DCMAKE_CXX_COMPILER="$compiler"
    )

    local _mode_args
    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args)

    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        conan install \
              --requires="libra/${LIBRA_CONAN_VERSION}" \
              --output-folder="$test_dir/conan" \
              --generator=CMakeToolchain \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing \
            &>/dev/null
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
    fi

    cmake_args+=("${cmake_options[@]}")

    cd "$test_dir"
    cmake "${cmake_args[@]}" &> /dev/null
    local rc=$?
    cd - > /dev/null
    return $rc
}

################################################################################
# CTest Registration Utilities
#
# Parse CTestTestfile.cmake (written by cmake during configuration) to verify
# which tests were registered with CTest and what labels they received.
#
# CTestTestfile.cmake format (relevant lines):
#   add_test(TEST_NAME "/path/to/binary")
#   set_tests_properties(TEST_NAME PROPERTIES ... LABELS "label" ...)
################################################################################

# Check whether a test name appears in CTestTestfile.cmake.
# The file uses the form: add_test(TEST_NAME ...)
# Usage: ctest_test_registered TEST_DIR TEST_NAME
# Returns: 0 if registered, 1 if absent
ctest_test_registered() {
    local test_dir="$1"
    local test_name="$2"
    local ctestfile="$test_dir/CTestTestfile.cmake"

    if [ ! -f "$ctestfile" ]; then
        return 1
    fi

    # The trailing space anchors the exact name, so "foo" does not match
    # "foo_bar".
    grep -qF "add_test(${test_name} " "$ctestfile"
}

# Check that a test has a given CTest LABELS value.
# Usage: ctest_test_has_label TEST_DIR TEST_NAME LABEL
# Returns: 0 if the label is present, 1 otherwise
ctest_test_has_label() {
    local test_dir="$1"
    local test_name="$2"
    local label="$3"
    local ctestfile="$test_dir/CTestTestfile.cmake"

    if [ ! -f "$ctestfile" ]; then
        return 1
    fi

    # set_tests_properties lines contain both the test name and LABELS "label"
    grep -F "set_tests_properties(${test_name} " "$ctestfile" \
        | grep -qF "${label}"
}

# Names of all tests registered in CTestTestfile.cmake, one per line.
# Usage: ctest_registered_tests TEST_DIR
ctest_registered_tests() {
    sed -n 's/^add_test(\([^ ]*\) .*/\1/p' "$1/CTestTestfile.cmake" 2>/dev/null
}

# Assert that a test is registered with CTest.
# Usage: assert_ctest_test_registered TEST_DIR TEST_NAME
assert_ctest_test_registered() {
    ctest_test_registered "$1" "$2" && return 0
    libra_fail "test not registered with CTest" \
        test "$2" \
        registered "$(ctest_registered_tests "$1")"
}

# Assert that a test is NOT registered with CTest.
# Usage: assert_ctest_test_absent TEST_DIR TEST_NAME
assert_ctest_test_absent() {
    ctest_test_registered "$1" "$2" || return 0
    libra_fail "test unexpectedly registered with CTest" \
        test "$2" file "$1/CTestTestfile.cmake"
}

# Assert that a test has a given CTest label.
# Usage: assert_ctest_test_label TEST_DIR TEST_NAME LABEL
assert_ctest_test_label() {
    ctest_test_has_label "$1" "$2" "$3" && return 0
    libra_fail "CTest label missing" \
        test "$2" \
        label "$3" \
        properties "$(grep -F "set_tests_properties($2 " \
                      "$1/CTestTestfile.cmake" 2>/dev/null)"
}

################################################################################
# CMake Cache Utilities
################################################################################

# Get value from CMakeCache.txt
# Usage: get_cache_value TEST_DIR VARIABLE_NAME
get_cache_value() {
    local test_dir="$1"
    local var_name="$2"

    if [ ! -f "$test_dir/CMakeCache.txt" ]; then
        echo "ERROR: CMakeCache.txt not found in $test_dir" >&2
        return 1
    fi

    # Extract value from CMakeCache.txt
    # Format: VARIABLE_NAME:TYPE=value
    grep "^${var_name}:" "$test_dir/CMakeCache.txt" | cut -d'=' -f2
}

# Assert that a cache variable equals an expected value
# Usage: assert_cache_value TEST_DIR VARIABLE_NAME EXPECTED
assert_cache_value() {
    local actual
    actual=$(get_cache_value "$1" "$2")

    [[ "$actual" == "$3" ]] && return 0
    libra_fail "CMake cache value differs" \
        variable "$2" expected "$3" actual "$actual"
}

# CMAKE_INSTALL_LIBDIR from GNUInstallDirs on this platform (lib or lib64).
# Usage: get_install_libdir
get_install_libdir() {
    local probe
    probe=$(mktemp -d "${BATS_FILE_TMPDIR:-$BATS_TMPDIR}/libdir_probe.XXXXXX")
    printf '%s\n' \
        'cmake_minimum_required(VERSION 3.5)' \
        'project(probe C)' \
        'include(GNUInstallDirs)' \
        'message(STATUS "LIBDIR=${CMAKE_INSTALL_LIBDIR}")' \
        > "$probe/CMakeLists.txt"

    local libdir
    libdir=$(cmake -S "$probe" -B "$probe/build" 2>/dev/null \
        | sed -n 's/^-- LIBDIR=//p')
    if [[ -z "$libdir" ]]; then
        echo "ERROR: could not determine CMAKE_INSTALL_LIBDIR (cmake probe failed)" >&2
        return 1
    fi
    echo "$libdir"
}

################################################################################
# Consumer Verification Utilities
################################################################################

# Path to the consumer's generated build info file for LANG
# Usage: get_consumer_build_info_file TEST_DIR LANG
get_consumer_build_info_file() {
    if [ "$2" = "c" ]; then
        echo "$1/consumer/consumer_build_info.c"
    else
        echo "$1/consumer/consumer_build_info.cpp"
    fi
}

# Check if define is present in consumer build info
# Usage: consumer_has_define TEST_DIR DEFINE LANG
consumer_has_define() {
    grep -q -- "$2" "$(get_consumer_build_info_file "$1" "$3")"
}

# Assert that a define is present in the consumer's build info
# Usage: assert_consumer_define_present TEST_DIR DEFINE LANG
assert_consumer_define_present() {
    consumer_has_define "$1" "$2" "$3" && return 0
    libra_fail "define missing from consumer" \
        define "$2" \
        lang "$3" \
        'build info' "$(get_consumer_build_info_file "$1" "$3")"
}

# Assert that a define is absent from the consumer's build info
# Usage: assert_consumer_define_absent TEST_DIR DEFINE LANG
assert_consumer_define_absent() {
    local build_info
    build_info=$(get_consumer_build_info_file "$1" "$3")

    consumer_has_define "$1" "$2" "$3" || return 0
    libra_fail "unexpected define in consumer" \
        define "$2" \
        lang "$3" \
        'build info' "$build_info" \
        'matching lines' "$(grep -- "$2" "$build_info")"
}

################################################################################
# CLI Test Helpers
#
# Helpers for testing the clibra CLI binary.
# CLI tests use sample_cli/ as their project fixture.
################################################################################

# Path to the sample_cli project fixture
CLI_PROJECT_DIR="${LIBRA_TESTS_DIR}/sample_cli"

# Setup function for CLI tests.
# Changes into a temporary copy of sample_cli so each test gets an isolated
# project directory with no pre-existing build artifacts.
setup_cli_test() {
    export CLIBRA_BIN="${LIBRA_TESTS_DIR}/../target/debug/clibra"

    if [[ ! -x "$CLIBRA_BIN" ]]; then
        echo "ERROR: clibra binary not found at $CLIBRA_BIN" >&2
        echo "Build with: cargo build" >&2
        return 1
    fi

    # Copy the fixture into a fresh temp directory so each test is isolated
    export CLI_TEST_DIR="${BATS_TEST_TMPDIR}/project"
    cp -r "$CLI_PROJECT_DIR" "$CLI_TEST_DIR"
    cd "$CLI_TEST_DIR"

    # Optionally run against another generator (e.g. Ninja, which is what
    # `clibra init` produces) by rewriting the fixture's presets.
    if [[ -n "${LIBRA_TEST_GENERATOR:-}" ]]; then
        python3 -I -c 'import json,sys
p, gen = sys.argv[1], sys.argv[2]
d = json.load(open(p))
for c in d["configurePresets"]:
    if "generator" in c:
        c["generator"] = gen
json.dump(d, open(p, "w"), indent=2)' CMakePresets.json "$LIBRA_TEST_GENERATOR"
    fi
}

# Run clibra with the given arguments.
# Sets $status and $output (standard BATS run semantics).
# Usage: run_clibra [ARGS...]
run_clibra() {
    # echo "$CLIBRA_BIN" "$@" >& 3
    run "$CLIBRA_BIN" "$@"
}

# Run clibra with --dry-run and assert the printed command contains a string.
# Useful for verifying flag forwarding without needing a real build.
# Usage: assert_dry_run_contains EXPECTED_FRAGMENT [ARGS...]
assert_dry_run_contains() {
    local expected="$1"
    shift
    run_clibra --dry-run "$@"
    assert_success
    assert_output --partial "$expected"
}

# Assert the build directory for a preset exists.
# Usage: assert_build_dir_exists PRESET
assert_build_dir_exists() {
    assert_dir_exists "build/$1"
}

# Assert the build directory for a preset does NOT exist.
# Usage: assert_build_dir_absent PRESET
assert_build_dir_absent() {
    assert_dir_not_exists "build/$1"
}

################################################################################
# Execution helpers
#
# The helpers above mostly inspect what a configure step *generated*. The
# helpers below actually run things: configure-only runs whose failure is the
# expected outcome, builds of individual targets, ctest, and the commands a
# target would execute. They work with both Unix Makefiles and Ninja.
################################################################################

# Configure a sample project into a fresh directory WITHOUT building, for use
# under `run` when the configure step itself is what's being tested (including
# expected failures).
#
# Usage: run libra_try_configure SAMPLE_SRC_DIR LANG [CMAKE_OPTIONS...]
#   SAMPLE_SRC_DIR  absolute path, or a directory name under tests/
#   LANG            c | cxx | both (which compilers to pass explicitly)
# Output: cmake's combined stdout/stderr; the last line is the build dir as
#         "LIBRA_TEST_BUILD_DIR=<path>".
# Returns: cmake's exit status
libra_try_configure() {
    local src="$1" lang="$2"
    shift 2
    [[ "$src" = /* ]] || src="$LIBRA_TESTS_DIR/$src"

    local test_dir
    test_dir="$(mktemp -d "$TEST_BUILD_DIR/try_XXXXXX")"

    local cmake_args=(
        -S "$src" -B "$test_dir"
        -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Debug}"
        -DCMAKE_INSTALL_PREFIX="$test_dir/install"
        --log-level="${LOGLEVEL:-STATUS}"
    )
    case "$lang" in
        c)    cmake_args+=(-DCMAKE_C_COMPILER="$(get_compiler "${COMPILER_TYPE:-gnu}" c)") ;;
        cxx)  cmake_args+=(-DCMAKE_CXX_COMPILER="$(get_compiler "${COMPILER_TYPE:-gnu}" cxx)") ;;
        both) cmake_args+=(-DCMAKE_C_COMPILER="$(get_compiler "${COMPILER_TYPE:-gnu}" c)"
                           -DCMAKE_CXX_COMPILER="$(get_compiler "${COMPILER_TYPE:-gnu}" cxx)") ;;
    esac

    while IFS= read -r _flag; do
        [[ -n "$_flag" ]] && cmake_args+=("$_flag")
    done < <(_consume_mode_cmake_args; _libra_generator_args)

    # conan mode: generate the per-test toolchain, as run_libra_cmake_test
    # does. Its output isn't part of what callers assert on.
    if [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]]; then
        mkdir -p "$test_dir/conan"
        if ! conan install \
              --requires="libra/${LIBRA_CONAN_VERSION}" \
              --output-folder="$test_dir/conan" \
              --generator=CMakeToolchain \
              -s build_type="${CMAKE_BUILD_TYPE:-Debug}" \
              --build=missing > "$test_dir/conan/install.log" 2>&1; then
            cat "$test_dir/conan/install.log"
            echo "LIBRA_TEST_BUILD_DIR=$test_dir"
            return 1
        fi
        cmake_args+=("-DCMAKE_TOOLCHAIN_FILE=$test_dir/conan/conan_toolchain.cmake")
        cmake_args+=("-DCMAKE_RUNTIME_OUTPUT_DIRECTORY=$test_dir/bin")
    fi

    cmake_args+=("$@")

    local rc=0
    cmake "${cmake_args[@]}" 2>&1 || rc=$?
    echo "LIBRA_TEST_BUILD_DIR=$test_dir"
    return $rc
}

# Extract the build dir from the output of `run libra_try_configure ...`.
# Usage: test_dir=$(try_configure_build_dir "$output")
try_configure_build_dir() {
    sed -n 's/^LIBRA_TEST_BUILD_DIR=//p' <<< "$1" | tail -1
}

# Copy a sample project to a scratch location so a test can add, remove or
# edit fixture files without touching the repository. The copy keeps working
# because tests/consume is symlinked next to it (samples include
# ../consume/libra_consume.cmake).
#
# Usage: copy=$(libra_copy_sample SAMPLE_NAME)
libra_copy_sample() {
    local name="$1"
    local root="$BATS_TEST_TMPDIR/samples"
    mkdir -p "$root"
    [[ -e "$root/consume" ]] || ln -s "$LIBRA_TESTS_DIR/consume" "$root/consume"
    [[ -e "$root/common.cmake" ]] || ln -s "$LIBRA_TESTS_DIR/common.cmake" "$root/common.cmake"
    rm -rf "${root:?}/$name"
    cp -r "$LIBRA_TESTS_DIR/$name" "$root/$name"
    libra_strip_packaging_for_conan "$root/$name"
    echo "$root/$name"
}

# When Conan drives the build, LIBRA's packaging modules aren't in the Conan
# package (Conan does the packaging), so drop a sample copy's single-line
# packaging calls from its project-local.cmake. Other modes: no-op.
# Usage: libra_strip_packaging_for_conan SAMPLE_COPY_DIR
libra_strip_packaging_for_conan() {
    [[ "${LIBRA_CONSUME_MODE:-in_situ}" == "conan" ]] || return 0
    local f="$1/cmake/project-local.cmake"
    [[ -f "$f" ]] || return 0
    sed -i -E '/^[[:space:]]*libra_(configure_exports|install_[a-z_]+|configure_cpack|register_[a-z_]+_for_install)\(.*\)[[:space:]]*$/d' "$f"
}

# Build one target in a configured build dir.
# Usage: run build_target TEST_DIR TARGET
build_target() {
    cmake --build "$1" --target "$2" 2>&1
}

# Whether a build target exists, for either generator.
# Usage: build_target_exists TEST_DIR TARGET
build_target_exists() {
    local test_dir="$1" target="$2"
    if [[ -f "$test_dir/build.ninja" ]]; then
        ninja -C "$test_dir" -t targets all 2>/dev/null \
            | grep -q "^${target}: "
    else
        makefile_target_exists "$test_dir" "$target"
    fi
}

# Print the shell commands a target (and its dependencies) would run, without
# running them. Ninja: `ninja -t commands`; Makefiles: `make -n`.
# Usage: build_command_for TEST_DIR TARGET
build_command_for() {
    local test_dir="$1" target="$2"
    if [[ -f "$test_dir/build.ninja" ]]; then
        ninja -C "$test_dir" -t commands "$target" 2>/dev/null
    else
        make -C "$test_dir" -n "$target" 2>/dev/null
    fi
}

# Assert that the commands for TARGET contain a fixed string.
# Usage: assert_build_command_contains TEST_DIR TARGET STRING
assert_build_command_contains() {
    local cmds
    cmds="$(build_command_for "$1" "$2")"
    grep -qF -- "$3" <<< "$cmds" && return 0
    libra_fail "build command missing expected text" \
        target "$2" expected "$3" commands "$cmds"
}

# Assert that the commands for TARGET do NOT contain a fixed string.
# Usage: assert_build_command_lacks TEST_DIR TARGET STRING
assert_build_command_lacks() {
    local cmds
    cmds="$(build_command_for "$1" "$2")"
    grep -qF -- "$3" <<< "$cmds" || return 0
    libra_fail "build command contains unexpected text" \
        target "$2" unexpected "$3" commands "$cmds"
}

# Run ctest in a build dir. Extra args are passed through (e.g. -R name).
# Usage: run run_ctest TEST_DIR [CTEST_ARGS...]
run_ctest() {
    local test_dir="$1"
    shift
    ctest --test-dir "$test_dir" --output-on-failure "$@" 2>&1
}

# Assert the ctest result of a single test, by exact name.
# Usage: assert_ctest_result TEST_DIR TEST_NAME passed|failed
assert_ctest_result() {
    local test_dir="$1" name="$2" want="$3"
    local out rc=0
    out="$(ctest --test-dir "$test_dir" -R "^${name}\$" --output-on-failure 2>&1)" || rc=$?
    if ! grep -q "tests passed\|tests failed" <<< "$out" \
       || grep -q "No tests were found" <<< "$out"; then
        libra_fail "ctest did not run the test" test "$name" output "$out"
        return
    fi
    if [[ "$want" == passed && $rc -eq 0 ]] || [[ "$want" == failed && $rc -ne 0 ]]; then
        return 0
    fi
    libra_fail "unexpected ctest result" test "$name" expected "$want" \
        exit_status "$rc" output "$out"
}

# Skip the current test unless a tool is on PATH.
# Usage: skip_if_tool_missing TOOL [TOOL...]
skip_if_tool_missing() {
    local t
    for t in "$@"; do
        command -v "$t" > /dev/null 2>&1 || skip "$t not installed"
    done
}

# Assert that $output contains TEXT once whitespace runs (including the line
# breaks CMake inserts when it wraps a message) are squeezed to single spaces.
# Usage: assert_output_flat TEXT
assert_output_flat() {
    local flat want
    flat=$(tr -s ' \n\t' '   ' <<< "$output" | sed 's/  */ /g')
    want=$(tr -s ' \n\t' '   ' <<< "$1" | sed 's/  */ /g; s/^ //; s/ $//')
    [[ "$flat" == *"$want"* ]] && return 0
    libra_fail "output does not contain text (whitespace-insensitive)" \
        expected "$want" output "$output"
}

# The negation of assert_output_flat.
# Usage: refute_output_flat TEXT
refute_output_flat() {
    local flat want
    flat=$(tr -s ' \n\t' '   ' <<< "$output" | sed 's/  */ /g')
    want=$(tr -s ' \n\t' '   ' <<< "$1" | sed 's/  */ /g; s/^ //; s/ $//')
    [[ "$flat" != *"$want"* ]] && return 0
    libra_fail "output contains unexpected text (whitespace-insensitive)" \
        unexpected "$want" output "$output"
}
