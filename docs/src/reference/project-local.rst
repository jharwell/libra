.. SPDX-License-Identifier:  MIT

.. _reference/project-local:

===========================================
project-local.cmake: How To Hook Into LIBRA
===========================================

``cmake/project-local.cmake`` is the file where you define your project's
targets, configure LIBRA features, and hook into LIBRA's build machinery. You
can put standard CMake in this file alongside LIBRA-specific calls.

For an introduction to what this file should contain and a minimal working
example, see :ref:`concepts/project-setup/project-local`. This page covers the
full reference: target declaration wrappers, all available variables,
configure-time utilities, and installation/deployment helpers.

.. NOTE:: All cmake functions which LIBRA exposes are prefixed with ``libra_``;
          anything else should be considered non-API and may change at any time.


.. _usage/project-local/targets:

Target Declaration Wrappers
===========================

.. cmake-module:: ../../../cmake/libra/targets.cmake

.. _reference/project-local/variables:

Variables
=========

The variables listed in this section are generally for configuring various LIBRA
features on a per-project basis, and are stable for the duration of the
project. However, they are NOT defined as cache variables because (a) they don't
*need* to be, and (b) so the user doesn't need to remember to ``set(VAR "value"
CACHE FORCE)`` them instead of just ``set(VAR "value")`` them.

.. NOTE:: Many of the cmdline interface variables detailed in
   :ref:`reference/variables` can be set permanently in ``project-local.cmake``
   too, but not all of them. Exceptions are:

   - :cmake:variable:`LIBRA_C_STANDARD`
   - :cmake:variable:`LIBRA_CXX_STANDARD`

   If you do set any, you will need to add ``CACHE FORCE`` when setting or
   things may break in subtle ways.

General
-------

.. cmake:variable:: LIBRA_MAIN_TARGET

   :default: :cmake:variable:`PROJECT_NAME`

   The project's main target: what tests and the test harness link, and what
   analysis, negative compile tests and ``apidoc-check-clang`` take include
   directories and definitions from (see :ref:`usage/testing/main-target`).
   Set it if your main target isn't named after the project. With
   :cmake:variable:`LIBRA_TESTS`, :cmake:variable:`LIBRA_ANALYSIS` or
   :cmake:variable:`LIBRA_DOCS` on, configure fails if it doesn't exist.

.. cmake:variable:: LIBRA_C_DIAG_CANDIDATES

   The list of compiler warning options you want to pass to the C compiler. This
   can be a superset of the options supported by the minimum C compiler version
   you target; each option in the list is checked to see if the current C
   compiler supports it. If not defined, uses LIBRA's internal C diagnostic
   option set, which is fairly comprehensive.  If you don't want to compile with
   any warnings, set this to ``""``.

   .. versionadded:: 0.8.6

.. cmake:variable:: LIBRA_CXX_DIAG_CANDIDATES

   The list of compiler warning options you want to pass to the compiler. This
   can be a superset of the options supported by the minimum compiler version
   you target; each option in the list is checked to see if the current CXX
   compiler supports it. If not defined, uses LIBRA's internal CXX diagnostic
   option set, which is fairly comprehensive. If you don't want to compile with
   any warnings, set this to ``""``.

   .. versionadded:: 0.8.6

.. _reference/project-local/interface:

Library Interface
-----------------

These determine what consumers of the project's shared libraries link against:
which symbols are exported, and the SONAME. LIBRA applies them as properties of
the project's own library targets after ``project-local.cmake`` runs, so they
can be set anywhere in it. Executables are unaffected.

Like LIBRA's compiler flags, they apply to the top-level project only.

See also :ref:`reference/variables/interface` for the build options which are
part of the ABI.

.. cmake:variable:: LIBRA_VISIBILITY

   Default symbol visibility for the project's library targets (static, shared,
   module, and object libraries). Valid values:

   - ``DEFAULT`` - Every symbol with external linkage is exported. The
     compiler's default.

   - ``HIDDEN`` - Only symbols marked with an export macro are exported; see
     :cmake:variable:`LIBRA_EXPORT_SYMBOL`. Sets the :cmake:prop_tgt:`C_VISIBILITY_PRESET <<LANG>_VISIBILITY_PRESET>`,
     :cmake:prop_tgt:`CXX_VISIBILITY_PRESET <<LANG>_VISIBILITY_PRESET>`, and :cmake:prop_tgt:`VISIBILITY_INLINES_HIDDEN` properties,
     i.e., ``-fvisibility=hidden -fvisibility-inlines-hidden``.

   ``HIDDEN`` is recommended for shared libraries: the exported symbols are
   the ABI you commit to, and hiding the rest lets the compiler optimize them
   more freely. Mark the public API for export first, or the library exports
   nothing (and with :cmake:variable:`LIBRA_LTO`, its code may be discarded
   entirely).

   A property already set on a target, e.g. through
   :cmake:variable:`CMAKE_CXX_VISIBILITY_PRESET <CMAKE_<LANG>_VISIBILITY_PRESET>`, is left alone.

   :default: ``DEFAULT``, whatever :cmake:variable:`LIBRA_OPT_INLINE` is set
             to. (:cmake:variable:`LIBRA_OPT_INLINE` used to hide symbols; set
             :cmake:variable:`LIBRA_VISIBILITY` to ``HIDDEN`` to keep that behaviour.)

   .. versionadded:: 0.13.19

.. cmake:variable:: LIBRA_SOVERSION

   ABI version of the project's shared libraries, i.e., their :cmake:prop_tgt:`SOVERSION`
   property. It is part of the SONAME (``libfoo.so.<SOVERSION>``), which
   consumers record at link time and the runtime loader looks for, so bump it
   when the ABI changes incompatibly; see :cmake:variable:`LIBRA_ABI`. E.g.,
   ``1`` in a project with version 1.4.2 gives::

     libfoo.so       -> libfoo.so.1        (linker name; -lfoo)
     libfoo.so.1     -> libfoo.so.1.4.2    (SONAME; runtime loader)
     libfoo.so.1.4.2                       (real name)

   Each shared library which doesn't set its own :cmake:prop_tgt:`SOVERSION` gets this
   value, and each one which doesn't set its own ``VERSION`` gets
   :cmake:variable:`PROJECT_VERSION` (if defined). To version libraries
   differently, set the :cmake:prop_tgt:`SOVERSION` property on them directly.

   Before 1.0, :cmake:variable:`PROJECT_VERSION_MAJOR`\ ``.``\ :cmake:variable:`PROJECT_VERSION_MINOR` is a common
   choice if minor releases can break the ABI; ``0`` promises that no 0.x
   release will.

   LIBRA warns about shared libraries with no :cmake:prop_tgt:`SOVERSION`: with only
   ``VERSION``, CMake uses the full version as the SONAME, so it changes every
   release; with neither, the SONAME is unversioned. Set this to ``""`` to
   accept an unversioned SONAME and silence the warning.

   :default: Undefined.

   .. versionadded:: 0.13.19

.. cmake:variable:: LIBRA_EXPORT_SYMBOL

   Preprocessor symbol defined when compiling each of the project's SHARED or
   MODULE libraries, and never otherwise, including for consumers. Headers use
   it to decide whether to export a symbol, e.g.::

     #if defined(MYLIB_EXPORTS)
     #define MYLIB_API __attribute__((visibility("default")))
     #else
     #define MYLIB_API
     #endif

   This matters when symbols are hidden by default, i.e. with
   :cmake:variable:`LIBRA_VISIBILITY` ``=HIDDEN``: a shared library then exports
   only what is marked this way. CMake defines ``<target>_EXPORTS`` on its own, but that
   differs for each library, so headers shared between a project's main
   library and its components (see :cmake:command:`libra_add_component_library`)
   can't use it; this symbol is the same for all of them. CMake's
   ``<target>_EXPORTS`` is still defined too.

   Defaults to ``<PROJECT_NAME>_EXPORTS``, uppercased, with any characters not
   valid in a C identifier replaced by ``_``. Set it to ``""`` to define nothing.

   .. versionadded:: 0.13.4

.. cmake:variable:: LIBRA_ABI_SUPPRESSIONS

   List of `libabigail suppression files
   <https://sourceware.org/libabigail/manual/libabigail-concepts.html#suppression-specifications>`_
   to apply when dumping and checking the ABI, e.g. for changes known to be
   harmless. Relative paths are relative to :cmake:variable:`PROJECT_SOURCE_DIR`.

   :default: Empty.

   .. versionadded:: 0.13.19


.. cmake:variable:: LIBRA_ABI_BASELINE_DIR

   Location where ABI info will be stored to for baselining, and where
   non-baseline operations will look for the baseline to compare against.

   :default: :cmake:variable:`PROJECT_SOURCE_DIR`\ ``/abi``.

   .. versionadded:: 0.13.19


Source Discovery
----------------

.. cmake:variable:: ${PROJECT_NAME}_C_SRC

   Glob containing all C source files.

.. cmake:variable:: ${PROJECT_NAME}_CXX_SRC

   Glob containing all C++ source files.

.. cmake:variable:: ${PROJECT_NAME}_C_HEADERS

   Glob containing all C header files.

.. cmake:variable:: ${PROJECT_NAME}_CXX_HEADERS

   Glob containing all C++ header files.

   .. versionchanged:: 0.13.19

      This now contains the C++ headers under both ``include/`` and ``src/``;
      previously it contained only the headers under ``include/``.

.. NOTE:: See :ref:`design/philosophy/globbing` for rationale on why globs are
          used, contrary to common cmake guidance.

Analysis
--------

.. cmake:variable:: LIBRA_CPPCHECK_IGNORES

   A list of files to totally ignore when running ``cppcheck``. Only used if
   :cmake:variable:`LIBRA_ANALYSIS` is enabled and ``cppcheck`` is found. The
   ``-i`` separators are added by LIBRA--this should just be a raw list.

   .. versionadded:: 0.8.5

.. cmake:variable:: LIBRA_CPPCHECK_SUPPRESSIONS

   A list of categories of warnings to suppress for matching patterns
   ``cppcheck``. Only used if :cmake:variable:`LIBRA_ANALYSIS` is enabled and
   ``cppcheck`` is found. The ``--suppress=`` separators are added by
   LIBRA--this should just be a raw list.

   .. versionadded:: 0.8.5

.. cmake:variable:: LIBRA_CPPCHECK_EXTRA_ARGS

   A list of extra arguments to pass to cppcheck. If you want to pass
   suppressions or ignores, use the above variables; this is for other things
   which don't fit in those buckets. Passed as-is to cppcheck.

   .. versionadded:: 0.8.5

.. cmake:variable:: LIBRA_CLANG_EXTRA_ARGS

   A list of extra arguments to pass as-is to clang when LIBRA invokes it
   as a checker (e.g., ``make apidoc-check-clang``), not when it compiles
   your targets. Useful for telling clang about custom documentation commands
   defined in your Doxyfile, e.g. ``-fcomment-block-commands=internal,todo``,
   so they aren't rejected as unknown. If clang is also your compiler, add the
   same flags to your targets directly. For clang-tidy, use
   :cmake:variable:`LIBRA_CLANG_TIDY_EXTRA_ARGS`.

   .. versionadded:: 0.13.16

.. cmake:variable:: LIBRA_CLANG_FORMAT_FILEPATH

   The path to the ``.clang-format`` file you want to use. If not defined, LIBRA
   will use its internal .clang-format file.

   .. versionadded:: 0.8.8

.. cmake:variable:: LIBRA_CMAKE_FORMAT_FILEPATH

   The path to the ``.cmake-format`` config file passed to ``cmake-format``
   (``-c``) by the ``format-cmake`` and ``format-check-cmake`` targets. If not
   defined, LIBRA uses its internal ``.cmake-format`` file.

.. cmake:variable:: LIBRA_CLANG_TIDY_FILEPATH

   The path to the ``.clang-tidy`` file you want to use. If not defined, LIBRA
   will use its internal .clang-tidy file.

   .. versionadded:: 0.8.8

.. cmake:variable:: LIBRA_CLANG_TIDY_CHECKS_CONFIG

   Check specifiers appended verbatim to the ``--checks`` argument on every
   clang-tidy invocation. **Must start with a comma** when non-empty, because
   LIBRA always places ``-*,<category>*`` before this value: each category
   gets its own invocation (see :ref:`concepts/analysis`).

   Use this to disable specific checks within a category without forking the
   ``.clang-tidy`` file. For example, to suppress
   ``readability-identifier-length`` and ``modernize-use-trailing-return-type``
   across all runs:

   .. code-block:: cmake

      set(LIBRA_CLANG_TIDY_CHECKS_CONFIG
          ",-readability-identifier-length,-modernize-use-trailing-return-type")

   The resulting ``--checks`` argument in category mode would then be, e.g.:

   .. code-block:: none

      --checks=-*,readability*,-readability-identifier-length,-modernize-use-trailing-return-type

   If left undefined, LIBRA uses its built-in list of disabled checks for
   :cmake:variable:`LIBRA_CLANG_TIDY_CHECKS_CONFIG_C_DEFAULT` or
   :cmake:variable:`LIBRA_CLANG_TIDY_CHECKS_CONFIG_CXX_DEFAULT`, chosen by
   :cmake:variable:`LIBRA_ANALYSIS_LANGUAGE` (not per file). Setting this
   variable *replaces* that list; to extend it, start from the default:

   .. code-block:: cmake

      set(LIBRA_CLANG_TIDY_CHECKS_CONFIG
          "${LIBRA_CLANG_TIDY_CHECKS_CONFIG_CXX_DEFAULT},-readability-identifier-length")

   .. versionadded:: 0.8.15

.. cmake:variable:: LIBRA_CLANG_TIDY_CHECKS_CONFIG_C_DEFAULT
.. cmake:variable:: LIBRA_CLANG_TIDY_CHECKS_CONFIG_CXX_DEFAULT

   LIBRA's built-in lists of disabled clang-tidy checks for C and C++, used
   when :cmake:variable:`LIBRA_CLANG_TIDY_CHECKS_CONFIG` is undefined. Read
   them to extend the defaults; don't set them.

.. cmake:variable:: LIBRA_CLANG_TIDY_EXTRA_ARGS

   Additional flags appended verbatim to every clang-tidy invocation. Useful for
   flags that LIBRA does not otherwise expose, such as
   ``--allow-enabling-analyzer-alpha-checkers``. Passed as-is; no separators are
   added.

   .. versionadded:: 0.8.15

.. cmake:variable:: LIBRA_CLANG_TOOLS_USE_FIXED_DB

   :default: TRUE

   When :cmake:variable:`LIBRA_USE_COMPDB` is ``NO``, this controls how include
   paths and defines are passed to clang-based tools. When ``YES`` (default),
   flags are passed after ``--`` (fixed compilation database convention). When
   ``NO``, ``--extra-arg=`` is used for each flag.

   The fixed-DB path (``YES``) is more reliable for projects with complex
   include paths or those using CPM, where include directories may contain
   special characters or spaces. Use the extra-arg path only if a specific tool
   version requires it.

   .. versionadded:: 0.10.0

.. cmake:variable:: LIBRA_CLANG_TIDY_CATEGORIES

   :default: ``abseil``, ``bugprone``, ``cert``, ``clang-analyzer-core``,
             ``concurrency``, ``cppcoreguidelines``, ``google``, ``hicpp``,
             ``misc``, ``modernize``, ``performance``, ``portability``,
             ``readability``

   This variable defines the categories of clang-tidy checks to create dedicated
   targets for. Full analysis is available via the umbrella analysis target for
   clang-tidy, which will run analysis for each category in the list . Useful
   for creating a single ``make analyze`` target which will run all
   analyzers/analyses you care about. *Must be specified as a CMake list*.

   .. versionchanged:: 0.13.17
      ``analyze-clang-tidy`` now only includes things from
      :cmake:variable:`LIBRA_CLANG_TIDY_CATEGORIES`, instead of always including
      all categories.

.. cmake:variable:: LIBRA_ANALYSIS_LANGUAGE

   :default: ``CXX``
   :type: STRING

   Set the language to use for analysis. This exists distinct from the language
   for the project, because e.g., the project may be exclusively C and use C++
   for testing, necessitating C++ as a project language. This makes the intent
   clear.

   .. versionadded:: 0.13.5

Testing
-------

.. cmake:variable:: LIBRA_TEST_HARNESS_LIBS

   Defines the link libraries that all tests/test harnesses need to link with,
   if any. Goes hand in hand with
   :cmake:variable:`LIBRA_TEST_HARNESS_PACKAGES`. Does not apply to interpreted
   tests.

.. cmake:variable:: LIBRA_TEST_HARNESS_PACKAGES

   Defines the packages that contain the libraries that all tests/test harnesses
   need to link with, if any. Goes hand in hand with
   :cmake:variable:`LIBRA_TEST_HARNESS_LIBS`. Does not apply to interpreted
   tests.

.. cmake:variable:: LIBRA_UNIT_TEST_MATCHER

   The common suffix before the ``.cpp`` that all unit tests under ``tests/``
   will have so LIBRA can glob them. If not specified, defaults to ``-utest``; a
   valid unit test would then be, e.g., ``tests/myclass-utest.cpp``.

.. cmake:variable:: LIBRA_INTEGRATION_TEST_MATCHER

   The common suffix before the ``.cpp`` that all integration tests under
   ``tests/`` will have so LIBRA can glob them. If not specified, defaults to
   ``-itest``; a valid integration test would then be, e.g.,
   ``tests/thing-itest.cpp``.

.. cmake:variable:: LIBRA_REGRESSION_TEST_MATCHER

   The common suffix before the ``.cpp`` that all regression tests under
   ``tests/`` will have so LIBRA can glob them. If not specified, defaults to
   ``-rtest``; a valid integration test would then be, e.g.,
   ``tests/thing-rtest.cpp``.

.. cmake:variable:: LIBRA_NEGATIVE_TEST_INCLUDE_DIRS

   Knob for additional include directories that need to be passed to negative
   compile tests. ``-I`` is added to each directory by LIBRA. Because these
   tests do *not* depend on the main target, we can only extract the dirs from
   the main target itself, *not* from its transitive dependencies. This is a
   limitation of CMake.

.. cmake:variable:: LIBRA_NEGATIVE_TEST_COMPILE_FLAGS

   Knob for additional compile flags that need to be passed to negative compile
   tests. Because these tests do *not* depend on the main target, we can only
   extract the flags, definitions, etc. from the main target itself, *not* from
   its transitive dependencies. This is a limitation of CMake.

.. cmake:variable:: LIBRA_TEST_HARNESS_MATCHER

   The common suffix before the ``{.cpp,.hpp}`` that all test harness files
   tests under ``tests/`` will have so LIBRA can glob them. If not specified,
   defaults to ``_test``; valid test harness would then be, e.g.,
   ``tests/thing_test{.cpp,.hpp}``. Does not apply to interpreted tests.

.. _reference/project-local/diagnostics:

Configure-time Utilities
========================

LIBRA provides a number of functions/macros to simplify the complexity of cmake,
and answer questions such as "am I really building/running what I think I
am?". Some useful functions available in ``project-local.cmake`` are:

.. cmake-module:: ../../../cmake/libra/compile/require.cmake

.. cmake-module:: ../../../cmake/libra/summary.cmake

.. cmake-module:: ../../../cmake/libra/build_meta.cmake

.. cmake-module:: ../../../cmake/libra/messaging.cmake


.. _reference/project-local/packaging:

Packaging
=========

All functions in this section are only available if
:cmake:variable:`LIBRA_DRIVER` is ``SELF``.

The installation API is split across two areas: installing build outputs
(libraries, headers, executables, and CMake config files) and defining
components for use with :cmake:command:`find_package` COMPONENTS.

For worked examples and common patterns, see :ref:`cookbook/packaging`.

.. _reference/project-local/install/functions:

Install functions
-----------------

.. cmake-module:: ../../../cmake/libra/package/install.cmake

.. _reference/project-local/install/call-order:

Call order
----------

LIBRA doesn't depend on the order of these calls; this is the order the
examples use in ``cmake/project-local.cmake``:

#. :cmake:command:`libra_configure_exports` — generates the
   ``<target>-config.cmake`` file.
#. :cmake:command:`libra_install_target` — installs the compiled library
   or executable and its export file.
#. :cmake:command:`libra_install_headers` — install headers.
#. :cmake:command:`libra_install_cmake_modules` — optional; only if your
   project ships reusable ``.cmake`` modules.
#. :cmake:command:`libra_install_copyright` — optional but required for
   ``.deb`` lintian compliance.
#. :cmake:command:`libra_install_files` and
   :cmake:command:`libra_install_dir` — optional; any other files or
   directories to install, e.g. data or config files.

.. _reference/project-local/install/what-goes-where:

What gets installed where
-------------------------

.. list-table::
   :widths: 30 70
   :header-rows: 1

   * - Artifact
     - Destination

   * - Shared/static libraries
     - :cmake:variable:`CMAKE_INSTALL_PREFIX`\ ``/``\ :cmake:variable:`CMAKE_INSTALL_LIBDIR`

   * - Executables
     - :cmake:variable:`CMAKE_INSTALL_PREFIX`\ ``/``\ :cmake:variable:`CMAKE_INSTALL_BINDIR`

   * - Headers
     - :cmake:variable:`CMAKE_INSTALL_PREFIX`\ ``/``\ :cmake:variable:`CMAKE_INSTALL_INCLUDEDIR`

   * - CMake config file
     - :cmake:variable:`CMAKE_INSTALL_LIBDIR`\ ``/cmake/<target>/``

   * - CMake export file
     - :cmake:variable:`CMAKE_INSTALL_LIBDIR`\ ``/cmake/<target>/``

   * - Extra ``.cmake`` modules
     - :cmake:variable:`CMAKE_INSTALL_LIBDIR`\ ``/cmake/<target>/``

   * - Copyright file
     - :cmake:variable:`CMAKE_INSTALL_DATAROOTDIR`\ ``/doc/<target>/copyright``

.. _reference/project-local/components:

Components
----------

Components allow downstream projects to request subsets of your library
via ``find_package(mylib REQUIRED COMPONENTS networking)``. Each component
is built as a separate library with
:cmake:command:`libra_add_component_library`.

.. cmake-module:: ../../../cmake/libra/package/components.cmake

.. _reference/project-local/deploy:

Deployment
----------

.. cmake-module:: ../../../cmake/libra/package/deploy.cmake

Complete Example
================

Here's a full-featured ``cmake/project-local.cmake`` showing common patterns::

    # ── Targets ────────────────────────────────────────────────────────────────
    libra_add_library(my_library ${${PROJECT_NAME}_CXX_SRC})

    # Application target
    libra_add_executable(my_app src/main.cpp)
    target_link_libraries(my_app PRIVATE my_library)

    # ── Installation (LIBRA_DRIVER=SELF only) ──────────────────────────────────
    libra_configure_exports(my_library)

    libra_install_target(my_library)

    libra_install_copyright(my_library ${PROJECT_SOURCE_DIR}/LICENSE)

    # ── Packaging (LIBRA_DRIVER=SELF only) ─────────────────────────────────────
    libra_configure_cpack(
      "DEB;TGZ"
      "One-line summary"
      "Full description."
      "My Organisation"
      "https://example.com/my_library"
      "maintainer@example.com")

See :ref:`cookbook/packaging` for a complete walk-through of all
installation and packaging options.
