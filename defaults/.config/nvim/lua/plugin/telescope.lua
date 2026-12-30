local map = require('mappings')
local utl = require('utils.utils')

local M = {}

local function with_ignore_file(cmd)
  local dir = utl.has_win and vim.env.APPDATA or vim.fs.joinpath(vim.uv.os_homedir(), '.config')
  local path = vim.fs.joinpath(dir, 'ignore-file')
  if vim.fn.filereadable(path) == 1 then
    table.insert(cmd, '--ignore-file=' .. path)
  end
  return cmd
end

function M.file_options()
  local opts = { hidden = true, follow = true, file_ignore_patterns = { '%.git[/\\]' } }
  -- Telescope adds flags to the command for every invocation.
  if vim.fn.executable('rg') == 1 then
    opts.find_command = function()
      return with_ignore_file({ 'rg', '--files', '--color', 'never', '--glob', '!.git' })
    end
  else
    for _, bin in ipairs({ 'fd', 'fdfind' }) do
      if vim.fn.executable(bin) == 1 then
        opts.find_command = function()
          return with_ignore_file({ bin, '--type', 'f', '--color', 'never', '--exclude', '.git' })
        end
        break
      end
    end
  end
  if not opts.find_command and utl.has_win then
    -- Windows 'where' includes hidden files and does not support these flags.
    opts.hidden, opts.follow = nil, nil
  end
  return opts
end

function M.grep_command()
  return with_ignore_file({
    'rg', '--color=never', '--no-heading', '--with-filename', '--line-number',
    '--column', '--smart-case', '--hidden', '--follow', '--glob', '!.git',
  })
end

M.cust_path_display = function(opts, path)
  if utl.has_win then
    path = path:gsub('/', '\\')
  end -- normalize paths
  local tail = require('telescope.utils').path_tail(path)
  return string.format('%-35s %s', tail, path)
end

M.cust_layout_config = { height = 0.5, width = 0.6 }

M.cust_files_opts = {
  previewer = false,
  layout_config = M.cust_layout_config,
  path_display = M.cust_path_display,
}

M.cust_buff_opts = function()
  return {
    show_all_buffers = true,
    only_cwd = false,
    sort_mru = true,
    sort_lastused = true,
    previewer = false,
    path_display = M.cust_path_display,
    layout_config = M.cust_layout_config,
  }
end

function M.set_lsp_mappings(bufnr)
  local opts = { buffer = bufnr, silent = true }
  local prefix = '<localleader>lt'
  local ts = require('telescope.builtin')
  local mappings = {
    r = { ts.lsp_references, 'tele_references' },
    d = { ts.lsp_definitions, 'tele_definitions' },
    i = { ts.lsp_implementations, 'tele_implementations' },
    s = { ts.lsp_document_symbols, 'tele_document_symbols' },
    w = { ts.lsp_workspace_symbols, 'tele_workspace_symbols' },
  }

  map.keymaps_set(mappings, 'n', opts, prefix)

  -- Override default mappings with telescope lsp intelligent analogous
  prefix = '<localleader>'
  mappings = {
    D = {
      function()
        vim.cmd([[vsplit]])
        ts.lsp_definitions()
      end,
      'tele_lsp_definition_split',
    },
    d = { ts.lsp_definitions, 'tele_lsp_definition' },
    r = { ts.lsp_references, 'tele_lsp_references' },
  }

  map.keymaps_set(mappings, 'n', opts, prefix)
end

function M.find_files_sanitize(path)
  vim.validate('path', path, 'string')
  local Path = require('plenary.path')

  local ppath = Path:new(path)
  if not ppath:is_dir() then
    vim.notify(
      'telescope.lua: path not found: ' .. ppath:absolute(),
      vim.log.levels.ERROR
    )
    return
  end
  local opts = vim.deepcopy(M.cust_files_opts)
  local spath = ppath:absolute()
  opts['prompt_title'] = 'Files in "' .. spath .. '"...'
  opts['cwd'] = spath
  return opts
end

function M.find_files_yank(_prompt_bufnr)
  local actions = require('telescope.actions')
  local entry = require('telescope.actions.state').get_selected_entry()
  if not entry or not entry.path then return end
  local p = entry.path
  -- put the selected entry in the clipboard register
  vim.fn.setreg('p', p)
  vim.fn.setreg('*', p)
  vim.fn.setreg('+', p)
  -- close search window
  actions.close(_prompt_bufnr)
  print('Path copied to clipboard: ' .. p)
  -- Telescope runs async, in case you want to do something with special
  -- with this filename subscribe to this autocommand, value is in
  -- register p
  vim.api.nvim_exec_autocmds('User', { pattern = 'TelescopeFindFilesYankPost' })
end

function M.file_fuzzer_yank(path)
  local opts = M.find_files_sanitize(path)
  if not opts then return end

  opts['attach_mappings'] = function(_, map)
    map('i', '<cr>', M.find_files_yank)
    -- needs to return true if you want to map default_mappings and
    -- false if not
    return true
  end
  require('telescope.builtin').find_files(opts)
end

function M.file_fuzzer(path)
  local opts = M.find_files_sanitize(path)
  if not opts then return end

  opts['attach_mappings'] = function(_, map)
    map('i', '<c-y>', M.find_files_yank)
    if vim.ui.open then
      map({ 'i', 'n' }, '<C-o>', function(prompt_bufnr)
        local entry = require('telescope.actions.state').get_selected_entry()
        if not entry or not entry.path then
          return
        end

        local _, err = vim.ui.open(entry.path)
        if err then
          vim.notify(err, vim.log.levels.ERROR)
          return
        end

        require('telescope.actions').close(prompt_bufnr)
      end, { desc = 'Open in default app' })
    end
    -- needs to return true if you want to map default_mappings and
    -- false if not
    return true
  end
  require('telescope.builtin').find_files(opts)
end

return M
