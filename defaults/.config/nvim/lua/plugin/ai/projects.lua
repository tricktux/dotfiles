local api, fn, fs = vim.api, vim.fn, vim.fs
local wiki = require('plugin.wiki')
local M = {}

function M.list()
  local projects = {}
  local current = api.nvim_buf_get_name(0)
  for _, name in ipairs({ 'work', 'personal' }) do
    local root = wiki.path[name]
    if root then
      for _, project in ipairs(wiki.projects(root)) do
        local path = fs.joinpath(root, 'projects', project)
        projects[#projects + 1] = { path = path, label = name .. ' / ' .. project,
          current = fs.relpath(path, current) ~= nil }
      end
    end
  end
  table.sort(projects, function(a, b)
    if a.current ~= b.current then return a.current end
    if a.current then return #a.path > #b.path end
    return a.label < b.label
  end)
  return projects
end

local function choose(action)
  local projects = M.list()
  if #projects == 0 then
    local path = api.nvim_buf_get_name(0)
    local dir = path == '' and fn.getcwd() or M.cwd(path)
    projects = { { path = dir, label = 'Current directory' } }
  end
  vim.ui.select(projects, {
    prompt = 'Conversation project',
    format_item = function(item) return item.label .. '  (' .. item.path .. ')' end,
  }, function(item)
    if item then action(item.path) end
  end)
end

local function open(path)
  vim.cmd.edit({ args = { path }, magic = { file = false } })
end

function M.create(project, title)
  local dir = fs.joinpath(project, 'ai', os.date('%Y-%m-%d'))
  fn.mkdir(dir, 'p')
  local slug = title:lower():gsub('[%s%p]+', '-'):gsub('^%-', ''):gsub('%-$', '')
  local stem = fs.joinpath(dir, os.date('%H%M%S-') .. fn.strcharpart(slug, 0, 54))
  local path, n = stem .. '.md', 1
  while vim.uv.fs_stat(path) or vim.uv.fs_stat(path .. '.ai') do
    n = n + 1
    path = stem .. '-' .. n .. '.md'
  end
  local lines = { '# ' .. title, '', require('plugin.ai.conversation').draft, '', '' }
  assert(fn.writefile(lines, path) == 0)
  open(path)
  api.nvim_win_set_cursor(0, { #lines, 0 })
  return path
end

function M.new()
  choose(function(project)
    vim.ui.input({ prompt = 'Conversation title: ' }, function(title)
      if title and title:find('%S') then M.create(project, vim.trim(title)) end
    end)
  end)
end

function M.history()
  choose(function(project)
    local root = fs.joinpath(project, 'ai')
    local paths = {}
    if fn.isdirectory(root) == 1 then
      for name, kind in fs.dir(root, { depth = 2 }) do
        if kind == 'file' and name:match('%.md$') then paths[#paths + 1] = name end
      end
    end
    if #paths == 0 then return vim.notify('No saved conversations for this project') end
    table.sort(paths, function(a, b) return a > b end)
    vim.ui.select(paths, { prompt = 'Open conversation' }, function(name)
      if name then open(fs.joinpath(root, name)) end
    end)
  end)
end

function M.cwd(path)
  local dir = fs.dirname(path)
  local parent = fs.dirname(dir)
  if fs.basename(parent) == 'ai' and fs.basename(dir):match('^%d%d%d%d%-%d%d%-%d%d$') then
    return fs.dirname(parent)
  end
  return dir
end

return M
