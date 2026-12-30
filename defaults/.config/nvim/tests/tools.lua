-- Run from the config root after installing the locked plugins.
local api, fn = vim.api, vim.fn
vim.opt.rtp:prepend(fn.getcwd())
for _, name in ipairs({ 'nvim-lint', 'conform.nvim', 'telescope.nvim', 'plenary.nvim' }) do
  vim.opt.rtp:append(vim.fs.joinpath(fn.stdpath('data'), 'lazy', name))
end
vim.g.mapleader = ' '
vim.g.maplocalleader = 'g'
fn['mappings#Set']()
require('mappings'):setup()

local function keys(input)
  api.nvim_feedkeys(vim.keycode(input), 'mx', false)
end

local tmp = fn.tempname()
fn.mkdir(tmp, 'p')
vim.cmd.cd(tmp)
fn.writefile({ 'first', 'second' }, '.hidden file.md')
require('telescope').setup({
  pickers = { find_files = require('plugin.telescope').file_options() },
})
keys('<C-p>')
local state = require('telescope.actions.state')
assert(vim.wait(3000, function() return state.get_selected_entry() ~= nil end))
require('telescope.actions').select_default(api.nvim_get_current_buf())
assert(fn.expand('%:t') == '.hidden file.md')
vim.bo.filetype = 'markdown'

-- Record dispatch without running any external formatter or linter.
local conform = require('conform')
conform.setup(require('plugins.conform').opts)
local formats = {}
conform.format = function(opts)
  assert(opts.async)
  table.insert(formats, api.nvim_get_mode().mode)
end

local lint = require('lint')
require('plugin.lint').setup()
local calls = {}
lint.try_lint = function(names, opts)
  assert(opts.wrap_linter)
  table.insert(calls, names)
end
lint.linters.markdownlint.cmd = vim.v.progpath
lint.linters.vale.cmd = vim.v.progpath
vim.cmd.write()
assert(vim.deep_equal(calls, { { 'markdownlint' } }))
assert(#formats == 0)
keys('gf')
keys('Vgf<Esc>')
assert(vim.deep_equal(formats, { 'n', 'V' }), vim.inspect(formats))

keys(' tnv')
assert(vim.deep_equal(calls[2], { 'vale' }))
vim.cmd.write()
assert(vim.deep_equal(calls[3], { 'markdownlint' }))
keys(' tnr')
assert(vim.deep_equal(calls[4], { 'markdownlint', 'vale' }))
local ns = lint.get_namespace('vale')
vim.diagnostic.set(ns, 0, { { lnum = 0, col = 0, message = 'old result' } })
keys(' tnD')
assert(#vim.diagnostic.get(0, { namespace = ns }) == 0)
vim.cmd.write()
assert(#calls == 4)
vim.cmd.edit('another.md')
vim.bo.filetype = 'markdown'
vim.cmd.write()
assert(vim.deep_equal(calls[5], { 'markdownlint' }))
api.nvim_buf_set_lines(0, 0, -1, false, { string.rep('x', 1024 * 1024 + 1) })
vim.cmd.write()
assert(#calls == 5)

local items = require('plugin.build').items({
  [[C:\my project\src.cs(14,2): error CS1002: Missing token [Project.csproj] ]],
  'src/example.cpp(42): warning C1234: Example',
}, tmp)
assert(items[1].filename == [[C:\my project\src.cs]] and items[1].type == 'E')
assert(items[1].lnum == 14 and items[1].col == 2)
assert(items[2].filename == vim.fs.joinpath(tmp, 'src/example.cpp'))
assert(items[2].lnum == 42 and items[2].col == 1 and items[2].type == 'W')
print('Tool checks passed')
