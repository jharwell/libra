# Test fixtures

Tool configuration files used by the bats suites so that tests which *run*
external tools do not depend on LIBRA's own `dots/` defaults (or on the
developer's personal configuration).

| File                    | Used by                | Purpose                                            |
|-------------------------|------------------------|----------------------------------------------------|
| `clang-tidy-minimal`    | `LIBRA_ANALYSIS.bats`  | Valid clang-tidy config that never fails the run   |
| `clang-format-disabled` | `LIBRA_FORMAT.bats`    | clang-format config with formatting disabled, so   |
|                         |                        | `format-check-clang` passes on any sample source   |
