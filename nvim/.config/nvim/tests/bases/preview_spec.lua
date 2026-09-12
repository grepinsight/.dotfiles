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

describe("body", function()
  local tmp

  before_each(function()
    tmp = vim.fn.tempname() .. ".md"
  end)
  after_each(function()
    vim.fn.delete(tmp)
  end)

  it("reads the note", function()
    vim.fn.writefile({ "# Title", "", "Some prose." }, tmp)
    assert.are.same({ "# Title", "", "Some prose." }, preview.body(tmp, 100))
  end)

  it("stops at the line budget, so a transcript cannot stall the pane", function()
    local many = {}
    for i = 1, 500 do
      many[i] = "line " .. i
    end
    vim.fn.writefile(many, tmp)
    local out = preview.body(tmp, 10)
    assert.are.equal(10, #out)
    assert.are.equal("line 1", out[1])
  end)

  it("returns nothing for a path that does not exist", function()
    assert.are.same({}, preview.body("/no/such/note.md", 10))
  end)

  it("returns nothing for a nil path", function()
    assert.are.same({}, preview.body(nil, 10))
  end)

  --- The attributes pane sits directly above and already lists every property,
  --- so repeating the frontmatter wastes the top of the preview.
  it("skips the note's own frontmatter, which the attributes already show", function()
    vim.fn.writefile({ "---", "title: X", "tags:", "  - a", "---", "", "# Heading" }, tmp)
    assert.are.same({ "# Heading" }, preview.body(tmp, 100))
  end)

  it("keeps a leading --- that is not frontmatter", function()
    vim.fn.writefile({ "--- not frontmatter", "prose" }, tmp)
    assert.are.same({ "--- not frontmatter", "prose" }, preview.body(tmp, 100))
  end)

  it("shows nothing but the frontmatter when that is the whole note", function()
    vim.fn.writefile({ "---", "title: X", "---" }, tmp)
    assert.are.same({}, preview.body(tmp, 100))
  end)
end)

describe("render", function()
  local tmp

  before_each(function()
    tmp = vim.fn.tempname() .. ".md"
    vim.fn.writefile({ "# Heading", "body text" }, tmp)
  end)
  after_each(function()
    vim.fn.delete(tmp)
  end)

  it("puts the attributes first and the note below them", function()
    local lines = preview.render({ ["file.path"] = tmp, status = "active" }, {})
    local attr_at, body_at
    for i, l in ipairs(lines) do
      if l:match("^status") then
        attr_at = i
      end
      if l:match("# Heading") then
        body_at = i
      end
    end
    assert.is_truthy(attr_at)
    assert.is_truthy(body_at)
    assert.is_true(body_at > attr_at)
  end)

  it("separates the two halves", function()
    local lines = preview.render({ ["file.path"] = tmp, status = "active" }, {})
    assert.is_truthy(table.concat(lines, "\n"):match("────"))
  end)

  it("omits the separator when there is no note to show", function()
    local lines = preview.render({ ["file.path"] = "/no/such.md", status = "active" }, {})
    assert.is_falsy(table.concat(lines, "\n"):match("────"))
    assert.is_truthy(table.concat(lines, "\n"):match("status%s+active"))
  end)

  it("does not show file.path twice, once as an attribute and once as a body", function()
    local lines = preview.render({ ["file.path"] = tmp }, { body_lines = 0 })
    assert.is_truthy(table.concat(lines, "\n"):match("file.path"))
  end)

  it("honours a body_lines budget of zero by showing attributes only", function()
    local lines = preview.render({ ["file.path"] = tmp, status = "active" }, { body_lines = 0 })
    assert.is_falsy(table.concat(lines, "\n"):match("# Heading"))
  end)
end)
