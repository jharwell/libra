.. _design/api:

===
API
===


LIBRA API Conventions
=====================

- All public API functions/macros start with ``libra_``; anything else is
  non-API and can change at any time.

- All public API variables start with ``LIBRA_``; anything else is non-API and
  can change at any time.

- All private API functions/macros start with ``_libra_``. They should never be
  used outside of LIBRA itself.

- All private API variables start with ``_LIBRA_``. They should never be used
  outside of LIBRA itself. Private API variables are ones which have some
  semantic significance beyond just a temp variable for calculations.

LIBRA Private API
=================

This section is for people working on LIBRA itself. It documents internal
``_libra_*`` helpers, which can change in any release; nothing here is for use
in ``project-local.cmake``. The public functions are in
:ref:`reference/project-local`.

Core
----

.. cmake-module:: ../../../cmake/libra/utils.cmake
.. cmake-module:: ../../../cmake/libra/help.cmake
.. cmake-module:: ../../../cmake/libra/targets-impl.cmake
.. cmake-module:: ../../../cmake/libra/summary-impl.cmake
.. cmake-module:: ../../../cmake/libra/build_meta_finalize.cmake
.. cmake-module:: ../../../cmake/libra/compile/standard.cmake

Testing and coverage
--------------------

.. cmake-module:: ../../../cmake/libra/test/testing.cmake
.. cmake-module:: ../../../cmake/libra/test/coverage.cmake

Packaging and ABI
-----------------

.. cmake-module:: ../../../cmake/libra/package/install-impl.cmake
.. cmake-module:: ../../../cmake/libra/package/deploy-impl.cmake
.. cmake-module:: ../../../cmake/libra/abi/check.cmake

Analysis
--------

.. cmake-module:: ../../../cmake/libra/analyze/analyze.cmake
.. cmake-module:: ../../../cmake/libra/analyze/utils.cmake
.. cmake-module:: ../../../cmake/libra/analyze/clang-check.cmake
.. cmake-module:: ../../../cmake/libra/analyze/clang-tidy.cmake
.. cmake-module:: ../../../cmake/libra/analyze/cppcheck.cmake

Formatting
----------

.. cmake-module:: ../../../cmake/libra/format/cmake-format.cmake
.. cmake-module:: ../../../cmake/libra/format/clang-format.cmake
.. cmake-module:: ../../../cmake/libra/format/format.cmake

Documentation
-------------

.. cmake-module:: ../../../cmake/libra/docs/doxygen.cmake
.. cmake-module:: ../../../cmake/libra/docs/clang.cmake
.. cmake-module:: ../../../cmake/libra/docs/sphinx.cmake

Versioning
----------

.. cmake-module:: ../../../cmake/libra/version-impl.cmake
