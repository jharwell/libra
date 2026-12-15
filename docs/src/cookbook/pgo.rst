.. SPDX-License-Identifier: MIT

.. _cookbook/pgo:

===========================
Profile-Guided Optimisation
===========================

Profile-Guided Optimisation (PGO) is a two-phase process: first build
an instrumented binary, run it with a representative workload to collect
profile data, then rebuild with the profile data to produce an optimised
binary. LIBRA automates the compiler flags for both phases.

For the variable reference, see :cmake:variable:`LIBRA_PGO` in
:ref:`reference/variables`.

1. Add PGO presets
===================

.. code-block:: json

   {
     "configurePresets": [
       {
         "name": "pgo-gen",
         "inherits": "base",
         "cacheVariables": {
           "CMAKE_BUILD_TYPE": "Release",
           "LIBRA_PGO": "GEN"
         }
       },
       {
         "name": "pgo-use",
         "inherits": "base",
         "cacheVariables": {
           "CMAKE_BUILD_TYPE": "Release",
           "LIBRA_PGO": "USE",
           "LIBRA_PGO_PROFILE_PATH": "${sourceDir}/build/pgo-gen/pgo"
         }
       }
     ],
     "buildPresets": [
       { "name": "pgo-gen", "configurePreset": "pgo-gen" },
       { "name": "pgo-use", "configurePreset": "pgo-use" }
     ]
   }

2. GEN phase — build and profile
==================================

Build the instrumented binary and run it with a representative
workload. Profiles go to ``pgo/`` in the GEN build directory
(``build/pgo-gen/pgo/`` here), wherever the binary is run from. The workload should cover the hot paths you want the
compiler to optimise — typically your benchmarks or a realistic
subset of your test suite.

.. tab-set::

   .. tab-item:: CLI

      .. code-block:: bash

         clibra build --preset pgo-gen
         ./build/pgo-gen/my_application --representative-workload

   .. tab-item:: CMake

      .. code-block:: bash

         cmake --preset pgo-gen
         cmake --build --preset pgo-gen
         ./build/pgo-gen/my_application --representative-workload

3. Merge profile data (Clang only)
====================================

GCC writes ``.gcda`` files directly in a form the USE phase can read.
Clang writes ``.profraw`` files that must be merged into
``default.profdata`` in the same directory, which is the file the USE phase
reads:

.. code-block:: bash

   # Clang / Intel LLVM only
   llvm-profdata merge \
     -output=build/pgo-gen/pgo/default.profdata \
     build/pgo-gen/pgo/*.profraw

Profiles from several runs all land in ``build/pgo-gen/pgo/``, and the
command above merges them all.

4. USE phase — build the optimised binary
==========================================

.. tab-set::

   .. tab-item:: CLI

      .. code-block:: bash

         clibra build --preset pgo-use

   .. tab-item:: CMake

      .. code-block:: bash

         cmake --preset pgo-use
         cmake --build --preset pgo-use

The ``pgo-use`` preset's :cmake:variable:`LIBRA_PGO_PROFILE_PATH` points
at the GEN build's profile directory. The resulting binary in
``build/pgo-use/`` is tuned to the workload you ran in the GEN phase.

5. Verify the improvement
==========================

Compare the instrumented and optimised binaries with your benchmark:

.. code-block:: bash

   # Instrumented binary (GEN phase — slower due to instrumentation)
   time ./build/pgo-gen/my_application --benchmark

   # Optimised binary (USE phase)
   time ./build/pgo-use/my_application --benchmark

Typical improvements are 5–20% for CPU-bound workloads. Memory-bound
workloads see smaller gains.

Common issues
=============

**"Profile data not found" during USE phase**
   Check that :cmake:variable:`LIBRA_PGO_PROFILE_PATH` names the GEN build's
   ``pgo/`` directory, that the GEN binary was run, and, for Clang, that
   ``default.profdata`` was merged into that directory.

**"Profile data out of date" warnings**
   The source changed between the GEN and USE builds. The compiler
   falls back to non-PGO optimisation for affected functions. Re-run
   the GEN phase with the current source before rebuilding with USE.

**Low workload coverage**
   If the workload only exercises 20% of the code, PGO only helps that
   20%. Profile data from test suites tends to cover more code paths
   than a single benchmark run — consider running the full test suite
   as the GEN workload if individual benchmarks are insufficient.
