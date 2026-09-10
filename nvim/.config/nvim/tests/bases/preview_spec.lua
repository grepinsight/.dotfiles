local preview = require("insight.bases.preview")

describe("lines", function()
  it("renders one line per attribute, key first", function()
    local lines = preview.lines({ area = "workshop", status = "active" })
    assert.are.equal(2, #lines)
    assert.is_truthy(lines[1]:match("^area"))
  end)

  it("sorts keys so the same note previews the same way twice", function()
    local lines = preview.lines({ zebra = "z", alpha = "a", middle = "m" })
    assert.is_truthy(lines[1]:match("^alpha"))
    assert.is_truthy(lines[3]:match("^zebra"))
  end)

  it("aligns values into a column", function()
    local lines = preview.lines({ a = "short", longer_key = "x" })
    assert.are.equal(lines[1]:find("short"), lines[2]:find("x"))
  end)

  it("renders a JSON null as an empty value rather than v:null", function()
    local lines = preview.lines({ created_at = vim.NIL })
    assert.is_falsy(lines[1]:match("null"))
    assert.is_truthy(lines[1]:match("^created_at"))
  end)

  it("joins a list value, since tags arrive as arrays", function()
    local lines = preview.lines({ tags = { "project", "active" } })
    assert.is_truthy(lines[1]:match("project, active"))
  end)

  --- next_action runs to several sentences in the real vault, and reading it is
  --- usually the reason the preview pane is open.
  it("wraps a multi-line value under its key instead of truncating", function()
    local lines = preview.lines({ next_action = "first line\nsecond line" })
    assert.are.equal(2, #lines)
    assert.is_truthy(lines[1]:match("first line"))
    assert.is_truthy(lines[2]:match("second line"))
    assert.is_falsy(lines[2]:match("next_action"))
  end)

  it("survives a row with no attributes", function()
    assert.are.same({}, preview.lines({}))
  end)
end)
