# bases.nvim

Browse Obsidian `.base` views from Telescope.

A `.base` file is a saved query with columns: a filter over the vault plus a set
of attributes to show. The vault holds 98 of them declaring 362 views between
them. `obsidian.nvim` has no concept of either, so this sits beside it.

## Usage

```
:Bases          " or <leader>ob, or :Telescope bases
```

One picker lists every base/view pair. Selecting one opens its rows:

```
┌ 01-Atlas/Projects · Next Actions ────────────┐┌ Attributes ─────────────┐
│ > 00-PROJECT                active  workshop ││ area        workshop    │
│   2026-08-07--notes-kb      active  knowle…  ││ file.name   00-PROJECT  │
│   2026-08-18--bike-route    active  hobby    ││ next_action 08-PLAN St… │
└──────────────────────────────────────────────┘└─────────────────────────┘
```

| Key | Action |
|---|---|
| `<CR>` | open the note |
| `<C-v>` | open in a vertical split |
| `<C-x>` | open in a horizontal split |
| `<C-t>` | open in a new tab |

Typing filters on the whole record, including attributes the line has no room
to show.

## Requirements

`bases-query` **0.2.0 or later** on `PATH`:

```bash
cd ~/src/99-Rust-Tools/bases-query && cargo install --path .
```

0.2.0 is the first version with `--list-views` and the guarantee that every JSON
row carries `file.path`. Earlier versions cannot drive this plugin.

## Configuration

Optional. `:Bases` works untouched.

```lua
require("insight.bases").setup({
  vault = nil,          -- default: $OBSIDIAN_VAULT, then obsidian.nvim's dir
  bin = "bases-query",
  column_width = 16,    -- width of each attribute column
  name_width = 40,      -- cap on the note-name column
  columns_shown = 2,    -- how many attribute columns to show
  columns = nil,        -- override the automatic choice, e.g. { "status", "area" }
  telescope = {},       -- passed to both pickers
})
```

### Which columns get shown

A view declares up to nine columns; a Telescope line fits about two. Declared
order alone picks badly: `Projects.base` leads with `next_action` and
`restart_with`, both sentences, which at 16 cells render as `08-PLAN Stage 0…`
and identify nothing.

So columns whose values actually fit the width are preferred, with declared
order breaking ties among them. That is why `Projects.base` shows `status` and
`area` rather than its first two declared columns. Set `columns` to override.

Judging by the data rather than by Obsidian's stored `columnSize` keeps the
choice stable when a column is dragged in the app.

## Layout

| File | Holds |
|---|---|
| `cli.lua` | argv construction, JSON parsing, failure messages, `vim.system` calls |
| `entry.lua` | column choice, truncation, alignment, the entry_maker |
| `preview.lua` | the attribute pane |
| `picker.lua` | both pickers, wired together |
| `init.lua` | config, vault resolution, `open()` |
| `../../../plugin/bases.lua` | `:Bases` and `<leader>ob` |

`cli.lua`, `entry.lua` and `preview.lua` know nothing about Telescope and are
tested directly.

`plugin/bases.lua` rather than a `lua/plugins/` spec on purpose: a second lazy
spec for `telescope.nvim` gets merged with the one in `lua/plugins/telescope.lua`
and the later `config` wins, which would silently replace that file's setup.

## Tests

```bash
just test        # from ~/.config/nvim
```

42 specs under `tests/bases/`, run headlessly against plenary.

## Known gaps

Two of the vault's 98 bases (`Poems.base`, `Recipes.base`) do not
parse: they put a map where `order` expects a column name, which is not valid
Bases syntax. They are skipped, and the other 96 list normally.
