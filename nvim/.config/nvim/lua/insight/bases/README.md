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
│   2026-08-18--bike-route    active  hobby    ││ status      active      │
│                                              ││ ──────────────────────  │
│                                              ││ # Workshop Roadmap 2026 │
│                                              ││                         │
│                                              ││ ## Phase One            │
└──────────────────────────────────────────────┘└─────────────────────────┘
```

| Key | Action |
|---|---|
| `<CR>` | open the note |
| `<C-o>` | back to the base list |
| `<C-v>` | open in a vertical split |
| `<C-x>` | open in a horizontal split |
| `<C-t>` | open in a new tab |

`<C-o>` is vim's jump-back, so it already means "where I came from". It returns
to the base list with your query still typed and without a second CLI call, so
opening the wrong base costs one key rather than a cancel and a restart. It is
bound only when you arrived from the base picker; `require("insight.bases.picker")
.rows(...)` called directly has nowhere to go back to and says so by leaving the
results title alone.

Typing filters on the whole record, including attributes the line has no room
to show. The right pane lists every attribute, then the note itself below a rule.
The note's own frontmatter is dropped from that half, since the attributes above
already show it.

## Requirements

`bases-query` **0.4.0 or later** on `PATH`:

```bash
cd ~/src/99-Rust-Tools/bases-query && cargo install --path .
```

0.2.0 added `--list-views` and the guarantee that every JSON row carries
`file.path`, without which this plugin cannot work at all. 0.3.0 made queries
about five times faster, which is the difference between a picker that opens and
one you wait on: the vault's largest base took 5.5 seconds on 0.2.0 and takes
about one on 0.3.0. 0.4.0 parses the filter shapes Obsidian actually writes, and
without it any view using a boolean or numeric filter errors instead of opening.

## Configuration

Optional. `:Bases` works untouched.

```lua
require("insight.bases").setup({
  vault = nil,          -- see Which vault, below
  bin = "bases-query",
  column_width = 16,    -- width of each attribute column
  name_width = 40,      -- cap on the note-name column
  columns_shown = 2,    -- how many attribute columns to show
  columns = nil,        -- override the automatic choice, e.g. { "status", "area" }
  body_lines = 200,     -- lines of the note shown under its attributes; 0 for none
  telescope = {},       -- passed to both pickers
})
```

### Which vault

Nothing is hardcoded. In order:

1. the `vault` option, if set
2. **the vault the current file is in**, found by walking up for a `.obsidian/`
   directory
3. `$OBSIDIAN_VAULT`, `$VAULT`, or `$OBSIDIAN_VAULT_PATH`, the same variables
   `bases-query` itself reads, so setting one configures both
4. the `dir` obsidian.nvim is configured with

Step 2 does the work. Editing a note means you are standing in a vault, and that
answers the question without configuration, on any machine, including a second
vault nested inside the first: the walk stops at the nearest `.obsidian/`, not
the outermost. If every step fails, the error names all four rather than
guessing.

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
| `picker.lua` | both pickers, wired together, and the path back |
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

68 specs under `tests/bases/`, run headlessly against plenary. `picker_spec.lua`
drives telescope for real with the CLI stubbed, so the navigation itself is
covered rather than only the pure helpers around it.

## Known gaps

Two of the vault's 98 bases (`Poems.base`, `Recipes.base`) do not
parse: they put a map where `order` expects a column name, which is not valid
Bases syntax. They are skipped, and the other 96 list normally.

14 of 362 views fail to parse because their filters do arithmetic on dates
(`(today() - date(last_reviewed)).days > 30`, `startOfMonth(today())`,
`tracking_month.contains(string(today().year))`). Selecting one reports the
parse error and opens nothing. Supporting them needs an expression evaluator in
bases-query rather than another filter pattern.
