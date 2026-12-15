.. SPDX-License-Identifier: MIT

.. _cli/reference/install:

install
=======

Configure (if needed), build, and install the project.

.. code-block:: bash

   clibra install --preset release

``clibra install`` runs the ``install`` target for the resolved preset.
Like :ref:`cli/reference/build`, it configures automatically when the
build directory is absent and otherwise builds incrementally. The install
destination is the preset's :cmake:variable:`CMAKE_INSTALL_PREFIX`.

Configure-time defines
----------------------

``-D VAR=VALUE`` values are forwarded to the configure step, but only when
a configure actually runs. If the build directory already exists and
neither ``--reconfigure`` nor ``--fresh`` is given, passing ``-D`` values
is treated as a configuration error and the command aborts rather than
silently ignoring them.

LTO
---

``clibra`` has no LTO flag. Turn LTO on through the preset's
``cacheVariables`` or with a define:

.. code-block:: bash

   clibra install --preset release --reconfigure -DLIBRA_LTO=ON

See :cmake:variable:`LIBRA_LTO`.

CMake equivalent
----------------

Cold start (no build directory):

.. code-block:: bash

   cmake --preset <name> [-D VAR=VALUE ...]
   cmake --build --preset <name> --target install

Incremental:

.. code-block:: bash

   cmake --build --preset <name> --target install

Flag reference
--------------

.. include:: ../../../_generated/install.md
   :parser: myst_parser.sphinx_
