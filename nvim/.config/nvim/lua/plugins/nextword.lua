-- nextword: the local model's most likely next words, in the cmp menu, on <C-g>n
-- (insert mode). Source and docs: ~/src/99-Python-Tools/nextword (nvim/ holds the plugin).
return {
  {
    dir = "~/src/99-Python-Tools/nextword/nvim",
    name = "nextword",
    event = "InsertEnter",
    dependencies = { "hrsh7th/nvim-cmp" },
    opts = {},
  },
}
