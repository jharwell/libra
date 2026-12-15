.. SPDX-License-Identifier: MIT

.. _reference/testing:

=================
Testing Reference
=================

LIBRA automatically discovers, registers, and runs tests when
:cmake:variable:`LIBRA_TESTS` is enabled. This page covers what LIBRA
supports and how discovery is configured. For building, running,
filtering, and debugging tests, see :ref:`cookbook/testing`. For the
mental model behind the test workflow, see :ref:`concepts/testing`.

Supported test types
====================

LIBRA discovers both compiled and interpreted tests:

.. list-table::
   :header-rows: 1
   :widths: 20 80

   * - File extension
     - Interpreter / compiler

   * - ``.c``, ``.cpp``
     - Compiled and linked as a test executable.

   * - ``.py``
     - ``python3``

   * - ``.bats``
     - ``bats``

   * - ``.sh``
     - ``bash``

The interpreter for each extension can be changed with
:cmake:variable:`LIBRA_py_INTERPRETER` and its siblings (plus the matching
``*_INTERPRETER_ARGS``). All tests, compiled and interpreted, run with the
project's source directory as their working directory.

Interpreted tests are useful for integration and regression tests where
it is more convenient to use shell scripts or Python than compiled code.

.. _usage/testing/naming:

Test naming and matchers
========================

LIBRA discovers tests by matching filenames against configurable suffix
patterns called *matchers*. Each test category has its own matcher
variable set in ``project-local.cmake``. If a variable is not set,
LIBRA uses its built-in default.

A test's name (its target and CTest name) is its file name without directory
or extension: ``tests/net/parse-utest.cpp`` is ``parse-utest``. Names must be
unique across all test files and project targets, so ``tests/a/x-utest.cpp``
and ``tests/b/x-utest.cpp``, or ``x-utest.cpp`` and ``x-utest.neg.cpp``, stop
configure with an error naming both.

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - CMake variable
     - Category

   * - :cmake:variable:`LIBRA_UNIT_TEST_MATCHER`
     - Unit tests (default: ``-utest``)

   * - :cmake:variable:`LIBRA_INTEGRATION_TEST_MATCHER`
     - Integration tests (default: ``-itest``)

   * - :cmake:variable:`LIBRA_REGRESSION_TEST_MATCHER`
     - Regression tests (default: ``-rtest``)

   * - :cmake:variable:`LIBRA_TEST_HARNESS_MATCHER`
     - Test harness sources (default: ``_test``)

.. _usage/testing/negative:

Negative compilation tests
==========================

Files with the extensions ``.neg.cpp`` or ``.neg.c`` are *negative
compile tests*: they are expected to **fail** compilation. LIBRA
registers each as a CTest entry that inverts the compiler exit code,
so the test passes if and only if the compiler rejects the source.

Naming convention::

  er_missing_log_error-utest.neg.cpp
  bad_struct-utest.neg.c

Each one becomes a build target and a CTest entry named after the file
without its extensions, e.g. ``bad_struct-utest``, labelled like the positive
tests of its kind. The umbrella targets (``unit-tests``, etc.) and
``build-and-test`` depend on them, so a negative test that compiles fails the
umbrella build, not just ``ctest``. To run one::

  make bad_struct-utest

The compiler is selected by extension:

- ``.neg.cpp`` uses :cmake:variable:`CMAKE_CXX_COMPILER <CMAKE_<LANG>_COMPILER>` with ``-std=c++${LIBRA_CXX_STANDARD}``
- ``.neg.c`` uses :cmake:variable:`CMAKE_C_COMPILER <CMAKE_<LANG>_COMPILER>` with ``-std=c${LIBRA_C_STANDARD}``

**Optional** ``.expected`` **companion file**

If a file ``<name>.expected`` exists alongside the negative test source,
its contents must appear somewhere in the compiler's stderr for the
test to pass. This lets you assert not just that compilation failed,
but that it failed with the right diagnostic::

  er_missing_log_error-utest.neg.cpp   # must fail to compile
  er_missing_log_error-utest.expected  # e.g. "ER_ERROR was not called"

**Which flags they get**

A negative test is compiled with ``-fsyntax-only`` by running the compiler
directly, with the include directories and compile definitions a compiled test
gets from the project's main target (see :ref:`usage/testing/main-target`).
A missing header doesn't count as the expected failure: without an
``.expected`` file, a "file not found" error fails the test. Add anything else
with the knobs below.

**Project-local knobs** (set in ``project-local.cmake``):

- :cmake:variable:`LIBRA_NEGATIVE_TEST_INCLUDE_DIRS` — additional
  include directories for negative tests.
- :cmake:variable:`LIBRA_NEGATIVE_TEST_COMPILE_FLAGS` — additional
  compiler flags for negative tests.

Negative tests participate in the ``negative-tests`` umbrella target
and in ``build-and-test``. They receive both the category label
(e.g. ``unit``) and the ``negative`` label, so ``ctest -L negative``
selects them exclusively.

.. _usage/testing/main-target:

What tests link
===============

Tests, the test harness, negative tests, and the analysis and documentation
checkers use the project's *main target*, :cmake:variable:`LIBRA_MAIN_TARGET`
(by default the target named after the project), declared with
:cmake:command:`libra_add_library` or :cmake:command:`libra_add_executable`.
If it's a library, tests link it and get its usage requirements; if it's an
executable or a ``MODULE`` library, which can't be linked, they get its
include directories and compile definitions. With
:cmake:variable:`LIBRA_TESTS`, :cmake:variable:`LIBRA_ANALYSIS` or
:cmake:variable:`LIBRA_DOCS` on, a missing main target is a configure error.

.. _usage/testing/harness:

Test harness
============

Files matching :cmake:variable:`LIBRA_TEST_HARNESS_MATCHER` under
``tests/`` are compiled into static libraries linked into every test
binary automatically:

- C harness sources (``*.c``, ``*.h``) → ``${PROJECT_NAME}-c-harness``
- C++ harness sources (``*.cpp``, ``*.hpp``) → ``${PROJECT_NAME}-cxx-harness``

Both libraries link against the main project target so that all project
includes, defines, and transitive dependencies are propagated.

All tests and test harness files automatically get the ``tests/`` directory
added to their include directories.
