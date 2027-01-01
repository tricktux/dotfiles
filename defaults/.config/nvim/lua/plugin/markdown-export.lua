local M = {}
local running = {}
local filter = vim.api.nvim_get_runtime_file('pandoc/page-title.lua', false)[1]

local function open_html(path)
  -- Avoid cmd.exe interpreting special characters in Windows paths.
  local opts = vim.fn.has('win32') == 1 and { cmd = { 'explorer.exe' } } or nil
  local ok, job, err = pcall(vim.ui.open, path, opts)
  if not ok or not job then
    vim.notify('Cannot open HTML: ' .. tostring(err or job), vim.log.levels.WARN)
  end
end

local function render(format, preview)
  local input = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= '' or input == '' then
    return vim.notify('Save the Markdown file before exporting', vim.log.levels.WARN)
  end
  local output = vim.fn.fnamemodify(input, ':r') .. '.html'
  if output:lower() == input:lower() then
    return vim.notify('HTML export would overwrite the source', vim.log.levels.ERROR)
  end
  if running[output] then
    return vim.notify('Already exporting ' .. output, vim.log.levels.WARN)
  end
  if not filter then
    return vim.notify('Missing pandoc/page-title.lua on runtimepath', vim.log.levels.ERROR)
  end
  if vim.bo.modified then
    local ok, err = pcall(vim.cmd.update, { mods = { silent = true } })
    if not ok then
      return vim.notify('Cannot save Markdown: ' .. err, vim.log.levels.ERROR)
    end
  end
  if vim.fn.filereadable(input) == 0 then
    return vim.notify('Cannot read ' .. input, vim.log.levels.ERROR)
  end

  -- Keep the extension inside the output argument, even on Windows.
  local cmd = {
    'pandoc', '--from=markdown', '--to=' .. format,
    '--standalone', '--embed-resources', '--lua-filter', filter,
  }
  if preview then
    local dir = vim.fs.dirname(filter)
    vim.list_extend(cmd, {
      '--css', vim.fs.joinpath(dir, 'reading.css'),
      '--lua-filter', vim.fs.joinpath(dir, 'conversation.lua'),
      '--toc', '--toc-depth=2',
    })
  end
  vim.list_extend(cmd, { '--output', output, '--', input })
  local opts = { cwd = vim.fs.dirname(input), text = true }
  local function finish(result)
    running[output] = nil
    local message = vim.trim(result.stderr or '')
    if result.code ~= 0 or result.signal ~= 0 then
      if message == '' then
        message = ('exit code %d, signal %d'):format(result.code, result.signal)
      end
      return vim.notify('Pandoc failed: ' .. message, vim.log.levels.ERROR)
    end
    if vim.fn.filereadable(output) == 0 then
      return vim.notify('Pandoc did not create ' .. output, vim.log.levels.ERROR)
    end
    local summary = 'Exported ' .. output
    if message ~= '' then
      vim.notify(summary .. '\n' .. message, vim.log.levels.WARN)
    else
      vim.notify(summary)
    end
    if preview then open_html(output) end
  end
  running[output] = true
  local ok, err = pcall(vim.system, cmd, opts, vim.schedule_wrap(finish))
  if not ok then
    running[output] = nil
    vim.notify('Cannot start Pandoc: ' .. err, vim.log.levels.ERROR)
  end
end

function M.html()
  render('html5', false)
end

function M.preview()
  render('html5', true)
end

function M.slides()
  render('revealjs', false)
end

return M
