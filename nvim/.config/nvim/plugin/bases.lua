--- bases.nvim entry points.
---
--- Registered here rather than as a lazy.nvim spec on purpose. A second spec
--- for telescope.nvim would be merged with the existing one in
--- lua/plugins/telescope.lua, and the later `config` wins, which would silently
--- replace that file's setup. A plugin/ file cannot collide with anything.
---
--- Only the command and keymap are created at startup; the modules that talk to
--- the CLI and build pickers are required when one of them fires.

if vim.g.loaded_bases then
  return
end
vim.g.loaded_bases = true

vim.api.nvim_create_user_command("Bases", function()
  require("insight.bases").open()
end, { desc = "Obsidian: browse base views" })

vim.keymap.set("n", "<leader>ob", "<cmd>Bases<cr>", { desc = "Obsidian: browse base views" })
