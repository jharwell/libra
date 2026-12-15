#!/usr/bin/env bats
#
# Checks that the hand-written CLI docs only mention flags clibra has.
#
# Every `--flag` in docs/src/cli/**/*.rst must appear in the --help output of
# clibra or one of its subcommands. This is how `--lto`/`--no-lto` survived in
# the docs after the flags were removed.

load test_helpers

setup() {
    setup_cli_test
}

# Print every long flag clibra accepts, one per line.
_known_flags() {
    local cmd sub
    {
        "$CLIBRA_BIN" --help
        for cmd in $("$CLIBRA_BIN" --help | awk '/^Commands:/{f=1;next} /^$/{f=0} f{print $1}'); do
            [[ "$cmd" == help ]] && continue
            "$CLIBRA_BIN" "$cmd" --help
            for sub in $("$CLIBRA_BIN" "$cmd" --help | awk '/^Commands:/{f=1;next} /^$/{f=0} f{print $1}'); do
                [[ "$sub" == help ]] && continue
                "$CLIBRA_BIN" "$cmd" "$sub" --help
            done
        done
        "$CLIBRA_BIN" generate --help
    } 2>/dev/null | grep -oE -- '--[a-z][a-z0-9-]+' | sort -u
}

@test "CLI_DOCS: every --flag in the CLI docs exists in clibra" {
    local docs="$LIBRA_TESTS_DIR/../docs/src/cli"
    [ -d "$docs" ] || skip "docs not present"

    local known
    known=$(_known_flags)

    # Flags that belong to cmake/ctest in "CMake equivalent" blocks, not clibra.
    local external="--build --preset --target --fresh --workflow --test-dir
        --output-on-failure --list-presets --install --verbose --clean-first
        --keep-going --config --parallel"
    # Hidden clibra flags that the docs describe on purpose.
    external+=" --self"

    local unknown=() flag
    for flag in $(grep -rhoE -- '--[a-z][a-z0-9-]+' "$docs" --include='*.rst' | sort -u); do
        grep -qx -- "$flag" <<< "$known" && continue
        [[ " $external " == *" $flag "* ]] && continue
        unknown+=("$flag")
    done
    run echo "${unknown[@]}"
    assert_output ""
}
