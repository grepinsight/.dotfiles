--- Talking to the bases-query binary.
---
--- Knows nothing about Telescope. Command construction, output parsing and
--- failure messages are separated from the subprocess call so each can be
--- tested without one.

local M = {}

local INSTALL_HINT =
  "cd ~/src/99-Rust-Tools/bases-query && cargo install --path ."

--- Where the vault lives.
---
--- Explicit setting first, then $OBSIDIAN_VAULT, then whatever the caller
--- passes as a fallback (in practice the `dir` obsidian.nvim already declares).
--- Returns nil rather than guessing, so the caller can name what it tried.
---@return string?
function M.resolve_vault(opts)
  opts = opts or {}
  if opts.vault and opts.vault ~= "" then
    return opts.vault
  end
  local env = vim.env.OBSIDIAN_VAULT
  if env and env ~= "" then
    return env
  end
  if opts.fallback and opts.fallback ~= "" then
    return opts.fallback
  end
  return nil
end

--- Argv for listing every base/view pair.
---
--- Argv, never a shell string: 20-odd of the vault's base files have spaces in
--- the name, and a shell string turns each into two arguments.
---@return string[]
function M.list_views_cmd(opts)
  return { opts.bin, "--list-views", "--vault", opts.vault }
end

--- Argv for querying one view of one base.
---@return string[]
function M.query_cmd(base, view, opts)
  local cmd = { opts.bin, "--vault", opts.vault, "-f", "json" }
  if view and view ~= "" then
    table.insert(cmd, "-v")
    table.insert(cmd, view)
  end
  table.insert(cmd, base)
  return cmd
end

--- Decode bases-query JSON.
---@return table[]? rows, string? err
function M.parse(stdout)
  if stdout == nil or vim.trim(stdout) == "" then
    return {}
  end
  local ok, decoded = pcall(vim.json.decode, stdout)
  if not ok then
    return nil, "bases-query returned output that is not JSON: " .. tostring(decoded)
  end
  if type(decoded) ~= "table" then
    return nil, "bases-query returned JSON that is not a list of rows"
  end
  return decoded
end

--- Turn a failed run into something worth reading.
---
--- The CLI's own stderr is already specific ("View 'Nope' not found"), so it is
--- passed through rather than replaced.
---@return string
function M.explain_failure(result, opts)
  local stderr = vim.trim(result.stderr or "")
  if stderr ~= "" then
    return stderr
  end
  if result.code == 127 or result.code == nil then
    return ("%s is not on PATH. Install it with:\n  %s"):format(opts.bin, INSTALL_HINT)
  end
  return ("%s exited with code %d and said nothing"):format(opts.bin, result.code)
end

local function run(cmd, opts, on_rows)
  local ok, err = pcall(vim.system, cmd, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        on_rows(nil, M.explain_failure(result, opts))
        return
      end
      on_rows(M.parse(result.stdout))
    end)
  end)

  -- A missing binary surfaces as a raised error from vim.system rather than a
  -- non-zero exit, so it needs the same message by a different route.
  if not ok then
    on_rows(nil, M.explain_failure({ code = 127, stderr = "" }, opts))
    return
  end
  return err
end

--- Every base/view pair in the vault.
---@param on_done fun(views: table[]?, err: string?)
function M.list_views(opts, on_done)
  run(M.list_views_cmd(opts), opts, on_done)
end

--- The rows of one view.
---@param on_done fun(rows: table[]?, err: string?)
function M.query(base, view, opts, on_done)
  run(M.query_cmd(base, view, opts), opts, on_done)
end

return M
