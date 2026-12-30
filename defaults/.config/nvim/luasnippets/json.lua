return require('plugin.snippets').templates({
  { 'obj', 'Object', '{\n  "${1:key}": ${2:null}\n}' },
  { 'arr', 'Array', '[$0]' },
  { 'kv', 'String property', '"${1:key}": "${2:value}"' },
})
