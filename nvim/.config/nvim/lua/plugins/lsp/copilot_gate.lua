---Buffers Copilot must not attach to.
---
---Gating attachment rather than the ghost text: a client sends the whole buffer in
---`textDocument/didOpen`, so hiding suggestions would still ship a `.env` to GitHub.
local M = {}

local BLOCKED_FILETYPES = {
  markdown = true,
}

---Credential files with a fixed name. `config` is extensionless on purpose: it is
---`~/.ssh/config`, `~/.aws/config` and `~/.kube/config`, while `config.py` is code.
local SECRET_BASENAMES = {
  ["connections.toml"] = true, -- snowflake CLI and snowsql
  ["config"] = true,
  ["credentials"] = true,
  [".netrc"] = true,
  [".pgpass"] = true,
}

---Directories where every file can hold a credential (`~/.snowflake/config.toml`).
local SECRET_DIR_SEGMENTS = { "/.snowflake/" }

---Matched by name, since `.env.secret` gets no filetype to match on.
---@param name string
---@return boolean
local function is_secret_name(name)
  return name == ".env"
    or name == ".envrc"
    or vim.startswith(name, ".env.")
    or vim.endswith(name, ".secret")
    or SECRET_BASENAMES[name] == true
end

---@param bufnr integer
---@return boolean
function M.is_blocked(bufnr)
  if BLOCKED_FILETYPES[vim.bo[bufnr].filetype] then
    return true
  end
  local path = vim.api.nvim_buf_get_name(bufnr)
  for _, segment in ipairs(SECRET_DIR_SEGMENTS) do
    if path:find(segment, 1, true) then
      return true
    end
  end
  return is_secret_name(vim.fs.basename(path))
end

return M
