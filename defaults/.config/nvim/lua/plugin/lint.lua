local lint = require('lint')
local api = vim.api
local M = {}

-- Only these tools may run on a write, including an autosave.
local on_save = {
  markdown = 'markdownlint',
  text = 'markdownlint',
  sh = 'shellcheck',
  bash = 'shellcheck',
  cmake = 'cmake_lint',
}

local manual = {
  markdown = { 'write_good', 'proselint' },
  text = { 'write_good', 'proselint' },
  tex = { 'proselint' },
  python = { 'mypy', 'pylint' },
  c = { 'cppcheck' },
  cpp = { 'cppcheck' },
  nix = { 'statix' },
  plantuml = { 'plantuml' },
}
for _, ft in ipairs({
  'terraform', 'tf', 'terraform-vars', 'helm', 'dockerfile', 'yaml', 'json',
}) do
  manual[ft] = { 'trivy' }
end

local function tools(buf)
  local ft = vim.bo[buf].filetype
  local names = { 'codespell', 'vale' }
  if on_save[ft] then table.insert(names, 1, on_save[ft]) end
  return vim.list_extend(names, manual[ft] or {})
end

local function enabled(buf, name)
  local choice = (vim.b[buf].lint_enabled or {})[name]
  if choice ~= nil then return choice end
  return on_save[vim.bo[buf].filetype] == name
end

local function installed(name)
  return vim.fn.executable(lint.linters[name].cmd) == 1
end

-- Ignore results from processes still running when a tool is switched off.
local function guard(linter)
  local parse = linter.parser
  linter.parser = function(output, buf, cwd)
    if not enabled(buf, linter.name) then return {} end
    return parse(output, buf, cwd)
  end
  return linter
end

local function run(buf, names, quiet)
  if vim.bo[buf].buftype ~= '' or api.nvim_buf_get_name(buf) == ''
    or require('utils.filesystem').is_large_buffer(buf)
  then
    if not quiet then
      vim.notify('Linting requires a named file within the size limit', vim.log.levels.WARN)
    end
    return
  end
  local selected = {}
  for _, name in ipairs(names) do
    if enabled(buf, name) and installed(name) then
      if vim.bo[buf].modified and not lint.linters[name].stdin then
        vim.notify('Save the file before running ' .. name, vim.log.levels.WARN)
      else
        table.insert(selected, name)
      end
    end
  end
  if #selected == 0 then
    if not quiet then vim.notify('No runnable linters. Use <leader>tns to select tools.') end
    return
  end
  api.nvim_buf_call(buf, function()
    lint.try_lint(selected, { wrap_linter = guard })
  end)
end

local function set_enabled(buf, names, value)
  local state = vim.b[buf].lint_enabled or {}
  local selected = {}
  for _, name in ipairs(names) do
    if not value then
      state[name] = false
      vim.diagnostic.reset(lint.get_namespace(name), buf)
    elseif installed(name) then
      state[name] = true
      table.insert(selected, name)
    elseif #names == 1 then
      vim.notify('Missing executable: ' .. lint.linters[name].cmd, vim.log.levels.WARN)
    end
  end
  vim.b[buf].lint_enabled = state
  if #selected > 0 then run(buf, selected) end
end

local function picker(value)
  local buf = api.nvim_get_current_buf()
  local actions = require('telescope.actions')
  local action_state = require('telescope.actions.state')
  local verb = value == nil and 'Toggle' or (value and 'Enable' or 'Disable')
  require('telescope.pickers').new({}, {
    -- A resumed picker could otherwise change the buffer it originally captured.
    cache_picker = false,
    prompt_title = verb .. ' buffer linter',
    finder = require('telescope.finders').new_table({
      results = tools(buf),
      entry_maker = function(name)
        local status = enabled(buf, name) and '[x]' or '[ ]'
        local mode = on_save[vim.bo[buf].filetype] == name and 'on save' or 'manual'
        if not installed(name) then mode = 'missing ' .. lint.linters[name].cmd end
        return {
          value = name,
          ordinal = name,
          display = ('%s %-16s %s'):format(status, name, mode),
        }
      end,
    }),
    sorter = require('telescope.config').values.generic_sorter({}),
    attach_mappings = function(prompt)
      actions.select_default:replace(function()
        local entry = action_state.get_selected_entry()
        actions.close(prompt)
        if not entry or not api.nvim_buf_is_valid(buf) then return end
        local choice = value
        if choice == nil then choice = not enabled(buf, entry.value) end
        set_enabled(buf, { entry.value }, choice)
      end)
      return true
    end,
  }):find()
end

local function run_enabled()
  local buf = api.nvim_get_current_buf()
  run(buf, tools(buf))
end

function M.setup()
  lint.linters.plantuml = {
    cmd = 'plantuml',
    args = { '-checkonly' },
    stdin = false,
    ignore_exitcode = true,
    stream = 'both',
    parser = require('lint.parser').from_errorformat(
      '%EError line %l in file: %f,%Z%m', { source = 'plantuml' }
    ),
  }
  local config = vim.fs.joinpath(vim.fs.dirname(vim.fn.stdpath('config')), '.vale.ini')
  if vim.fn.filereadable(config) == 1 then
    local vale = vim.deepcopy(lint.linters.vale)
    table.insert(vale.args, 1, '--config=' .. config)
    lint.linters.vale = vale
  end
  api.nvim_create_autocmd('BufWritePost', {
    group = api.nvim_create_augroup('FileLint', { clear = true }),
    callback = function(ev)
      local name = on_save[vim.bo[ev.buf].filetype]
      if name then run(ev.buf, { name }, true) end
    end,
  })
  api.nvim_create_user_command('Lint', run_enabled, { desc = 'Run enabled buffer linters' })
  require('mappings').keymaps_set({
    s = { picker, 'Toggle buffer linter' },
    e = { function() picker(true) end, 'Enable and run linter' },
    d = { function() picker(false) end, 'Disable linter' },
    r = { run_enabled, 'Run enabled linters' },
    E = { function() set_enabled(0, tools(0), true) end, 'Enable and run all installed linters' },
    D = { function() set_enabled(0, tools(0), false) end, 'Disable all buffer linters' },
    v = { function() set_enabled(0, { 'vale' }, true) end, 'Enable and run Vale' },
    V = { function() set_enabled(0, { 'vale' }, false) end, 'Disable Vale' },
  }, 'n', nil, '<leader>tn')
end

return M
