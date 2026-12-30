-- Run after installing the locked plugins with nvim --clean -l tests/snippets.lua.
local api, fn = vim.api, vim.fn
vim.opt.rtp:prepend(fn.getcwd())
for _, plugin in ipairs({ 'LuaSnip', 'friendly-snippets', 'plenary.nvim', 'telescope.nvim' }) do
  vim.opt.rtp:append(vim.fs.joinpath(fn.stdpath('data'), 'lazy', plugin))
end
vim.cmd('runtime! plugin/luasnip.*')
require('plugins.luasnip').config()
local ls = require('luasnip')

local function buffer(ft)
  vim.cmd.enew({ bang = true })
  vim.bo.filetype = ft
end

-- Exercise every personal template, including loading a filetype for the first time.
local count = 0
for _, path in ipairs(fn.glob('luasnippets/*.lua', false, true)) do
  local ft = fn.fnamemodify(path, ':t:r')
  buffer(ft)
  local seen = {}
  for _, snippet in ipairs(ls.get_snippets(ft)) do
    if snippet.effective_priority == 1100 then
      assert(not seen[snippet.trigger], ft .. ' duplicate: ' .. snippet.trigger)
      seen[snippet.trigger] = true
      buffer(ft)
      ls.snip_expand(snippet)
      assert(fn.line('$') > 1 or fn.getline(1) ~= '', ft .. ' empty: ' .. snippet.trigger)
      count = count + 1
    end
  end
  assert(next(seen), 'Missing personal snippets for ' .. ft)
end

local function has(ft, trigger)
  buffer(ft)
  for _, group in pairs(ls.available()) do
    for _, snip in ipairs(group) do
      if snip.trigger == trigger then return true end
    end
  end
  return false
end

assert(has('markdown', 'h') and has('markdown', 'scr'))
assert(has('bash', 'shebang') and has('jsonc', 'kv'))
assert(has('lua', '@param') and has('python', '###function'))
assert(has('cpp', 'class') and has('cpp', 'singleton'))
assert(not has('python', 'singleton'))

buffer('markdown')
local source = api.nvim_get_current_buf()
require('plugin.snippets').pick()
local state = require('telescope.actions.state')
local picker = state.get_current_picker(api.nvim_get_current_buf())
assert(vim.wait(2000, function() return picker.manager and picker.manager:num_results() > 0 end))
for i = 1, picker.manager:num_results() do
  if picker.manager:get_entry(i).value.trigger == 'cb' then
    picker:set_selection(picker:get_row(i))
    break
  end
end
assert(state.get_selected_entry().value.trigger == 'cb')
require('telescope.actions').select_default(api.nvim_get_current_buf())
assert(api.nvim_get_current_buf() == source)
assert(fn.getline(1) == '```language' and fn.getline(3) == '```')
print(('Expanded %d personal snippets and tested the picker'):format(count))
