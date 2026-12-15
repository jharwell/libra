.. SPDX-License-Identifier: MIT

.. _cli/reference/coverage:

coverage
========

Configure (if needed) and generate a coverage report, check coverage
against configured thresholds, or both.

.. code-block:: bash

   clibra coverage --preset coverage --html          # generate HTML report
   clibra coverage --preset coverage --check         # check thresholds
   clibra coverage --preset coverage --html --open   # generate and open in browser
   clibra coverage --preset coverage --html --check  # do both

Requires :cmake:variable:`LIBRA_COVERAGE` to be ``ON`` in the preset's
CMake cache. At least one of ``--html`` or ``--check`` must be given;
running ``clibra coverage`` with neither is an error. The two may be
combined, in which case the report is generated first and the check runs
after.

``--open`` opens the generated ``index.html`` in the system browser after
a successful ``--html`` run (ignored under ``--dry-run``).

Like the other subcommands, ``clibra coverage`` configures when the build
directory doesn't exist yet, and reconfigures when ``--reconfigure`` or
``--fresh`` is given.

CMake equivalent
----------------

``--html`` takes the report builder as an optional value: ``--html`` or
``--html=gcovr`` builds ``gcovr-report``, ``--html=lcov`` builds
``lcov-report``, and ``--html=llvm`` builds ``llvm-report``. With Clang's
native coverage format, pass ``--html=llvm``. ``--check`` uses ``gcovr-check``.

.. code-block:: bash

   # --html / --html=gcovr
   cmake --build --preset <name> --target gcovr-report

   # --html=lcov
   cmake --build --preset <name> --target lcov-report

   # --html=llvm
   cmake --build --preset <name> --target llvm-report

   # Threshold check
   cmake --build --preset <name> --target gcovr-check

Coverage thresholds are configured via :cmake:variable:`LIBRA_GCOVR_LINES_THRESH`,
:cmake:variable:`LIBRA_GCOVR_FUNCTIONS_THRESH`,
:cmake:variable:`LIBRA_GCOVR_BRANCHES_THRESH`, and
:cmake:variable:`LIBRA_GCOVR_DECISIONS_THRESH`. See
:ref:`reference/targets/coverage` for the full target reference.

Flag reference
--------------

.. include:: ../../../_generated/coverage.md
   :parser: myst_parser.sphinx_
