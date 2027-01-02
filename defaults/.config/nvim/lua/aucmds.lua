local api = vim.api
local opt = require('options')

local M = {}

local function rename_buffer()
  local o = {
    prompt = 'Please new term name: ',
    default = 'term-',
  }
  local i = function(input)
    vim.cmd('silent keepalt noautocmd file ' .. input)
  end
  vim.ui.input(o, i)
end

M.setup = function()
  local highlight_yank = vim.hl.hl_op or vim.hl.on_yank
  local id = api.nvim_create_augroup('highlight_yank', { clear = true })
  api.nvim_create_autocmd('TextYankPost', {
    callback = function()
      highlight_yank({ timeout = 250 })
    end,
    desc = 'Highlight text on Yank',
    group = id,
  })

  id = api.nvim_create_augroup('AutoSave', { clear = true })
  local pending
  local function cancel()
    if pending then
      pending:stop()
      pending:close()
      pending = nil
    end
  end
  api.nvim_create_autocmd({ 'BufLeave', 'InsertEnter', 'VimLeavePre' }, {
    group = id,
    callback = cancel,
  })
  api.nvim_create_autocmd({ 'TextChanged', 'InsertLeave', 'BufEnter', 'CursorMoved' }, {
    group = id,
    desc = 'Save a modified file after one quiet second in normal mode',
    callback = function(event)
      cancel()
      local buf = event.buf
      if not vim.bo[buf].modified or vim.bo[buf].buftype ~= '' then
        return
      end
      local timer
      timer = vim.defer_fn(function()
        -- An expired timer can still be queued when a new edit arrives.
        if pending ~= timer then
          return
        end
        pending = nil
        if api.nvim_get_current_buf() ~= buf or api.nvim_get_mode().mode ~= 'n' then
          return
        end
        local bo = vim.bo[buf]
        if bo.modified and bo.modifiable and not bo.readonly and bo.buftype == ''
          and api.nvim_buf_get_name(buf) ~= '' then
          vim.cmd('silent update')
        end
      end, 1000)
      pending = timer
    end,
  })
  api.nvim_create_autocmd({ 'FocusGained', 'BufEnter' }, {
    group = id,
    desc = 'Check for external edits when returning to a file',
    callback = function(event)
      if vim.bo[event.buf].buftype == '' then
        vim.cmd('checktime ' .. event.buf)
      end
    end,
  })

  -- resize splits if window got resized
  id = api.nvim_create_augroup('resize_splits', { clear = true })
  vim.api.nvim_create_autocmd({ 'VimResized' }, {
    group = id,
    callback = function()
      vim.cmd('tabdo wincmd =')
    end,
  })

  id = api.nvim_create_augroup('Terminal', { clear = true })
  api.nvim_create_autocmd('TermOpen', {
    callback = function()
      vim.opt_local.wrap = false
      vim.opt_local.spell = false
      vim.opt_local.number = false
      vim.opt_local.relativenumber = false
      vim.opt_local.bufhidden = 'hide'
      vim.keymap.set('n', [[q]], [[ZZ]], { silent = true, buffer = true })
      vim.keymap.set('n', [[<M-`>]], [[ZZ]], { silent = true, buffer = true })
      vim.keymap.set('n', [[<c-r>]], rename_buffer, { silent = true, buffer = true })
    end,
    pattern = '*',
    desc = 'Better settings for terminal',
    group = id,
  })

  id = api.nvim_create_augroup('FiletypesLua', { clear = true })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      vim.opt_local.cursorline = true
    end,
    pattern = { 'qf', 'csv' },
    desc = 'Set cursor line where it makes sense',
    group = id,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      opt.set_text_settings()
      vim.cmd([[
        vnoremap <buffer> <localleader>Q :s/^/> /<CR>:noh<CR>``
        nnoremap <buffer> <localleader>Q :.,$s/^/> /<CR>:noh<CR>``
      ]])
    end,
    pattern = { 'markdown', 'mkd', 'text' },
    desc = 'Better settings for markdown',
    group = id,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      opt.set_text_settings()
      vim.opt_local.formatoptions:remove({ 't', 'c' })
    end,
    pattern = 'tex',
    desc = 'Better settings for tex',
    group = id,
  })
  -- close some filetypes with <q>
  vim.api.nvim_create_autocmd('FileType', {
    group = id,
    pattern = {
      'qf',
      'help',
      'man',
      'notify',
      'lspinfo',
      'spectre_panel',
      'startuptime',
      'tsplayground',
      'PlenaryTestPopup',
      'Messages',
    },
    callback = function(event)
      vim.bo[event.buf].buflisted = false
      vim.keymap.set('n', 'q', '<cmd>close<cr>', { buffer = event.buf, silent = true })
    end,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      vim.opt_local.textwidth = 120
    end,
    pattern = 'zig',
    desc = 'Zig has very long lines',
    group = id,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      vim.opt_local.textwidth = 72
    end,
    pattern = 'mail',
    desc = 'Better settings for mail',
    group = id,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      vim.opt_local.tabstop = 2
      vim.opt_local.shiftwidth = 2
    end,
    pattern = { 'json' },
    desc = 'Better settings for json',
    group = id,
  })
  api.nvim_create_autocmd('FileType', {
    callback = function()
      local tab = vim.fn.has('unix') > 0 and 2 or 4
      vim.opt_local.tabstop = tab
      vim.opt_local.shiftwidth = tab
    end,
    pattern = { 'c', 'cpp' },
    desc = 'Better settings for c',
    group = id,
  })

  id = api.nvim_create_augroup('cmdwin', { clear = true })
  vim.api.nvim_create_autocmd('CmdwinEnter', {
    group = id,
    desc = 'Disable some conflicting mappings',
    pattern = '*',
    callback = function()
      vim.keymap.set('n', [[<c-c>]], [[<c-c>]], { silent = true, buffer = true })
      vim.keymap.set('n', [[<cr>]], [[<cr>]], { silent = true, buffer = true })
    end,
  })

  id = api.nvim_create_augroup('Buf', { clear = true })
  api.nvim_create_autocmd('BufEnter', {
    group = id,
    desc = 'Set the local directory to the Git root of the current file',
    callback = function(event)
      if event.buf == api.nvim_get_current_buf() and api.nvim_win_get_config(0).relative == '' then
        require('utils.filesystem').cd_git_root(true)
      end
    end,
  })
  vim.api.nvim_create_autocmd('BufEnter', {
    group = id,
    desc = 'Set winbar',
    callback = function()
      local win = api.nvim_get_current_win()
      if
        vim.bo.buftype ~= ''
        or api.nvim_win_get_config(win).relative ~= ''
        or api.nvim_win_get_height(win) <= 1
      then
        return
      end
      local bufname = vim.api.nvim_buf_get_name(0) -- Get the name of the current buffer
      local bufname_no_path = vim.fn.fnamemodify(bufname, ':t') -- Strips the path, keeping just the file name
      vim.wo.winbar = bufname_no_path -- Set the winbar
    end, -- Call the function we defined
  })
end

return M
