--- The two pickers: base/view pairs, then the rows of the chosen view.

local cli = require("insight.bases.cli")
local entry = require("insight.bases.entry")
local preview = require("insight.bases.preview")

local M = {}

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.ERROR, { title = "bases" })
end

--- "01-Atlas/Projects.base" -> "01-Atlas/Projects"
local function label(base)
  return (base:gsub("%.base$", ""))
end

--- bases-query resolves a relative base path against the process cwd, which is
--- Neovim's, not the vault's. --list-views reports paths relative to the vault,
--- so they have to be rejoined before use.
local function absolute(base, vault)
  return vault .. "/" .. base
end

--- Rows of one view.
---
--- `on_back` reopens whatever picker led here. Passed in rather than calling
--- M.views directly so this picker does not need to know it was reached from
--- one, and so the caller can restore its own state.
---@param view_ref table {base, view, columns}
---@param opts table
---@param on_back function? reopen the previous picker
function M.rows(view_ref, opts, on_back)
  cli.query(absolute(view_ref.base, opts.vault), view_ref.view, opts, function(rows, err)
    if err then
      return notify(err)
    end

    local title = ("%s · %s"):format(label(view_ref.base), view_ref.view)
    if #rows == 0 then
      notify(("%s matched no notes"):format(title), vim.log.levels.INFO)
    end

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")

    local open = function(prompt_bufnr, cmd)
      local selection = action_state.get_selected_entry()
      actions.close(prompt_bufnr)
      if not selection then
        return
      end
      if not selection.path or selection.path == "" then
        return notify("That row carries no file.path, so there is nothing to open")
      end
      vim.cmd[cmd](vim.fn.fnameescape(selection.path))
    end

    pickers
      .new(opts.telescope or {}, {
        prompt_title = title,
        results_title = on_back and "<C-o> back to bases" or "Results",
        finder = finders.new_table({
          results = rows,
          entry_maker = entry.maker(rows, view_ref.columns, opts),
        }),
        sorter = conf.generic_sorter({}),
        previewer = preview.previewer(opts),
        attach_mappings = function(prompt_bufnr, map)
          actions.select_default:replace(function()
            open(prompt_bufnr, "edit")
          end)
          map({ "i", "n" }, "<C-v>", function()
            open(prompt_bufnr, "vsplit")
          end)
          map({ "i", "n" }, "<C-x>", function()
            open(prompt_bufnr, "split")
          end)
          map({ "i", "n" }, "<C-t>", function()
            open(prompt_bufnr, "tabedit")
          end)
          -- <C-o> is vim's jump-back, so it already means "where I came from".
          -- <C-h> is taken by this config's select_horizontal.
          if on_back then
            map({ "i", "n" }, "<C-o>", function()
              actions.close(prompt_bufnr)
              on_back()
            end)
          end
          return true
        end,
      })
      :find()
  end)
end

--- The base/view picker itself.
---
--- Separate from M.views so returning here costs no second CLI call and can
--- restore what was typed.
---@param views table[] base/view pairs
---@param opts table
---@param prompt string? query to restore
local function views_picker(views, opts, prompt)
  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")

  local picker_opts = vim.tbl_extend("force", opts.telescope or {}, {
    default_text = prompt or "",
  })

  pickers
    .new(picker_opts, {
      prompt_title = ("Bases (%d views)"):format(#views),
      finder = finders.new_table({
        results = views,
        entry_maker = function(view_ref)
          local text = ("%s · %s"):format(label(view_ref.base), view_ref.view)
          return { value = view_ref, display = text, ordinal = text }
        end,
      }),
      sorter = conf.generic_sorter({}),
      attach_mappings = function(prompt_bufnr)
        actions.select_default:replace(function()
          local selection = action_state.get_selected_entry()
          -- Read the query before closing; the prompt buffer is gone after.
          local typed = action_state.get_current_line()
          actions.close(prompt_bufnr)
          if not selection then
            return
          end
          M.rows(selection.value, opts, function()
            views_picker(views, opts, typed)
          end)
        end)
        return true
      end,
    })
    :find()
end

--- Every base/view pair in the vault.
function M.views(opts)
  cli.list_views(opts, function(views, err)
    if err then
      return notify(err)
    end
    if #views == 0 then
      return notify(("No .base files under %s"):format(opts.vault), vim.log.levels.WARN)
    end
    views_picker(views, opts, nil)
  end)
end

return M
