.. SPDX-License-Identifier: MIT

.. _cookbook/fpc-erl:

================================================
Precondition checking and event reporting levels
================================================

:cmake:variable:`LIBRA_FPC` (function precondition checking) and
:cmake:variable:`LIBRA_ERL` (event reporting level) let a build choose how much
checking and logging is compiled in. LIBRA only passes the choice to the
compiler as a define; what it means is up to your code. This page shows how
to wire that up.

What LIBRA passes
=================

For a value other than ``INHERIT``, every LIBRA target of the top-level
project gets a define whose value is a token:

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - Setting
     - Define
   * - ``-DLIBRA_FPC=ABORT``
     - ``-DLIBRA_FPC=LIBRA_FPC_ABORT``
   * - ``-DLIBRA_ERL=WARN``
     - ``-DLIBRA_ERL=LIBRA_ERL_WARN``

``INHERIT`` (the default for both) passes nothing.

Define the tokens
=================

LIBRA doesn't define ``LIBRA_FPC_ABORT``, ``LIBRA_ERL_WARN`` and the rest.
In the preprocessor an undefined name is ``0``, so until you define them,
``LIBRA_ERL == LIBRA_ERL_DEBUG`` is ``0 == 0`` for every level. Put the
definitions in a header everything includes, with ERL levels in increasing
order of verbosity:

.. code-block:: c

   /* myproject/config.h */
   #define LIBRA_FPC_NONE   0
   #define LIBRA_FPC_RETURN 1
   #define LIBRA_FPC_ABORT  2

   #define LIBRA_ERL_NONE   0
   #define LIBRA_ERL_FATAL  1
   #define LIBRA_ERL_ERROR  2
   #define LIBRA_ERL_WARN   3
   #define LIBRA_ERL_INFO   4
   #define LIBRA_ERL_DEBUG  5
   #define LIBRA_ERL_TRACE  6
   #define LIBRA_ERL_ALL    6   /* same as TRACE */

   /* What a build with neither set gets. */
   #ifndef LIBRA_FPC
   #define LIBRA_FPC LIBRA_FPC_ABORT
   #endif
   #ifndef LIBRA_ERL
   #define LIBRA_ERL LIBRA_ERL_ALL
   #endif

Then compare against them:

.. code-block:: c

   #if LIBRA_FPC == LIBRA_FPC_ABORT
   #define REQUIRE(cond) do { if (!(cond)) abort(); } while (0)
   #elif LIBRA_FPC == LIBRA_FPC_RETURN
   #define REQUIRE(cond) do { if (!(cond)) return; } while (0)
   #else
   #define REQUIRE(cond) ((void)0)
   #endif

   #if LIBRA_ERL >= LIBRA_ERL_DEBUG
   #define LOG_DEBUG(...) log_debug(__VA_ARGS__)
   #else
   #define LOG_DEBUG(...) ((void)0)
   #endif

Choose per preset
=================

Set the levels in each configure preset's ``cacheVariables``, e.g.
``"LIBRA_ERL": "ALL"`` for ``debug`` and ``"LIBRA_ERL": "WARN"`` for
``release``.

Across libraries
================

By default the define is ``PRIVATE``: it applies to your targets' own
sources only. With :cmake:variable:`LIBRA_FPC_EXPORT` /
:cmake:variable:`LIBRA_ERL_EXPORT` it is ``PUBLIC`` instead, so it travels
with your library to whatever links it, including through an installed
package's exported targets.

That is what ``INHERIT`` is for. A project left at ``INHERIT`` adds no define
of its own, so its code sees the value exported by the libraries it links.
If a project sets its own value *and* links a library that exports a
different one, the compiler sees two conflicting ``-DLIBRA_ERL=`` options;
use ``INHERIT`` in one of them.
