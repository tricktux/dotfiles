local luv = vim.uv
local home = luv.os_homedir()

local M = {}

M.path = {
  default = vim.fs.joinpath(home, 'Documents/wiki'),
  work = nil,
  personal = nil,
  org = {
    main = [[/org/notes.org]],
    random = [[/org/random.org]],
  },
}

M.path.find = function(wikis)
  vim.validate('wikis', wikis, 'table')
  for _, dir in pairs(wikis) do
    local w = luv.fs_stat(dir)
    if w and w.type == 'directory' then
      return dir
    end
  end

  return nil
end

local exists = function(folder)
  local stat = luv.fs_stat(folder)
  return stat and stat.type == 'directory' and true or false
end

function M:add_rtp()
  local work = luv.os_getenv('WIKI_WORK')
  if not work then
    return
  end

  local lua_dir = vim.fs.joinpath(work, 'projects', 'dev', 'lua')
  if not exists(lua_dir) then
    return
  end

  lua_dir = vim.fs.joinpath(work, 'projects', 'dev')
  if not vim.tbl_contains(vim.opt.runtimepath:get(), lua_dir) then
    vim.opt.runtimepath:append(lua_dir)
  end
end

function M:setup()
  local w = luv.os_getenv('WIKI_WORK')
  if w then
    M.path.work = exists(w) and w or nil
    if not M.path.work then
      print('ERROR: Invalid WIKI_WORK directory: ' .. w)
    end
  end
  local p = luv.os_getenv('WIKI_PERSONAL')
  if not p then
    vim.fn.mkdir(self.path.default, 'p')
    self.path.personal = self.path.default
    return
  end

  M.path.personal = exists(p) and p or nil
  if not M.path.personal then
    print('ERROR: Invalid WIKI_PERSONAL directory: ' .. p)
    return
  end
  vim.g.advanced_plugins = 1
end

-- Get list of project directories (updated for nested projects)
function M.projects(root)
  local projects_path = vim.fs.joinpath(root, 'projects')

  -- Check if projects directory exists
  if vim.fn.isdirectory(projects_path) == 0 then
    return {}
  end

  local projects = {}

  -- Recursive function to find projects with depth limit
  local function find_projects_recursive(path, relative_path, depth)
    if depth > 3 then
      return
    end -- Max 3 levels

    for name, type in vim.fs.dir(path) do
      if type == 'directory' then
        local current_path = vim.fs.joinpath(path, name)
        local current_relative = relative_path
            and (relative_path .. '/' .. name)
          or name

        -- Check if this directory contains a project file
        local project_file_name = current_relative:gsub('/', '-') .. '.md'
        local project_file_path =
          vim.fs.joinpath(current_path, project_file_name)

        if vim.fn.filereadable(project_file_path) == 1 then
          table.insert(projects, current_relative)
        end

        -- Recurse into subdirectories
        find_projects_recursive(current_path, current_relative, depth + 1)
      end
    end
  end

  find_projects_recursive(projects_path, nil, 1)

  table.sort(projects)
  return projects
end

return M
