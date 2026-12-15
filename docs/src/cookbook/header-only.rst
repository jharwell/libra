.. SPDX-License-Identifier: MIT

.. _cookbook/header-only:

=========================
Header-only libraries
=========================

A header-only library is a CMake ``INTERFACE`` library: it has no sources of
its own, only headers and usage requirements for whoever links it. LIBRA
supports it like any other library; this page covers what differs.

1. Declare the library
======================

.. code-block:: cmake

   # cmake/project-local.cmake
   libra_add_library(${PROJECT_NAME} INTERFACE)

   # The language standard your headers need. Set it yourself: LIBRA picks
   # the newest standard the *build* compiler supports, which is no promise
   # about your consumers' compilers, so it doesn't export one.
   target_compile_features(${PROJECT_NAME} INTERFACE cxx_std_17)

:cmake:command:`libra_add_library` adds ``include/`` as an ``INTERFACE``
include directory, as it does for compiled libraries.

2. What LIBRA applies to it
===========================

An ``INTERFACE`` library has nothing to compile, so LIBRA's compile and link
options aren't attached to it; they would become requirements on every
consumer. The exported :cmake:variable:`LIBRA_FPC` /
:cmake:variable:`LIBRA_ERL` settings (with :cmake:variable:`LIBRA_FPC_EXPORT`
/ :cmake:variable:`LIBRA_ERL_EXPORT`) do reach consumers, which for a
header-only library is the only way they take effect.

3. Tests
========

Tests link the library as the project's main target (see
:ref:`usage/testing/main-target`), so they get its include directories and
definitions:

.. code-block:: bash

   clibra test --preset debug
   # or: cmake --build --preset debug --target all-tests && ctest --preset debug

4. Static analysis
==================

Analysis tools need translation units, so LIBRA generates a small source file
for each header no source file includes and analyses those; a project with no
sources at all can still be analysed. Reconfigure after adding or removing
headers. See :ref:`reference/targets/analysis-internals`.

5. Install and consume
======================

Installing works as for any library:

.. code-block:: cmake

   libra_configure_exports(TARGET ${PROJECT_NAME} COMPATIBILITY SameMajorVersion)
   libra_install_headers(${PROJECT_SOURCE_DIR}/include/)
   libra_install_target(${PROJECT_NAME})

and a consumer uses it with ``find_package(<project> CONFIG)`` and
``target_link_libraries(app PRIVATE <project>::<project>)``.

Not applicable
==============

- :cmake:variable:`LIBRA_ABI`, :cmake:variable:`LIBRA_SOVERSION`,
  :cmake:variable:`LIBRA_VISIBILITY` and :cmake:variable:`LIBRA_NO_UNDEFINED`
  concern shared libraries, so they do nothing for an ``INTERFACE`` one.
- Coverage only counts header code that tests instantiate.
