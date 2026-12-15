.. SPDX-License-Identifier: MIT

.. _cookbook/abi:

===========================
Checking a library's ABI
===========================

With :cmake:variable:`LIBRA_ABI`, LIBRA compares each of the project's shared
libraries against a baseline of its ABI committed to the repository, and
fails the check if a change would break programs already linked against it.
This page is the workflow; the targets are described in
:ref:`reference/targets/abi`.

Requirements
============

- libabigail's ``abidw`` and ``abidiff`` on ``PATH`` at configure time.
- Linux (libabigail reads ELF).
- Shared libraries declared with :cmake:command:`libra_add_library`. Static
  libraries, executables and imported targets are skipped. LIBRA compiles the
  checked libraries with ``-g`` whatever the build type, because libabigail
  needs debug info to see types; ``-g`` doesn't change the generated code.

A preset with :cmake:variable:`LIBRA_ABI` on is the easiest way to run it;
``clibra abi`` uses one named ``abi`` by default.

At each release: write the baseline
===================================

After tagging the release, build the baseline and commit it:

.. code-block:: bash

   clibra abi dump            # or: cmake --build --preset abi --target abi-dump
   git add abi/
   git commit -m "ABI baseline for v1.4.0"

Each library gets ``abi/<lib>-v<PROJECT_VERSION_MAJOR>.abi``, e.g.
``abi/mylib-v1.abi``. Set :cmake:variable:`LIBRA_ABI_BASELINE_DIR` to
keep them elsewhere.

Between releases: check
=======================

.. code-block:: bash

   clibra abi check           # or: cmake --build --preset abi --target abi-check

Add this to CI. ``abi-check`` looks for the baseline of the *current*
:cmake:variable:`PROJECT_VERSION`:

- With git-derived versions (:ref:`concepts/versioning`), a commit after the
  ``v1.4.0`` tag still has numeric version 1.4.0, so it is compared with
  ``mylib-v1.4.0.abi``: everything since the release is checked against it.
- With a hand-set ``project(VERSION ...)``, bumping the version before the
  next release means there is no baseline for it and ``abi-check`` fails.
  Bump the version as part of the release, or dump a baseline as soon as you
  bump it.

When a break is intended
========================

Adding functions or variables passes. Removing them, or changing a type that
public functions use, fails, unless the library's SONAME changed. So for an
intended break, bump :cmake:variable:`LIBRA_SOVERSION`; the check then
passes, and programs built against the old library won't load the new one by
accident. Write a new baseline at the release as usual.

For changes you've judged harmless, e.g. a change to a type only used
internally, use :cmake:variable:`LIBRA_ABI_SUPPRESSIONS` rather than bumping
the SOVERSION.
