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

  it("says something useful when the CLI fails silently", function()
    local msg = cli.explain_failure({ code = 2, stderr = "" }, { bin = "b" })
    assert.is_truthy(msg:match("2"))
  end)
end)

describe("resolve_vault", function()
  it("prefers an explicit setting", function()
    assert.are.equal("/explicit", cli.resolve_vault({ vault = "/explicit" }))
  end)

  it("falls back to the environment", function()
    vim.env.OBSIDIAN_VAULT = "/from-env"
    assert.are.equal("/from-env", cli.resolve_vault({}))
    vim.env.OBSIDIAN_VAULT = nil
  end)

  it("returns nil when nothing resolves, so the caller can explain", function()
    vim.env.OBSIDIAN_VAULT = nil
    assert.is_nil(cli.resolve_vault({ fallback = nil }))
  end)
end)
