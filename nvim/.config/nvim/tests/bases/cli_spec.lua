local cli = require("insight.bases.cli")

describe("command construction", function()
  it("passes the base file as its own argument, so spaces survive", function()
    local cmd = cli.query_cmd("01-Atlas/Focus Sessions.base", "All", {
      bin = "bases-query",
      vault = "/v",
    })
    local last = cmd[#cmd]
    assert.are.equal("01-Atlas/Focus Sessions.base", last)
  end)

  it("asks for json and names the view", function()
    local cmd = table.concat(cli.query_cmd("a.base", "Next Actions", { bin = "b", vault = "/v" }), "\31")
    assert.is_truthy(cmd:match("json"))
    assert.is_truthy(cmd:match("Next Actions"))
  end)

  it("builds the listing command without a base file", function()
    local cmd = cli.list_views_cmd({ bin = "bases-query", vault = "/v" })
    assert.are.same({ "bases-query", "--list-views", "--vault", "/v" }, cmd)
  end)
end)

describe("parse", function()
  it("decodes an array of rows", function()
    local rows = cli.parse('[{"file.name":"a"},{"file.name":"b"}]')
    assert.are.equal(2, #rows)
    assert.are.equal("a", rows[1]["file.name"])
  end)

  it("treats an empty result as no rows rather than an error", function()
    assert.are.same({}, cli.parse("[]"))
    assert.are.same({}, cli.parse(""))
    assert.are.same({}, cli.parse("   \n"))
  end)

  it("returns nil and a reason for output that is not json", function()
    local rows, err = cli.parse("thread 'main' panicked")
    assert.is_nil(rows)
    assert.is_truthy(err)
  end)
end)

describe("explain_failure", function()
  it("names the install command when the binary is missing", function()
    local msg = cli.explain_failure({ code = 127, stderr = "" }, { bin = "bases-query" })
    assert.is_truthy(msg:match("bases%-query"))
    assert.is_truthy(msg:match("cargo install"))
  end)

  it("surfaces the CLI's own stderr, which is already specific", function()
    local msg = cli.explain_failure({ code = 1, stderr = "View 'Nope' not found" }, { bin = "b" })
    assert.is_truthy(msg:match("View 'Nope' not found"))
  end)

  --- A multi-line vim.notify triggers the more-prompt, so a failed query stops
  --- the editor on "Press ENTER" instead of just reporting itself.
  it("collapses anyhow's cause chain onto one line", function()
    local stderr = "Error: Failed to parse view filters\n\nCaused by:\n    Could not parse filter: owned == true\n"
    local msg = cli.explain_failure({ code = 1, stderr = stderr }, { bin = "b" })
    assert.is_falsy(msg:match("\n"))
    assert.is_truthy(msg:match("Failed to parse view filters"))
    assert.is_truthy(msg:match("owned == true"))
    assert.is_falsy(msg:match("Caused by"))
  end)

  it("keeps a single-line stderr as it is", function()
    local msg = cli.explain_failure({ code = 1, stderr = "View 'Nope' not found" }, { bin = "b" })
    assert.are.equal("View 'Nope' not found", msg)
  end)

  it("says something useful when the CLI fails silently", function()
    local msg = cli.explain_failure({ code = 2, stderr = "" }, { bin = "b" })
    assert.is_truthy(msg:match("2"))
  end)
end)

describe("resolve_vault", function()
  local tmp

  local function mkvault(rel)
    local dir = tmp .. "/" .. rel
    vim.fn.mkdir(dir .. "/.obsidian", "p")
    return dir
  end

  before_each(function()
    tmp = vim.fn.resolve(vim.fn.tempname())
    vim.fn.mkdir(tmp, "p")
    vim.env.OBSIDIAN_VAULT = nil
    vim.env.VAULT = nil
    vim.env.OBSIDIAN_VAULT_PATH = nil
  end)

  after_each(function()
    vim.fn.delete(tmp, "rf")
    vim.env.OBSIDIAN_VAULT = nil
    vim.env.VAULT = nil
    vim.env.OBSIDIAN_VAULT_PATH = nil
  end)

  it("prefers an explicit setting over everything", function()
    local vault = mkvault("v")
    vim.env.OBSIDIAN_VAULT = "/from-env"
    assert.are.equal("/explicit", cli.resolve_vault({ vault = "/explicit", start_dir = vault }))
  end)

  --- Being inside a vault is the strongest signal available, and the one that
  --- makes the plugin work on a machine it was never configured for.
  it("finds the vault containing the current file", function()
    local vault = mkvault("v")
    vim.fn.mkdir(vault .. "/01-Projects/deep", "p")
    assert.are.equal(vault, cli.resolve_vault({ start_dir = vault .. "/01-Projects/deep" }))
  end)

  --- One vault can nest another inside it, so "nearest" and
  --- "outermost" are different answers and only nearest is right.
  it("picks the nearest vault when vaults are nested", function()
    local outer = mkvault("outer")
    vim.fn.mkdir(outer .. "/work/.obsidian", "p")
    assert.are.equal(outer .. "/work", cli.resolve_vault({ start_dir = outer .. "/work" }))
  end)

  it("ignores a directory that merely looks like a vault root", function()
    vim.fn.mkdir(tmp .. "/notavault/sub", "p")
    assert.is_nil(cli.resolve_vault({ start_dir = tmp .. "/notavault/sub" }))
  end)

  it("falls back to the environment when outside every vault", function()
    vim.env.OBSIDIAN_VAULT = "/from-env"
    assert.are.equal("/from-env", cli.resolve_vault({ start_dir = tmp }))
  end)

  --- bases-query reads $VAULT (clap) and $OBSIDIAN_VAULT_PATH. Honouring the
  --- same names means setting one thing configures the CLI and the plugin.
  it("honours the same environment variables the CLI does", function()
    vim.env.VAULT = "/from-vault-var"
    assert.are.equal("/from-vault-var", cli.resolve_vault({ start_dir = tmp }))
    vim.env.VAULT = nil

    vim.env.OBSIDIAN_VAULT_PATH = "/from-path-var"
    assert.are.equal("/from-path-var", cli.resolve_vault({ start_dir = tmp }))
  end)

  it("uses the caller's fallback last", function()
    assert.are.equal("/fallback", cli.resolve_vault({ start_dir = tmp, fallback = "/fallback" }))
  end)

  it("returns nil when nothing resolves, so the caller can explain", function()
    assert.is_nil(cli.resolve_vault({ start_dir = tmp }))
  end)

  it("treats an empty string as unset rather than as a path", function()
    vim.env.OBSIDIAN_VAULT = ""
    assert.are.equal("/fallback", cli.resolve_vault({ start_dir = tmp, fallback = "/fallback" }))
  end)
end)
