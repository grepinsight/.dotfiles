# bases.nvim: a Telescope front end for the bases-query CLI

**Date:** 2026-09-10
**Status:** approved, not yet implemented
**Repos touched:** `~/src/99-Rust-Tools/bases-query`, `~/.dotfiles/nvim/.config/nvim`

## Problem

An Obsidian `.base` file is a saved query with columns: a filter over the vault plus a
declared set of attributes to show. The vault holds 98 of them, and 75 declare more than
one view. Two do not parse (see Known gaps), so 96 are reachable, declaring 362 views. `01-Atlas/Projects.base` alone declares seven views, each returning a different
result set.

None of that is reachable from Neovim today. `obsidian.nvim` is installed and handles note
search and navigation, but it has no concept of a base: it cannot filter by a saved query,
and it cannot show attributes. The `bases-query` CLI can do both, and is now installed at
`~/.cargo/bin/bases-query` (0.1.1), but reading its output means leaving the editor.

The gap this closes: pick a saved view, see its rows with their attributes, jump to a note.

## Non-goals

Deliberately excluded, each reachable later:

- Writing back to `.base` files.
- Editing note attributes from the picker.
- Live re-query when the vault changes on disk.
- Replacing `obsidian.nvim`. This sits beside it and does the part it does not do.

## Constraints discovered

Three facts shaped the design and are recorded because they are not obvious from the code:

1. **`-f json` omits the file path.** The JSON formatter emits only the columns the view
   declares. `file.path` is a supported property but appears in output only when a view
   asks for it, which 10 of the first 50 bases do. Navigation needs it on every row.
2. **`-f list` and `-f json` agree on row order.** Both consume the same `sorted_notes`,
   so pairing the two outputs by index works today. It is an undocumented invariant across
   two subprocess calls, and the design does not rely on it.
3. **A view is a table, a Telescope entry is one line.** `Projects.base`'s `Next Actions`
   view declares nine columns, one of which (`next_action`) is 430px wide in Obsidian.
   Any single-line rendering has to drop most of the record.
4. **Base filenames contain spaces.** `01-Atlas/Focus Sessions.base` and 20-odd others.
   Every path crossing a boundary has to survive it: `--list-views` emits JSON rather than
   newline-delimited text, and the Lua side passes argument lists to `vim.system()` rather
   than building a shell string. A word-splitting `for f in $(find ...)` inflated the base
   count by 45 while this spec was being drafted, which is the failure mode in miniature.

## Deliverable 1: bases-query 0.2.0

### Always inject `file.path` into JSON

`format_json` gains `file.path` as the first key of every object, absolute, regardless of
the view's declared columns. Existing keys are untouched, so consumers that already read a
declared `file.path` column see no change.

Minor version rather than patch: the JSON shape gains a key, which is
backwards-compatible for readers but is a new user-visible guarantee.

### New `--list-views` flag

```
bases-query --list-views --vault ~/vault
[{ "base": "01-Atlas/Projects.base", "view": "Next Actions" }, ...]
```

Walks the vault for `*.base`, parses each, emits one object per base/view pair. `base` is
relative to the vault root so the picker can render it without string surgery.

Each entry also carries the view's declared `columns`, added during implementation: JSON
objects are unordered and serde emits keys alphabetically, so a decoded row cannot tell a
consumer which columns the base author put first.

This makes the `BASE_FILE` positional optional in clap. Passing both `--list-views` and a
base file is rejected with a message saying to pick one, rather than silently ignoring an
argument.

### Tests

- `file.path` present when the view omits it.
- `file.path` present and not duplicated when the view declares it.
- `--list-views` finds every base under a fixture vault, including nested directories.
- `--list-views` with a base file argument exits non-zero with the explanatory message.

## Deliverable 2: the Neovim plugin

### Layout

```
lua/insight/bases/
  init.lua      setup(), :Bases command, config resolution
  cli.lua       subprocess: list_views(), query(base, view)
  entry.lua     entry_maker: column pick, truncation, alignment
  preview.lua   key/value previewer
  picker.lua    the two pickers, wired together
lua/telescope/_extensions/bases.lua    extension registration
plugin/bases.lua                       :Bases and <leader>ob
tests/bases/cli_spec.lua
tests/bases/entry_spec.lua
```

`lua/insight/` is the existing personal namespace, currently holding only
`disable_builtins.lua`. The plugin goes there rather than adding a new top-level directory.

Entry points live in `plugin/bases.lua` rather than a `lua/plugins/` spec, decided during
implementation: a second lazy.nvim spec for `telescope.nvim` is merged with the existing one
in `lua/plugins/telescope.lua`, and the later `config` wins, which would have silently
replaced that file's setup.

Each module answers one question. `cli.lua` knows how to talk to the binary and nothing
about Telescope. `entry.lua` turns a row into a display string and nothing about
subprocesses. That split is what makes the two of them testable without opening a window.

### Flow

```
:Bases
  |- cli.list_views()  ->  bases-query --list-views --vault $VAULT
  |     -> [{base, view, columns}] x 362
  |- telescope picker  ->  "Projects . Next Actions"
        |- <CR>
             |- cli.query(base, view)
             |     -> bases-query --vault $VAULT -v <view> -f json <base>
             |     -> rows, each carrying file.path
             |- telescope picker
                  |- entry line:  file.name + 2 columns, aligned
                  |- preview:     every attribute as key/value
                  |- <CR>:        vim.cmd.edit(row["file.path"])
```

Both CLI calls run through `vim.system()` (nvim 0.12.4 is installed, so it is available)
with a callback, so neither picker blocks while the vault is walked.

### Which two columns

**Revised during implementation.** The original rule was "the first two entries in the
view's `order` after `file.name`". Driving the finished chain against the real vault showed
it picking `next_action` and `restart_with` on `Projects.base`, both of them sentences,
which at 16 cells render as `08-PLAN Stage 0…` and `open workshop-r…` and identify nothing.
The rule produced the wrong answer on the base the approved mockup was drawn from, which
showed `active  workshop`.

Shipped rule: among the declared columns, prefer those whose values actually fit the width,
with declared order breaking ties. A column empty on every row ranks with the misfits rather
than ahead of a real one. `Projects.base` therefore shows `status` and `area`.

Rejected alternative, unchanged: rank by the view's `columnSize` hints. It couples what
Neovim shows to a column width dragged in Obsidian, which is a surprising action at a
distance. Judging by the data keeps the choice stable. A `columns` config key overrides.

Fuzzy matching runs against the whole record rather than the visible substring, so an
attribute that is not displayed is still searchable.

### Configuration

```lua
require("insight.bases").setup({
  vault = nil,        -- default: $OBSIDIAN_VAULT, else obsidian.nvim's dir
  bin = "bases-query",
  column_width = 16,
  columns = {},       -- per-base override: ["01-Atlas/Projects.base"] = { "status", "area" }
})
```

### Vault resolution

`$OBSIDIAN_VAULT` first, then the `dir` that `obsidian.nvim` already declares
(its configured vault path), then error with a message naming both. Resolution matters here
because vaults can be nested: a second one inside the first may be a real directory
rather than a symlink, so a naive walk sees both vaults'
bases at once.

### Error handling

| Condition | Behavior |
|---|---|
| `bases-query` not on PATH | One notification naming the install command, no stack trace |
| Non-zero exit | Surface the CLI's own stderr, which is already specific |
| Zero rows | Empty picker titled with the view name, not an error |
| Row missing `file.path` | Entry still lists; `<CR>` notifies rather than opening a nil path |
| Malformed JSON | Report the base and view that produced it, keep the picker closed |
| Vault unresolvable | Message naming both resolution sources that were tried |

### Tests

Under plenary busted, runnable with `PlenaryBustedDirectory tests/bases/`:

- `cli_spec`: fixture JSON parses into rows; non-zero exit surfaces stderr; a missing
  binary produces the install message rather than an error from deep in `vim.system`.
- `entry_spec`: column selection with 9 columns, with 1 column, and with 0 beyond
  `file.name`; truncation at the boundary; alignment when one value is empty.
- Picker smoke test: the finder builds from fixture rows without opening a window.

## Trade-offs

**Flattened base/view picker over a two-stage drill-down.** One selection instead of two,
at the cost of a picker with 364 entries. Fuzzy matching makes the larger list cheap to
search, and the alternative hid six of seven views on the most-used base behind a step
that only 23 of 98 bases could skip: 75 are multi-view, so the drill-down would have cost
a keystroke on three quarters of the vault.

**Changing the CLI instead of working around it in Lua.** The workaround existed: pair
`-f list` with `-f json` by index and regex-scan 98 YAML files for view names. It would
ship sooner and rest on an invariant nothing tests, in a language with no YAML parser. The
CLI change costs a version bump and a test pass, and leaves the plugin a thin client over
a contract that is stated rather than inferred.

**Two columns rather than a full table.** A scratch buffer could show all nine columns, but
loses fuzzy filtering, which is the reason to be in Telescope. The preview pane carries the
full record, so nothing is unreachable, only one keystroke further away.

**Living in the dotfiles repo rather than its own.** The per-project-repo rule targets
`~/src/99-*` and `01-Projects/`. This is Neovim configuration, it is useless outside this
config, and splitting it out would mean a submodule for 500 lines of Lua.

## Known gaps

Two of the vault's 98 bases fail to parse and are skipped:

```yaml
order:
  - created_at: desc    # a map where a column name belongs
columns:                # not a key in the Bases schema
  - title
```

`01-Atlas/Poems.base` and `01-Atlas/Recipes.base`. This is not valid Obsidian
Bases syntax either (`order` is the column list, `sort` does ordering), so they are vault
content to fix rather than a parser gap. The listing skips them and reports the other 96.

## Navigation, added after first use

The two pickers only went one way, so opening the wrong base meant cancelling and
starting over. The row picker now takes an `on_back` closure from whoever opened
it, bound to `<C-o>`, vim's jump-back.

Passing a closure rather than calling the view picker directly keeps the row
picker ignorant of what led to it, and lets the caller restore its own state: the
view list is handed back rather than re-fetched, and the query that was typed is
restored as `default_text`. A row picker opened directly gets no closure, no
binding, and no promise of one in its results title.
