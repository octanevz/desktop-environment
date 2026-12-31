-- Updates the LazyVim plugins, and installs those that are missing. ":Lazy
-- update" does the first, but run headlessly Neovim then ends with 0 even when
-- a plugin could not be updated. Run by update-all.sh, with headless.lua:
--
--   nvim --headless "+luafile lazy-update.lua"
--
-- Ends Neovim itself, with 1 when a plugin failed or is not installed.
local ok, err = pcall(function()
  local config = require("lazy.core.config")
  local lazy = require("lazy")
  -- By default lazy.nvim passes the output of git straight on when headless and
  -- does not record that git failed. Without this it does, and still prints
  -- the error.
  config.options.headless.process = false

  local missing, failed = {}, {}
  for name, plugin in pairs(config.plugins) do
    if not plugin._.installed then
      missing[#missing + 1] = name
    end
  end
  if #missing > 0 then
    -- As in lazy-install.lua.
    require("lazy.core.cache").reset()
    lazy.install({ plugins = missing, wait = true, show = false })
    -- Noted now, because the update forgets the tasks.
    for _, name in ipairs(missing) do
      if _G.dev_workstation.build_failed(config.plugins[name]) then
        failed[name] = true
      end
    end
  end
  local has_errors = require("lazy.core.plugin").has_errors
  lazy.update({ wait = true, show = false })
  for name, plugin in pairs(config.plugins) do
    if has_errors(plugin) or not plugin._.installed then
      failed[name] = true
    end
  end

  local ended = _G.dev_workstation.wait_for_jobs()
  if ended and not _G.dev_workstation.check_markdown_preview() then
    failed["markdown-preview.nvim (the download of its program)"] = true
  end
  local names = vim.tbl_keys(failed)
  table.sort(names)
  assert(#names == 0, "could not update " .. table.concat(names, ", "))
  assert(ended, "a build step does not end")
end)
if not ok then
  io.stdout:write("\n  Error: " .. tostring(err):gsub("^.-:%d+: ", "") .. "\n")
end
vim.cmd(ok and "qall!" or "cquit 1")
