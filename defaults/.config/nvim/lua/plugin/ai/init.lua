local api, fn, fs = vim.api, vim.fn, vim.fs
local conversation = require('plugin.ai.conversation')
local history = require('plugin.ai.history')
local providers = require('plugin.ai.providers')
local projects = require('plugin.ai.projects')
local podman = require('plugin.ai.podman')
local progress = require('plugin.ai.progress')
local M = {}
local pending = {}
local active = {}

local function warn(msg)
  vim.notify(msg, vim.log.levels.WARN)
end

local function context()
  local path = api.nvim_buf_get_name(0)
  assert(path ~= '' and vim.bo.buftype == '', 'Save the conversation as a Markdown file first')
  local provider, session, workspace = history.lookup(path, vim.b.ai_provider)
  assert(provider == 'codex' or provider == 'devin', 'Unknown provider')
  local project = projects.cwd(path)
  local boxed = provider == 'codex' and podman.enabled()
  return { buf = api.nvim_get_current_buf(), path = path, provider = provider,
    session = session, project = project, cwd = boxed and project or vim.b.ai_cwd or project,
    podman = boxed, workspace = boxed and (vim.b.ai_workspace or workspace) or nil }
end

local function with_target(ctx, choose, callback)
  if pending[ctx.path] then return warn('Already looking up this sandbox') end
  if not ctx.podman then return callback(ctx.cwd) end
  pending[ctx.path] = ctx
  if ctx.prompt then progress.start(ctx) end
  local function resolved(label, err)
    if pending[ctx.path] ~= ctx then return end
    pending[ctx.path] = nil
    if err or not label then
      progress.stop(ctx, err and 'Workspace unavailable' or 'Cancelled')
      if err then warn(err) end
      return
    end
    if not api.nvim_buf_is_loaded(ctx.buf) or api.nvim_buf_get_name(ctx.buf) ~= ctx.path
        or (ctx.tick and api.nvim_buf_get_changedtick(ctx.buf) ~= ctx.tick) then
      progress.stop(ctx, 'Not sent')
      return warn('Note changed before Podman was ready. Nothing sent.')
    end
    podman.remember(ctx)
    local ok, failure = pcall(callback, label)
    if not ok then
      progress.stop(ctx, 'Failed')
      warn(tostring(failure))
    end
  end
  local ok, err = pcall(podman.resolve, ctx, choose, resolved)
  if not ok then resolved(nil, tostring(err)) end
end

function M.container()
  local ctx = context()
  if not ctx.podman then return warn('Space aC requires the Unix Podman Codex backend') end
  if active[ctx.path] then return warn('Wait for the current turn first') end
  with_target(ctx, true, function(label) vim.notify('Codex workspace · ' .. label) end)
end

local function draft(buf)
  local first, last = conversation.bounds(buf)
  if not first then return end
  local lines = api.nvim_buf_get_lines(buf, first, last, false)
  -- An unfinished code fence can hide the following reply heading from
  -- the Markdown scanner. Never send the rest of the note in that case.
  for _, line in ipairs(lines) do
    if line:match('^## .+ <!%-%- ai:%a+ %-%->%s*$') then
      error('Turn marker inside the draft. Check code fences or send a visual selection.')
    end
  end
  -- Drop only the blank separators around the draft. Preserve indentation
  -- and Markdown hard breaks in the actual message.
  local a, b = 1, #lines
  while a <= b and lines[a] == '' do a = a + 1 end
  while b >= a and lines[b] == '' do b = b - 1 end
  return table.concat(lines, '\n', a, b)
end

local function save(run, result)
  local file = fs.joinpath(run.dir, 'response.md')
  if run.container and not run.cancelled and result.code == 0 and not run.io_error then
    local ok, err = pcall(providers.capture, run.dir)
    if not ok or err then run.io_error = tostring(err) end
  end
  local response = history.read(file):gsub('\r\n', '\n'):gsub('\n$', '')
  local ok = result.code == 0 and result.signal == 0 and not run.io_error and response:find('%S')
  local session = providers.session(run.provider, run.dir)
  if session and run.session and session ~= run.session then
    run.io_error, ok = 'Unexpected session ID', false
  else
    run.session = session or run.session
  end
  history.finish(run, result, run.cancelled and 'cancelled' or ok and 'completed' or 'failed')
  if run.cancelled then
    local detail = run.container and ' Check the in-container process before retrying.' or ''
    return 'Cancelled', 'Cancelled.' .. detail .. ' Archive in ' .. run.dir
  end
  if not ok then
    local detail = run.io_error or history.read(fs.joinpath(run.dir, 'stderr.log')):sub(-500)
    return 'Failed', run.provider .. ' failed. See ' .. run.dir .. '\n' .. detail
  end
  local buf = run.buf
  if not api.nvim_buf_is_loaded(buf) or api.nvim_buf_get_name(buf) ~= run.path
      or not vim.bo[buf].modifiable or vim.bo[buf].readonly
      or api.nvim_buf_get_changedtick(buf) ~= run.tick then
    return 'Reply archived', 'Note changed or closed. Use <leader>aI to insert. Reply preserved at ' .. file
  end
  local follow = api.nvim_get_current_buf() == buf and api.nvim_get_mode().mode == 'n'
    and api.nvim_get_current_win() == run.win and vim.deep_equal(run.cursor, api.nvim_win_get_cursor(0))
  local row = conversation.insert(buf, run.prompt, response, run.provider, run.stamp, run.visual)
  api.nvim_buf_call(buf, function() vim.cmd('silent update') end)
  if follow then
    api.nvim_win_set_cursor(0, { row, 0 })
    vim.cmd('normal! zvzz')
    if not vim.b.ai_manual_reading then require('plugin.markdown-reading').read(true) end
  end
  if not run.session then return 'Reply saved', 'Reply saved but no resume ID in ' .. run.dir end
  return 'Reply ready'
end

local function finish(run, result)
  active[run.path] = nil
  local ok, outcome, warning = pcall(save, run, result)
  progress.stop(run, ok and outcome or 'Failed')
  if not ok then return warn(tostring(outcome) .. '\nCheck ' .. run.dir) end
  if warning then warn(warning) end
end

local function launch(run, label)
  run.started, run.stamp = os.time(), os.date('%Y-%m-%d %H:%M:%S')
  history.start(run)
  local cmd = providers.args(run.provider, run.session, run.dir, run.container)
  local output = run.provider == 'codex' and 'events.jsonl' or 'response.md'
  local opts = { cwd = run.cwd, stdin = run.prompt,
    stdout = progress.output(run, history.stream(run, output)),
    stderr = history.stream(run, 'stderr.log') }
  active[run.path] = run
  progress.start(run)
  local success, job = pcall(vim.system, cmd, opts, vim.schedule_wrap(function(result)
    finish(run, result)
  end))
  if not success then
    run.io_error = tostring(job)
    return finish(run, { code = -1, signal = 0 })
  end
  run.job = job
  vim.notify(('Sent to %s in %s'):format(run.provider, label))
end

function M.send(selection)
  local run = context()
  if active[run.path] then return warn('Already running. Use <leader>ai for status.') end
  if vim.bo.readonly or not vim.bo.modifiable then return warn('Conversation is read-only') end
  run.visual = selection ~= nil
  run.prompt = selection or draft(run.buf)
  if not run.prompt then return warn('Use <leader>an for a new draft or send a visual selection') end
  if not run.prompt:find('%S') then return warn('Empty prompt') end
  if run.visual and #conversation.sections() > 0 and not conversation.bounds(run.buf) then
    return warn('Ambiguous conversation headers. Check the draft marker.')
  end
  vim.cmd('silent update')
  run.tick = api.nvim_buf_get_changedtick(run.buf)
  run.win, run.cursor = api.nvim_get_current_win(), api.nvim_win_get_cursor(0)
  with_target(run, false, function(label) launch(run, label) end)
end

function M.visual()
  local lines = fn.getregion(fn.getpos('v'), fn.getpos('.'), {
    type = fn.mode(), exclusive = vim.o.selection == 'exclusive',
  })
  vim.cmd('normal! ' .. vim.keycode('<Esc>'))
  M.send(table.concat(lines, '\n'))
end

function M.provider()
  local buf = api.nvim_get_current_buf()
  vim.ui.select({ 'codex', 'devin' }, { prompt = 'Provider for this note' }, function(choice)
    if choice and api.nvim_buf_is_valid(buf) then
      vim.b[buf].ai_provider = choice
      vim.notify('Provider set to ' .. choice)
    end
  end)
end

function M.status()
  if pending[api.nvim_buf_get_name(0)] then return vim.notify('Looking up Codex sandbox') end
  local run = active[api.nvim_buf_get_name(0)]
  if not run then
    local ctx = context()
    local target = ctx.podman and (podman.preferred(ctx) or 'Podman · choose with Space aC') or ctx.cwd
    return vim.notify(('%s · %s · %s'):format(ctx.provider, ctx.session or 'new session', target))
  end
  local now = os.time()
  vim.notify(('%s · %ds elapsed · %ds since output · %s'):format(run.provider,
    now - run.started, now - (run.activity or run.started), run.dir))
end

function M.cancel()
  local path = api.nvim_buf_get_name(0)
  if pending[path] then
    pending[path].cancelled = true
    progress.stop(pending[path], 'Cancelled')
    pending[path] = nil
    return vim.notify('Cancelled sandbox lookup')
  end
  local run = active[api.nvim_buf_get_name(0)]
  if not run then return warn('No active request for this note') end
  run.cancelled = true
  run.job:kill(15)
  vim.defer_fn(function()
    if active[run.path] == run and not run.job:is_closing() then run.job:kill(9) end
  end, 2000)
end

-- Import explicitly after an edit, rename or reload prevented automatic insertion.
-- The draft is always kept, even if it still matches the original prompt.
function M.recover()
  local buf, path = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
  if active[path] then return warn('Wait for the current request first') end
  local items = {}
  for _, name in ipairs(history.turns(path)) do
    local meta, dir = history.result(path, name)
    if meta and meta.status == 'completed' then
      items[#items + 1] = { name = name, dir = dir, meta = meta }
    end
  end
  if #items == 0 then return warn('No completed turns to insert') end
  vim.ui.select(items, {
    prompt = 'Insert a copy of a saved exchange',
    format_item = function(item)
      return item.name .. ' · ' .. item.meta.provider .. os.date(' · %Y-%m-%d %H:%M', item.meta.finished)
    end,
  }, function(item)
    if not item or api.nvim_get_current_buf() ~= buf or api.nvim_buf_get_name(buf) ~= path then return end
    if vim.bo.readonly or not vim.bo.modifiable then return warn('Conversation is read-only') end
    if #conversation.sections(buf) > 0 and not conversation.bounds(buf) then
      return warn('Check the conversation draft marker before inserting')
    end
    local prompt = history.read(fs.joinpath(item.dir, 'prompt.md')):gsub('\r\n', '\n')
    local reply = history.read(fs.joinpath(item.dir, 'response.md')):gsub('\r\n', '\n'):gsub('\n$', '')
    if not prompt:find('%S') or not reply:find('%S') then return warn('Incomplete turn archive') end
    conversation.insert(buf, prompt, reply, item.meta.provider,
      os.date('%Y-%m-%d %H:%M:%S', item.meta.finished), true)
  end)
end

function M.logs()
  local path = api.nvim_buf_get_name(0) .. '.ai'
  if fn.isdirectory(path) == 0 then return warn('No archived turns yet') end
  local files = {}
  for name, kind in fs.dir(path, { depth = 2 }) do
    if kind == 'file' then files[#files + 1] = name end
  end
  table.sort(files, function(a, b) return a > b end)
  vim.ui.select(files, { prompt = 'Turn archives' }, function(name)
    if name then vim.cmd.sview({ args = { fs.joinpath(path, name) }, magic = { file = false } }) end
  end)
end

function M.terminal()
  local ctx = context()
  if active[ctx.path] then return warn('Wait for the current request before resuming') end
  with_target(ctx, false, function()
    if api.nvim_get_current_buf() ~= ctx.buf then return warn('Return to the note to open a terminal') end
    vim.cmd.vnew()
    fn.jobstart(providers.terminal(ctx.provider, ctx.session, ctx.container), { term = true, cwd = ctx.cwd })
  end)
end

return M
