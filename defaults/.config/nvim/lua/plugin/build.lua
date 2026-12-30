local M = {}

local function command()
  if vim.fn.executable('dotnet') == 1 then
    return { 'dotnet', 'msbuild' }
  end
  if vim.fn.executable('msbuild') == 1 then
    return { 'msbuild' }
  end
  if vim.fn.has('win32') == 1 then
    for _, pattern in ipairs({
      '$ProgramFiles/Microsoft Visual Studio/*/*/MSBuild/Current/Bin/MSBuild.exe',
      'C:/Program Files (x86)/Microsoft Visual Studio/*/*/MSBuild/*/Bin/MSBuild.exe',
      'C:/Program Files (x86)/MSBuild/14.0/Bin/MSBuild.exe',
      '$WINDIR/Microsoft.NET/Framework/v4.0.30319/MSBuild.exe',
    }) do
      local paths = vim.fn.glob(pattern, false, true)
      if #paths > 0 then return { paths[#paths] } end
    end
  end
end

function M.items(lines, cwd)
  local items = {}
  for _, line in ipairs(lines) do
    local path, row, col, kind, text = line:match(
      '^%s*(.-)%((%d+),?(%d*)%):%s*(%a+)%s+(.+)'
    )
    if kind == 'error' or kind == 'warning' then
      if not vim.startswith(path, '/') and not path:match('^%a:[/\\]') and not vim.startswith(path, [[\\]]) then
        path = vim.fs.joinpath(cwd, path)
      end
      table.insert(items, {
        filename = path,
        lnum = tonumber(row),
        col = tonumber(col) or 1,
        type = kind == 'error' and 'E' or 'W',
        text = text,
      })
    end
  end
  return items
end

local running = false
function M.run(target)
  if running then
    return vim.notify('MSBuild is already running', vim.log.levels.WARN)
  end
  local cmd = command()
  if not cmd then
    return vim.notify('Cannot find dotnet or MSBuild', vim.log.levels.WARN)
  end
  local cwd
  if target ~= '' then
    target = vim.fs.abspath(target)
    cwd = vim.fs.dirname(target)
    table.insert(cmd, target)
  else
    cwd = vim.fs.root(0, function(name)
      return name:match('%.%w+proj$') or name:match('%.slnx?$')
    end) or vim.fn.getcwd()
  end
  vim.list_extend(cmd, { '-nologo', '-property:GenerateFullPaths=true', '-clp:NoSummary' })
  vim.system(cmd, { cwd = cwd, text = true }, vim.schedule_wrap(function(result)
    running = false
    local output = (result.stdout or '') .. '\n' .. (result.stderr or '')
    local lines = vim.split(output, '\n', { trimempty = true })
    local items = M.items(lines, cwd)
    local failed = result.code ~= 0
    local list = { title = 'MSBuild ' .. cwd, items = items }
    if failed and not vim.iter(items):any(function(item) return item.type == 'E' end) then
      -- Project-level failures may have no filename or line number.
      list.items = nil
      list.lines = lines
      list.efm = '%+G%.%#'
    end
    vim.fn.setqflist({}, ' ', list)
    if failed or #items > 0 then vim.cmd('copen') end
    vim.notify(failed and 'MSBuild failed' or 'MSBuild finished',
      failed and vim.log.levels.ERROR or vim.log.levels.INFO)
  end))
  running = true
end

return M
