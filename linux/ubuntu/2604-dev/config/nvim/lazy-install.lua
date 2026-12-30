-- Installs the LazyVim plugins that are missing, and tries those that could
-- not be cloned a second time. ":Lazy install" does the first, but run
-- headlessly Neovim then ends with 0 even when a plugin failed. Run by
-- setup-04-lazyvim.sh, with headless.lua:
--
--   nvim --headless "+luafile lazy-install.lua"
--
-- PLUGIN     only this plugin, not all of them
-- REBUILD=1  repeats the build steps of the plugins that are there already
-- FAILURES   the file for the names of the plugins that failed, one a line
--
-- Ends Neovim itself, with 1 when a plugin failed.

-- Their build steps cannot succeed here: mason.nvim is ended before it has
-- its list of packages, which mason-sync.lua gets afterwards, and copilot.lua
-- needs somebody who signs in.
local needs_no_build = { ["mason.nvim"] = true, ["copilot.lua"] = true }

local failures = {}
local ok, err = pcall(function()
  local config = require("lazy.core.config")
  local lazy = require("lazy")
  -- As in lazy-update.lua: only then does lazy.nvim record that a command
  -- failed.
  config.options.headless.process = false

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
      for _, task in ipairs(plugin._.tasks or {}) do
        if task.name == "build" and task:has_errors() and not needs_no_build[name] then
          failures[name .. " (its build step)"] = true
        end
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
  -- A build step can leave a job running that lazy.nvim does not wait for:
  -- markdown-preview.nvim downloads its program that way, and half of it would
  -- be left if Neovim ended now. Processes that are no jobs are not waited
  -- for, because the server of Copilot is one and does not end.
  local ended = vim.wait(900000, function()
    for _, channel in ipairs(vim.api.nvim_list_chans()) do
      if channel.stream == "job" then
        return false
      end
    end
    return true
  end, 200)
  if not ended then
    failures["a build step that does not end"] = true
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
