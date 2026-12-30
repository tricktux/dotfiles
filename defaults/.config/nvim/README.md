# dotfiles/defaults/.config/nvim

<a href="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim"><img src="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim/badges/plugins?style=flat" /></a>
<a href="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim"><img src="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim/badges/leaderkey?style=flat" /></a>
<a href="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim"><img src="https://dotfyle.com/tricktux/dotfiles-defaults-config-nvim/badges/plugin-manager?style=flat" /></a>


## Vim and Neovim settings

These dotfiles support both legacy Vim, including the versions found on CentOS 6 and CentOS 7, and modern Neovim. The two editors share a Vimscript core. Neovim loads its Lua configuration on top of that core.

- Put editor defaults in the shared Vimscript whenever legacy Vim supports them. [`autoload/options.vim`](autoload/options.vim) holds options, [`autoload/mappings.vim`](autoload/mappings.vim) holds mappings, and [`autoload/commands.vim`](autoload/commands.vim) holds commands. Define shared behavior once so both editors inherit it.
- Put Neovim-specific behavior in Lua. Use [`lua/options.lua`](lua/options.lua) for Neovim options and [`lua/plugins/`](lua/plugins/) for features such as Tree-sitter, LSP, and plugin configuration.
- Preserve the compatibility checks. Vim options can depend on an individual patch or a compiled feature. Guard those settings with the relevant version, patch, or feature check. Guard newer Neovim options and APIs with the appropriate Neovim version or capability check. Keep the shared Vimscript syntax compatible with legacy Vim, including inside guarded branches.

Both [`vimrc`](vimrc) and [`init.lua`](init.lua) call the shared setup functions. When changing a setting, check the shared setup first, then look for a Neovim override in Lua.

## Install Instructions

> Install requires Neovim 0.12+. Always review the code before installing a configuration.

Clone the repository and install the plugins:

```sh
git clone git@github.com:tricktux/dotfiles ~/.config/tricktux/dotfiles
NVIM_APPNAME=tricktux/dotfiles/defaults/.config/nvim nvim --headless +"Lazy! sync" +qa
```

Open Neovim with this config:

```sh
NVIM_APPNAME=tricktux/dotfiles/defaults/.config/nvim nvim
```

## Plugins

### ai

+ [dpayne/CodeGPT.nvim](https://dotfyle.com/plugins/dpayne/CodeGPT.nvim)
+ [jackMort/ChatGPT.nvim](https://dotfyle.com/plugins/jackMort/ChatGPT.nvim)
### bars-and-lines

+ [luukvbaal/statuscol.nvim](https://dotfyle.com/plugins/luukvbaal/statuscol.nvim)
### code-runner

+ [jedrzejboczar/toggletasks.nvim](https://dotfyle.com/plugins/jedrzejboczar/toggletasks.nvim)
### colorscheme

+ [catppuccin/nvim](https://dotfyle.com/plugins/catppuccin/nvim)
### comment

+ [danymat/neogen](https://dotfyle.com/plugins/danymat/neogen)
+ [b3nj5m1n/kommentary](https://dotfyle.com/plugins/b3nj5m1n/kommentary)
### completion

+ [hrsh7th/nvim-cmp](https://dotfyle.com/plugins/hrsh7th/nvim-cmp)
+ [zbirenbaum/copilot.lua](https://dotfyle.com/plugins/zbirenbaum/copilot.lua)
### debugging

+ [mfussenegger/nvim-dap](https://dotfyle.com/plugins/mfussenegger/nvim-dap)
### diagnostics

+ [folke/trouble.nvim](https://dotfyle.com/plugins/folke/trouble.nvim)
### editing-support

+ [mizlan/iswap.nvim](https://dotfyle.com/plugins/mizlan/iswap.nvim)
+ [nvim-treesitter/nvim-treesitter-context](https://dotfyle.com/plugins/nvim-treesitter/nvim-treesitter-context)
+ [johmsalas/text-case.nvim](https://dotfyle.com/plugins/johmsalas/text-case.nvim)
+ [monaqa/dial.nvim](https://dotfyle.com/plugins/monaqa/dial.nvim)
+ [cshuaimin/ssr.nvim](https://dotfyle.com/plugins/cshuaimin/ssr.nvim)
+ [folke/zen-mode.nvim](https://dotfyle.com/plugins/folke/zen-mode.nvim)
### file-explorer

+ [kyazdani42/nvim-tree.lua](https://dotfyle.com/plugins/kyazdani42/nvim-tree.lua)
+ [stevearc/oil.nvim](https://dotfyle.com/plugins/stevearc/oil.nvim)
### fuzzy-finder

+ [nvim-telescope/telescope.nvim](https://dotfyle.com/plugins/nvim-telescope/telescope.nvim)
### git

+ [sindrets/diffview.nvim](https://dotfyle.com/plugins/sindrets/diffview.nvim)
+ [lewis6991/gitsigns.nvim](https://dotfyle.com/plugins/lewis6991/gitsigns.nvim)
### indent

+ [lukas-reineke/indent-blankline.nvim](https://dotfyle.com/plugins/lukas-reineke/indent-blankline.nvim)
### keybinding

+ [folke/which-key.nvim](https://dotfyle.com/plugins/folke/which-key.nvim)
### lsp

+ [simrat39/symbols-outline.nvim](https://dotfyle.com/plugins/simrat39/symbols-outline.nvim)
+ [ray-x/lsp_signature.nvim](https://dotfyle.com/plugins/ray-x/lsp_signature.nvim)
+ [neovim/nvim-lspconfig](https://dotfyle.com/plugins/neovim/nvim-lspconfig)
+ [jose-elias-alvarez/null-ls.nvim](https://dotfyle.com/plugins/jose-elias-alvarez/null-ls.nvim)
+ [smjonas/inc-rename.nvim](https://dotfyle.com/plugins/smjonas/inc-rename.nvim)
+ [nvimtools/none-ls.nvim](https://dotfyle.com/plugins/nvimtools/none-ls.nvim)
+ [j-hui/fidget.nvim](https://dotfyle.com/plugins/j-hui/fidget.nvim)
### lsp-installer

+ [williamboman/mason.nvim](https://dotfyle.com/plugins/williamboman/mason.nvim)
### media

+ [HakonHarnes/img-clip.nvim](https://dotfyle.com/plugins/HakonHarnes/img-clip.nvim)
### note-taking

+ [epwalsh/obsidian.nvim](https://dotfyle.com/plugins/epwalsh/obsidian.nvim)
### nvim-dev

+ [MunifTanjim/nui.nvim](https://dotfyle.com/plugins/MunifTanjim/nui.nvim)
+ [nvim-lua/plenary.nvim](https://dotfyle.com/plugins/nvim-lua/plenary.nvim)
+ [jbyuki/one-small-step-for-vimkind](https://dotfyle.com/plugins/jbyuki/one-small-step-for-vimkind)
### plugin-manager

+ [wbthomason/packer.nvim](https://dotfyle.com/plugins/wbthomason/packer.nvim)
+ [folke/lazy.nvim](https://dotfyle.com/plugins/folke/lazy.nvim)
### project

+ [ahmedkhalf/project.nvim](https://dotfyle.com/plugins/ahmedkhalf/project.nvim)
### quickfix

+ [yorickpeterse/nvim-pqf](https://dotfyle.com/plugins/yorickpeterse/nvim-pqf)
### snippet

+ [rafamadriz/friendly-snippets](https://dotfyle.com/plugins/rafamadriz/friendly-snippets)
+ [L3MON4D3/LuaSnip](https://dotfyle.com/plugins/L3MON4D3/LuaSnip)
### split-and-window

+ [anuvyklack/windows.nvim](https://dotfyle.com/plugins/anuvyklack/windows.nvim)
+ [beauwilliams/focus.nvim](https://dotfyle.com/plugins/beauwilliams/focus.nvim)
### statusline

+ [nvim-lualine/lualine.nvim](https://dotfyle.com/plugins/nvim-lualine/lualine.nvim)
### syntax

+ [kylechui/nvim-surround](https://dotfyle.com/plugins/kylechui/nvim-surround)
+ [RRethy/nvim-treesitter-textsubjects](https://dotfyle.com/plugins/RRethy/nvim-treesitter-textsubjects)
+ [nvim-treesitter/nvim-treesitter](https://dotfyle.com/plugins/nvim-treesitter/nvim-treesitter)
### terminal-integration

+ [mikesmithgh/kitty-scrollback.nvim](https://dotfyle.com/plugins/mikesmithgh/kitty-scrollback.nvim)
### utility

+ [stevearc/dressing.nvim](https://dotfyle.com/plugins/stevearc/dressing.nvim)
+ [kazhala/close-buffers.nvim](https://dotfyle.com/plugins/kazhala/close-buffers.nvim)
## Language Servers

+ clangd
+ cmake
+ efm
+ html
+ marksman
+ omnisharp


This readme was generated by [Dotfyle](https://dotfyle.com)
