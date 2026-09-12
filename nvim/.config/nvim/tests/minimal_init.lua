-- Headless runtime for the bases.nvim test suite.
--
-- Loads only plenary (the test runner) and this config's own lua/ directory, so
-- a failure here is a failure in the plugin rather than in one of the 90-odd
-- plugins the interactive config pulls in.
--
-- The config root is derived from this file's own path via debug.getinfo:
-- `<sfile>` does not resolve under `-u`, and the resulting error opens a
-- "Press ENTER" prompt that headless nvim waits on until killed.

local this = debug.getinfo(1, "S").source:sub(2)
local config = vim.fn.fnamemodify(this, ":p:h:h")

vim.opt.runtimepath:prepend(config)
vim.opt.runtimepath:prepend(vim.fn.stdpath("data") .. "/lazy/plenary.nvim")
-- The picker spec drives telescope for real; it opens fine headlessly.
vim.opt.runtimepath:prepend(vim.fn.stdpath("data") .. "/lazy/telescope.nvim")

-- `--noplugin` skips every plugin/ directory, plenary's included, so the
-- :PlenaryBustedDirectory command would not exist. Source just that one.
vim.cmd("runtime plugin/plenary.vim")

vim.opt.swapfile = false
