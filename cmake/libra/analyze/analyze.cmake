#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
include(libra/analyze/cppcheck)
include(libra/analyze/clang-tidy)
include(libra/analyze/clang-check)
include(libra/analyze/utils)
include(libra/messaging)
include(libra/utils)

#[[.rst:
.. cmake:command:: _libra_register_code_checkers

  Registers all code-checking analysis tools (distinct from documentation
  checking analysis tools). Currently this is:

  - cppcheck. Operates on sources and stubs.
  - clang-tidy. Operates on sources, headers, and stubs.
  - clang-check. Operates on sources and stubs.

  :param TARGET: The name of the target {sources,headers,stubs} are attached to.

  :param SRCS: Source files for checkers to check.

  :param HEADERS: Header files for checkers to check.

  :param STUBS: Stub C/C++ files which include a single header for checkers to
   check. Used to check headers which aren't included in any source file and
   thus don't have compdb entries.
]]
function(
  _libra_register_code_checkers
  TARGET
  SRCS
  HEADERS
  STUBS)
  list(APPEND CMAKE_MESSAGE_INDENT " ")
  if("${SRCS}" STREQUAL "" AND "${STUBS}" STREQUAL "")
    libra_error("No source files passed--misconfiguration?")
  endif()

  add_custom_target(analyze)

  set_target_properties(analyze PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                           EXCLUDE_FROM_ALL 1)

  _libra_register_checker_cppcheck(${TARGET} ${SRCS} ${STUBS})
  _libra_register_custom_target(analyze-cppcheck LIBRA_ANALYSIS
                                cppcheck_EXECUTABLE)

  if(NOT LIBRA_CLANG_TIDY_CATEGORIES)
    set(LIBRA_CLANG_TIDY_CATEGORIES ${LIBRA_CLANG_TIDY_CATEGORIES_DEFAULT})
  endif()
  _libra_register_checker_clang_tidy(${TARGET} "${SRCS}" "${HEADERS}"
                                     "${STUBS}")
  _libra_register_custom_target(analyze-clang-tidy LIBRA_ANALYSIS
                                clang_tidy_EXECUTABLE)
  _libra_register_custom_target(fix-clang-tidy LIBRA_ANALYSIS
                                clang_tidy_EXECUTABLE)

  foreach(c ${LIBRA_CLANG_TIDY_CATEGORIES})
    _libra_register_custom_target(analyze-clang-tidy-${c} LIBRA_ANALYSIS
                                  clang_tidy_EXECUTABLE)
    _libra_register_custom_target(fix-clang-tidy-${c} LIBRA_ANALYSIS
                                  clang_tidy_EXECUTABLE)
  endforeach()

  _libra_register_checker_clang_check(${TARGET} ${SRCS} ${STUBS})
  _libra_register_custom_target(analyze-clang-check LIBRA_ANALYSIS
                                clang_check_EXECUTABLE)
  _libra_register_custom_target(fix-clang-check LIBRA_ANALYSIS
                                clang_check_EXECUTABLE)

  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_register_code_fixers

  Registers all code-fixing analysis tools. Currently this is:

  - clang-tidy
  - clang-check

  Fixing is limited to source files because fixing with raw header files and/or
  stubs is not very reliable.

  :param TARGET: The name of the target {sources,headers,stubs} are attached to.

  :param SRCS: Source files for checkers to check.

]]
function(_libra_register_code_fixers TARGET SRCS)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  add_custom_target(fix)

  set_target_properties(fix PROPERTIES EXCLUDE_FROM_DEFAULT_BUILD 1
                                       EXCLUDE_FROM_ALL 1)

  _libra_register_fixer_clang_tidy(${TARGET} "${SRCS}")
  _libra_register_fixer_clang_check(${TARGET} "${SRCS}")
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_project_include_dirs

  Collect the include directories of the top-level project's registered targets
  (public ones from :cmake:prop_tgt:`INTERFACE_INCLUDE_DIRECTORIES`, plus the private
  :cmake:prop_tgt:`INCLUDE_DIRECTORIES` of executables), normalized with
  :cmake:command:`_libra_normalize_includes`.

  :param RET: Name of the variable in the caller's scope to set.
]]
function(_libra_project_include_dirs RET)
  set(_dirs)
  foreach(_t ${_LIBRA_TARGETS})
    if(NOT TARGET ${_t} OR NOT "${_LIBRA_TARGET_OWNER_${_t}}" STREQUAL
                           "${PROJECT_NAME}")
      continue()
    endif()
    get_target_property(_type ${_t} TYPE)
    get_target_property(_iface ${_t} INTERFACE_INCLUDE_DIRECTORIES)
    if(_iface)
      list(APPEND _dirs ${_iface})
    endif()
    if(_type STREQUAL "EXECUTABLE")
      get_target_property(_priv ${_t} INCLUDE_DIRECTORIES)
      if(_priv)
        list(APPEND _dirs ${_priv})
      endif()
    endif()
  endforeach()
  _libra_normalize_includes("${_dirs}" _normalized)
  set(${RET}
      ${_normalized}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_header_stubs

  Generate stub translation units for public headers that no source file
  includes, and delete stale stubs from earlier configures.

  A header needs a stub if no ``.c``/``.cpp`` file of the project includes it.
  Each header is considered under the include directory it lives in, and is
  "included" if some source has an ``#include`` whose path equals the header's
  path relative to that directory, or ends with ``/`` plus it. Paths are
  compared as strings, so headers under directories like ``c++/`` work. Each
  source file is read once.

  Each stub contains a single ``#include`` of its header, written as consumers
  would write it, so missing self-containment or include-order bugs show up as
  real errors. Stubs are only rewritten when the header is newer, to avoid
  spurious rebuilds. The stub extension follows
  :cmake:variable:`LIBRA_ANALYSIS_LANGUAGE`.

  This replaces deleting the stub directory on every configure, which would
  invalidate every stub object and force a full recompile before each analysis
  run; a ``--fresh`` configure cleans up naturally.

  :param INCLUDE_DIRS: Public include directories (from
   :cmake:command:`_libra_project_include_dirs`).

  :param STUB_DIR: Directory the stubs are written to.

  :param STUBS_VAR: Name of the variable in the caller's scope that receives the
   list of stub files.
]]
function(_libra_header_stubs INCLUDE_DIRS STUB_DIR STUBS_VAR)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  if("${LIBRA_ANALYSIS_LANGUAGE}" STREQUAL "C")
    set(_STUB_EXT "c")
  else()
    set(_STUB_EXT "cpp")
  endif()

  # Every #include path written in the project's sources, read once.
  set(_included)
  foreach(_src IN LISTS ${PROJECT_NAME}_C_SRC ${PROJECT_NAME}_CXX_SRC)
    file(STRINGS "${_src}" _lines REGEX "^[ \t]*#[ \t]*include")
    foreach(_line IN LISTS _lines)
      if(_line MATCHES "#[ \t]*include[ \t]*[<\"]([^>\"]+)[>\"]")
        list(APPEND _included "${CMAKE_MATCH_1}")
      endif()
    endforeach()
  endforeach()
  list(REMOVE_DUPLICATES _included)

  set(_stubs)
  set(_skipped 0)
  foreach(_header IN LISTS ${PROJECT_NAME}_C_HEADERS
                           ${PROJECT_NAME}_CXX_HEADERS)
    # The include directory the header lives in, if any.
    set(_rel "")
    foreach(_dir IN LISTS INCLUDE_DIRS)
      string(LENGTH "${_dir}/" _dlen)
      string(SUBSTRING "${_header}" 0 ${_dlen} _prefix)
      if(_prefix STREQUAL "${_dir}/")
        file(RELATIVE_PATH _rel "${_dir}" "${_header}")
        break()
      endif()
    endforeach()
    if(_rel STREQUAL "")
      continue()
    endif()

    set(_covered NO)
    foreach(_inc IN LISTS _included)
      if(_inc STREQUAL _rel)
        set(_covered YES)
        break()
      endif()
      string(LENGTH "/${_rel}" _rlen)
      string(LENGTH "${_inc}" _ilen)
      if(_ilen GREATER _rlen)
        math(EXPR _start "${_ilen} - ${_rlen}")
        string(SUBSTRING "${_inc}" ${_start} -1 _tail)
        if(_tail STREQUAL "/${_rel}")
          set(_covered YES)
          break()
        endif()
      endif()
    endforeach()
    if(_covered)
      math(EXPR _skipped "${_skipped} + 1")
      continue()
    endif()

    string(REPLACE "/" "__" _name "${_rel}")
    string(REPLACE "." "_" _name "${_name}")
    set(_stub "${STUB_DIR}/${_name}.${_STUB_EXT}")
    if(NOT EXISTS "${_stub}" OR "${_header}" IS_NEWER_THAN "${_stub}")
      libra_message(STATUS "Generated header stub for <${_rel}>")
      file(WRITE "${_stub}" "/* Auto-generated by libra -- DO NOT EDIT */\n"
                            "#include <${_rel}>\n")
    endif()
    list(APPEND _stubs "${_stub}")
  endforeach()
  list(REMOVE_DUPLICATES _stubs)

  # Remove stubs for headers that are gone or now included somewhere.
  file(GLOB _existing "${STUB_DIR}/*.c" "${STUB_DIR}/*.cpp")
  foreach(_e IN LISTS _existing)
    if(NOT "${_e}" IN_LIST _stubs)
      libra_message(STATUS "Removing stale stub: ${_e}")
      file(REMOVE "${_e}")
    endif()
  endforeach()

  list(LENGTH _stubs _count)
  libra_message(
    STATUS
    "Header stubs: ${_count} generated, ${_skipped} skipped (covered by .${_STUB_EXT} TUs)"
  )
  set(${STUBS_VAR}
      ${_stubs}
      PARENT_SCOPE)
  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_normalize_includes

  Normalize a list of includes for the purposes of stub file generation.

  - Strip BUILD_INTERFACE genex, since we only want the actual dir
  - Ignore INSTALL_INTERFACE dirs

  After the above, remove duplicates.
]]
function(_libra_normalize_includes INCLUDES OUTVAR)
  set(_normalized "")
  foreach(_dir IN LISTS INCLUDES)
    if(_dir MATCHES "^\\$<BUILD_INTERFACE:(.+)>$")
      # Unwrap BUILD_INTERFACE -- plain path is what analysis tools need
      list(APPEND _normalized "${CMAKE_MATCH_1}")
    elseif(_dir MATCHES "^\\$<INSTALL_INTERFACE:")
      # Skip -- not meaningful at build time for analysis
    elseif(_dir MATCHES "^\\$<")
      # Other genex -- keep as-is, can't resolve at configure time
      list(APPEND _normalized "${_dir}")
    else()
      list(APPEND _normalized "${_dir}")
    endif()
  endforeach()
  list(REMOVE_DUPLICATES _normalized)
  set(${OUTVAR}
      ${_normalized}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_find_code_analyzers

  Finds acceptable versions of all analysis tools libra uses for analyze code.

  Currently this is:

  - clang-tidy
  - clang-check
  - cppcheck
]]
function(_libra_find_code_analyzers)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  # clang-tidy
  # The unversioned name first: it's normally the newest. Versioned
  # names are fallbacks for installs that only provide those.
  find_program(
    clang_tidy_EXECUTABLE
    NAMES clang-tidy
          clang-tidy-21
          clang-tidy-20
          clang-tidy-19
          clang-tidy-18
          clang-tidy-17
          clang-tidy
    PATHS "${clang_tidy_DIR}")
  if(NOT clang_tidy_EXECUTABLE)
    libra_message(STATUS "clang-tidy [disabled=notfound]")
  endif()

  # cppcheck
  find_program(
    cppcheck_EXECUTABLE
    NAMES cppcheck
    PATHS "${cppcheck_DIR}" "$ENV{CPPCHECK_DIR}")

  if(NOT cppcheck_EXECUTABLE)
    libra_message(STATUS "cppcheck [disabled=notfound]")
  endif()

  # clang-check
  # The unversioned name first: it's normally the newest. Versioned
  # names are fallbacks for installs that only provide those.
  find_program(
    clang_check_EXECUTABLE
    NAMES clang-check
          clang-check-21
          clang-check-20
          clang-check-19
          clang-check-18
          clang-check-17
          clang-check
    PATHS "${clang_check_DIR}")

  if(NOT clang_check_EXECUTABLE)
    libra_message(STATUS "clang-check [disabled=notfound]")
  endif()

  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

#[[.rst:
.. cmake:command:: _libra_find_apidoc_analyzers

  Finds acceptable versions of all analysis tools libra uses for analyze
  documentation.

  Currently this is:

  - clang
  - doxygen
]]
function(_libra_find_apidoc_analyzers)
  list(APPEND CMAKE_MESSAGE_INDENT " ")

  # clang
  # The unversioned name first: it's normally the newest. Versioned
  # names are fallbacks for installs that only provide those.
  find_program(
    clang_EXECUTABLE
    NAMES clang-21
          clang-20
          clang-19
          clang-18
          clang-17
          clang
    PATHS "${clang_DIR}")

  if(NOT clang_EXECUTABLE)
    libra_message(STATUS "clang [disabled=notfound]")
  endif()

  list(POP_BACK CMAKE_MESSAGE_INDENT)
endfunction()

if(LIBRA_ANALYSIS AND CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  # Default here, at directory scope, so both the checker and the fixer
  # registration see it.
  if(NOT LIBRA_CLANG_TIDY_CATEGORIES)
    set(LIBRA_CLANG_TIDY_CATEGORIES ${LIBRA_CLANG_TIDY_CATEGORIES_DEFAULT})
  endif()

  _libra_calculate_srcs("STATIC_ANALYSIS" ${PROJECT_NAME}_ANALYSIS_SRC
                        ${PROJECT_NAME}_ANALYSIS_HEADERS)

  # Should not be needed, but just for safety
  if("${LIBRA_DRIVER}" MATCHES "CONAN")
    list(
      FILTER
      ${PROJECT_NAME}_ANALYSIS_SRC
      EXCLUDE
      REGEX
      "\\.conan2")
    list(
      FILTER
      ${PROJECT_NAME}_ANALYSIS_HEADERS
      EXCLUDE
      REGEX
      "\\.conan2")
  endif()

  set(STUB_DIR "${CMAKE_BINARY_DIR}/libra_header_stubs")
  file(MAKE_DIRECTORY "${STUB_DIR}")
  _libra_project_include_dirs(_libra_analysis_incdirs)
  _libra_header_stubs("${_libra_analysis_incdirs}" "${STUB_DIR}"
                      ${PROJECT_NAME}_ANALYSIS_STUBS)

  if(${PROJECT_NAME}_ANALYSIS_STUBS)
    # Stubs get compdb entries and --header-filter picks up their headers. A
    # plain add_library: the stubs aren't a LIBRA target, so they don't join the
    # registry or get SOVERSION/visibility/export handling.
    add_library(_${PROJECT_NAME}_analysis_stubs OBJECT
                EXCLUDE_FROM_ALL ${${PROJECT_NAME}_ANALYSIS_STUBS})
    _libra_configure_standard(_${PROJECT_NAME}_analysis_stubs)
    target_link_libraries(_${PROJECT_NAME}_analysis_stubs
                          PRIVATE ${_LIBRA_MAIN_USAGE})
  endif()
  list(LENGTH ${PROJECT_NAME}_ANALYSIS_STUBS STUBS_LEN)
  list(LENGTH ${PROJECT_NAME}_ANALYSIS_SRC SRC_LEN)

  if(STUBS_LEN EQUAL 0 AND SRC_LEN EQUAL 0)
    libra_message(
      WARNING
      "LIBRA_ANALYSIS: no ${LIBRA_ANALYSIS_LANGUAGE} sources or public headers "
      "to analyze; no analysis targets created")
  else()
    libra_message(STATUS
                  "Registering ${STUBS_LEN}+${SRC_LEN} stubs+source files")

    # Find tools
    _libra_find_code_analyzers()

    # Configure checking tools
    libra_message(STATUS "Enabling analysis tools: checkers")
    _libra_register_code_checkers(
      ${_LIBRA_MAIN_USAGE} "${${PROJECT_NAME}_ANALYSIS_SRC}"
      "${${PROJECT_NAME}_ANALYSIS_HEADERS}" "${${PROJECT_NAME}_ANALYSIS_STUBS}")

    # Configure fixing tools
    libra_message(STATUS "Enabling analysis tools: fixers")
    _libra_register_code_fixers(${_LIBRA_MAIN_USAGE}
                                "${${PROJECT_NAME}_ANALYSIS_SRC}")
    _libra_register_custom_target(analyze LIBRA_ANALYSIS NONE)
    _libra_register_custom_target(fix LIBRA_ANALYSIS NONE)
  endif()
endif()
