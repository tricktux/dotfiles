-- Run from the config root with nvim --clean -l tests/vimscript.lua.
local api, ts = vim.api, vim.treesitter
vim.opt.rtp:prepend(vim.fn.getcwd())
for _, plugin in ipairs({ 'nvim-treesitter-context', 'nvim-treesitter-textobjects' }) do
  vim.opt.rtp:append(vim.fs.joinpath(vim.fn.stdpath('data'), 'lazy', plugin))
end

local source = [[
function! Example(first, second) abort
  if a:first
    echo 1
  elseif a:second
    echo 2
  else
    echo 3
  endif
endfunction
]]
local root = ts.get_string_parser(source, 'vim'):parse()[1]:root()
assert(not root:has_error())

local function captures(name)
  local ok, original = pcall(ts.query.get, 'vim', name)
  require('plugin.vim_queries').ensure(name)
  local query = assert(ts.query.get('vim', name), 'Missing Vimscript ' .. name .. ' query')
  if ok then assert(query == original, 'Replaced a working ' .. name .. ' query') end
  local found = {}
  for id, node in query:iter_captures(root, source) do
    local line = node:start()
    found[query.captures[id] .. ':' .. line] = true
  end
  return found
end

local context = captures('context')
assert(context['context:0'] and context['context:1'] and context['context:3'])
local objects = captures('textobjects')
assert(objects['function.outer:0'] and objects['parameter.inner:0'] and objects['conditional.outer:1'])

require('aucmds').setup()
api.nvim_buf_set_lines(0, 0, -1, false, { 'yank me' })
vim.cmd('normal! yy')
local function highlighted()
  for _, mark in ipairs(api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    if mark[4].hl_group == 'IncSearch' then return true end
  end
  return false
end
assert(highlighted(), 'Expected yank highlight')
assert(vim.wait(1000, function() return not highlighted() end), 'Yank highlight did not clear')
assert(not vim.fn.execute('messages'):find('vim.hl.on_yank is deprecated', 1, true))
print('Vimscript queries and yank highlighting passed')
