-- nextword: the local model's most likely next words in the cmp menu. Insert mode:
-- <C-g>n all text before the cursor, <C-g>l line, <C-g>. sentence, <C-g>w last 8 words.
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
