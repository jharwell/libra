.. SPDX-License-Identifier: MIT

.. _concepts/scope:

=======================
What LIBRA applies to
=======================

LIBRA's features apply to **targets the top-level project declares with**
:cmake:command:`libra_add_library` **or** :cmake:command:`libra_add_executable`,
and to nothing else. This one rule decides who gets compiler flags, tests,
analysis, coverage and the other features, so it is worth knowing exactly.

The top-level project
=====================

The top-level project is the one CMake was pointed at: the project whose
source directory is :cmake:variable:`CMAKE_SOURCE_DIR`. A dependency brought in with
:cmake:command:`add_subdirectory`, CPM or :cmake:module:`FetchContent` is not top-level, even if it
also does ``include(libra/project)``.

Only the top-level project gets:

- compiler and linker settings: build-type flags, warnings, sanitizers,
  fortification, LTO, PGO, coverage instrumentation and the other
  ``LIBRA_*`` build options;
- library interface settings: :cmake:variable:`LIBRA_VISIBILITY`,
  :cmake:variable:`LIBRA_SOVERSION`, :cmake:variable:`LIBRA_NO_UNDEFINED`;
- the targets for tests, coverage, analysis, formatting, docs and ABI
  checking;
- packaging: the install, export, CPack and component functions and the
  ``uninstall`` target (see :cmake:variable:`LIBRA_NO_PACKAGING`).

So setting, say, ``LIBRA_SAN=ASAN`` sanitizes your code, not the
dependencies you build alongside it. If a dependency also uses LIBRA, its
``project-local.cmake`` still runs and its targets are still declared, but
LIBRA leaves them alone.

Which targets
=============

Within the top-level project, LIBRA only touches targets declared with
``libra_add_library()``/``libra_add_executable()``. Targets made with plain
:cmake:command:`add_library`/:cmake:command:`add_executable` are never changed, which is what lets
you adopt LIBRA one target at a time (see :ref:`cookbook/existing-project`).

The ``libra_add_*`` calls must be in ``cmake/project-local.cmake``. LIBRA
applies its settings while ``include(libra/project)`` runs, right after it
reads that file; a target declared later in ``CMakeLists.txt`` is registered
but never configured.

What does cross project boundaries
==================================

Settings LIBRA puts on a target with ``PUBLIC`` or ``INTERFACE`` scope travel
to whatever links that target, as with any CMake usage requirement. In
particular, :cmake:variable:`LIBRA_FPC_EXPORT` and
:cmake:variable:`LIBRA_ERL_EXPORT` make the FPC/ERL defines public, so they
reach consumers of your libraries; see :ref:`cookbook/fpc-erl`.
