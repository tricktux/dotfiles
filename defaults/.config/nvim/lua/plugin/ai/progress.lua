-- Share one status-line timer. Only live progress needs a Fidget handle.
local M = {}
local jobs, timer = {}, nil
local frames = { '⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏' }
local names = { codex = 'Codex', devin = 'Devin' }
local phases = {
  command_execution = 'Running a command',
  mcp_tool_call = 'Using a tool',
  web_search = 'Searching the web',
  file_change = 'Editing files',
}

-- Called from the libuv output callback. Only publish fixed labels, never
-- a command, prompt, tool result or partial answer. Redraw on the timer.
local function observe(run, line)
  local ok, event = pcall(vim.json.decode, line)
  if not ok or type(event) ~= 'table' then return end
  if event.type == 'turn.started' or event.type == 'item.completed' then
    run.phase = 'Working'
  elseif event.type == 'item.started' and type(event.item) == 'table' then
    run.phase = phases[event.item.type] or 'Working'
  elseif event.type == 'turn.completed' then
    run.phase = 'Saving reply'
  end
end

function M.output(run, write)
  local partial = ''
  return function(err, bytes)
    write(err, bytes)
    if not bytes or not jobs[run] or not jobs[run].handle then return end
    if run.provider == 'devin' then
      run.phase = 'Receiving reply'
      return
    end
    -- JSONL records can cross chunks. Skip large tool outputs here while
    -- keeping every byte in the archive above.
    local start = 1
    while true do
      local stop = bytes:find('\n', start, true)
      if partial and #partial + (stop or #bytes + 1) - start <= 16384 then
        partial = partial .. bytes:sub(start, stop and stop - 1 or -1)
      else
        partial = nil
      end
      if not stop then break end
      if partial then observe(run, partial) end
      partial, start = '', stop + 1
    end
  end
end

local function duration(seconds)
  return ('%d:%02d'):format(math.floor(seconds / 60), seconds % 60)
end

local function message(run, now)
  if run.cancelled then return 'Cancelling' end
  if not run.started then return 'Checking workspace' end
  local quiet = now - (run.activity or run.started)
  if quiet >= 30 then return 'No output for ' .. duration(quiet) end
  return run.phase or 'Waiting for reply'
end

local function refresh()
  local now, count, oldest = os.time(), 0, nil
  for run, job in pairs(jobs) do
    count = count + 1
    if not oldest or job.start < oldest.start then oldest = job end
    if job.handle then
      local text = message(run, now)
      if job.text ~= text then
        job.text = text
        pcall(job.handle.report, job.handle, { message = text })
      end
    end
  end

  local text = ''
  if oldest and vim.g.ai_statusline ~= false then
    local spinner = frames[math.floor(vim.uv.now() / 200) % #frames + 1]
    local label = count == 1 and oldest.name or ('AI ×' .. count)
    text = (' %s %s %s'):format(spinner, label, duration(math.max(0, now - oldest.start)))
  end
  if text ~= vim.g.markdown_ai_progress then
    vim.g.markdown_ai_progress = text
    vim.cmd.redrawstatus()
  end
end

function M.start(run)
  if jobs[run] then return refresh() end
  local now = os.time()
  local job = { start = now, name = names[run.provider] }
  jobs[run] = job
  if vim.g.ai_fidget == 'progress' then
    job.text = message(run, now)
    -- lazy.nvim can load Fidget here before the first LspAttach.
    local ok, handle = pcall(function()
      return require('fidget.progress').handle.create({
        lsp_client = { name = job.name },
        title = vim.fn.fnamemodify(run.path, ':t'),
        message = job.text,
      })
    end)
    if ok then job.handle = handle end
  end
  if not timer then
    timer = vim.uv.new_timer()
    timer:start(200, 200, vim.schedule_wrap(refresh))
  end
  refresh()
end

function M.stop(run, outcome)
  local job = jobs[run]
  if not job then return end
  jobs[run] = nil
  if not next(jobs) then
    timer:stop()
    timer:close()
    timer = nil
  end
  refresh()

  local elapsed = duration(math.max(0, os.time() - job.start))
  if job.handle then
    local ok = pcall(job.handle.report, job.handle, {
      message = outcome .. ' · ' .. elapsed, done = true,
    })
    if ok then return end
  end
  if outcome ~= 'Reply ready' and outcome ~= 'Reply archived' and outcome ~= 'Reply saved' then
    return
  end
  local note = vim.fn.fnamemodify(run.path, ':t')
  if vim.g.ai_fidget ~= false then
    local ok = pcall(function()
      require('fidget').notify(('%s · %s · %s'):format(outcome, note, elapsed),
        vim.log.levels.INFO, { annote = job.name, ttl = 4 })
    end)
    if ok then return end
  end
  -- The caller already warns about archived replies and missing session IDs.
  if outcome == 'Reply ready' then
    vim.notify(('%s replied in %s (%s)'):format(run.provider, note, elapsed),
      vim.log.levels.INFO, { title = 'AI reply ready' })
  end
end

return M
