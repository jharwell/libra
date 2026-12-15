#
# Copyright 2022 John Harwell, All rights reserved.
#
# SPDX-License-Identifier:  MIT
#
include(libra/test/negative)

#[[.rst:
.. cmake:command:: _libra_set_policy

  Set a CMake policy if that policy exists in the running CMake version.
  Silently does nothing if the policy is unknown, making it safe to use
  forward-compatibility guards without version checks at the call site.

  :param POL: The policy identifier, e.g. :cmake:policy:`CMP0077`.
  :param VAL: The value to set: ``NEW`` or ``OLD``.
]]
function(_libra_set_policy POL VAL)

  if(POLICY ${POL})
    cmake_policy(SET ${POL} ${VAL})
  endif()

endfunction(_libra_set_policy)

#[[.rst:
.. cmake:command:: _libra_list_extract

  Extract elements from a list that match a given regular expression.

  :param OUTPUT: Name of the variable in the caller's scope that receives the
   list of matching elements. Existing contents are preserved; matches are
   appended.
  :param REGEX: Regular expression passed to CMake's ``MATCHES`` operator.
  :param ARGN: The list of elements to filter (passed as additional positional
   arguments).

  Example::

    _libra_list_extract(MY_HEADERS "\\.hpp$" ${ALL_FILES})
]]
function(_libra_list_extract OUTPUT REGEX)
  foreach(FILENAME ${ARGN})
    if(${FILENAME} MATCHES "${REGEX}")
      list(APPEND ${OUTPUT} ${FILENAME})
    endif()
  endforeach()

  set(${OUTPUT}
      ${${OUTPUT}}
      PARENT_SCOPE)

endfunction(_libra_list_extract)

#[[.rst:
.. cmake:command:: _libra_dual_scope_set

  Set a variable to the same value in both the current scope and the immediate
  parent scope. Useful inside macros (which share scope with the caller) when
  you also need the variable to be visible after the macro returns into a
  function's parent.

  :param name: Name of the variable to set.
  :param value: Value to assign.
]]
macro(_libra_dual_scope_set name value)
  set(${name}
      "${value}"
      PARENT_SCOPE)
  set(${name} "${value}")
endmacro()

#[[.rst:
.. cmake:command:: _libra_calculate_srcs

  Populate source and header lists for a given build purpose by inspecting the
  project's language and the well-known ``${PROJECT_NAME}_<LANG>_SRC`` /
  ``${PROJECT_NAME}_<LANG>_HEADERS`` variables.  Files whose extension matches
  any entry in ``_LIBRA_NEGATIVE_EXTENSIONS`` are silently excluded (they are
  intentional negative-compilation tests and must not be analysed or built
  normally).

  The macro sets ``SRCS_RET`` and ``HEADERS_RET`` in the caller's scope.

  :param SOURCE: Purpose token that controls which sources are included.
   Pass ``APIDOC`` to restrict to non-test sources; any other value includes
   test sources as well.

  :param SRCS_RET: Name of the variable that receives the filtered source list.

  :param HEADERS_RET: Name of the variable that receives the header list.
]]
macro(_libra_calculate_srcs SOURCE SRCS_RET HEADERS_RET)
  libra_message(STATUS "Calculating sources for ${SOURCE}")

  list(APPEND CMAKE_MESSAGE_INDENT " ")

  if(NOT LIBRA_ANALYSIS_LANGUAGE)
    set(LIBRA_ANALYSIS_LANGUAGE ${LIBRA_ANALYSIS_LANGUAGE_DEFAULT})
  endif()

  if("${SOURCE}" STREQUAL "FORMATTING")
    libra_message(STATUS "Use languages C and C++ for formatting")
  elseif("${LIBRA_ANALYSIS_LANGUAGE}" STREQUAL "C")
    libra_message(STATUS "Use language C for analysis")
  else()
    libra_message(STATUS "Use language C++ for analysis")
  endif()

  if("${SOURCE}" STREQUAL "FORMATTING")
    # Formatting covers every C and C++ file, whatever the analysis language.
    set(CANDIDATE_SRCS
        ${${PROJECT_NAME}_C_SRC} ${${PROJECT_NAME}_C_TESTS_SRC}
        ${${PROJECT_NAME}_CXX_SRC} ${${PROJECT_NAME}_CXX_TESTS_SRC})
    set(CANDIDATE_HEADERS
        ${${PROJECT_NAME}_C_HEADERS} ${${PROJECT_NAME}_CXX_HEADERS}
        ${${PROJECT_NAME}_C_TESTS_HEADERS} ${${PROJECT_NAME}_CXX_TESTS_HEADERS})
    list(REMOVE_DUPLICATES CANDIDATE_SRCS)
    list(REMOVE_DUPLICATES CANDIDATE_HEADERS)
  elseif("${LIBRA_ANALYSIS_LANGUAGE}" STREQUAL "C")
    if("${SOURCE}" STREQUAL "APIDOC")
      set(CANDIDATE_SRCS ${${PROJECT_NAME}_C_SRC})
      set(CANDIDATE_HEADERS ${${PROJECT_NAME}_C_HEADERS})
    else()
      set(CANDIDATE_SRCS ${${PROJECT_NAME}_C_SRC}
                         ${${PROJECT_NAME}_C_TESTS_SRC})
      set(CANDIDATE_HEADERS ${${PROJECT_NAME}_C_HEADERS})
    endif()
  elseif("${LIBRA_ANALYSIS_LANGUAGE}" STREQUAL "CXX")
    if("${SOURCE}" STREQUAL "APIDOC")
      set(CANDIDATE_SRCS ${${PROJECT_NAME}_CXX_SRC})
      set(CANDIDATE_HEADERS ${${PROJECT_NAME}_CXX_HEADERS})
    else()
      set(CANDIDATE_SRCS ${${PROJECT_NAME}_CXX_SRC}
                         ${${PROJECT_NAME}_CXX_TESTS_SRC})
      set(CANDIDATE_HEADERS ${${PROJECT_NAME}_CXX_HEADERS})
    endif()
  else()
    libra_error(
      "Bad language '${LIBRA_ANALYSIS_LANGUAGE}' for project: must be {C,CXX}")
  endif()

  set(SELECTED_HEADERS ${CANDIDATE_HEADERS})
  set(SELECTED_SRCS)
  foreach(file ${CANDIDATE_SRCS})
    get_filename_component(_fname ${file} NAME)

    set(_SKIP_NEG_TEST)
    foreach(neg_ext ${_LIBRA_NEGATIVE_EXTENSIONS})
      if(_fname MATCHES "\\.${neg_ext}$")
        libra_message(STATUS "Skipping negative compilation test ${file}")
        set(_SKIP_NEG_TEST YES)
        continue()
      endif()
    endforeach()
    if(_SKIP_NEG_TEST)
      continue()
    endif()
    list(APPEND SELECTED_SRCS ${file})
  endforeach()

  set(${SRCS_RET} ${SELECTED_SRCS})
  set(${HEADERS_RET} ${SELECTED_HEADERS})

  list(POP_BACK CMAKE_MESSAGE_INDENT)
endmacro()

#[[.rst:
.. cmake:command:: _libra_register_custom_target

  Record a LIBRA custom target and its gating options in
  :cmake:variable:`CMAKE_BINARY_DIR`\ ``/libra_targets.cmake`` so that
  :cmake:command:`_libra_create_targets_json` can later serialise availability
  state into ``libra_targets.json``.

  .. IMPORTANT:: Only call this function AFTER the necessary tool variable has
     been populated or the tool will always report "unavailable".

  Each call appends a 4-element record to the ``_LIBRA_SUMMARY_TARGETS`` list
  stored in the ``.cmake`` file::

    [NAME, OPTIONS_SERIALIZED, TOOLS_SERIALIZED, UNAVAILABLE]

  ``OPTIONS_SERIALIZED`` and ``TOOLS_SERIALIZED`` are the semicolon-separated
  option and tool-variable lists. The current ON/OFF value of every option and
  the resolved path of every tool are also written so the file is
  self-contained after ``include()``.

  Registration is skipped for subprojects pulled in via :cmake:command:`add_subdirectory`
  or CPM to avoid duplicate entries; only the top-level source directory
  registers targets.

  :param NAME: The CMake target name, e.g. ``analyze-clang-tidy-bugprone``.

  :param OPTIONS: A CMake list of one or more LIBRA option variable names that
   must **all** be ``ON`` for the target to be available, e.g.
   ``"LIBRA_ANALYSIS;LIBRA_CLANG_TIDY_CATEGORIES"``.  A single option may be
   passed as a plain string.

  :param TOOLS: A CMake list of the variable names whose values are the paths
   to the tools the target needs (e.g. ``clang_tidy_EXECUTABLE``, or
   ``"lcov_EXECUTABLE;GENHTML_EXECUTABLE;GCOV_TOOL"``). Each one that is empty
   or ``-NOTFOUND`` is named in the reason the target is unavailable. Pass
   ``NONE`` for targets that are not gated on a tool being present.

  :param UNAVAILABLE: Optional. Why the target doesn't apply to this
   configuration, e.g. ``"LIBRA_COVERAGE_NATIVE=ON (llvm-cov coverage)"``.
   When given, the target is reported unavailable with this reason (after the
   option gate, before the tool gate).
]]
function(_libra_register_custom_target NAME OPTIONS TOOLS)
  cmake_parse_arguments(
    ARG
    ""
    "UNAVAILABLE"
    ""
    ${ARGN})
  if(NOT NAME)
    libra_error("_libra_register_custom_target: NAME is required")
  endif()
  if(NOT OPTIONS)
    libra_error("_libra_register_custom_target: OPTIONS is required")
  endif()
  if(NOT TOOLS)
    libra_error(
      "_libra_register_custom_target: TOOLS is required (pass NONE if tool-agnostic)"
    )
  endif()

  # Don't register for subprojects included via add_subdirectory() or CPM. We
  # can't use the cache trick here because none of that stuff exists yet; this
  # function is called on initial file import for custom targets LIBRA creates.
  # This SEEMS to work well enough.
  if(NOT "${CMAKE_CURRENT_SOURCE_DIR}" STREQUAL "${CMAKE_SOURCE_DIR}")
    return()
  endif()

  set(_targets_file "${CMAKE_BINARY_DIR}/libra_targets.cmake")

  # Serialize the lists with \; so CMake list separators survive the
  # file(APPEND) round-trip inside [[ ]] brackets.
  string(REPLACE ";" "\\;" _opts_serialized "${OPTIONS}")
  string(REPLACE ";" "\\;" _tools_serialized "${TOOLS}")
  file(
    APPEND "${_targets_file}"
    "list(APPEND _LIBRA_SUMMARY_TARGETS [[${NAME}]] [[${_opts_serialized}]] [[${_tools_serialized}]] [[${ARG_UNAVAILABLE}]])\n"
  )

  # Write each option's current value so _libra_create_targets_json can
  # re-evaluate them after include()ing the .cmake file.
  foreach(_opt IN LISTS OPTIONS)
    if(${_opt})
      file(APPEND "${_targets_file}" "set([[${_opt}]] ON)\n")
    else()
      file(APPEND "${_targets_file}" "set([[${_opt}]] OFF)\n")
    endif()
  endforeach()

  if(NOT TOOLS STREQUAL "NONE")
    foreach(_tool IN LISTS TOOLS)
      file(APPEND "${_targets_file}" "set([[${_tool}]] [[${${_tool}}]])\n")
    endforeach()
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_reject_removed_variable

  Stop configure if a variable LIBRA no longer reads is set, naming the one
  that replaced it. Without this, a removed name would be silently ignored.
  Call it once before ``project-local.cmake`` is included (catches ``-D`` and
  presets) and once after (catches ``set()`` in ``project-local.cmake``).

  :param OLD: The removed variable name.

  :param NEW: The variable name which replaces it, or "" if none.
]]
function(_libra_reject_removed_variable OLD NEW)
  if(DEFINED ${OLD})
    if(DEFINED CACHE{${OLD}})
      set(_hint " (it is in the cache: reconfigure with -U${OLD} or remove it from your preset)")
    else()
      set(_hint "")
    endif()
    if(NEW)
      set(_instead " Use ${NEW} instead")
    else()
      set(_instead " There is no replacement")
    endif()
    # No ';' in the message: libra_error() would take it as a list separator.
    libra_error("${OLD} was removed from LIBRA.${_instead}${_hint}.")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_all_targets

  List every buildsystem target defined in a directory and its subdirectories
  so far (imported targets are not buildsystem targets, so they're excluded).

  :param RET: Name of the variable in the caller's scope to set.

  :param DIR: Directory to start from.
]]
function(_libra_all_targets RET DIR)
  get_property(
    _targets
    DIRECTORY ${DIR}
    PROPERTY BUILDSYSTEM_TARGETS)
  get_property(
    _subdirs
    DIRECTORY ${DIR}
    PROPERTY SUBDIRECTORIES)
  foreach(_sub ${_subdirs})
    _libra_all_targets(_sub_targets ${_sub})
    list(APPEND _targets ${_sub_targets})
  endforeach()
  set(${RET}
      ${_targets}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_validate_choice

  Fail configure unless ``VAR`` holds exactly one of the allowed values (compared
  as whole strings, so e.g. ``WARNING`` isn't taken for ``WARN``).

  :param VAR: Name of the variable to check.

  :param ARGN: The allowed values.
]]
function(_libra_validate_choice VAR)
  if(NOT "${${VAR}}" IN_LIST ARGN)
    list(JOIN ARGN "," _allowed)
    libra_error("${VAR}='${${VAR}}' is not valid: must be one of {${_allowed}}")
  endif()
endfunction()

#[[.rst:
.. cmake:command:: _libra_validate_list

  Split ``VAR`` into a list (``;`` or ``,`` separated) and fail configure unless
  every item is one of the allowed values. ``NONE``, if allowed, must be alone.

  :param VAR: Name of the variable to check.

  :param RET: Name of the variable in the caller's scope that receives the list.

  :param ARGN: The allowed values.
]]
function(_libra_validate_list VAR RET)
  string(REPLACE "," ";" _items "${${VAR}}")
  list(TRANSFORM _items STRIP)
  list(REMOVE_ITEM _items "")
  list(REMOVE_DUPLICATES _items)
  list(JOIN ARGN "," _allowed)
  foreach(_i IN LISTS _items)
    if(NOT "${_i}" IN_LIST ARGN)
      libra_error(
        "${VAR}='${${VAR}}': '${_i}' is not valid: each item must be one of {${_allowed}}"
      )
    endif()
  endforeach()
  list(LENGTH _items _n)
  if("NONE" IN_LIST _items AND _n GREATER 1)
    libra_error("${VAR}='${${VAR}}': NONE can't be combined with other values")
  endif()
  set(${RET}
      ${_items}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_flag_affects_build

  Whether a compile or link option changes what the compiler or linker
  produces. Diagnostics don't: warnings (``-W…``, ``-w``, ``-pedantic``,
  ``-Werror``), diagnostic formatting (``-fdiagnostics-*``, colour, message
  length, error limits, Clang's ``-fcomment-block-commands``) and optimisation
  remarks/reports (``-Rpass…``, ``-fopt-info…``, ``-fsave-optimization-record``,
  Intel's ``-qopt-report…``). ``-Wl,``, ``-Wa,`` and ``-Wp,`` pass options to
  the linker, assembler and preprocessor, so they *do* affect the build.

  Leading ``$<$<cond>:`` generator-expression guards are looked through.

  :param FLAG: The option.

  :param RET: Name of the variable in the caller's scope to set (TRUE/FALSE).
]]
function(_libra_flag_affects_build FLAG RET)
  set(_f "${FLAG}")
  while(_f MATCHES "^[$][<][$][<][^>]*[>]:(.*)[>]$")
    set(_f "${CMAKE_MATCH_1}")
  endwhile()

  set(_affects TRUE)
  if(_f MATCHES "^-W[lap],")
    set(_affects TRUE)
  elseif(_f MATCHES "^-W" OR _f MATCHES "^-w$" OR _f MATCHES "^-pedantic")
    set(_affects FALSE)
  elseif(_f MATCHES "^-f(no-)?(diagnostics|color-diagnostics|ansi-escape-codes)"
         OR _f MATCHES "^-fmessage-length"
         OR _f MATCHES "^-f(max-errors|error-limit|template-backtrace-limit)"
         OR _f MATCHES "^-fconcepts-diagnostics-depth"
         OR _f MATCHES "^-fcomment-block-commands")
    set(_affects FALSE)
  elseif(_f MATCHES "^-R(pass|no-)" OR _f MATCHES "^-fopt-info"
         OR _f MATCHES "^-f(no-)?save-optimization-record"
         OR _f MATCHES "^-qopt-report"
         OR _f MATCHES "^-diag-")
    set(_affects FALSE)
  endif()
  set(${RET}
      ${_affects}
      PARENT_SCOPE)
endfunction()

#[[.rst:
.. cmake:command:: _libra_file_target_name

  The suffix for a per-file target (``analyze-clang-tidy-<cat>-<suffix>``,
  ``format-clang-<suffix>``, ...): the file's path relative to the project's
  source directory (or ``build/`` + its path relative to the build directory,
  for generated files such as header stubs), with ``/`` replaced by ``__`` and
  every other character not allowed in a target name by ``_``. So names are
  short, the same on every machine, and paths with spaces work.

  :param FILE: Absolute path of the file.

  :param RET: Name of the variable in the caller's scope to set.
]]
function(_libra_file_target_name FILE RET)
  cmake_path(IS_PREFIX PROJECT_SOURCE_DIR "${FILE}" NORMALIZE _in_src)
  cmake_path(IS_PREFIX PROJECT_BINARY_DIR "${FILE}" NORMALIZE _in_bin)
  # A build dir inside the source tree: generated files count as build/.
  if(_in_bin)
    file(RELATIVE_PATH _rel "${PROJECT_BINARY_DIR}" "${FILE}")
    set(_rel "build/${_rel}")
  elseif(_in_src)
    file(RELATIVE_PATH _rel "${PROJECT_SOURCE_DIR}" "${FILE}")
  else()
    set(_rel "${FILE}")
  endif()
  string(REGEX REPLACE "^/+" "" _rel "${_rel}")
  string(REPLACE "/" "__" _name "${_rel}")
  string(REGEX REPLACE "[^A-Za-z0-9_-]" "_" _name "${_name}")
  set(${RET}
      "${_name}"
      PARENT_SCOPE)
endfunction()
