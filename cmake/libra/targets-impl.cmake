#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Internal helpers for targets.cmake. Not public API.

#[[.rst:
.. cmake:command:: _libra_define_export_symbol

  If NAME is a shared or module library, compile it with the project's export
  symbol defined; see :cmake:variable:`LIBRA_EXPORT_SYMBOL`. CMake defines
  <target>_EXPORTS by itself, but that differs for each of a project's
  libraries, so a header shared between them can't test for it. This matters
  for some component-based libraries.
]]
function(_libra_define_export_symbol NAME)
  get_target_property(_type ${NAME} TYPE)
  if(NOT _type MATCHES "^(SHARED|MODULE)_LIBRARY$")
    return()
  endif()

  if(DEFINED LIBRA_EXPORT_SYMBOL)
    set(_symbol "${LIBRA_EXPORT_SYMBOL}")
  else()
    string(MAKE_C_IDENTIFIER "${PROJECT_NAME}_EXPORTS" _symbol)
    string(TOUPPER "${_symbol}" _symbol)
  endif()

  if(_symbol)
    target_compile_definitions(${NAME} PRIVATE ${_symbol})
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_create_main_target

  Tests, test harnesses, negative compile tests, header stubs, fixed-DB
  analysis and ``apidoc-check-clang`` need the project's main target,
  :cmake:variable:`LIBRA_MAIN_TARGET`. When one of those features is on
  (:cmake:variable:`LIBRA_TESTS`, :cmake:variable:`LIBRA_ANALYSIS`,
  :cmake:variable:`LIBRA_DOCS`), this checks the target exists, failing with a
  clear message otherwise, and creates ``_libra_<project>_main``, an INTERFACE
  target those features use in its place:

  - a linkable library (STATIC, SHARED, OBJECT, INTERFACE) is linked, so its
    usage requirements travel transitively;
  - an executable or MODULE library can't be linked, so only its include
    directories and compile definitions are passed on.

  Sets ``_LIBRA_MAIN_USAGE`` in the caller's scope to the INTERFACE target, or
  to "" if no feature needs it.
]]
function(_libra_create_main_target)
  set(_LIBRA_MAIN_USAGE
      ""
      PARENT_SCOPE)
  if(NOT
     (LIBRA_TESTS
      OR LIBRA_ANALYSIS
      OR LIBRA_DOCS))
    return()
  endif()
  if(NOT TARGET ${LIBRA_MAIN_TARGET})
    libra_error(
      "LIBRA_TESTS, LIBRA_ANALYSIS and LIBRA_DOCS need the project's main "
      "target, LIBRA_MAIN_TARGET='${LIBRA_MAIN_TARGET}', which doesn't exist. "
      "Declare it in cmake/project-local.cmake with libra_add_library() or "
      "libra_add_executable(), or set LIBRA_MAIN_TARGET to the right target.")
  endif()

  set(_main _libra_${PROJECT_NAME}_main)
  if(NOT TARGET ${_main})
    add_library(${_main} INTERFACE)
    get_target_property(_type ${LIBRA_MAIN_TARGET} TYPE)
    if(_type MATCHES "^(EXECUTABLE|MODULE_LIBRARY)$")
      target_include_directories(
        ${_main}
        INTERFACE $<TARGET_PROPERTY:${LIBRA_MAIN_TARGET},INCLUDE_DIRECTORIES>)
      target_compile_definitions(
        ${_main}
        INTERFACE $<TARGET_PROPERTY:${LIBRA_MAIN_TARGET},COMPILE_DEFINITIONS>)
    else()
      target_link_libraries(${_main} INTERFACE ${LIBRA_MAIN_TARGET})
    endif()
  endif()
  set(_LIBRA_MAIN_USAGE
      ${_main}
      PARENT_SCOPE)
endfunction()
