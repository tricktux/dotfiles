return require('plugin.snippets').templates({
  { 'fn', 'Vimscript function', 'function! ${1:s:Name}($2) abort\n  $0\nendfunction' },
  { 'if', 'Conditional', 'if ${1:condition}\n  $0\nendif' },
  { 'for', 'Loop over items', 'for ${1:item} in ${2:items}\n  $0\nendfor' },
  { 'map', 'Normal mode mapping', 'nnoremap <silent> ${1:<leader>x} $2' },
  { 'aug', 'Autocommand group', 'augroup ${1:Group}\n  autocmd!\n  $0\naugroup END' },
})
