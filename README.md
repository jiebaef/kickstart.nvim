# Neovim configuration

A modular Lua configuration based on Kickstart, with shared settings for Arch Linux,
Debian, Windows, WSL, and NixOS. The full configuration requires **Neovim 0.12+**.
Older versions keep Neovim defaults instead of loading incompatible plugins.

## Layout

- `init.lua`: options and global mappings.
- `lua/custom/config/`: environment selection, shell, autocommands, plugin loading, and LSP startup.
- `lua/custom/plugins/`: plugin specifications.
- `lua/custom/profiles/nas.lua`: the minimal NAS plugin specification.
- `lua/misc/lsp-servers.lua`: shared LSP options and optional machine overrides.
- `lua/misc/tools.lua`: optional Mason provisioning list, separate from LSP definitions.
- `after/ftplugin/`: filetype-specific indentation.
- `plugin/floating_terminal.lua`: reusable floating terminal.
- `tests/run.lua`: offline regression checks; no plugin installation required.

## Profiles and local settings

The default is `nas` on the `dockerhost` machine, `desktop` for other local interactive
sessions, and `server` for other SSH or headless sessions. Desktop and server profiles
retain language support, search, completion, Git tools, and normal editing. Database
and image-pasting integrations are desktop extras.
Obsidian, Slime, and the notebook integrations remain disabled.

Set `NVIM_PROFILE=desktop`, `NVIM_PROFILE=server`, or `NVIM_PROFILE=nas` to override detection. Set
`NVIM_TOOL_PROVIDER=mason` or `NVIM_TOOL_PROVIDER=system` to select tool ownership.
Desktop sessions default to Mason; server and NixOS sessions default to system tools.
For WSL, install Linux tools inside WSL and optionally expose `win32yank.exe` for
clipboard integration. Native Windows prefers `pwsh`, then `powershell`, and otherwise
retains Neovim's default shell. The shell is configured before plugin loading.

### NAS (`dockerhost`)

The NAS profile is selected automatically on hostname `dockerhost`, including local
console sessions. Use `NVIM_PROFILE=nas` on a differently named machine, or set
`profile = 'nas'` in `local.lua`. Explicit desktop/server selections still override
hostname detection. The other Linux and NixOS profiles retain their existing plugin sets.

The NAS imports **only `nvim-lspconfig`**, loaded when a supported file is opened.
It uses native syntax highlighting, netrw, native LSP navigation, and manual
`<C-x><C-o>` completion (`<C-y>` accepts an item). No Mason, nvim-cmp, LuaSnip,
Telescope, Treesitter, Git UI, custom theme/statusline, or formatting-on-save plugins
are loaded. Ordinary saves do not reformat the file. The built-in floating shell
remains available on demand.

Language servers are optional system executables; nothing is installed automatically:

| Files | Executable | Behavior |
| --- | --- | --- |
| Bash / shell | `bash-language-server` | Current-file support; background workspace analysis disabled |
| `.env`, `.env.*` | None | Native `env` syntax; no Bash language server |
| `compose.yml`, `docker-compose.yaml`, and override variants | `docker-compose-langserver` | Compose support without a second YAML client |
| JSON / JSONC | `vscode-json-language-server` | No automatic schema downloads |
| Other YAML | `yaml-language-server` | No schema/CRD catalog downloads |
| XML / XSD / XSL | `lemminx` | No external resource downloads |

Only installed executables start, and only for the corresponding filetype. Leaving
JSON/YAML/XML servers absent keeps occasional editing lightweight with normal syntax
highlighting. To disable one even when installed, use `servers = { lemminx = false }`
in `local.lua`. NAS always uses the system provider and does not initialize Mason.

NAS plugin revisions live in `lazy-lock-nas.json`; desktop/server revisions remain
in `lazy-lock.json`. The NAS lockfile starts with the same existing locked revisions.

### Machine-local overrides

An optional, Git-ignored `local.lua` in the configuration directory can return overrides:

```lua
return {
  profile = 'desktop',
  tool_provider = 'system',
  nerd_font = false,
  servers = {
    nil_ls = {},
    dockerls = false, -- disable this server on this machine
  },
}
```

Clipboard integration is enabled only with a detected desktop provider. Servers
retain normal registers. For explicit OSC52 support, a local override may set
`vim.g.clipboard = 'osc52'` and return `clipboard = true`; terminal and multiplexer
support is required. This is opt-in because OSC52 reads can block on unsupported terminals.

## Provisioning

**Ordinary startup does not clone plugins, install tools, or install parsers.**
Missing lazy.nvim leaves the core settings usable and reports the setup step.
Existing plugin versions are recorded in the tracked `lazy-lock.json` (or
`lazy-lock-nas.json` for the NAS profile).

Install Git and a supported Neovim using your platform's package manager. Clone
this repository into `stdpath('config')` (`~/.config/nvim` on Linux/WSL,
`$env:LOCALAPPDATA/nvim` on Windows). Then bootstrap lazy.nvim explicitly:

```sh
# Linux / WSL; adjust for a custom XDG_DATA_HOME or NVIM_APPNAME.
git clone --filter=blob:none --branch=stable https://github.com/folke/lazy.nvim.git "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim"
```

```powershell
# Native Windows; adjust for a custom NVIM_APPNAME.
git clone --filter=blob:none --branch=stable https://github.com/folke/lazy.nvim.git "$env:LOCALAPPDATA/nvim-data/lazy/lazy.nvim"
```

Launch Neovim and explicitly run `:Lazy install`, then `:Lazy restore` to align
installed revisions with the lockfile. These commands require network access.
Use `:Lazy update` only when intentionally upgrading, and review the lockfile changes.

With the Mason provider, run `:MasonToolsInstall` to install configured servers and
optional tools. This list includes formatters; installation alone does not enable
formatting for a language. Use `:ConformInfo` to inspect active formatters.

With the system provider, place language servers and formatters on Neovim's PATH.
On NixOS, provision them through Nix/Home Manager or a development shell; no Mason
initialization is performed. NixOS is detected from `/etc/NIXOS`, independently of hostname.
Server configurations are enabled independently of Mason. Missing commands are
skipped when a buffer is opened; project-local Node commands are also supported.
Reopen the buffer after making a previously missing executable available.

For C#, Roslyn is the sole configured server. Its plugin currently requires
Neovim 0.12+, a compatible Roslyn server, and the appropriate .NET SDK.
For Vue, install `@vue/typescript-plugin` in the project or set
`NVIM_VUE_TYPESCRIPT_PLUGIN` to its package directory. The configuration also checks
the standard Mason Vue package location. No machine-specific global npm path is assumed.

### Treesitter

The existing locked `master` branch is retained for parser installation and queries;
its legacy highlight/indent hooks are disabled. When available, Neovim's bundled
Markdown injection query handles fenced code blocks because the locked plugin's
directive expects a single node and Neovim 0.13 supplies a list.
Neovim owns highlighting and, where
available, Treesitter indentation. Missing or incompatible parsers leave normal syntax
and indentation available. Parser installation is explicit:

```vim
:TSInstall bash c cpp css go html javascript jsonc lua luadoc markdown python rust svelte tsx typescript vimdoc vim
```

Installation needs the appropriate compiler and download tools. Optional FZF and
LuaSnip native builds are skipped without their build prerequisites. On Windows,
provide a compatible `make`/C toolchain if those optional builds are wanted.
On NixOS, prefer Nix-provided parsers matching the chosen Neovim/plugin versions.
Manual parser installation uses writable `stdpath('data')/site`, never the Nix store.
Moving to Treesitter's rewritten main branch is a separate dependency migration.

## Editing behavior

- `<leader>w`: save changes; `<leader>sS`: search workspace symbols.
- SQL completion loads for `sql`, `mysql`, and `plsql`, retaining LSP/snippet/path sources.
- Lua formats with StyLua on save. Other languages use LSP formatting when available;
  C/C++ do not use that fallback. Save formatting has a 500 ms timeout.
- `<leader><leader>t`: toggle the floating terminal; `<Esc><Esc>` exits terminal mode.
- `:NixBuild`: run the current directory's `scripts/build.sh` in a separate build terminal.
  The script must be executable or Bash must be available; the general shell is never reused.
- `:checkhealth kickstart`: inspect the selected environment and dependencies.

## Validation

From the repository root:

```sh
NVIM_LOG_FILE=/dev/null nvim --headless -u NONE -i NONE -n -l tests/run.lua
stylua --check .
```

On Windows, set `NVIM_LOG_FILE` to `NUL` before running the same Neovim command.
The regression suite exercises platform and NAS selection, filetypes, server startup
guards, search patterns, completion sources, and provider fallbacks without loading plugins.
Actual language-server interoperability and clipboard behavior still require the
relevant executables and a representative native environment.
