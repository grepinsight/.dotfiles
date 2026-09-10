--- The attribute previewer.
---
--- A Telescope line has room for a name and two columns; a view declares up to
--- nine. This pane carries the rest, so nothing in the base is unreachable,
--- only one keystroke further away.

local M = {}

--- Render one row as aligned key/value lines.
---
--- Pure, so the layout is testable without a preview window.
---@param row table decoded bases-query row
---@return string[] lines
function M.lines(row)
  local keys = {}
  for key in pairs(row) do
    keys[#keys + 1] = key
  end
  table.sort(keys)

  local width = 0
  for _, key in ipairs(keys) do
    width = math.max(width, #key)
  end

  local lines = {}
  for _, key in ipairs(keys) do
    local value = row[key]
    if value == nil or value == vim.NIL then
      value = ""
    elseif type(value) == "table" then
      value = table.concat(value, ", ")
    else
      value = tostring(value)
    end

    -- Wrap rather than truncate: next_action is 430px wide in Obsidian and is
    -- usually the reason to look at the preview in the first place.
    local first = true
    for _, chunk in ipairs(vim.split(value, "\n", { plain = true })) do
      lines[#lines + 1] =
        ("%s  %s"):format(first and (key .. string.rep(" ", width - #key)) or string.rep(" ", width), chunk)
      first = false
    end
  end

  return lines
end

--- A Telescope previewer over M.lines.
function M.previewer()
  local previewers = require("telescope.previewers")
  return previewers.new_buffer_previewer({
    title = "Attributes",
    define_preview = function(self, entry)
      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, M.lines(entry.value))
      vim.bo[self.state.bufnr].filetype = "yaml"
    end,
  })
end

return M
