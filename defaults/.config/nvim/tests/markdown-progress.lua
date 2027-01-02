-- nvim --clean -l tests/markdown-progress.lua
-- Set FIDGET_PATH to exercise the installed plugin's floating window too.
local api, fn = vim.api, vim.fn
vim.opt.rtp:prepend(fn.getcwd())
vim.g.std_data_path = fn.tempname()
vim.g.std_cache_path = vim.g.std_data_path
fn['options#Set']()
vim.o.laststatus = 3

local progress = require('plugin.ai.progress')
local function status()
  return api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 120 }).str
end

local calls, notices = {}, {}
vim.notify = function(msg) notices[#notices + 1] = msg end
-- Control process completion so concurrent turns can finish in either order.
vim.g.ai_codex_backend = 'native'
vim.g.ai_fidget = false
vim.system = function(_, opts, done)
  calls[#calls + 1] = { opts = opts, done = done }
  return { kill = function() done({ code = 1, signal = 15 }) end }
end
local ai = require('plugin.ai')
local projects = require('plugin.ai.projects')
local path = projects.create(fn.tempname(), 'First')
local first = api.nvim_get_current_buf()
ai.send('one')
assert(status():find('Codex 0:'))
assert(#notices == 0, 'Unexpected notification on send')
local spinner = status()
assert(vim.wait(1200, function() return status() ~= spinner end))
projects.create(fn.tempname(), 'Second')
vim.b.ai_provider = 'devin'
ai.send('two')
assert(status():find('AI ×2'))
ai.cancel()
assert(vim.wait(1000, function() return status():find('Codex 0:') end))
assert(not table.concat(notices):find('replied'))
local opts = calls[1].opts
opts.stdout(nil, '{"type":"thread.started","thread_id":"thread-A"}\n')
fn.writefile({ 'Answer' }, vim.fs.joinpath(path .. '.ai', '0001', 'response.md'))
calls[1].done({ code = 0, signal = 0 })
assert(vim.wait(1000, function() return vim.g.markdown_ai_progress == '' end))
assert(notices[#notices]:find('codex replied') and notices[#notices]:find('first.md'))
assert(api.nvim_get_current_buf() ~= first)

vim.system = function() error('mock spawn failure') end
ai.send('failed')
assert(vim.g.markdown_ai_progress == '' and notices[#notices]:find('failed'))
vim.g.ai_fidget = nil

local idle = status()
local real = vim.env.FIDGET_PATH
local messages = {}
if real then
  vim.opt.rtp:prepend(real)
  require('fidget').setup({})
else
  package.loaded.fidget = { notify = function(msg) messages[#messages + 1] = msg end }
  package.loaded['fidget.progress'] = { handle = { create = function(data)
    messages[1] = data.message
    return { report = function(_, msg) messages[1] = msg.message end }
  end } }
end

local function shows(pattern)
  local text
  assert(vim.wait(1500, function()
    if real then
      local buf = require('fidget').notification.window.get_buffer()
      text = vim.inspect(api.nvim_buf_get_extmarks(buf, -1, 0, -1, { details = true }))
    else
      text = messages[1] or ''
    end
    assert(not text:find('private%-command'))
    return text:find(pattern)
  end), text)
end

-- By default even a long-running command stays out of the notification area.
local quiet = { provider = 'codex', path = path, started = os.time() - 60 }
local windows = #api.nvim_list_wins()
progress.start(quiet)
local quiet_output = progress.output(quiet, function() end)
quiet_output(nil, '{"type":"item.started","item":{"type":"command_execution"}}\n')
vim.wait(300)
assert(status():find('Codex 0:'))
assert(#messages == 0 and #api.nvim_list_wins() == windows)
progress.stop(quiet, 'Reply ready')
shows('Reply ready.*first%.md')
assert(status() == idle)

-- Live, per-command progress remains available as an opt-in.
vim.g.ai_fidget = 'progress'
local run = { provider = 'codex', path = path }
vim.g.ai_statusline = false
progress.start(run)
shows('Checking workspace')
assert(status() == idle)
vim.g.ai_statusline = nil
run.started = os.time()
progress.start(run)
shows('Waiting for reply')
assert(status():find('Codex 0:'))
local raw = ''
local output = progress.output(run, function(_, bytes) raw = raw .. bytes end)
local event = '{"type":"item.started","item":{"type":"command_execution","command":"private-command"}}\n'
output(nil, event:sub(1, 25))
output(nil, event:sub(26))
assert(raw == event)
shows('Running a command')
run.started = os.time() - 35
shows('No output for')
run.activity = os.time()
output(nil, '{"type":"turn.completed"}\n')
shows('Saving reply')
progress.stop(run, 'Reply ready')
shows('Reply ready')
assert(vim.g.markdown_ai_progress == '')
assert(status() == idle, status() .. ' vs ' .. idle)
print('Markdown AI progress checks passed')
