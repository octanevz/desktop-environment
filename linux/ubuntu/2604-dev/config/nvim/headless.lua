-- For the headless runs of Neovim in setup-04-lazyvim.sh, read before the
-- configuration:
--
--   nvim --headless --cmd "luafile headless.lua"

-- When a plugin cannot be loaded, the starter waits for a key before it goes
-- on, which without a window never comes. getchar is what it waits with.
vim.fn.getchar = function()
  return 0
end

-- lazy.nvim installs missing plugins at every start, in several rounds. One
-- that cannot be cloned would be tried about seven times each time.
vim.opt.rtp:prepend(vim.fn.stdpath("data") .. "/lazy/lazy.nvim")
require("lazy.core.config").defaults.install.missing = false
