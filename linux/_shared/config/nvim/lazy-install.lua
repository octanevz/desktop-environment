-- Installs the LazyVim plugins that are missing, and tries those that could
-- not be cloned a second time. Then it installs the treesitter parsers. ":Lazy
-- install" does the first, but run headlessly Neovim then ends with 0 even
-- when a plugin failed. Run by setup-04-lazyvim.sh, with headless.lua:
--
--   nvim --headless "+luafile lazy-install.lua"
--
-- PLUGIN     only this plugin, not all of them, and no parsers
-- REBUILD=1  repeats the build steps of the plugins that are there already
-- FAILURES   the file for the names of the plugins that failed, one a line
--
-- Ends Neovim itself, with 1 when a plugin failed.

local failures = {}
local ok, err = pcall(function()
  local config = require("lazy.core.config")
  local lazy = require("lazy")
  _G.dev_workstation.record_failures()
  _G.dev_workstation.hold_parsers()

  -- The names of the plugins that are installed, or of those that are not.
  -- One whose clone broke off counts as not installed.
  local function plugins(installed)
    local names = {}
    for name, plugin in pairs(config.plugins) do
      local wanted = vim.env.PLUGIN == nil or vim.env.PLUGIN == name
      if wanted and (plugin._.installed or false) == installed then
        names[#names + 1] = name
      end
    end
    table.sort(names)
    return names
  end

  -- Called after each pass, because the next one forgets the tasks.
  local function note_builds()
    for name, plugin in pairs(config.plugins) do
      if _G.dev_workstation.build_failed(plugin) then
        failures[name .. " (its build step)"] = true
      end
    end
  end

  local there = plugins(true)
  for _ = 1, 2 do
    local missing = plugins(false)
    if #missing > 0 then
      -- lazy.nvim remembers folders without modules, and these were not there
      -- when Neovim started. A build step could not load its own plugin. The
      -- installation at a normal start does the same.
      require("lazy.core.cache").reset()
      lazy.install({ plugins = missing, wait = true, show = false })
      note_builds()
    end
  end
  -- A build that failed or broke off leaves no trace on the disk.
  if vim.env.REBUILD == "1" and #there > 0 then
    lazy.build({ plugins = there, wait = true, show = false })
    note_builds()
  end
  for _, name in ipairs(plugins(false)) do
    failures[name] = true
  end
  if not _G.dev_workstation.wait_for_jobs() then
    failures["a build step that does not end"] = true
  elseif not _G.dev_workstation.check_markdown_preview() then
    failures["markdown-preview.nvim (the download of its program)"] = true
  end
  if not vim.env.PLUGIN then
    local parsers = _G.dev_workstation.install_parsers()
    if #parsers > 0 then
      failures["nvim-treesitter (the parsers " .. table.concat(parsers, " ") .. ")"] = true
    end
  end
  -- Without its configuration, lazy.nvim does not know the plugin at all.
  if vim.env.PLUGIN and not config.plugins[vim.env.PLUGIN] then
    failures[vim.env.PLUGIN] = true
  end
end)
if not ok then
  io.stdout:write("\n  Error: " .. tostring(err) .. "\n")
end
local names = vim.tbl_keys(failures)
table.sort(names)
if #names > 0 then
  vim.fn.writefile(names, vim.env.FAILURES)
end
vim.cmd(ok and #names == 0 and "qall!" or "cquit 1")
