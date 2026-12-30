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

  -- As in lazy-install.lua: a build step can leave a download running, which
  -- would be cut off if Neovim ended now.
  local ended = vim.wait(900000, function()
    for _, channel in ipairs(vim.api.nvim_list_chans()) do
      if channel.stream == "job" then
        return false
      end
    end
    return true
  end, 200)
  assert(#failed == 0, "could not update " .. table.concat(failed, ", "))
  assert(ended, "a build step does not end")
end)
if not ok then
  io.stdout:write("\n  Error: " .. tostring(err):gsub("^.-:%d+: ", "") .. "\n")
end
vim.cmd(ok and "qall!" or "cquit 1")
