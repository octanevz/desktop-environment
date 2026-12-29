-- Updates the LazyVim plugins. ":Lazy update" does the same, but run
-- headlessly Neovim then ends with 0 even when a plugin could not be updated.
-- Run by update-all.sh:
--
--   nvim --headless "+luafile lazy-update.lua"
--
-- Ends Neovim itself, with 1 when a plugin failed or is not installed.
local ok, err = pcall(function()
  local config = require("lazy.core.config")
  -- By default lazy.nvim passes the output of git straight on when headless and
  -- does not record that git failed. Without this it does, and still prints
  -- the error.
  config.options.headless.process = false
  require("lazy").update({ wait = true, show = false })

  local has_errors = require("lazy.core.plugin").has_errors
  local failed = {}
  for name, plugin in pairs(config.plugins) do
    if has_errors(plugin) or not plugin._.installed then
      failed[#failed + 1] = name
    end
  end
  table.sort(failed)
  assert(#failed == 0, "could not update " .. table.concat(failed, ", "))
end)
if not ok then
  io.stdout:write("\n  Error: " .. tostring(err):gsub("^.-:%d+: ", "") .. "\n")
end
vim.cmd(ok and "qall!" or "cquit 1")
