local snippets = require('plugin.snippets')
return vim.list_extend(snippets.logs(), snippets.templates({
  { 'inc', 'System include', '#include <${1:stdio.h}>' },
  { 'incl', 'Local include', '#include "${1:header.h}"' },
  { 'fn', 'Function', '${1:void} ${2:name}(${3:void}) {\n    $0\n}' },
  { 'ret', 'Return', 'return $1;' },
  { 'pr', 'Print a line', [[printf("${1:message}\\n"$2);]] },
  { 'guard', 'Header include guard', [[
    #ifndef ${1:HEADER_H}
    #define $1

    $0

    #endif /* $1 */]] },
}))
