--- Drives the two pickers for real, with the CLI stubbed.
---
--- The picker wiring was the one untested part of the plugin, and it is where
--- the navigation lives: which picker opens, what it carries, and how you get
--- back. Stubbing cli keeps it deterministic and off the subprocess.

local cli = require("insight.bases.cli")
local picker = require("insight.bases.picker")

local VIEWS = {
  { base = "01-Atlas/Projects.base", view = "Next Actions", columns = { "file.name", "status" } },
  { base = "01-Atlas/Projects.base", view = "Stalest First", columns = { "file.name", "status" } },
  { base = "03-Resources/Books/Book Lists.base", view = "Owned", columns = { "file.name", "type" } },
}

local ROWS = {
  { ["file.path"] = "/v/a.md", ["file.name"] = "a", status = "active" },
  { ["file.path"] = "/v/b.md", ["file.name"] = "b", status = "paused" },
}

local opts = { bin = "stub", vault = "/v", column_width = 16, columns_shown = 2 }

local real_list_views, real_query
local queried

local function state()
  return require("telescope.actions.state")
end

local function current()
  local ok, p = pcall(function()
    return state().get_current_picker(vim.api.nvim_get_current_buf())
  end)
  return ok and p or nil
end

--- Wait until a picker whose prompt_title matches is on screen.
local function wait_for(pattern)
  local found
  vim.wait(3000, function()
    local p = current()
    if p and p.prompt_title and p.prompt_title:match(pattern) then
      found = p
      return true
    end
    return false
  end, 20)
  return found
end

--- Send keys and let them run.
---
--- Mode "x" rather than "m": "m" only queues the keys, and in a headless test
--- nothing pumps the loop afterwards, so the mapping never fires.
local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "x", false)
end

local function close_any()
  local p = current()
  if p then
    pcall(require("telescope.actions").close, vim.api.nvim_get_current_buf())
  end
  vim.wait(200, function() return current() == nil end, 20)
end

describe("picker navigation", function()
  before_each(function()
    require("telescope").setup({})
    real_list_views, real_query = cli.list_views, cli.query
    queried = nil
    cli.list_views = function(_, done)
      vim.schedule(function() done(vim.deepcopy(VIEWS)) end)
    end
    cli.query = function(base, view, _, done)
      queried = { base = base, view = view }
      vim.schedule(function() done(vim.deepcopy(ROWS)) end)
    end
  end)

  after_each(function()
    close_any()
    cli.list_views, cli.query = real_list_views, real_query
  end)

  it("opens the base picker listing every view", function()
    picker.views(opts)
    local p = wait_for("^Bases")
    assert.is_truthy(p)
    assert.is_truthy(p.prompt_title:match("3 views"))
  end)

  it("drills into the selected view's rows", function()
    picker.views(opts)
    assert.is_truthy(wait_for("^Bases"))

    require("telescope.actions").select_default(vim.api.nvim_get_current_buf())

    local rows = wait_for("Next Actions")
    assert.is_truthy(rows, "expected the rows picker for the first view")
    assert.are.equal("/v/01-Atlas/Projects.base", queried.base)
    assert.are.equal("Next Actions", queried.view)
  end)

  --- The reason this exists: opening the wrong base should cost one key, not a
  --- cancel and a restart.
  it("goes back to the base picker with <C-o>", function()
    picker.views(opts)
    assert.is_truthy(wait_for("^Bases"))
    require("telescope.actions").select_default(vim.api.nvim_get_current_buf())
    assert.is_truthy(wait_for("Next Actions"))

    press("<C-o>")

    assert.is_truthy(wait_for("^Bases"), "expected to return to the base picker")
  end)

  it("restores what was typed when going back", function()
    picker.views(opts)
    local bases = wait_for("^Bases")
    assert.is_truthy(bases)
    bases:set_prompt("books")
    vim.wait(300, function() return false end, 50)

    require("telescope.actions").select_default(vim.api.nvim_get_current_buf())
    assert.is_truthy(wait_for("Owned"), "expected the filtered selection to open")

    press("<C-o>")
    local back = wait_for("^Bases")
    assert.is_truthy(back)

    local line
    vim.wait(1000, function()
      line = state().get_current_line()
      return line == "books"
    end, 20)
    assert.are.equal("books", line)
  end)

  it("advertises the way back in the results title", function()
    picker.views(opts)
    assert.is_truthy(wait_for("^Bases"))
    require("telescope.actions").select_default(vim.api.nvim_get_current_buf())
    local rows = wait_for("Next Actions")
    assert.is_truthy(rows.results_title:match("back"))
  end)

  --- Reached directly rather than through the base picker, there is nowhere to
  --- go back to, and the title must not promise one.
  it("offers no way back when opened directly", function()
    picker.rows(VIEWS[1], opts)
    local rows = wait_for("Next Actions")
    assert.is_truthy(rows)
    assert.is_falsy(rows.results_title:match("back"))
  end)
end)
