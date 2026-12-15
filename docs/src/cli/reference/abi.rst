.. SPDX-License-Identifier: MIT

.. _cli/reference/abi:

abi
===

Configure (if needed), then write or check the ABI baselines of the
project's shared libraries.

.. code-block:: bash

   clibra abi dump                       # write baselines (at a release)
   clibra abi check                      # compare against the baselines
   clibra abi --target mylib check       # one library

``clibra abi`` drives the :ref:`ABI targets <reference/targets/abi>`. The
resolved preset must have :cmake:variable:`LIBRA_ABI` enabled, and
libabigail's ``abidw``/``abidiff`` must have been found at configure time;
otherwise ``clibra`` stops with the reason before building anything. When
no preset is given and no user default is set, the ``abi`` preset is used.

Subcommands
-----------

``dump``
   Builds ``abi-dump``: writes each shared library's ABI to
   ``abi/<lib>-v<PROJECT_VERSION>.abi``. Run it when releasing and commit the
   files.

``check``
   Builds ``abi-check``: compares each shared library with its baseline and
   fails on an incompatible change unless the SOVERSION was bumped.

``--target <lib>`` restricts either subcommand to one library
(``abi-dump-<lib>`` / ``abi-check-<lib>``). It is an option of ``abi``
itself, so it goes before the subcommand. ``--keep-going`` can go anywhere.

Configure-time defines
----------------------

As with :ref:`cli/reference/build`, ``-D VAR=VALUE`` values are applied
only when a configure runs; with an existing build directory, pass
``--reconfigure`` or ``--fresh`` too, or the command aborts.

CMake equivalent
----------------

.. code-block:: bash

   cmake --preset <name>                        # if not configured yet
   cmake --build --preset <name> --target abi-dump
   cmake --build --preset <name> --target abi-check
   cmake --build --preset <name> --target abi-check-<lib>

Flag reference
--------------

.. include:: ../../../_generated/abi.md
   :parser: myst_parser.sphinx_
