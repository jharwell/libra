.. SPDX-License-Identifier: MIT

.. _cli/reference/info:

info
====

Show the resolved build configuration and available LIBRA targets.

.. code-block:: bash

   clibra info                # show everything (default)
   clibra info --targets      # available targets only
   clibra info --build        # build configuration only

Requires a prior ``clibra build`` to have configured the build directory.
Output is paged through ``less -rFX`` when it exceeds the terminal height.

This is the first command to run when a subcommand fails because a target
is unavailable — the ``Available LIBRA targets`` section shows each
target's status and, for unavailable targets, the exact reason reported
by the build system.

Output sections
---------------

**Build configuration**
  Build directory path, generator, and selected ``CMAKE_*`` cache
  variables: build type, compilers, flags, install prefix, project name,
  and compile-commands export status.

**LIBRA feature flags**
  All ``LIBRA_*`` cache variables. Values that are ``ON`` or ``YES`` are
  highlighted.

**Available LIBRA targets**
  All LIBRA-managed targets grouped by feature area (Analysis,
  Coverage, Docs, Format, Tests, ABI). Each entry shows availability (``YES`` / ``NO``)
  and, for unavailable targets, the reason.

CMake equivalent
----------------

``clibra info`` reads ``CMakeCache.txt`` and the ``libra_targets.json``
file LIBRA writes to the build directory at configure time; it doesn't run
a build. There is no single cmake equivalent, but the same information can
be obtained with:

.. code-block:: bash

   cmake --build --preset <n> --target help-targets
   grep -E "^(CMAKE_|LIBRA_)" build/<n>/CMakeCache.txt

Flag reference
--------------

.. include:: ../../../_generated/info.md
   :parser: myst_parser.sphinx_
