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

Run `nvim --clean -l tests/maintenance.lua` for the core regression checks and
`nvim --clean -l tests/editing.lua` for paste and directory checks. Run both
from this directory. The tests use temporary files and do not install plugins.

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

### Pasting in Neovim

`p` and `Alt-V` preserve the copied indentation. In Visual mode both keep the
source register for repeated replacements. `Alt-V` also works in Insert mode.
On Unix, local Kitty can read the system clipboard through OSC 52. Over SSH
or outside Kitty, the fallback uses Neovim's unnamed register. Use the
terminal's paste shortcut for text copied outside Neovim in those sessions.

### Git directories in Neovim

Opening a file in a Git repository automatically selects its nearest Git
root. Files outside Git and special buffers leave the directory alone.
Neovim 0.13+ uses a buffer-local directory. Manual changes, including clearing
the override, survive buffer switches. Neovim 0.12 uses the window-local
directory, which follows the Git file you enter in that window.

The leader is Space. Use `Space cd` followed by `Ctrl-P` to search the file's
folder, then `Space cr` to return to the Git root. The full set of buffer
directory mappings is available on Neovim 0.13+.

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

### Reading Markdown and drafting replies

Run `:Lazy install render-markdown.nvim` once and restart Neovim. The plugin is
pinned and starts disabled. Run `:TSInstallDefaults` if the Markdown parsers
are missing. Reading, navigation and chat work independently of Pandoc,
CodeCompanion and Obsidian.

| Keys | In a Markdown note |
| --- | --- |
| `Space mr` | Toggle reading in this split. Restore the prior window options on exit. |
| `Space mm` | Toggle just the Markdown renderer for this buffer. |
| `Space ml` | Emphasize leading labels such as Important, Note and Warning. |
| `Space mb` | Lightly emphasize the start of longer English words. |
| `Space tf` | Toggle the existing Zen Mode independently when you want a single column. |
| `Space ab` | Remember the current draft position in an existing note. |
| `Space ad` | Switch between the draft and the exact reading position. |
| `Space am` | Toggle automatic reading mode on replies and draft switches for this buffer. |

Reading mode soft-wraps lists, hides line numbers, signs, whitespace markers
and the cursor line, and turns off spelling in the current window. It also
enables rendering while you read. Rendered text and the optional word and
label highlights are shared by splits showing the same buffer. Word and label
highlights need active Tree-sitter highlighting. None of these controls edit
the file. Your centered `j` and `k` mappings stay in effect.

In older notes, put the cursor in your draft, press `Space ab`, then scroll
to an answer. Press `Space ad` to write and again to resume reading. With
a `## Response 2` heading, the first switch can also use the last change
above that heading or the preceding line. The two positions follow edits
while the buffer is loaded.

Press `ge` to send the current line to the terminal. In Visual mode, `ge`
sends every line touched by the selection, including the full first and
last lines. This works with `v`, `V` and `Ctrl-v` in any file and preserves
indentation, blank lines and trailing spaces. In Markdown, both forms save
a jump in the original window so you can return with `Ctrl-o`.

### Project conversations

1. Install and sign in to the CLI you want to use. Use a recent Codex CLI
   with [non-interactive sessions](https://developers.openai.com/codex/noninteractive/)
   or a [Devin CLI](https://docs.devin.ai/cli/reference/commands) that supports
   piped prompts, `--print`, `--export` and `--resume`. Run Devin interactively
   once in the project to complete workspace trust. Unix Codex runs in
   [your Podman sandbox](#unix-codex-with-podman) by default. Windows Codex
   supports a native executable or the standard npm shim through Node.
2. From any buffer, press `Space an`, pick a project and enter a title.
   `Space ah` reopens older conversations. Both use the daily note project
   convention in `WIKI_WORK` and `WIKI_PERSONAL`, including nested projects
   such as `projects/team/service/team-service.md`. The current project comes
   first. With no indexed projects, the picker offers the current folder.
3. Write under **Draft**. Choose `Space ap` to change the provider. A fresh
   conversation defaults to Codex. Check the provider and folder with
   `Space ai` before sending work material.
4. Press `Space as` to save and send the draft. The title and earlier turns
   are excluded. A successful turn leaves an empty draft above the latest
   reply and its original question. If your cursor is still there, Neovim
   takes you to the reply. Use `Space ad` as often as you like while drafting.
5. In any saved Markdown note, visual `Space as` sends only the selected
   text. It keeps the selection in place and adds a copy with the reply.
   The first visual send in an ordinary note adds the conversation at the end.

| Keys | Conversation controls |
| --- | --- |
| `Space aC` | Choose a running Codex sandbox by mounted project on Unix. |
| `Space ai` | Show provider, session and folder, or elapsed time and time since output. |
| `Space al` | Inspect an archived prompt, response, event stream or stderr in a read-only split. |
| `Space ax` | Request cancellation of this note's active CLI process. |
| `Space aI` | Insert a copy of an archived exchange, leaving your current draft intact. |
| `Space at` | Open the interactive CLI in a vertical split, resuming the saved session when available. |
| `Space ao` / `Space aq` | Search the conversation outline or just your questions. |
| `]a` / `[a` | Next or previous reply in file order. |
| `]Q` / `[Q` | Next or previous question. The existing `]p` and `[p` diff mappings stay available. |
| `Space af` | Fold completed messages by turn. Use `za` on a turn or repeat `Space af` to restore ordinary folds. |

While `Space as` is running, the global status line shows a spinner, provider
and elapsed time, such as `⠹ Codex 0:12`. With multiple requests, `AI ×2 0:12`
shows the count and the age of the oldest request. You can switch notes
without losing sight of the timer.

Fidget stays quiet until a reply is saved, then briefly shows **Reply ready**
with the note name and elapsed time. **Reply archived** means you can use
`Space aI` to insert it. Use `Space ai` while waiting to check the time
since the CLI last produced output.

Set `vim.g.ai_fidget = 'progress'` for live updates or `vim.g.ai_fidget = false`
to use `vim.notify` for completion. The status line is independent. Set
`vim.g.ai_statusline = false` to hide its spinner and timer.

Keep the generated `<!-- ai:draft -->`, `<!-- ai:reply -->` and
`<!-- ai:prompt -->` comments on their headings. The conversation commands
use these boundaries, so an answer can have its own headings. Normal Markdown
section motions still see all headings. An edited or closed buffer never
receives a stale reply automatically. Reopen the note and use `Space aI` to
insert the saved exchange without resending the prompt.

#### Unix Codex with Podman

Start your existing sandbox from its Makefile directory and leave it running.

```sh
make codex-direct PROJECT="/absolute/path/to/repo"
```

In Neovim, open a project conversation with `Space an` or `Space ah`.
Press `Space aC` (uppercase C) and choose the **host checkout** shown in
the picker. The first send also offers this picker when the project has no
selection. Check the selection with `Space ai`. Use `Space as` to send the
draft or `Space at` to open an interactive CLI in the selected container.

Neovim uses the host's `podman` on PATH and discovers running
`codex-sandbox:latest` containers. It checks the source of the bind mount
at `/workspace` and runs Codex by the inspected container ID. The choice is
remembered for the wiki project in this Neovim instance. Each archived turn
also records the workspace and container ID. Reopening a conversation after
`codex-direct` exits works once you restart it with the **same checkout**
and the same persisted Codex home. Start a new conversation for a different
checkout. A missing mount stops the send. There is no automatic host fallback.

The integration never starts, stops, copies or mounts anything. `Space as`
uses `podman exec -i` and sends the prompt on stdin. Neovim saves the raw
JSONL and extracts the last completed assistant message on the host. The wiki
and its archives can stay outside the checkout. `Space ax` cancels the host
command. If a process inside the container keeps running, check it before
retrying. `Space at` uses a separate `podman exec -it` session. Avoid running
two turns simultaneously against the same Codex session.

- **Optional detached direct mode.** Copy the [full Makefile](doc/codex-sandbox/Makefile)
  next to your Containerfile. Run `make up-direct PROJECT="/absolute/path/to/repo"`
  to keep the workspace running in the background. Use `make attach-direct`
  for an interactive Codex session and `make down-direct` when finished.
  To keep your original Makefile instead, the [smaller include](doc/codex-direct.mk)
  provides only the two start and stop targets. Use one approach or the other.
- **RAM mode.** Start `make up-ram PROJECT="/absolute/path/to/repo"` and
  choose `RAM · codex-box` with `Space aC` in a new conversation. The copy
  has no host mount to identify its source. Re-select it after recreating
  the container and verify you seeded the right project. Push, pull and
  teardown stay manual.
- **Overrides.** Set `vim.g.ai_codex_image` if you use a different image
  tag. For an intentionally native Unix installation, set
  `vim.g.ai_codex_backend = 'native'`. Windows Codex and Devin remain native.

Run `nvim --clean -l tests/markdown-podman.lua` on Unix to exercise discovery,
workspace selection, restart, session resume and JSONL handling offline.

#### Storage and execution

A project note might be `projects/team/ai/2027-01-01/093000-review.md`.
Its sibling `093000-review.md.ai/0001/` holds the first attempt. Move or
rename the note and its `.ai` directory together. The archive includes the
sent prompt, final answer, request and result metadata, stderr when present,
and Codex JSONL events or Devin's JSON export when available. Failed and
cancelled attempts keep their own folders. These files sync with the project
and may contain sensitive command output, paths or source code.

Each note remembers a separate session ID per provider. Switching providers
does not transfer the other provider's context. The CLI must still have that
session available locally. Syncing the archive preserves the record but may
not restore the CLI's own session store on another machine. A missing ID
after a successful turn stops automatic resume. Use a new note to start
fresh. Interactive terminal turns are outside automatic Markdown capture.

For native CLIs the working directory is the project folder, or the containing folder
for an ordinary note. To point a new session at a code checkout instead, set
`vim.b.ai_cwd` to its absolute path before sending. Automated Codex turns
use a read-only sandbox and allow folders outside Git. Podman Codex always
works in `/workspace` inside the container. Devin uses its
configured permissions. Prompts go through stdin without shell interpolation.
A quiet CLI can still be working. Check the log before cancelling.

Run `nvim --clean -l tests/markdown-ai.lua` for offline workflow tests.
Optionally set `RENDER_MARKDOWN_PATH` to the installed plugin directory to
exercise real rendering and conceal restoration in the same test.
Run `nvim --clean -l tests/markdown-progress.lua` for progress and notification
checks. Set `FIDGET_PATH` to your fidget.nvim directory to test the floating
window with the installed plugin.

### Sharing Markdown as HTML

Install Pandoc with `--embed-resources` support on PATH. In a Markdown buffer,
press `gj` to save changes and export in the background. For example,
`Team notes.v2.md` produces `Team notes.v2.html` in the same directory.
Pandoc embeds resources such as local images so you can send the HTML file
on its own. Check any warnings about missing resources before sharing.

- `gp` opens a styled reading copy with a narrow text column, automatic
  light and dark colors, a contents list and collapsible conversation turns.
  It uses the same HTML path as `gj`. Use `gj` again for a plain export.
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
