.. SPDX-License-Identifier: MIT

.. _cookbook/packaging:

========================
Packaging and Installing
========================

This guide covers how to configure a LIBRA project for installation and
packaging — making your library consumable by other CMake projects via
:cmake:command:`find_package`, generating distributable packages (``.deb``, ``.rpm``,
archives), and optionally exposing components so downstream projects can
request only what they need.

All functions described here are only available when
:cmake:variable:`LIBRA_DRIVER` is ``SELF``. For the full function reference
see :ref:`reference/project-local/packaging`.

.. _cookbook/packaging/install:

Basic installation
==================

The minimum setup to make your library installable and usable with
:cmake:command:`find_package` is two calls in ``cmake/project-local.cmake``:

.. code-block:: cmake

   libra_configure_exports(mylib)
   libra_install_target(mylib)

After ``cmake --build . --target install``, downstream projects can use:

.. code-block:: cmake

   find_package(mylib REQUIRED)
   target_link_libraries(their_target PRIVATE mylib::mylib)

**Required: config.cmake.in template**

:cmake:command:`libra_configure_exports` requires a template at
``cmake/config.cmake.in``. A minimal template for a library with no
dependencies:

.. code-block::

   @PACKAGE_INIT@

   include("${CMAKE_CURRENT_LIST_DIR}/mylib-exports.cmake")
   check_required_components(mylib)

If your library depends on other packages, add :cmake:command:`find_dependency` calls
before the ``include()``:

.. code-block::

   @PACKAGE_INIT@

   include(CMakeFindDependencyMacro)
   find_dependency(fmt REQUIRED)
   find_dependency(spdlog REQUIRED)

   include("${CMAKE_CURRENT_LIST_DIR}/mylib-exports.cmake")
   check_required_components(mylib)

.. NOTE::

   Do **not** add :cmake:command:`find_dependency` for header-only dependencies passed
   directly to :cmake:command:`libra_configure_exports` — this causes an
   infinite loop when :cmake:command:`find_package` is called.

.. _cookbook/packaging/headers:

Header-only libraries
=====================

For a header-only library there is no compiled target to install:

.. code-block:: cmake

   libra_configure_exports(mylib)
   libra_install_headers(${PROJECT_SOURCE_DIR}/include)

The ``cmake/config.cmake.in`` for a header-only library sets up the include
path rather than importing exported targets:

.. code-block::

   @PACKAGE_INIT@

   set_and_check(mylib)
   check_required_components(mylib)

.. _cookbook/packaging/cmake-modules:

Installing CMake modules
========================

If your project ships reusable ``.cmake`` modules for downstream projects,
install them alongside the config file:

.. code-block:: cmake

   libra_install_cmake_modules(mylib cmake/modules)         # whole directory
   libra_install_cmake_modules(mylib cmake/MyHelpers.cmake) # individual file

Installed modules land in :cmake:variable:`CMAKE_INSTALL_LIBDIR`\ ``/cmake/mylib/`` and are
accessible to downstream projects after ``find_package(mylib)``.

.. _cookbook/packaging/components:

Components
==========

Components let downstream projects request only a subset of your library:

.. code-block:: cmake

   find_package(mylib REQUIRED COMPONENTS networking serialization)

**Choosing a strategy**

LIBRA offers :cmake:command:`libra_add_component_library`, which builds a
separate ``mylib_<component>`` library target for each component. Useful when
setting components are large, optional, or have distinct link dependencies;
downstream projects link ``mylib_networking`` explicitly.

.. code-block:: cmake

   libra_add_component_library(
     TARGET    mylib  COMPONENT networking
     SOURCES   ${ALL_SRC}  REGEX "src/net/.*\\.cpp")

   libra_add_component_library(
     TARGET    mylib  COMPONENT serialization
     SOURCES   ${ALL_SRC}  REGEX "src/serial/.*\\.cpp")

   # Downstream:
   # find_package(mylib REQUIRED COMPONENTS networking)
   # target_link_libraries(their_target PRIVATE mylib_networking)

**Wiring up config.cmake.in**

Whichever strategy you use, call :cmake:command:`libra_check_components` at
the end of ``cmake/config.cmake.in`` so missing required components produce a
clear error at :cmake:command:`find_package` time:

.. code-block::

   @PACKAGE_INIT@

   include("${CMAKE_CURRENT_LIST_DIR}/mylib-exports.cmake")

   libra_add_component_library(TARGET mylib COMPONENT networking ...)
   libra_add_component_library(TARGET mylib COMPONENT serialization ...)

   libra_check_components(mylib)

.. _cookbook/packaging/abi:

Shared library ABI
==================

Consumers of a shared library link against its ABI: the exported symbols, the
types they use, and the SONAME. A minimal setup to control and check it, in
``cmake/project-local.cmake``:

.. code-block:: cmake

   set(LIBRA_VISIBILITY HIDDEN)  # export only what's marked
   set(LIBRA_SOVERSION 1)        # libmylib.so.1; bump on ABI breaks

with the public API marked by an export macro keyed on
:cmake:variable:`LIBRA_EXPORT_SYMBOL`, e.g. in ``include/mylib/api.hpp``:

.. code-block:: cpp

   #if defined(MYLIB_EXPORTS)
   #define MYLIB_API __attribute__((visibility("default")))
   #else
   #define MYLIB_API
   #endif

   class MYLIB_API Writer { ... };   // exports all its members
   MYLIB_API int mylib_version();

Then, in CI:

.. code-block:: bash

   cmake -DLIBRA_NO_UNDEFINED=ON -DLIBRA_ABI=ON ..
   make abi-check

with a baseline from the last release committed under ``abi/`` (``make
abi-dump``). ``abi-check`` fails when the ABI changes incompatibly and
:cmake:variable:`LIBRA_SOVERSION` wasn't bumped; see
:ref:`reference/targets/abi`.

.. _cookbook/packaging/cpack:

Generating packages
===================

LIBRA wraps CPack to generate distributable packages via
``cmake --build . --target package``. Add this to ``cmake/project-local.cmake``
after your target definitions:

.. code-block:: cmake

   libra_configure_cpack(
     "DEB;RPM;TGZ"
     "A short one-line summary of mylib"
     "Longer description of what mylib does."
     "Your Name or Organisation"
     "https://example.com/mylib"
     "Your Name <you@example.com>")

Then build packages:

.. code-block:: bash

   cmake --preset release
   cmake --build --preset release --target package

Packages land in the build directory. Filename format per generator:

- **DEB**: ``<n>_<version>_<arch>.deb``
- **RPM**: ``<n>-<version>-<release>.<arch>.rpm``
- **TGZ/ZIP/etc.**: ``<n>-<version>-<arch>.<ext>``

**Overriding CPack variables**

``libra_configure_cpack()`` sets only what its arguments supply and what LIBRA
wants to differ from CPack's own defaults; everything else (package name and
version, DEB section and priority, RPM release, ...) is left to
:cmake:module:`CPack` and its generators. Every variable it sets is a default:
set it *before* the call and your value is kept. It sets:

- from the arguments: :cmake:variable:`CPACK_GENERATOR`,
  :cmake:variable:`CPACK_PACKAGE_DESCRIPTION_SUMMARY`,
  :cmake:variable:`CPACK_PACKAGE_DESCRIPTION`,
  :cmake:variable:`CPACK_PACKAGE_VENDOR`, :cmake:variable:`CPACK_PACKAGE_CONTACT`,
  :cmake:variable:`CPACK_PACKAGE_HOMEPAGE_URL`, and for RPM
  :cmake:variable:`CPACK_RPM_PACKAGE_URL` and
  :cmake:variable:`CPACK_RPM_PACKAGE_DESCRIPTION`;
- :cmake:variable:`CPACK_RESOURCE_FILE_LICENSE` and
  :cmake:variable:`CPACK_RESOURCE_FILE_README` (see below);
- :cmake:variable:`CPACK_INSTALL_DEFAULT_DIRECTORY_PERMISSIONS`, so
  directories are ``0755``;
- DEB: :cmake:variable:`CPACK_DEBIAN_FILE_NAME` (``DEB-DEFAULT``),
  :cmake:variable:`CPACK_DEBIAN_PACKAGE_SHLIBDEPS`,
  :cmake:variable:`CPACK_DEBIAN_PACKAGE_GENERATE_SHLIBS` and
  :cmake:variable:`CPACK_DEBIAN_PACKAGE_CONTROL_STRICT_PERMISSION` (all on);
- RPM: :cmake:variable:`CPACK_RPM_FILE_NAME` (``RPM-DEFAULT``),
  :cmake:variable:`CPACK_RPM_PACKAGE_GROUP` (``Development/Libraries``),
  :cmake:variable:`CPACK_RPM_PACKAGE_LICENSE` (detected, see below) and
  :cmake:variable:`CPACK_RPM_EXCLUDE_FROM_AUTO_FILELIST_ADDITION` (the
  ``/usr/local`` directories).

For example:

.. code-block:: cmake

   set(CPACK_PACKAGE_INSTALL_DIRECTORY /opt/mylib)
   set(CPACK_DEBIAN_PACKAGE_SECTION "libs")
   set(CPACK_RPM_PACKAGE_LICENSE "MIT")

   libra_configure_cpack(...)

The license file is the first (alphabetically) of ``LICENSE*`` and
``COPYING*`` in the project's source directory; the README is the first
``README*``. License auto-detection recognises MIT, Apache-2.0 and BSD. For
anything else, including GPL-family licenses, set :cmake:variable:`CPACK_RPM_PACKAGE_LICENSE`
yourself; otherwise a warning is emitted and ``"Unknown"`` is used.

.. NOTE::

   ``libra_configure_cpack()`` is a CMake ``macro``, not a function, so
   ``CPACK_*`` variables propagate to the calling scope as required by CPack.
   Call it from the top level of ``project-local.cmake``, not from inside a
   function.

.. _cookbook/packaging/full-example:

Full example
============

A complete ``cmake/project-local.cmake`` for a library with components,
installation, and packaging:

.. code-block:: cmake

   # ── Components ─────────────────────────────────────────────────────────────
   libra_add_component_library(
     TARGET    ${PROJECT_NAME}  COMPONENT networking
     SOURCES   ${${PROJECT_NAME}_CXX_SRC}
     REGEX     "src/net/.*\\.cpp")

   libra_add_component_library(
     TARGET    ${PROJECT_NAME}  COMPONENT serialization
     SOURCES   ${${PROJECT_NAME}_CXX_SRC}
     REGEX     "src/serial/.*\\.cpp")

   # ── Main target ────────────────────────────────────────────────────────────
   libra_add_library(${PROJECT_NAME} ${${PROJECT_NAME}_CXX_SRC})

   # ── Installation ───────────────────────────────────────────────────────────
   libra_configure_exports(${PROJECT_NAME})

   libra_install_target(${PROJECT_NAME})

   libra_install_cmake_modules(${PROJECT_NAME} cmake/modules)

   libra_install_copyright(${PROJECT_NAME} ${PROJECT_SOURCE_DIR}/LICENSE)

   # ── Packaging ──────────────────────────────────────────────────────────────
   libra_configure_cpack(
     "DEB;TGZ"
     "One-line summary"
     "Full description."
     "Your Organisation"
     "https://example.com/${PROJECT_NAME}"
     "maintainer@example.com")
