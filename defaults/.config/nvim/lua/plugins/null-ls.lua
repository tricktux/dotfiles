local utl = require('utils.utils')
local map = require('mappings')

local function get_sources_for_filetype(ft)
  local srcs = require('null-ls').get_sources()
  local ret = {}
  for _, v in pairs(srcs) do
    if v.filetypes[ft] == true then
      table.insert(ret, v.name)
    end
  end

  return ret
end

local maps = {}
maps.mode = 'n'
maps.prefix = '<leader>tn'
maps.opts = { silent = true }
maps.mappings = {
  d = {
    function()
      local ft = vim.opt.filetype:get()
      local srcs = get_sources_for_filetype(ft)
      if vim.tbl_isempty(srcs) then
        vim.notify(
          "No null-ls sources installed for '" .. ft .. "'",
          vim.log.levels.WARN
        )
        return
      end
      vim.ui.select(srcs, {
        prompt = 'Select source to disable:',
        format_item = nil,
      }, function(choice)
        require('null-ls').disable(choice)
      end)
    end,
    'disable_source',
  },
  e = {
    function()
      local ft = vim.opt.filetype:get()
      local srcs = get_sources_for_filetype(ft)
      if vim.tbl_isempty(srcs) then
        vim.notify(
          "No null-ls sources installed for '" .. ft .. "'",
          vim.log.levels.WARN
        )
        return
      end
      vim.ui.select(srcs, {
        prompt = 'Select source to enable:',
        format_item = nil,
      }, function(choice)
        require('null-ls').enable(choice)
      end)
    end,
    'enable_source',
  },
  s = {
    function()
      local ft = vim.opt.filetype:get()
      local srcs = get_sources_for_filetype(ft)
      if vim.tbl_isempty(srcs) then
        vim.notify(
          "No null-ls sources installed for '" .. ft .. "'",
          vim.log.levels.WARN
        )
        return
      end
      vim.ui.select(srcs, {
        prompt = 'Select source to toggle:',
        format_item = nil,
      }, function(choice)
        require('null-ls').toggle(choice)
      end)
    end,
    'toggle_source',
  },
  E = {
    function()
      local ft = vim.opt.filetype:get()
      local srcs = get_sources_for_filetype(ft)
      if vim.tbl_isempty(srcs) then
        vim.notify(
          "No null-ls sources installed for '" .. ft .. "'",
          vim.log.levels.WARN
        )
        return
      end
      for _, v in pairs(srcs) do
        require('null-ls').enable(v)
      end
    end,
    'disable_all',
  },
  D = {
    function()
      local ft = vim.opt.filetype:get()
      local srcs = get_sources_for_filetype(ft)
      if vim.tbl_isempty(srcs) then
        vim.notify(
          "No null-ls sources installed for '" .. ft .. "'",
          vim.log.levels.WARN
        )
        return
      end
      for _, v in pairs(srcs) do
        require('null-ls').disable(v)
      end
    end,
    'disable_all',
  },
  v = {
    function()
      vim.b.null_enable_vale = 1
      require('null-ls').enable('vale')
    end,
    'vale_enable',
  },
  V = {
    function()
      vim.b.null_enable_vale = 0
      require('null-ls').disable('vale')
    end,
    'vale_disable',
  },
}

--- Dependencies:
local function get_plantuml()
  return {
    name = 'plantuml',
    filetypes = { 'plantuml' },
    method = require('null-ls').methods.DIAGNOSTICS,
    generator = require('null-ls').generator({
      command = 'plantuml',
      args = { '$FILENAME' },
      to_stdin = true,
      from_stderr = true,
      -- choose an output format (raw, json, or line)
      format = 'raw',
      check_exit_code = function(code, stderr)
        local success = code == 0

        if not success then
          -- can be noisy for things that run often (e.g. diagnostics), but can
          -- be useful for things that run on demand (e.g. formatting)
          print(stderr)
        end

        return success
      end,
      -- use helpers to parse the output from string matchers,
      -- or parse it manually with a function
      -- 'errorformat': '%EError line %l in file: %f,%Z%m',
      on_output = require('null-ls.helpers').diagnostics.from_errorformat(
        [[%EError line %l in file: %f,%Z%m]],
        'plantuml'
      ),
    }),
  }
end

local function setup()
  local null = require('null-ls')
  local sources = {}
  if vim.fn.executable('vale') > 0 then
    -- Initially run 'vale sync' to download style paths
    -- Check config with 'vale ls-config'
    table.insert(
      sources,
      null.builtins.diagnostics.vale.with({
        filetypes = {},
        extra_args = vim.fn.has('unix') > 0
            and { '--config=' .. vim.fs.normalize('$XDG_CONFIG_HOME/.vale.ini') }
          or {},
        runtime_condition = function(params)
          -- It's really annoying and slow on windows
          -- Register source, but enable it manually
          return vim.b.null_enable_vale == 1
        end,
      })
    )
  end
  if vim.fn.executable('trivy') > 0 then
    table.insert(sources, null.builtins.diagnostics.trivy)
  end
  if vim.fn.executable('markdownlint') > 0 then
    table.insert(
      sources,
      null.builtins.diagnostics.markdownlint.with({
        extra_filetypes = { 'text' },
      })
    )
  end
  if vim.fn.executable('write-good') > 0 then
    table.insert(sources, null.builtins.diagnostics.write_good)
  end
  if vim.fn.executable('proselint') > 0 then
    table.insert(
      sources,
      null.builtins.diagnostics.proselint.with({
        extra_filetypes = { 'text' },
      })
    )
  end
  if vim.fn.executable('codespell') > 0 then
    table.insert(sources, null.builtins.diagnostics.codespell)
  end
  if vim.fn.executable('mypy') > 0 then
    table.insert(sources, null.builtins.diagnostics.mypy)
  end
  if vim.fn.executable('pylint') > 0 then
    table.insert(sources, null.builtins.diagnostics.pylint)
  end
  if vim.fn.executable('cmake-lint') > 0 then
    table.insert(sources, null.builtins.diagnostics.cmake_lint)
  end
  if vim.fn.executable('statix') > 0 then
    table.insert(sources, null.builtins.diagnostics.statix)
  end
  if vim.fn.executable('cppcheck') > 0 then
    -- table.insert(sources, null.builtins.diagnostics.cppcheck)
    table.insert(
      sources,
      null.builtins.diagnostics.cppcheck.with({
        extra_args = { '--language=c++', '-j=16' },
      })
    )
  end

  if utl.log then
    utl.log.debug('Configured none-ls sources', #sources)
  end
  null.setup({
    debug = false,
    should_attach = function(buf)
      return not require('utils.filesystem').is_large_buffer(buf)
    end,
    debounce = 250,
    default_timeout = 60000,
    diagnostics_format = '(#{s}): #{m}',
    -- TODO: loop through sources to check if there's a formatting source
    -- Only then overwrite mappings.
    on_attach = function()
      -- Null ls on demand
      vim.b.null_enable_vale = 0
    end,
    on_exit = nil,
    sources = sources,
  })
  if vim.fn.executable('plantuml') > 0 then
    null.register(get_plantuml())
  end
  map:keymaps_sets(maps)
end

return {
  'nvimtools/none-ls.nvim',
  event = { 'BufReadPre', 'BufNewFile' },
  config = function()
    setup()
  end,
}
