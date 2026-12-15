.. SPDX-License-Identifier: MIT

.. _reference/variables:

.. _usage/configure-time:

==================
Variable reference
==================

All ``LIBRA_*`` CMake cache variables. These are set at configure time
via ``-D`` on the cmake command line, or in a preset's
``cacheVariables``. Most can also be set in ``project-local.cmake`` —
see :ref:`reference/project-local` for restrictions.

For a conceptual overview of how feature flags work and interact with
presets, see :ref:`concepts/feature-flags`. For file discovery and
layout conventions, see :ref:`concepts/project-setup/layout`.

.. IMPORTANT:: Unless specified otherwise, all variables apply only to
               the current project and its registered targets, so they
               don't cascade into dependency builds. The ``LIBRA_GLOBAL_*``
               variables are the deliberate exception.

               Independently of any variable, a top-level LIBRA project
               also sets these directory-scope or global CMake settings:

               * :cmake:variable:`CMAKE_EXPORT_COMPILE_COMMANDS` to ``ON`` and
                 :cmake:variable:`CMAKE_CXX_SCAN_FOR_MODULES` to ``OFF``;
               * :cmake:variable:`CMAKE_ARCHIVE_OUTPUT_DIRECTORY`,
                 :cmake:variable:`CMAKE_LIBRARY_OUTPUT_DIRECTORY` and
                 :cmake:variable:`CMAKE_RUNTIME_OUTPUT_DIRECTORY` to
                 ``lib``/``bin`` under the build directory (using
                 :cmake:variable:`CMAKE_INSTALL_LIBDIR`/:cmake:variable:`CMAKE_INSTALL_BINDIR`
                 from :cmake:module:`GNUInstallDirs`);
               * :cmake:variable:`CMAKE_BUILD_TYPE` to ``Release`` when it is empty;
               * the :cmake:prop_gbl:`RULE_LAUNCH_COMPILE`/:cmake:prop_gbl:`RULE_LAUNCH_LINK` global
                 properties to ``ccache``, when ccache is found.

General
=======

.. cmake:variable:: LIBRA_DRIVER

   :default: SELF
   :type: CACHE STRING

   The *primary* user-visible driver to LIBRA, if any. Possible values are:

   - ``SELF`` - LIBRA itself is the driver/main way users interact with the
     build system; for all intents and purposes, LIBRA *IS* the build system. It
     also handles packaging duties, to the extent that cmake supports packaging.

   - ``CONAN`` - CONAN is the primary driver of the build system. It sets up the
     environment and handles all packaging tasks. LIBRA only has to run the
     actual builds.

.. cmake:variable:: LIBRA_NO_PACKAGING

   :default: NO
   :type: CACHE BOOL

   Don't load LIBRA's packaging modules (components, install, deploy,
   uninstall) even when this is the top-level project. The
   ``libra_install_*``, ``libra_configure_exports``,
   ``libra_configure_cpack`` and component functions are then undefined,
   and there is no ``uninstall`` target. Only matters with
   :cmake:variable:`LIBRA_DRIVER` ``=SELF``; under ``CONAN`` these modules
   are never loaded.

.. cmake:variable:: LIBRA_SUMMARY

   :default: NO
   :type: CACHE BOOL

   Show a configuration summary after the configuration step finishes.

.. cmake:variable:: LIBRA_PROJECT_VERSION

   :type: CACHE INTERNAL (top-level project); normal variable (subprojects)

   Full version of the project, without the leading ``v``, e.g. ``1.5.0``,
   ``1.5.0-dev.3``, or ``1.5.0-dev.3+5.g230f029`` on an untagged commit. See
   :ref:`reference/versioning/formats`. Set by
   :cmake:command:`libra_extract_version`.

.. cmake:variable:: LIBRA_PROJECT_VERSION_NUMERIC

   :type: CACHE INTERNAL (top-level project); normal variable (subprojects)

   The ``MAJOR.MINOR.PATCH`` component only. Safe to pass to
   ``project(VERSION ...)`` and ``CPMAddPackage(VERSION ...)``. Set by
   :cmake:command:`libra_extract_version`.

.. cmake:variable:: LIBRA_PROJECT_VERSION_PRERELEASE

   :type: CACHE INTERNAL (top-level project); normal variable (subprojects)

   The prerelease identifier without the leading ``-``, e.g. ``dev.3`` or
   ``rc.1``. Empty for stable releases. Set by
   :cmake:command:`libra_extract_version`.

.. cmake:variable:: LIBRA_VERSION

   :type: CACHE INTERNAL

   Full version of the LIBRA framework itself, in the same format as
   :cmake:variable:`LIBRA_PROJECT_VERSION`. Unrelated to the version of the
   project being built. Set by ``include(libra/project)``.

.. cmake:variable:: LIBRA_LINK_COMPDB

   :type: CACHE BOOL
   :default: TRUE

   If TRUE, then LIBRA will link the appropriate ``compile_commands.json`` from
   the preset build directory to the root of the repo, so ``clangd`` and other
   such tooling can find it. It's replaced on every configure, so it follows
   the build directory configured last.

   .. versionadded:: 0.13.19

.. _reference/variables/sw-eng:

Quality Gates
=============

.. cmake:variable:: LIBRA_TESTS

   :default: NO
   :type: CACHE BOOL

   Enable building of tests via:

   - ``make unit-tests`` (unit tests only)
   - ``make integration-tests`` (integration tests only)
   - ``make regression-tests`` (regression tests only)
   - ``make all-tests`` (all tests)

.. cmake:variable:: LIBRA_COVERAGE

   :default: NO
   :type: CACHE BOOL

   Build in runtime code-coverage instrumentation for report generation and
   coverage checking. See :ref:`reference/targets` for the targets enabled.

.. cmake:variable:: LIBRA_COVERAGE_NATIVE

   :default: YES
   :type: CACHE BOOL

   Direct compilers to build in coverage instrumentation in their "native"
   format. E.g., clang will use LLVM format, and GCC will use GNU format. If
   false, all compilers will use GNU format. The created targets will reflect
   which format is selected.

.. cmake:variable:: LIBRA_ANALYSIS

   :default: NO
   :type: CACHE BOOL

   Enable static analysis targets for checkers, formatters, etc. See
   :ref:`reference/targets` for the targets enabled (assuming the necessary
   executables are found). See :ref:`concepts/analysis` for tool-specific
   configuration guidance.

.. cmake:variable:: LIBRA_DOCS

   :default: NO
   :type: CACHE BOOL

   Enable documentation build via ``make apidoc`` and/or ``make sphinxdoc``.


.. cmake:variable:: LIBRA_SPHINXDOC_COMMAND

   :default: ``sphinx-build``
   :type: CACHE STRING

   The command to run sphinx and generate documentation. via ``make sphinxdoc``.

.. cmake:variable:: LIBRA_FORMAT

   :default: NO
   :type: CACHE BOOL

   Enable formatting/format checking via ``make format`` and/or ``make
   format-check``.

.. cmake:variable:: LIBRA_WERROR

   :default: NO
   :type: CACHE BOOL

   Pass ``-Werror`` to the selected compiler so that all warnings are treated as
   errors when building.

.. cmake:variable:: LIBRA_NO_UNDEFINED

   :default: NO
   :type: CACHE BOOL

   Link the project's SHARED libraries with ``-Wl,-z,defs``, so a library which
   uses a symbol that neither it nor its link dependencies define fails to
   link, instead of failing when a consumer loads it. Typically this catches a
   missing :cmake:command:`target_link_libraries`.

   Not applied to MODULE libraries (plugins), which resolve symbols from their
   host, or when :cmake:variable:`LIBRA_SAN` is enabled, since sanitizer
   runtimes are linked into executables and leave their symbols undefined in
   shared libraries.

   .. versionadded:: 0.13.19

.. cmake:variable:: LIBRA_ABI

   :default: NO
   :type: CACHE BOOL

   Enable ABI checking of the project's SHARED libraries against committed
   baselines with `libabigail <https://sourceware.org/libabigail/>`_, via
   ``make abi-dump`` and ``make abi-check``. See :ref:`reference/targets` for
   the targets enabled (assuming ``abidw`` and ``abidiff`` are found), and
   :ref:`reference/project-local/interface` for configuration.

   libabigail needs debug info to see types, so this compiles those libraries
   with ``-g`` whatever the build type. ``-g`` doesn't change the generated code,
   so the checked ABI is the one you ship.

   .. versionadded:: 0.13.19

.. cmake:variable:: LIBRA_CTEST_INCLUDE_UNIT_TESTS

   :default: YES
   :type: BOOL

   Should registered unit tests be included in the ``test`` target to run?

.. cmake:variable:: LIBRA_CTEST_INCLUDE_INTEGRATION_TESTS

   :default: YES
   :type: BOOL

   Should registered integration tests be included in the ``test`` target to
   run?

.. cmake:variable:: LIBRA_CTEST_INCLUDE_REGRESSION_TESTS

   :default: YES
   :type: BOOL

   Should registered regression tests be included in the ``test`` target to run?

.. cmake:variable:: LIBRA_py_INTERPRETER

   :default: python3
   :type: string

   For ``.py`` tests, the interpreter to use.

.. cmake:variable:: LIBRA_py_INTERPRETER_ARGS

   :default: ""
   :type: string

   Extra args for the selected interpreter needed to run the tests, passed to
   the ``.py`` interpreter as ``<interpreter> <args> <test>``.

.. cmake:variable:: LIBRA_sh_INTERPRETER

   :default: bash
   :type: string

   For ``.sh`` tests, the interpreter to use.

.. cmake:variable:: LIBRA_sh_INTERPRETER_ARGS

   :default: ""
   :type: string

   Extra args for the selected interpreter needed to run the tests, passed to
   the ``.sh`` interpreter as ``<interpreter> <args> <test>``.

.. cmake:variable:: LIBRA_bats_INTERPRETER

   :default: bats
   :type: string

   For ``.bats`` tests, the interpreter to use.

.. cmake:variable:: LIBRA_bats_INTERPRETER_ARGS

   :default: ""
   :type: string

   Extra args for the selected interpreter needed to run the tests, passed to
   the ``.bats`` interpreter as ``<interpreter> <args> <test>``.

.. cmake:variable:: LIBRA_GCOVR_LINES_THRESH

   :default: 95
   :type: STRING

   Threshold for line coverage under which the ``gcovr-check`` target will
   return non-zero.

.. cmake:variable:: LIBRA_GCOVR_FUNCTIONS_THRESH

   :default: 60
   :type: STRING

   Threshold for functions coverage under which the ``gcovr-check`` target will
   return non-zero.

.. cmake:variable:: LIBRA_GCOVR_BRANCHES_THRESH

   :default: 50
   :type: STRING

   Threshold for branches coverage under which the ``gcovr-check`` target
   will return non-zero.

.. cmake:variable:: LIBRA_GCOVR_DECISIONS_THRESH

   :default: 50
   :type: STRING

   Threshold for decisions coverage under which the ``gcovr-check`` target will
   return non-zero.

Runtime Checking
================

.. cmake:variable:: LIBRA_SAN

   :default: NONE
   :type: CACHE STRING

   Build in runtime checking of code using any compiler. When passed, the
   value should be a semicolon-separated list of sanitizer groups to enable:

   - ``MSAN`` - Memory checking/sanitization (MemorySanitizer). GCC has no
     MemorySanitizer and uses LeakSanitizer instead, with a warning.
   - ``ASAN`` - Address sanitization. Requires ``libasan`` compatible with your
     compiler.
   - ``SSAN`` - Aggressive stack checking.
   - ``UBSAN`` - Undefined behavior checks.
   - ``TSAN`` - Multithreading checks. Requires ``libtsan`` compatible with your
     compiler.
   - ``NONE`` - None of the above.

   For more than one group, quote the list on the command line, e.g.
   ``-DLIBRA_SAN="ASAN;UBSAN"`` (``,`` also works as a separator). Unknown
   groups, ``NONE`` combined with a group, and combinations compilers reject
   (``MSAN`` with ``ASAN``; ``TSAN`` with ``ASAN`` or ``MSAN``) stop configure
   with an error. The flags for each group are listed per compiler in
   :ref:`design/compilers`.

.. cmake:variable:: LIBRA_VALGRIND_COMPAT

   :default: NO
   :type: CACHE BOOL

   Disable compiler instructions in 64-bit code so that programs will run
   under valgrind reliably.

.. _reference/variables/builds:

Build configuration
===================

.. cmake:variable:: LIBRA_FPC

   :default: INHERIT
   :type: CACHE STRING

   Enable Function Precondition Checking (FPC): checking function
   parameters/global state before executing a function. LIBRA defines a
   declarative interface for specifying *what* type of checking is desired;
   a library or application chooses how to interpret it.

   Possible values:

   - ``NONE`` - Checking compiled out.
   - ``RETURN`` - If a precondition is not met, return without executing the
     function.
   - ``ABORT`` - If a precondition is not met, abort() the program.
   - ``INHERIT`` - Inherit from a parent project that exposes it. Default,
     to avoid cluttering compiler commands for projects that do not use FPC.

   Any value other than ``INHERIT`` reaches the code as
   ``-DLIBRA_FPC=LIBRA_FPC_<VALUE>``, e.g. ``-DLIBRA_FPC=LIBRA_FPC_ABORT``.
   LIBRA does **not** define the ``LIBRA_FPC_NONE``/``_RETURN``/``_ABORT``
   tokens themselves. Your code must give them distinct values before
   comparing, or every comparison in the preprocessor is ``0 == 0``:

   .. code-block:: c

      #define LIBRA_FPC_NONE   0
      #define LIBRA_FPC_RETURN 1
      #define LIBRA_FPC_ABORT  2

      #if LIBRA_FPC == LIBRA_FPC_ABORT
      /* ... */
      #endif

.. cmake:variable:: LIBRA_FPC_EXPORT

   :default: NO
   :type: CACHE BOOL

   Make :cmake:variable:`LIBRA_FPC` visible to downstream projects. Private
   by default.

.. cmake:variable:: LIBRA_ERL

   :default: INHERIT
   :type: CACHE STRING

   Specify Event Reporting Level (ERL). LIBRA provides a declarative
   interface for specifying the desired result of event reporting framework
   configuration. Possible values:

   - ``ALL`` - All event reporting compiled in.
   - ``FATAL`` - Compile out all except FATAL events.
   - ``ERROR`` - Compile out all except [FATAL, ERROR].
   - ``WARN`` - Compile out all except [FATAL, ERROR, WARN].
   - ``INFO`` - Compile out all except [FATAL, ERROR, WARN, INFO].
   - ``DEBUG`` - Compile out all except [FATAL, ERROR, WARN, INFO, DEBUG].
   - ``TRACE`` - Same as ``ALL``.
   - ``NONE`` - All event reporting compiled out.
   - ``INHERIT`` - Inherit from a parent project. Default.

   As with :cmake:variable:`LIBRA_FPC`, any value other than ``INHERIT``
   reaches the code as ``-DLIBRA_ERL=LIBRA_ERL_<VALUE>`` (``LIBRA_ERL_NONE``
   through ``LIBRA_ERL_ALL``). LIBRA doesn't define those tokens; your code
   must give them distinct, ordered values before comparing them. ``TRACE``
   and ``ALL`` produce different tokens, so to treat them alike, give them
   the same value.

.. cmake:variable:: LIBRA_ERL_EXPORT

   :default: NO
   :type: CACHE BOOL

   Make :cmake:variable:`LIBRA_ERL` visible to downstream projects. Private
   by default.


Build optimization
==================

These change how code is generated, but not what consumers link against, so
they are safe to toggle per build. Some change behavior or portability, though:
see :cmake:variable:`LIBRA_OPT_NATIVE` and :cmake:variable:`LIBRA_OPT_FAST_MATH`.

.. cmake:variable:: LIBRA_OPT_NATIVE

   :default: NO
   :type: CACHE BOOL

   Enable compiler optimizations native to the current machine. Binaries
   compiled this way are not portable across CPU microarchitectures. Not
   recommended for CI pipelines or Docker builds.

   .. versionadded:: 0.9.15

.. cmake:variable:: LIBRA_OPT_NO_GUARDS

   :default: NO
   :type: CACHE BOOL

   Remove compiler safety scaffolding to improve performance: the frame
   pointer (``-fomit-frame-pointer``) and the stack protector
   (``-fno-stack-protector``). The cost is harder debugging and profiling, and
   losing a security hardening; weigh that before using it in release builds.

   If a sanitizer adds a stack protector, its ``-fstack-protector`` comes later
   on the command line and wins, so the stack protector stays on.

   .. versionadded:: 0.12.8

.. cmake:variable:: LIBRA_OPT_INLINE

   :default: NO
   :type: CACHE BOOL

   Improve code visibility for the compiler across TU/library boundaries. Helps
   inlining and devirtualizing in shared libs, by letting the compiler assume
   exported functions aren't interposed (``-fno-semantic-interposition``).

   Inlining improves further when symbols are hidden, but that is part of a
   library's ABI and set separately with :cmake:variable:`LIBRA_VISIBILITY`.

   .. versionadded:: 0.12.8

   .. versionchanged:: 0.13.19
      No longer hides symbols; use :cmake:variable:`LIBRA_VISIBILITY`.

.. cmake:variable:: LIBRA_OPT_LINKER

   :default: NO
   :type: CACHE BOOL

   Eliminate dead code at link time to reduce binary size and improve icache
   utilization.

   .. versionadded:: 0.12.8

.. cmake:variable:: LIBRA_OPT_FAST_MATH

   :default: NO
   :type: CACHE BOOL

   Relax floating point correctness requirements to squeeze maximum performance;
   may change numerical results. Validate correctness before enabling!

   .. versionadded:: 0.12.8

.. cmake:variable:: LIBRA_PGO

   :default: NONE
   :type: CACHE STRING

   Generate a Profile-Guided Optimisation build. Possible values (anything
   else stops configure with an error):

   - ``NONE``
   - ``GEN`` - Instrumentation phase: profiles are written to ``pgo/`` in the
     build directory.
   - ``USE`` - Optimisation phase: profiles are read from
     :cmake:variable:`LIBRA_PGO_PROFILE_PATH`.

   See :ref:`cookbook/pgo` for the workflow.

.. cmake:variable:: LIBRA_PGO_PROFILE_PATH

   :default: "" (use ``<build dir>/pgo``)
   :type: CACHE PATH

   Directory the ``USE`` phase reads profiles from: normally the ``pgo/``
   directory of the ``GEN`` build. Empty means ``pgo/`` in the current build
   directory. Ignored unless :cmake:variable:`LIBRA_PGO` is ``USE``.

.. cmake:variable:: LIBRA_LTO

   :default: NO
   :type: BOOL

   Enable Link-Time Optimisation (LTO), also known as Interprocedural
   Optimisation (IPO). Compiler-independent.

.. cmake:variable:: LIBRA_OPT_REPORT

   :default: NO
   :type: CACHE BOOL

   Enable compiler-generated reports for optimizations performed, as well as
   suggestions for further optimizations.


.. _reference/variables/interface:

Library interface/ABI
=====================

These change what consumers of the project's libraries link against, so they
are part of the libraries' ABI. They are best set once in
``project-local.cmake`` (with ``CACHE FORCE``) rather than toggled per build. See
also :ref:`reference/project-local/interface` for symbol visibility, the
SONAME, and ABI checking configuration.

.. cmake:variable:: LIBRA_NO_EXCEPTIONS

   :default: NO
   :type: CACHE BOOL

   Disable exception handling (C++ only). Turns exceptions into aborts in the
   STL, and removes stack unwinding code which can reduce binary size. Has no
   effect on C compilation.

   Exceptions can then no longer propagate out of the library's functions,
   which changes their contract with consumers.

   .. versionadded:: 0.12.8

   .. versionchanged:: 0.13.19
      Renamed from ``LIBRA_OPT_NO_EXCEPTIONS``.

.. cmake:variable:: LIBRA_NO_RTTI

   :default: NO
   :type: CACHE BOOL

   Disable RunTime Type Information (C++ only). If you don't use ``typeid``,
   ``dynamic_cast``, etc. then this can reduce binary size. See also
   :cmake:variable:`LIBRA_OPT_LINKER`.

   The library's polymorphic classes then have no typeinfo symbols, so
   consumers built with RTTI which derive from them, or use ``dynamic_cast`` or
   ``typeid`` on them, fail to link.

   .. versionadded:: 0.12.8

   .. versionchanged:: 0.13.19
      Renamed from ``LIBRA_OPT_NO_RTTI``.

.. cmake:variable:: LIBRA_STDLIB

   :default: UNDEFINED; use compiler built-in default.
   :type: CACHE STRING

   Select which standard library to use. Valid values:

   - ``NONE`` - No stdlib. Defines ``LIBRA_NOSTDLIB`` for all source files.
     For bare-metal builds.
   - ``CXX`` - Use libc++, if the compiler supports it.
   - ``STDCXX`` - Use libstdc++, if the compiler supports it.

   libc++ and libstdc++ are not ABI-compatible, so consumers must use the same
   one when standard library types appear in the library's API.

.. cmake:variable:: LIBRA_GLOBAL_32BIT

   :default: NO
   :type: CACHE BOOL

   Build everything in the project in 32-bit mode instead of the toolchain
   default. Use with care. For a fully 32-bit toolchain (including compiler
   detection), use a toolchain file instead. Not supported by Intel LLVM.

Toolchain/compiler
==================

.. cmake:variable:: LIBRA_C_STANDARD

   :default: Autodetected to the latest C standard supported by
             :cmake:variable:`CMAKE_C_COMPILER <CMAKE_<LANG>_COMPILER>`.
   :type: CACHE STRING

   Respects :cmake:variable:`CMAKE_C_STANDARD` if set. ``C_EXTENSIONS ON``
   is set for the configured version.

   .. versionadded:: 0.8.4

.. cmake:variable:: LIBRA_CXX_STANDARD

   :default: Autodetected to the latest C++ standard supported by
             :cmake:variable:`CMAKE_CXX_COMPILER <CMAKE_<LANG>_COMPILER>`.
   :type: CACHE STRING

   Respects :cmake:variable:`CMAKE_CXX_STANDARD` if set. ``CXX_EXTENSIONS ON``
   is set for the configured version.

   .. versionadded:: 0.8.4

.. cmake:variable:: LIBRA_GLOBAL_C_FLAGS

   :default: NO
   :type: CACHE BOOL

   Apply LIBRA's C compile and link flags to every target in the build, not
   just those declared with :cmake:command:`libra_add_library` /
   :cmake:command:`libra_add_executable`. Use with care — this affects
   external dependencies built alongside your code.

.. cmake:variable:: LIBRA_GLOBAL_CXX_FLAGS

   :default: NO
   :type: CACHE BOOL

   Like :cmake:variable:`LIBRA_GLOBAL_C_FLAGS`, for C++ sources. Use with
   care.

   .. versionchanged:: 0.9.14

Build tooling
=============

.. cmake:variable:: LIBRA_NO_CCACHE

   :default: NO
   :type: CACHE BOOL

   Disable usage of ``ccache`` even if it is found. Useful when doing build
   profiling where ``ccache`` would skew timing results.

.. cmake:variable:: LIBRA_BUILD_PROF

   :default: NO
   :type: CACHE BOOL

   To the extent supported by the selected compiler, enable build
   profiling. This can be helpful in determining why your build is taking so
   long (e.g., lots of header file parsing).


.. cmake:variable:: LIBRA_USE_COMPDB

   :default: YES
   :type: CACHE BOOL

   Use ``compile_commands.json`` for all analysis tools. See
   :ref:`concepts/analysis` for when to disable this.

   .. versionadded:: 0.9.36

See also the :ref:`individual docs pages for each compiler <design/compilers>`,
which describe how these variables are realized for each supported compiler.
