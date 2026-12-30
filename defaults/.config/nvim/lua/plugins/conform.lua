local function python(buf)
  local conform = require('conform')
  if vim.b[buf].python_formatter ~= 'black'
    and conform.get_formatter_info('ruff_format', buf).available
  then
    return { 'ruff_organize_imports', 'ruff_format' }
  end
  return { 'isort', 'black' }
end

local formatters = {
  lua = { 'stylua' },
  python = python,
  sh = { 'shfmt' },
  bash = { 'shfmt' },
  nix = { 'nixpkgs_fmt' },
  cmake = { 'gersemi', 'cmake_format', stop_after_first = true },
  markdown = { 'prettierd', 'prettier', 'markdownlint', stop_after_first = true },
  text = { 'markdownlint' },
}

for _, ft in ipairs({ 'c', 'cpp', 'cs', 'java', 'cuda', 'proto', 'objc', 'objcpp' }) do
  formatters[ft] = { 'clang-format' }
end
for _, ft in ipairs({
  'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue',
  'css', 'scss', 'less', 'html', 'json', 'json5', 'jsonc', 'yaml', 'markdown.mdx',
  'graphql', 'handlebars', 'svelte', 'astro', 'htmlangular',
}) do
  formatters[ft] = { 'prettierd', 'prettier', stop_after_first = true }
end

return {
  'stevearc/conform.nvim',
  cmd = 'ConformInfo',
  opts = {
    default_format_opts = { lsp_format = 'fallback' },
    formatters_by_ft = formatters,
    formatters = {
      ['clang-format'] = { prepend_args = { '-style=file', '-fallback-style=LLVM' } },
    },
  },
}
