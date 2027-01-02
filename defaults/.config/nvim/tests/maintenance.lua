-- Run from the config root with nvim --clean -l tests/maintenance.lua.
local api, fn = vim.api, vim.fn
vim.opt.rtp:prepend(fn.getcwd())
local tmp = fn.tempname()
fn.mkdir(tmp, 'p')
vim.g.sessions_path = tmp
vim.o.hidden = true
vim.o.swapfile = false

local function sessions()
  local path = vim.fs.joinpath(tmp, 'test session.vim')
  fn.writefile({ 'let g:did_load_session = 1' }, path)
  local buf = api.nvim_get_current_buf()
  api.nvim_buf_set_lines(buf, 0, -1, false, { 'unsaved' })
  vim.cmd.enew()
  local ok, err = pcall(fn['sessions#LoadFile'], path)
  assert(not ok and err:find('Unsaved changes'), tostring(err))
  assert(vim.bo[buf].modified and not vim.g.did_load_session)
  vim.bo[buf].modified = false
  fn['sessions#LoadFile'](path)
  assert(vim.g.did_load_session == 1)
end

local function tasks()
  local dir = vim.fs.joinpath(tmp, 'notes')
  fn.mkdir(dir)
  vim.cmd.edit(vim.fs.joinpath(dir, os.date('%Y-%m-%d.md')))
  local note = vim.fs.joinpath(dir, 'old.md')
  local backlog = vim.fs.joinpath(dir, 'backlog.md')
  fn.writefile({ '- [ ] One', '  - [ ] Two' }, note)
  fn.writefile({ '# Task Backlog', '## old', 'previous', '## more', 'ok' }, backlog)
  local collect = require('plugin.obsidian-tasks').collect_tasks
  local notify, rename = vim.notify, vim.uv.fs_rename
  local message
  vim.notify = function(msg)
    message = msg
  end
  vim.uv.fs_rename = function()
    return nil, 'simulated rename failure'
  end
  collect()
  vim.uv.fs_rename = rename
  assert(message:find('simulated rename failure'), message)
  assert(fn.readfile(note)[1] == '- [ ] One')
  assert(fn.readfile(backlog)[5] == 'ok')
  collect()
  assert(message:find('Collected 2'), message)
  assert(fn.readfile(note)[1] == '- [>] One')
  assert(fn.readfile(backlog)[5] == '- [ ] One')
  assert(fn.readfile(backlog)[7] == '## more')
  collect()
  assert(message:find('Collected 0'), message)
  vim.notify = notify
end

local function terminal_sends()
  local term = require('utils.utils').term
  local system, executable, window = vim.system, fn.executable, vim.env.KITTY_WINDOW_ID
  local line = "  echo\t'hello  world' C:\\temp\\notes  "
  local block = line .. '\n\n\tsecond  '
  local sent
  vim.env.KITTY_WINDOW_ID = '7'
  fn.executable = function(name) return name == 'kitten' and 1 or 0 end
  vim.system = function(args, opts)
    if args[3] == 'ls' then
      local windows = {
        { tabs = { { is_focused = false, windows = { {} } } } },
        { tabs = { { is_focused = true, windows = { {}, {} } } } },
      }
      return { wait = function() return { code = 0, stdout = vim.json.encode(windows) } end }
    end
    assert(vim.deep_equal(args, { 'kitten', '@', 'send-text', '--match', 'recent:1', '--stdin' }))
    sent = opts.stdin
  end
  term.exec(line)
  assert(sent == line .. '\r')
  term.exec(block)
  assert(sent == block .. '\r')

  local tmux, toggle = vim.env.TMUX, package.loaded.toggleterm
  vim.env.KITTY_WINDOW_ID, vim.env.TMUX = nil, 'mock'
  vim.system = function(args) sent = args end
  term.exec(block)
  assert(vim.deep_equal(sent, { 'tmux', 'send-keys', '-t', '!', '-l', '--', block .. '\r' }))

  vim.env.TMUX = nil
  package.loaded.toggleterm = { exec = function(cmd) sent = cmd end }
  term.exec(block)
  assert(sent == block)
  vim.env.TMUX, package.loaded.toggleterm = tmux, toggle
  vim.system, fn.executable, vim.env.KITTY_WINDOW_ID = system, executable, window
end

local function snippets()
  vim.g.mapleader = ' '
  local copy = require('plugin.markdown-code-copy')
  copy.setup()
  vim.cmd.edit(vim.fs.joinpath(tmp, 'target.md'))
  local target = api.nvim_get_current_buf()
  local win = api.nvim_get_current_win()
  api.nvim_feedkeys(' cM', 'mx', false)
  assert(copy.targets.pinned == target and api.nvim_get_current_win() == win)
  assert(not vim.bo.modified)

  vim.cmd.edit(vim.fs.joinpath(tmp, 'snippet.lua'))
  vim.bo.filetype = 'lua'
  api.nvim_buf_set_lines(0, 0, -1, false, { 'local x = 1', 'print(x)', '-- excluded' })
  api.nvim_feedkeys('ggVj cc', 'mx', false)
  assert(api.nvim_get_current_buf() == target)
  local lines = api.nvim_buf_get_lines(target, 0, -1, false)
  assert(lines[3] == '```lua' and lines[4]:find('snippet.lua:1', 1, true))
  assert(lines[5] == 'local x = 1' and lines[6] == 'print(x)' and lines[7] == '```')
  api.nvim_buf_delete(target, { force = true })
  assert(copy.targets.pinned == nil)
end

local function runner()
  if fn.executable('bash') == 0 then
    return
  end
  local path = vim.fs.joinpath(tmp, 'hello world.sh')
  fn.writefile({ 'echo done' }, path)
  vim.cmd.edit(path)
  vim.bo.filetype = 'sh'
  local buf = api.nvim_get_current_buf()
  api.nvim_buf_set_lines(buf, 0, -1, false, { 'echo changed' })
  require('utils.runner').runner.run({ float = false })
  assert(vim.bo.buftype == 'terminal' and api.nvim_get_current_buf() ~= buf)
  assert(vim.bo[buf].buflisted and vim.bo[buf].modified)
  assert(api.nvim_buf_get_lines(buf, 0, 1, false)[1] == 'echo changed')
  assert(fn.jobwait({ vim.b.terminal_job_id }, 3000)[1] == 0)
end

local function options()
  local toggle = require('mappings').toggle.mappings
  vim.diagnostic.enable(true)
  toggle.d[1]()
  assert(not vim.diagnostic.is_enabled())
  toggle.d[1]()
  assert(vim.diagnostic.is_enabled())
  vim.diagnostic.config({ virtual_text = false })
  toggle.V[1]()
  assert(vim.diagnostic.config().virtual_text)
  local width = vim.go.textwidth
  vim.g.advanced_plugins = 0
  require('options').set_text_settings()
  assert(vim.go.textwidth == width and vim.bo.textwidth == 0)
end

sessions()
tasks()
options()
terminal_sends()
snippets()
runner()
print('Maintenance checks passed')
