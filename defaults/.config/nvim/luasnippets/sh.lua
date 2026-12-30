return require('plugin.snippets').templates({
  { 'shebang', 'POSIX shell script', '#!/bin/sh\nset -eu\n\n$0' },
  { 'bash', 'Bash script with pipefail', '#!/usr/bin/env bash\nset -euo pipefail\n\n$0' },
  { 'for', 'Iterate over quoted arguments', [[
    for ${1:arg} in "\$@"; do
      $0
    done]] },
  { 'fn', 'Shell function', '${1:name}() {\n  $0\n}' },
  { 'pr', 'Print a string', [[printf '%s\\n' "${1:message}"]] },
})
