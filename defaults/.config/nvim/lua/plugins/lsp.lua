local vks = vim.keymap.set
local map = require('mappings')

local M = {}

-- Mason enables its installed servers. Also support tools installed on PATH.
local servers = {
  clangd = 'clangd',
  rust_analyzer = 'rust-analyzer',
  ruff = 'ruff',
  pyright = 'pyright-langserver',
  omnisharp = 'omnisharp',
  zls = 'zls',
}

local function supports(bufnr, method)
  return #vim.lsp.get_clients({ bufnr = bufnr, method = method }) > 0
end

function M.set_lsp_mappings(bufnr)
  local opts = { silent = true, buffer = bufnr }
  local prefix = '<localleader>l'
  local lprefix = '<leader>l'
  local lsp = vim.lsp
  local diag = vim.diagnostic
  local list = function()
    vim.print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
  end
  local workspace = {
    a = { lsp.buf.add_workspace_folder, 'add_workspace_folder' },
    r = { lsp.buf.remove_workspace_folder, 'remove_workspace_folder' },
    l = { list, 'list_folders' },
  }

  map.keymaps_set(workspace, 'n', opts, prefix .. 'w')
  map.keymaps_set(workspace, 'n', opts, lprefix .. 'w')
  local rename = vim.fn.exists(':IncRename') > 0 and ':IncRename '
    or lsp.buf.rename

  local mappings = {
    R = { rename, 'rename' },
    e = { lsp.buf.declaration, 'declaration' },
    d = { lsp.buf.definition, 'definition' },
    h = { lsp.buf.hover, 'hover' },
    i = { lsp.buf.implementation, 'implementation' },
    H = { lsp.buf.signature_help, 'signature_help' },
    D = { lsp.buf.type_definition, 'type_definition' },
    r = { lsp.buf.references, 'references' },
    S = { function()
      for _, client in ipairs(lsp.get_clients({ bufnr = bufnr })) do
        client:stop()
      end
    end, 'stop_client' },
    n = { vim.diagnostic.open_float, 'show_line_diagnostics' },
    a = { vim.lsp.buf.code_action, 'code_action' },
    t = { '<cmd>LspRestart<cr>', 'lsp_restart' },
  }

  map.keymaps_set(mappings, 'n', opts, prefix)
  map.keymaps_set(mappings, 'n', opts, lprefix)

  -- Override default mappings with lsp intelligent analougous
  prefix = ']l'
  opts.desc = 'diagnostic_next'
  vks('n', prefix, function() diag.jump({ count = 1 }) end, opts)
  prefix = '[l'
  opts.desc = 'diagnostic_prev'
  vks('n', prefix, function() diag.jump({ count = -1 }) end, opts)
  prefix = '<localleader>'
  mappings = {
    D = {
      function()
        vim.cmd([[vsplit]])
        lsp.buf.definition()
      end,
      'lsp_definition_split',
    },
    E = {
      function()
        vim.cmd([[vsplit]])
        lsp.buf.declaration()
      end,
      'lsp_declaration_split',
    },
    H = { lsp.buf.signature_help, 'lsp_signature_help' },
    R = { rename, 'lsp_rename' },
    d = { lsp.buf.definition, 'lsp_definition' },
    r = { lsp.buf.references, 'lsp_references' },
    n = { vim.diagnostic.open_float, 'show_line_diagnostics' },
    h = { lsp.buf.hover, 'lsp_hover' },
  }

  -- Set some keybinds conditional on server capabilities
  vks({ 'n', 'v' }, '<plug>format_code', function()
    lsp.buf.format({ async = true, timeout_ms = 5000 })
  end, { silent = true, buffer = bufnr, desc = 'formatting' })

  map.keymaps_set(mappings, 'n', opts, prefix)
  require('plugin.telescope').set_lsp_mappings(bufnr)

  local hov_ok, hov = pcall(require, 'pretty_hover')
  if hov_ok then
    vks('n', '<localleader>h', hov.hover, { silent = true, buffer = bufnr })
  end
  local trbl_ok, trbl = pcall(require, 'trouble')
  if trbl_ok then
    vks('n', '<s-u>', function()
      trbl.toggle({ mode = 'diagnostics', filter = { buf = 0 } })
    end, { silent = true, buffer = bufnr })
  end
end

local function update_highlights(buf, group)
  vim.api.nvim_clear_autocmds({ group = group, buffer = buf })
  if not supports(buf, 'textDocument/documentHighlight') then
    return
  end
  vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
    callback = vim.lsp.buf.document_highlight,
    buffer = buf,
    group = group,
  })
  vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
    callback = vim.lsp.buf.clear_references,
    buffer = buf,
    group = group,
  })
end

function M.setup_lsp_attach()
  local group = vim.api.nvim_create_augroup('lsp-attach', { clear = true })
  local highlights = vim.api.nvim_create_augroup('lsp-highlight', { clear = true })

  vim.api.nvim_create_autocmd('LspDetach', {
    group = group,
    -- LspDetach runs before the client is removed from the buffer.
    callback = vim.schedule_wrap(function(event)
      if vim.api.nvim_buf_is_loaded(event.buf) then
        update_highlights(event.buf, highlights)
        if not supports(event.buf, 'textDocument/documentHighlight') then
          vim.api.nvim_buf_call(event.buf, vim.lsp.buf.clear_references)
        end
      end
    end),
  })

  vim.api.nvim_create_autocmd('LspAttach', {
    group = group,
    callback = function(event)
      local buf = event.buf
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if not client then
        return
      end
      M.set_lsp_mappings(buf)
      -- Leave tagfunc and formatexpr to the native capability-aware defaults.
      vim.bo[buf].omnifunc = ''
      if client.name == 'clangd' then
        vks('n', '<localleader>a', '<cmd>LspClangdSwitchSourceHeader<cr>', { buffer = buf })
        vks('n', '<localleader>A', '<cmd>vs<cr><cmd>LspClangdSwitchSourceHeader<cr>', { buffer = buf })
      end

      local ok, sig = pcall(require, 'lsp_signature')
      if ok then
        sig.on_attach(nil, buf)
      end
      if client:supports_method('textDocument/foldingRange', buf) then
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          if not vim.wo[win].diff then
            vim.wo[win][0].foldmethod = 'expr'
            vim.wo[win][0].foldexpr = 'v:lua.vim.lsp.foldexpr()'
          end
        end
      end
      if client:supports_method('textDocument/inlayHint', buf) then
        local hints = vim.lsp.inlay_hint
        local filter = { bufnr = buf }
        hints.enable(true, filter)
        vks('n', '<leader>ti', function()
          hints.enable(not hints.is_enabled(filter), filter)
        end, { buffer = buf, desc = 'toggle_inlay_hints' })
      end
      if client:supports_method('textDocument/codeLens', buf) and vim.lsp.codelens.enable then
        vim.lsp.codelens.enable(true, { bufnr = buf })
      end
      update_highlights(buf, highlights)
    end,
  })
end

function M:config()
  self.setup_lsp_attach()
  -- A project config supplying only a command must never match all files.
  vim.lsp.config('clangd', {
    filetypes = { 'c', 'c.doxygen', 'cpp', 'cpp.doxygen', 'objc', 'objcpp', 'cuda' },
  })
  for name, command in pairs(servers) do
    if vim.fn.executable(command) == 1 and vim.lsp.config[name] then
      vim.lsp.enable(name)
    end
  end
end

return {
  {
    'neovim/nvim-lspconfig',
    event = { 'BufReadPre', 'BufNewFile' },
    config = function()
      M:config()
    end,
  },
  {
    'mason-org/mason.nvim',
    event = { 'BufReadPre', 'BufNewFile' },
    opts = {},
  },
  {
    'mason-org/mason-lspconfig.nvim',
    event = { 'BufReadPre', 'BufNewFile' },
    dependencies = {
      'neovim/nvim-lspconfig',
      'mason-org/mason.nvim',
    },
    opts = {
      ensure_installed = {},
    },
  },
  {
    'ray-x/lsp_signature.nvim',
    event = 'LspAttach',
  },
  {
    'hrsh7th/cmp-nvim-lsp',
    event = 'LspAttach',
  },
  {
    'j-hui/fidget.nvim',
    event = 'LspAttach',
    opts = {},
  },
  {
    'dgagn/diagflow.nvim',
    event = { 'LspAttach' },
    opts = {
      scope = 'line',
    },
  },
  {
    'folke/trouble.nvim',
    event = { 'LspAttach' },
    cmd = 'Trouble',
    keys = {
      {
        '<leader>oj',
        '<cmd>Trouble<cr>',
        desc = 'Trouble cmd',
      },
      {
        '<leader>ot',
        '<cmd>Trouble diagnostics toggle<cr>',
        desc = 'Diagnostics (Trouble)',
      },
      {
        '<leader>od',
        '<cmd>Trouble diagnostics toggle filter.buf=0<cr>',
        desc = 'Buffer Diagnostics (Trouble)',
      },
      {
        '<leader>ob',
        '<cmd>Trouble symbols toggle focus=false<cr>',
        desc = 'Symbols sidebar (Trouble)',
      },
      {
        '<leader>os',
        '<cmd>Trouble lsp_document_symbols<cr>',
        desc = 'Symbols Quickfix (Trouble)',
      },
      {
        '<leader>ol',
        '<cmd>Trouble loclist toggle<cr>',
        desc = 'Location List (Trouble)',
      },
      {
        '<leader>oq',
        '<cmd>Trouble qflist toggle<cr>',
        desc = 'Quickfix List (Trouble)',
      },
    },
    dependencies = vim.g.advanced_plugins > 0 and {
      'nvim-tree/nvim-web-devicons',
    } or {},
    opts = {
      cycle_results = false, -- cycle item list when reaching beginning or end of list
      auto_preview = false, -- automatically open preview when on an item
    },
  },
}
