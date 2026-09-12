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

--- Drop a leading frontmatter block.
---
--- The attributes pane sits directly above the body and already lists every
--- property, so repeating the frontmatter costs the top of the preview for
--- nothing. A `---` that opens no block is left alone: it is a horizontal rule.
---@param lines string[]
---@return string[]
local function strip_frontmatter(lines)
  if lines[1] ~= "---" then
    return lines
  end
  for i = 2, #lines do
    if lines[i] == "---" then
      local rest = vim.list_slice(lines, i + 1)
      -- Blank lines between the block and the first real content are noise.
      while rest[1] == "" do
        table.remove(rest, 1)
      end
      return rest
    end
  end
  return lines
end

--- The start of the note itself.
---
--- Bounded rather than whole: the vault holds transcript notes running to
--- thousands of lines, and the pane only ever shows the first screenful.
---@param path string?
---@param limit integer
---@return string[]
function M.body(path, limit)
  if not path or path == "" or limit <= 0 then
    return {}
  end
  if vim.fn.filereadable(path) ~= 1 then
    return {}
  end
  -- Read past the budget so dropping frontmatter still leaves a full screen.
  local ok, lines = pcall(vim.fn.readfile, path, "", limit + 40)
  if not ok or type(lines) ~= "table" then
    return {}
  end
  return vim.list_slice(strip_frontmatter(lines), 1, limit)
end

--- Attributes, then the note below them.
---
--- The attributes answer "which note is this", which is what the list cannot
--- fit; the body answers "is it the one I want", which the attributes cannot.
---@param row table
---@param opts table? body_lines
---@return string[]
function M.render(row, opts)
  opts = opts or {}
  local lines = M.lines(row)
  local body = M.body(row["file.path"], opts.body_lines or 200)

  if #body == 0 then
    return lines
  end

  lines[#lines + 1] = ""
  lines[#lines + 1] = string.rep("─", 60)
  lines[#lines + 1] = ""
  return vim.list_extend(lines, body)
end

--- A Telescope previewer over M.render.
function M.previewer(opts)
  local previewers = require("telescope.previewers")
  return previewers.new_buffer_previewer({
    title = "Attributes",
    define_preview = function(self, entry)
      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, M.render(entry.value, opts))
      -- markdown rather than yaml: the pane is mostly the note now, and the
      -- aligned attribute block reads fine either way.
      vim.bo[self.state.bufnr].filetype = "markdown"
    end,
  })
end

return M
