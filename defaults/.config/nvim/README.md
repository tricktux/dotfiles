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

## Neovim maintenance

Run `nvim --clean -l tests/maintenance.lua` from this directory for the core
regression checks. The tests use temporary files and do not install plugins.

- After plugin installation, run `:TSInstallDefaults` to install the configured
  parser set. Use `:TSUpdate` to update installed parsers. `<leader>tt` toggles
  highlighting in the current buffer. Automatic Tree-sitter setup and nvim-lint
  skip buffers larger than 256 KiB on Windows or 1 MiB elsewhere.
- Autosave waits for a second of normal-mode inactivity. It skips unnamed,
  read-only and special buffers. The separate shared `autowrite` option still
  applies when running commands.
- `<leader>sl` replaces the current session. Save modified buffers and close
  running terminals before switching.
- In Markdown, `<leader>wd` collects unfinished tasks from other notes in the
  same directory, excluding today's note and the backlog. `<leader>wl` opens
  the backlog. `<leader>wL` opens tomorrow's daily note. If the backlog saves
  but marking a source fails, check the backlog before retrying.
- On builds with `vim.log.new`, enable config tracing for the current session
  with `:lua vim.log.set_level(require('utils.utils').log, vim.log.levels.TRACE)`.
  Builds without that API still show regular notifications.

### Buffer directories (Neovim 0.13+)

The leader is Space. Use `Space cd` followed by `Ctrl-P` to search the current
file's folder, or `Space cr` followed by `Space jG` to grep its Git repository.
Switching buffers restores each buffer's directory. A newly opened file uses
the underlying window, tab or global directory until you set its own.

| Normal mode | Action |
| --- | --- |
| `Space cd` | Use the current file's folder (`:bcd %:p:h`) |
| `Space cu` | Go up one directory |
| `Space cr` | Use the Git root of the current file |
| `Space cc` | Show the effective directory and scope |
| `Space c-` | Return to the previous buffer directory |
| `Space c!` | Remove the buffer override |

Vim and Neovim 0.12 retain their original directory mappings. Markdown copy
still uses `Space cm` to pick a target, `Space cM` to target the current buffer,
and visual `Space cc` to copy the selection.

### Sharing Markdown as HTML

Install Pandoc with `--embed-resources` support on PATH. In a Markdown buffer,
press `gj` to save changes and export in the background. For example,
`Team notes.v2.md` produces `Team notes.v2.html` in the same directory.
Pandoc embeds resources such as local images so you can send the HTML file
on its own. Check any warnings about missing resources before sharing.

- `gp` exports and opens the new HTML file in the default application.
- `gk` exports Reveal.js slides to the same HTML path. Each export replaces
  the previous one.

Pandoc keeps an existing page or document title. Otherwise the browser tab
uses the first heading or, if there are no headings, the filename without
its extension. This adds no heading to the document.

Run `nvim --clean -l tests/markdown-export.lua` to check the shortcuts with
Pandoc. The test uses temporary files and leaves the browser closed.

### Multicursors and macros (Neovim 0.13+)

| Keys | Action |
| --- | --- |
| `Ctrl-Q` or `Space qq` | Toggle a cursor, or place one on each selected line |
| `Space qw` | Match the word under the cursor |
| `Space qs` | Match the last search pattern |
| `Space qc` / `Space qr` | Clear / restore cursors |

Word and search matches cover the buffer or just the visual selection.
Normal searches still stop at the end of the buffer.

- **Repeat a macro.** On the first line, type `qagUiwq` to record uppercasing
  a word. Move to the next line, select the remaining lines with `V` and
  motions, press `Ctrl-Q`, then `@a`. Finish with `Space qc`. Record the edit
  before placing cursors. Cursor placement cannot be recorded in a macro.
- **Rename a word.** Press `Space qw`, then `gvc`, type the replacement,
  press Escape and clear with `Space qc`. For a pattern, search first and
  use `Space qs` instead. These edits are textual, including comments.
- **Edit scattered lines.** Press `Ctrl-Q` at each spot except the last.
  Move to the last spot and type `I` to prefix all those lines at once.

`Q` still toggles quickfix, `Ctrl-L` refreshes the buffer, and `Ctrl-V`
starts block selection. Use `Space qq` if your terminal intercepts `Ctrl-Q`.
Run `nvim --clean -l tests/multicursor.lua` to test the mappings.

### File search and diagnostics

In Neovim, press `Ctrl-P` in normal mode to find files under the current
directory. Hidden files are included. Install ripgrep for text search. The file
picker can also use `fd`, `fdfind` or the system fallback. With ripgrep or fd,
a readable `~/.config/ignore-file` or `%APPDATA%/ignore-file` adds exclusions.
Vim keeps `:F` completion with fd and falls back to `:find` without it.

Inside Telescope, `Ctrl-P` goes back through prompt history,
`Ctrl-E` toggles the preview, and `Ctrl-Q` sends results to quickfix.

Once Telescope loads, `vim.ui.select()` opens a searchable dropdown. Type to
filter, press Enter to choose or Escape to cancel. In Neovim 0.13 this includes
`z=` for spelling, `:browse oldfiles`, `:tselect` and `:recover` when they
offer a choice. These menus stay out of the resume history.

| Keys | Action |
| --- | --- |
| `Space jG` / `Space jw` | Live grep / search for the word under the cursor |
| `Space jD` / `Space jq` | Browse diagnostics / quickfix |
| `Space jf` | Find frequently and recently opened files |
| `Space jp` / `Space je` | Browse the last five cached pickers / resume the latest |
| `Space tns` | Choose a buffer linter in Telescope. Enter toggles it. |
| `Space tne` / `Space tnd` | Enable and run / disable a chosen linter |
| `Space tnE` / `Space tnD` | Enable and run all applicable installed linters / disable all |
| `Space tnv` / `Space tnV` | Enable and run Vale / disable Vale |
| `Space tnr` or `:Lint` | Rerun enabled linters for this buffer |

### Snippets

Press **Space jS** in normal mode to search snippets for the current filetype
by trigger or name. Preview the placeholders and press Enter to insert at the
cursor. In insert mode, type a trigger and press **Ctrl-L**. Completion items
from LuaSnip have a `[Snip]` label. **Ctrl-Space** opens completion manually.

- **Ctrl-L** expands a trigger or jumps to the next field.
- **Ctrl-H** jumps back inside a snippet and keeps its usual behavior elsewhere.
- **Ctrl-;** opens the menu for an active choice if the terminal sends that key.

| Filetype | Useful triggers |
| --- | --- |
| General | `filehdr`, `date`, `datetime`, `uuid` |
| Markdown | `hdr`, `cb` (code fence), `wiki`, `mtg`, `t` (task with owner), `scr`, `author` |
| Text and Markdown | `s` (signature), `h` (greeting), `d` (timestamp) |
| Org | `d` through `ddddd` for deadlines, `t` through `ttttt` for scheduled tasks, `tc` for a choice |
| C and C++ | `inc`, `incl`, `fn`, `ret`, `lgi`, `lgw`, `lge`, `@param` |
| C++ | `vec`, `um`, `rfor`, `lambda`, `singleton`, `clock`, `logue` |
| CMake | `project`, `link` |
| Python | `main`, `pr`, `dbg`, `test`, `path`, `###function` |
| Lua | `fn`, `mod`, `map`, `auc`, `inspect`, `forsel`, `@param` |
| Shell | `shebang`, `bash`, `for`, `fn`, `pr` |
| PowerShell | `fn`, `pr`, `join` |
| JSON and JSONC | `obj`, `arr`, `kv` |
| Vimscript | `fn`, `if`, `for`, `map`, `aug` |

Edit personal templates in `luasnippets/<filetype>.lua`. Each row contains
the trigger, a searchable name and an LSP snippet body. Use `${1:default}`
for an editable field, `$1` to mirror it and `$0` for the final cursor position.
Personal triggers take precedence over friendly-snippets during direct expansion.
For example, Markdown `t` inserts a task and `tip` inserts the tip callout.
The original `snippets/*.snip` files remain available for legacy Vim.

Run `nvim --clean -l tests/snippets.lua` from the config root with the locked
plugins installed to exercise the personal templates and picker.

### Formatting and external tools

Use `gf` in normal or visual mode for manual formatting. Conform falls back
to LSP formatting when no configured formatter is available. Use `:ConformInfo`
to check tool discovery. For Python, Ruff handles imports and formatting when
available. Use `:let b:python_formatter = 'black'` to prefer isort and Black
for this buffer. Markdown prefers prettierd, then Prettier, then markdownlint.

Install the command-line tools you want on PATH. Saves, including autosaves,
can run markdownlint for Markdown and text, ShellCheck for shell scripts, or
cmake-lint for CMake. Enabling a manual tool runs it once. Subsequent saves
leave it alone. Use `:Lint` to refresh its results. Save first for tools that
read files from disk. Language servers continue to provide their own diagnostics.

Use `:MSBuild` to build from the closest project or solution directory, or
give a project or solution path explicitly. The command uses dotnet msbuild
or MSBuild and puts errors and warnings in quickfix.

Run `nvim --clean -l tests/tools.lua` from the config root with the locked
plugins installed. It opens a temporary file via Telescope and checks formatter
and linter dispatch without invoking project tools.

### Windows projects and clangd

Neovim checks trusted project files in the startup directory and its parents.
Changing directories also checks the new directory's `.nvim.lua`. Review a
project file before using `:trust`. Treat its Lua settings as session-wide
unless you explicitly scope them.

If clangd is on PATH or installed with Mason, no project Lua is required.
For example, a trusted `.nvim.lua` can customize the command when the Windows
binary is outside PATH. Adjust the path for your installation.

```lua
local clangd = [[C:\Program Files\LLVM\bin\clangd.exe]]
if vim.fn.executable(clangd) == 1 then
  vim.lsp.config('clangd', { cmd = { clangd, '--background-index' } })
  vim.lsp.enable('clangd')
end
```

If Markdown behaves like C, run `:FiletypeInfo` in the affected buffer. Compare
`current`, `detected` and `last_set`. If the filetype is C, use `:verbose autocmd
BufRead` and inspect project files or modelines that change it. If it is
Markdown and clangd appears under `clients`, check for direct `vim.lsp.start()`
calls or broad attachment rules. Compare with a fresh launch outside the
project directory using an absolute path to the same file.

## Plugins and language servers

The active plugin specifications live in [lua/plugins](lua/plugins).
[lazy-lock.json](lazy-lock.json) records the pinned revisions. Use `:Lazy`
to inspect what loaded in your current profile.

[Language server configuration](lua/plugins/lsp.lua) enables clangd,
rust-analyzer, Ruff, Pyright, OmniSharp and ZLS when their executables are
available. Mason also enables servers it manages. Run `:checkhealth vim.lsp`
to inspect enabled configurations and attached clients.
