return {
  'mfussenegger/nvim-lint',
  event = { 'BufReadPost', 'BufNewFile' },
  cmd = 'Lint',
  config = function()
    require('plugin.lint').setup()
  end,
}
