--- Telescope registration, so `:Telescope bases` works alongside `:Bases`.

local ok, telescope = pcall(require, "telescope")
if not ok then
  error("bases.nvim requires telescope.nvim")
end

return telescope.register_extension({
  exports = {
    bases = function(opts)
      require("insight.bases").open(opts)
    end,
  },
})
