local M = {}

M.set_text_settings = function()
  vim.opt_local.wrap = true
  vim.opt_local.spell = true
  vim.opt_local.conceallevel = vim.g.advanced_plugins == 1 and 2 or 0
  vim.opt_local.textwidth = 0
  vim.opt_local.foldenable = true
  vim.opt_local.complete:append('kspell')
  vim.opt_local.tabstop = 2
  vim.opt_local.shiftwidth = 2
  -- vim.opt_local.comments:append({ b = '-' })
end

function M:unix()
  if vim.fn.has('unix') <= 0 then
    return
  end

  local function paste()
    local lines = vim.fn.getreg('', 1, true)
    -- The provider takes a single type character and consumes the final
    -- empty string for linewise and blockwise registers.
    local kind = vim.fn.getregtype(''):sub(1, 1)
    if kind == 'V' or kind == vim.keycode('<C-v>') then
      lines[#lines + 1] = ''
    end
    return { lines, kind }
  end

  -- Only local Kitty reliably supports the OSC 52 read round-trip.
  local is_ssh = vim.env.SSH_TTY or vim.env.SSH_CONNECTION
  local use_osc52_paste = vim.env.KITTY_WINDOW_ID and not is_ssh
  local osc52 = require('vim.ui.clipboard.osc52')
  vim.g.clipboard = {
    name = 'osc52',
    copy = { ['+'] = osc52.copy('+'), ['*'] = osc52.copy('*') },
    paste = {
      ['+'] = use_osc52_paste and osc52.paste('+') or paste,
      ['*'] = use_osc52_paste and osc52.paste('*') or paste,
    },
  }
end

function M:windows()
  if vim.fn.has('win32') <= 0 then
    return
  end

  -- Fixing git-bash issue 28384
  vim.opt.shelltemp = true
  vim.opt.shellpipe = '>'
  vim.opt.shellredir = '>'
end

function M:setup()
  self:unix()
  self:windows()

  vim.opt.showcmd = false
  vim.opt.cmdheight = 0
  vim.opt.cmdwinheight = 15

  vim.opt.inccommand = 'split'
  vim.opt.shada = {
    [['1024]],
    -- Do not restore buffer list, leave that for sessions
    -- [[%]],
    's10000',
    -- Removable media below, avoid storing marks on these drivers
    'r/tmp', -- Unix
    'rE:', -- Windows
    'rF:',
  }
  vim.opt.signcolumn = 'auto:1'
  -- https://www.reddit.com/r/neovim/comments/zg44mm/comment/izfdbtw/?utm_source=reddit&utm_medium=web2x&context=3
  vim.opt.virtualedit = 'block'

  -- diagnostics
  -- See :help vim.diagnostic.Opts
  vim.diagnostic.config({
    severity_sort = true,
    virtual_text = false,
    underline = { severity = vim.diagnostic.severity.ERROR },
    signs = true,
    update_in_insert = false,
    float = { border = 'rounded', source = 'if_many' },

    -- Auto open the float, so you can easily read the errors when jumping with `[d` and `]d`
    jump = {
      on_jump = function(diagnostic, buf)
        if diagnostic then
          vim.diagnostic.open_float({ bufnr = buf, scope = 'cursor', focus = false })
        end
      end,
    },
  })

  vim.opt.exrc = true
  vim.opt.redrawtime = 8000

  vim.opt.messagesopt = 'hit-enter,history:10000'
  local extui_ok, extui = pcall(require, 'vim._core.ui2')
  if extui_ok then
    extui.enable({
      enable = true, -- Whether to enable or disable the UI.
    })
  end

  -- Coming from lazyvim
  vim.opt.laststatus = 3

  vim.opt.splitkeep = 'cursor'
  vim.opt.shortmess:append('C')

  vim.opt.diffopt = {
    'internal',
    'filler',
    'closeoff',
    'vertical',
    'algorithm:histogram',
    'context:999999',
    'foldcolumn:0',
    'indent-heuristic',
    'linematch:40',
    'inline:word',
  }

  -- fold
  vim.o.foldtext = ''
  vim.opt.foldcolumn = '0'
  vim.opt.fillchars:append({ fold = ' ' })

  -- Fix markdown indentation settings
  vim.g.markdown_recommended_style = 0
end

return M
