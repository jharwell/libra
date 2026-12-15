.. SPDX-License-Identifier: MIT

.. _cli/reference/package:

package
=======

Configure (if needed), build, and create distributable packages with
CPack.

.. code-block:: bash

   clibra package --preset release

``clibra package`` builds the ``package`` target for the resolved preset.
That target exists only when the project calls
:cmake:command:`libra_configure_cpack` in ``cmake/project-local.cmake``;
the generators it is given (e.g. ``DEB``, ``RPM``, ``TGZ``) decide which
packages are produced. Packages are written to the build directory.

There is no per-command default preset: give ``--preset`` or set a user
default with :ref:`cli/reference/preset`.

Configure-time defines
----------------------

As with :ref:`cli/reference/build`, ``-D VAR=VALUE`` values are applied
only when a configure runs; with an existing build directory, pass
``--reconfigure`` or ``--fresh`` too, or the command aborts.

CMake equivalent
----------------

.. code-block:: bash

   cmake --preset <name> [-D VAR=VALUE ...]     # if not configured yet
   cmake --build --preset <name> --target package

Flag reference
--------------

.. include:: ../../../_generated/package.md
   :parser: myst_parser.sphinx_
