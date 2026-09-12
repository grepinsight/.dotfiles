--- bases.nvim: browse Obsidian .base views from Telescope.
---
--- An Obsidian `.base` file is a saved query with columns. The vault holds 98 of
--- them declaring 362 views between them, and obsidian.nvim has no concept of
--- either. This drives the bases-query CLI to list those views, show a chosen
--- view's rows with their attributes, and open the note behind a row.
---
--- Requires bases-query >= 0.2.0, which is where `--list-views` and the
--- guarantee that every JSON row carries `file.path` come from.

local M = {}

local defaults = {
  --- Vault root. nil resolves $OBSIDIAN_VAULT, then obsidian.nvim's `dir`.
  vault = nil,
  bin = "bases-query",
  --- Display width of each attribute column beside the note name.
  column_width = 16,
  --- Cap on the note-name column, so one long title cannot push the
  --- attributes off the right edge.
  name_width = 40,
  --- Attribute columns to show, overriding the automatic choice.
  columns = nil,
  --- How many attribute columns to show on the entry line.
  columns_shown = 2,
  --- Lines of the note to show under its attributes in the preview pane.
  --- 0 shows attributes only.
  body_lines = 200,
  --- Telescope picker options, merged into both pickers.
  telescope = {},
}

M.options = vim.deepcopy(defaults)

--- The vault obsidian.nvim is already configured for, if it is loaded.
---
--- Read defensively: this runs whether or not obsidian.nvim has been set up,
--- and its internals are not a public API.
---@return string?
local function obsidian_vault()
  local ok, obsidian = pcall(require, "obsidian")
  if not ok then
    return nil
  end
  local client = obsidian.get_client and select(2, pcall(obsidian.get_client))
  if type(client) == "table" and client.dir then
    return tostring(client.dir)
  end
  return nil
end

--- Resolve the vault, or explain what was tried.
---@return string?, string?
local function resolve(options)
  local vault = require("insight.bases.cli").resolve_vault({
    vault = options.vault,
    fallback = obsidian_vault(),
  })
  if vault then
    return vault
  end
  return nil,
    "No vault found. Tried the `vault` option, $OBSIDIAN_VAULT, and obsidian.nvim's dir.\n"
      .. "Set one with: require('insight.bases').setup({ vault = '/path/to/vault' })"
end

--- Override any of the defaults above. Optional: `:Bases` works untouched,
--- since plugin/bases.lua registers it and every default resolves on its own.
function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
end

--- Open the base/view picker.
function M.open(opts)
  local options = vim.tbl_deep_extend("force", vim.deepcopy(M.options), opts or {})

  local vault, err = resolve(options)
  if not vault then
    return vim.notify(err, vim.log.levels.ERROR, { title = "bases" })
  end
  options.vault = vault

  require("insight.bases.picker").views(options)
end

return M
