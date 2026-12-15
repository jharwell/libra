#
# Copyright 2026 John Harwell, All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Internal helpers for deploy.cmake. Not public API.

#[[.rst:
.. cmake:command:: _libra_cpack_default

  Set VAR to the remaining arguments unless the caller already defined it.
]]
macro(_libra_cpack_default VAR)
  if(NOT DEFINED ${VAR})
    set(${VAR} ${ARGN})
  endif()
endmacro()

#[[.rst:
.. cmake:command:: _libra_cpack_detect_license

  Guess an RPM License: tag from the start of a license file: MIT, Apache-2.0 or
  BSD. Anything else, including the GPL family (where the exact license and "or
  later" can't be read reliably), is "Unknown" and the caller warns.
]]
function(_libra_cpack_detect_license FILE RET)
  set(_lic "Unknown")
  if(FILE AND EXISTS "${FILE}")
    file(READ "${FILE}" _text LIMIT 2000)
    string(TOUPPER "${_text}" _text)
    if(_text MATCHES "GENERAL PUBLIC LICENSE|GPL")
      set(_lic "Unknown")
    elseif(_text MATCHES "APACHE LICENSE")
      set(_lic "Apache-2.0")
    elseif(_text MATCHES
           "MIT LICENSE|PERMISSION IS HEREBY GRANTED, FREE OF CHARGE")
      set(_lic "MIT")
    elseif(_text MATCHES
           "BSD|REDISTRIBUTION AND USE IN SOURCE AND BINARY FORMS")
      set(_lic "BSD")
    endif()
  endif()
  set(${RET}
      "${_lic}"
      PARENT_SCOPE)
endfunction()
