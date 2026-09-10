local entry = require("insight.bases.entry")

describe("display_columns", function()
  it("drops file.name, which is rendered on its own", function()
    local cols = entry.display_columns({ "file.name", "status", "area" }, 2)
    assert.are.same({ "status", "area" }, cols)
  end)

  it("takes at most the requested count", function()
    local cols = entry.display_columns({ "file.name", "a", "b", "c", "d" }, 2)
    assert.are.same({ "a", "b" }, cols)
  end)

  it("returns fewer than requested when the view declares fewer", function()
    assert.are.same({ "status" }, entry.display_columns({ "file.name", "status" }, 2))
  end)

  it("returns nothing for a view that declares only a name", function()
    assert.are.same({}, entry.display_columns({ "file.name" }, 2))
  end)

  it("survives a view that declares no columns at all", function()
    assert.are.same({}, entry.display_columns({}, 2))
  end)

  it("never offers file.path, which is navigation rather than content", function()
    local cols = entry.display_columns({ "file.path", "file.name", "status" }, 2)
    assert.are.same({ "status" }, cols)
  end)
end)

describe("display_columns with rows to judge by", function()
  -- Projects.base declares next_action and restart_with before status and area.
  -- Both leaders are prose; at 16 cells they render as "08-PLAN Stage 0…",
  -- which identifies nothing. status and area are enums and stay readable.
  local rows = {
    {
      next_action = "08-PLAN Stage 0: set up the two baseline runs",
      restart_with = "open workshop-roadmap-2026/08-PLAN.md",
      status = "active",
      area = "workshop",
    },
    {
      next_action = "Check the measurements, then order the parts.",
      restart_with = "open [[Spring Planting List]]",
      status = "active",
      area = "garden",
    },
  }
  local declared = { "file.name", "next_action", "restart_with", "status", "area" }

  it("prefers columns whose values fit the width over earlier prose columns", function()
    local cols = entry.display_columns(declared, 2, rows, 16)
    assert.are.same({ "status", "area" }, cols)
  end)

  it("keeps declared order among the columns that fit", function()
    local cols = entry.display_columns({ "file.name", "area", "status" }, 2, rows, 16)
    assert.are.same({ "area", "status" }, cols)
  end)

  it("falls back to prose columns when nothing fits", function()
    local cols = entry.display_columns({ "file.name", "next_action", "restart_with" }, 1, rows, 16)
    assert.are.same({ "next_action" }, cols)
  end)

  it("widening the column brings the prose columns back into contention", function()
    local cols = entry.display_columns(declared, 1, rows, 60)
    assert.are.same({ "next_action" }, cols)
  end)

  it("ignores empty values when judging fit, so a sparse column is not favoured", function()
    local sparse = { { note = "", status = "active" }, { note = vim.NIL, status = "paused" } }
    local cols = entry.display_columns({ "file.name", "note", "status" }, 1, sparse, 16)
    assert.are.same({ "status" }, cols)
  end)
end)

describe("truncate", function()
  it("leaves a string shorter than the width alone", function()
    assert.are.equal("abc", entry.truncate("abc", 10))
  end)

  it("cuts an over-long string to exactly the width, ellipsis included", function()
    local out = entry.truncate("abcdefghij", 5)
    assert.are.equal(5, vim.fn.strchars(out))
    assert.is_truthy(out:match("…$"))
  end)

  it("renders a missing value as blank rather than the string nil", function()
    assert.are.equal("", entry.truncate(nil, 5))
  end)

  it("renders a JSON null as blank, not v:null", function()
    -- vim.json.decode maps null to vim.NIL, and most vault rows carry nulls.
    assert.are.equal("", entry.truncate(vim.NIL, 5))
  end)

  it("renders a non-string value through tostring", function()
    assert.are.equal("42", entry.truncate(42, 5))
  end)
end)

describe("maker", function()
  local rows = {
    { ["file.path"] = "/v/a.md", ["file.name"] = "a", status = "active", area = "workshop" },
    { ["file.path"] = "/v/bbbb.md", ["file.name"] = "bbbb", status = "paused", area = "home" },
  }

  it("honours an explicit column override", function()
    local make = entry.maker(rows, { "file.name", "status", "area" }, { columns = { "area" } })
    local e = make(rows[1])
    assert.is_truthy(e.display:match("workshop"))
    assert.is_falsy(e.display:match("active"))
  end)

  it("shows the name and the chosen columns", function()
    local make = entry.maker(rows, { "file.name", "status", "area" }, { column_width = 12 })
    local e = make(rows[1])
    assert.is_truthy(e.display:match("a"))
    assert.is_truthy(e.display:match("active"))
    assert.is_truthy(e.display:match("workshop"))
  end)

  it("carries the path so the picker can open the note", function()
    local make = entry.maker(rows, { "file.name", "status" }, {})
    assert.are.equal("/v/a.md", make(rows[1]).path)
  end)

  it("matches on attributes that are not displayed", function()
    local make = entry.maker(rows, { "file.name", "status" }, { columns_shown = 1 })
    local e = make(rows[1])
    assert.is_falsy(e.display:match("workshop"))
    assert.is_truthy(e.ordinal:match("workshop"))
  end)

  it("pads names to the widest so columns line up", function()
    local make = entry.maker(rows, { "file.name", "status" }, {})
    local short, long = make(rows[1]), make(rows[2])
    assert.are.equal(short.display:find("active"), long.display:find("paused"))
  end)

  it("renders a row missing a column as blank, not nil", function()
    local sparse = { { ["file.path"] = "/v/c.md", ["file.name"] = "c" } }
    local make = entry.maker(sparse, { "file.name", "status" }, {})
    assert.is_falsy(make(sparse[1]).display:match("nil"))
  end)

  it("keeps the row for the previewer", function()
    local make = entry.maker(rows, { "file.name", "status" }, {})
    assert.are.equal("workshop", make(rows[1]).value.area)
  end)
end)
