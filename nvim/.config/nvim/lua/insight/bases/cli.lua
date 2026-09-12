--- Talking to the bases-query binary.
---
--- Knows nothing about Telescope. Command construction, output parsing and
--- failure messages are separated from the subprocess call so each can be
--- tested without one.

local M = {}

local INSTALL_HINT =
  "cd ~/src/99-Rust-Tools/bases-query && cargo install --path ."

--- Directories bases-query and this plugin both read a vault path from.
---
--- bases-query takes $VAULT (clap derives it from the --vault flag) and
--- $OBSIDIAN_VAULT_PATH. Honouring the same names means setting one variable
--- configures the CLI and the picker together instead of diverging.
local VAULT_ENV = { "OBSIDIAN_VAULT", "VAULT", "OBSIDIAN_VAULT_PATH" }

--- The vault containing `dir`, found by walking up for a `.obsidian/` directory.
---
--- This is the strongest signal there is: if the file being edited lives in a
--- vault, that is the vault, whatever any config says. It is also what makes
--- the plugin work on a machine it was never set up on, and it resolves nested
--- vaults correctly by stopping at the first match rather than the outermost.
---@return string?
local function enclosing_vault(dir)
  if not dir or dir == "" then
    return nil
  end
  local found = vim.fs.find(".obsidian", { path = dir, upward = true, type = "directory" })[1]
  return found and vim.fs.dirname(found) or nil
end

--- Where the vault lives.
---
--- In order: an explicit setting, the vault the current file sits in, the
--- environment, then whatever the caller offers as a fallback (in practice the
--- `dir` obsidian.nvim is configured with). Returns nil rather than guessing,
--- so the caller can say what it tried.
---@param opts table? vault, start_dir, fallback
---@return string?
function M.resolve_vault(opts)
  opts = opts or {}

  if opts.vault and opts.vault ~= "" then
    return opts.vault
  end

  local here = enclosing_vault(opts.start_dir or M.current_dir())
  if here then
    return here
  end

  for _, name in ipairs(VAULT_ENV) do
    local value = vim.env[name]
    if value and value ~= "" then
      return value
    end
  end

  if opts.fallback and opts.fallback ~= "" then
    return opts.fallback
  end

  return nil
end

--- Directory of the current buffer, falling back to the working directory.
---@return string
function M.current_dir()
  local name = vim.api.nvim_buf_get_name(0)
  if name ~= "" and vim.fn.filereadable(name) == 1 then
    return vim.fs.dirname(name)
  end
  return vim.fn.getcwd()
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

--- Flatten anyhow's multi-line cause chain onto one line.
---
--- vim.notify shows a multi-line message through the more-prompt, so an error
--- from the CLI stopped the editor on "Press ENTER" rather than just reporting
--- itself. The chain reads fine as "context: cause".
---@param stderr string
---@return string
local function compact(stderr)
  local msg = stderr
    :gsub("^Error:%s*", "")
    :gsub("%s*Caused by:%s*", ": ")
    :gsub("%s*\n%s*", " ")
  return vim.trim(msg)
end

--- Turn a failed run into something worth reading.
---
--- The CLI's own stderr is already specific ("View 'Nope' not found"), so it is
--- passed through rather than replaced.
---@return string
function M.explain_failure(result, opts)
  local stderr = vim.trim(result.stderr or "")
  if stderr ~= "" then
    return compact(stderr)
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
