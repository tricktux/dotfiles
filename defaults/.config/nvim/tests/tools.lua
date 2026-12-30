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
if fn.exists(':bcd') == 2 then
  local function cwd()
    return vim.fs.normalize(fn.getcwd())
  end
  local base = cwd()
  fn.writefile({ 'outside the project' }, 'outside.md')
  local root = base .. '/test # project'
  fn.mkdir(root .. '/.git', 'p')
  fn.mkdir(root .. '/src/sub', 'p')
  vim.cmd.edit({ args = { root .. '/src/sub/source.lua' }, magic = { file = false } })
  local source = api.nvim_get_current_buf()
  keys(' cd')
  assert(cwd() == root .. '/src/sub')
  keys(' cu')
  assert(cwd() == root .. '/src')
  keys(' cr')
  assert(cwd() == root)
  vim.cmd.enew()
  assert(cwd() == base)
  api.nvim_set_current_buf(source)
  keys(' cc')
  assert(cwd() == root)
  keys(' c-')
  assert(cwd() == root .. '/src')
  keys(' c!')
  assert(cwd() == base)
  keys(' cd')
end
local expected = vim.fs.joinpath(fn.getcwd(), '.hidden file.md')
fn.writefile({ 'first', 'second' }, '.hidden file.md')
require('telescope').setup({
  pickers = { find_files = require('plugin.telescope').file_options() },
})
keys('<C-p>')
local state = require('telescope.actions.state')
assert(vim.wait(3000, function() return state.get_selected_entry() ~= nil end))
assert(state.get_current_picker(api.nvim_get_current_buf()).manager:num_results() == 1)
require('telescope.actions').select_default(api.nvim_get_current_buf())
assert(vim.fs.normalize(api.nvim_buf_get_name(0)) == vim.fs.normalize(expected))
vim.bo.filetype = 'markdown'

-- Exercise Telescope's actual URI check and cwd normalization on every OS.
local function buffer_paths()
  local opts = require('plugin.telescope').cust_buff_opts()
  local make = require('telescope.make_entry').gen_from_buffer(opts)
  local function display(path)
    local entry = make({
      bufnr = api.nvim_get_current_buf(),
      flag = '%',
      info = { name = path, lnum = 1 },
    })
    if path ~= '' then
      assert(entry.path == path)
      assert(entry.ordinal:find(entry.filename, 1, true))
    end
    return require('telescope.utils').transform_path(opts, entry.filename)
  end
  local function check(path, name, dir)
    local row = display(path)
    assert(vim.startswith(row, name .. '  ') and vim.endswith(row, dir), row)
  end
  check('C:/one/src/index.lua', 'index.lua', [[C:\one\src\]])
  check([[D:\two/src\index.lua]], 'index.lua', [[D:\two\src\]])
  check([[\\server\share name\index.lua]], 'index.lua', [[\\server\share name\]])
  check('C:/root.txt', 'root.txt', [[C:\]])
  check('/src/名 前.lua', '名 前.lua', '/src/')
  local cwd = fn.getcwd():gsub('\\', '/')
  local dir = fn.has('win32') == 1 and (cwd .. '/'):gsub('/', '\\') or cwd .. '/'
  check(cwd .. '/index.lua', 'index.lua', dir)
  assert(display('') == '[No Name]')
  assert(display('term://work//1:sh') == 'term://work//1:sh')
end
buffer_paths()

local function selection(cancel)
  local source = api.nvim_get_current_buf()
  local items = { { name = 'alpha' }, { name = 'beta' } }
  local calls = 0
  require('plugin.telescope').select(items, {
    format_item = function(item) return item.name end,
  }, function(item, index)
    assert(api.nvim_get_current_buf() == source)
    if cancel then
      assert(item == nil and index == nil)
    else
      assert(item == items[2] and index == 2)
    end
    calls = calls + 1
  end)
  local prompt = api.nvim_get_current_buf()
  local picker = state.get_current_picker(prompt)
  keys('<Esc>') -- Drain Telescope's queued start-insert key in headless mode.
  picker:set_prompt('beta')
  assert(vim.wait(1000, function()
    local entry = state.get_selected_entry()
    return entry and entry.display == 'beta'
  end))
  local actions = require('telescope.actions')
  if cancel then actions.close(prompt) else actions.select_default(prompt) end
  assert(vim.wait(1000, function() return calls == 1 end))
end
selection(false)
selection(true)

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
