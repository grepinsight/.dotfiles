--- Turning a bases-query row into a Telescope entry.
---
--- Kept free of Telescope and of subprocesses so the column and alignment rules
--- can be tested without opening a window.

local M = {}

--- Columns to show beside the note name.
---
--- Order comes from the view's own `order`, which `--list-views` reports,
--- because a decoded JSON object has no key order to recover it from.
---
--- Declared order alone picks badly. `Projects.base` leads with `next_action`
--- and `restart_with`, both of which are sentences: at 16 cells they render as
--- "08-PLAN Stage 0…" and identify nothing, while `status` and `area` sit
--- further along and stay readable. So when rows are available to judge by,
--- columns whose values fit the width are preferred, and declared order breaks
--- ties among them. Judging by the data rather than by Obsidian's stored column
--- widths keeps the choice from changing when a column is dragged in the app.
---
---@param view_columns string[] the view's declared column order
---@param count integer how many to show
---@param rows table[]? rows to measure typical value length against
---@param width integer? display width one column gets
---@return string[]
function M.display_columns(view_columns, count, rows, width)
  local candidates = {}
  for _, col in ipairs(view_columns or {}) do
    -- `file.name` heads its own column; `file.path` is how we open the note
    -- rather than something to read.
    if col ~= "file.name" and col ~= "file.path" then
      candidates[#candidates + 1] = col
    end
  end

  if rows and #rows > 0 and width then
    local fits, rest = {}, {}
    for _, col in ipairs(candidates) do
      local longest, seen = 0, false
      for _, row in ipairs(rows) do
        local value = row[col]
        if value ~= nil and value ~= vim.NIL and tostring(value) ~= "" then
          seen = true
          longest = math.max(longest, vim.fn.strchars(tostring(value)))
        end
      end
      -- A column that is empty everywhere fits trivially and tells you nothing,
      -- so it ranks with the misfits rather than ahead of a real column.
      if seen and longest <= width then
        fits[#fits + 1] = col
      else
        rest[#rest + 1] = col
      end
    end
    candidates = vim.list_extend(fits, rest)
  end

  return vim.list_slice(candidates, 1, math.min(count, #candidates))
end

--- Cut a value to `width` display cells, ellipsis included in the budget.
---@return string
function M.truncate(value, width)
  -- vim.json.decode maps JSON null to vim.NIL, whose tostring is "v:null".
  -- Most rows in the vault carry nulls, so this is the common case.
  if value == nil or value == vim.NIL then
    return ""
  end
  local s = type(value) == "string" and value or tostring(value)
  s = s:gsub("[\r\n]+", " ")
  if vim.fn.strchars(s) <= width then
    return s
  end
  return vim.fn.strcharpart(s, 0, math.max(width - 1, 0)) .. "…"
end

local function pad(s, width)
  local short = width - vim.fn.strchars(s)
  return short > 0 and (s .. string.rep(" ", short)) or s
end

--- Build an entry_maker over a fixed set of rows.
---
--- Rows are passed up front so the name column can be sized to the widest name
--- in this result set: Telescope calls the maker per row, which is too late to
--- align anything.
---
---@param rows table[] decoded bases-query rows
---@param view_columns string[] the view's declared column order
---@param opts table? column_width, columns_shown
---@return function
function M.maker(rows, view_columns, opts)
  opts = opts or {}
  local width = opts.column_width or 16
  local columns = opts.columns
    or M.display_columns(view_columns, opts.columns_shown or 2, rows, width)

  -- Size the name column to the widest name actually present, capped so one
  -- long title does not push every attribute off the right edge.
  local cap = opts.name_width or 40
  local name_width = 0
  for _, row in ipairs(rows) do
    name_width = math.max(name_width, vim.fn.strchars(M.truncate(row["file.name"], cap)))
  end

  return function(row)
    local parts = { pad(M.truncate(row["file.name"], cap), name_width) }
    for _, col in ipairs(columns) do
      parts[#parts + 1] = pad(M.truncate(row[col], width), width)
    end

    -- Match against every attribute, displayed or not, so a value the line has
    -- no room for is still reachable by typing it.
    local searchable = {}
    for key, value in pairs(row) do
      if key ~= "file.path" and value ~= nil and value ~= vim.NIL then
        searchable[#searchable + 1] = tostring(value)
      end
    end
    table.sort(searchable)

    return {
      value = row,
      path = row["file.path"],
      display = vim.trim(table.concat(parts, "  ")),
      ordinal = table.concat(searchable, " "),
    }
  end
end

return M
