-- For the headless runs of Neovim in setup-04-lazyvim.sh and update-all.sh,
-- read before the configuration:
--
--   nvim --headless --cmd "luafile headless.lua"

-- When a plugin cannot be loaded, the starter waits for a key before it goes
-- on, which without a window never comes. getchar is what it waits with.
vim.fn.getchar = function()
  return 0
end

-- lazy.nvim installs missing plugins at every start, in several rounds. One
-- that cannot be cloned would be tried about seven times each time. The
-- scripts install what is missing on purpose instead.
vim.opt.rtp:prepend(vim.fn.stdpath("data") .. "/lazy/lazy.nvim")
require("lazy.core.config").defaults.install.missing = false

-- What lazy-install.lua and lazy-update.lua share.
_G.dev_workstation = {}

-- Has lazy.nvim record that a command has failed. By default it passes the
-- output of the commands straight on when headless and records nothing.
-- Without that it does, and still prints the errors, but only for a command
-- that has printed something. Called once the configuration is loaded.
function _G.dev_workstation.record_failures()
  require("lazy.core.config").options.headless.process = false
  local task = require("lazy.manage.task")
  local spawn = task.spawn
  function task:spawn(...)
    local ok = spawn(self, ...)
    -- Only for build steps: others may run a command to see whether it fails.
    if not ok and self.name == "build" and not self:has_errors() then
      self:error("The build step has failed without a message.")
    end
    return ok
  end
end

-- Whether the build step of a plugin has failed in the last pass. Those of two
-- cannot succeed here: mason.nvim is ended before it has its list of packages,
-- which mason-sync.lua gets afterwards, and copilot.lua needs somebody who
-- signs in.
local needs_no_build = { ["mason.nvim"] = true, ["copilot.lua"] = true }
function _G.dev_workstation.build_failed(plugin)
  for _, task in ipairs(plugin._.tasks or {}) do
    if task.name == "build" and task:has_errors() and not needs_no_build[plugin.name] then
      return true
    end
  end
  return false
end

-- A build step can leave a job running that lazy.nvim does not wait for:
-- markdown-preview.nvim downloads its program that way, and half of it would
-- be left if Neovim ended now. Processes that are no jobs are not waited for,
-- because the server of Copilot is one and does not end. Returns false when
-- one is still running after 15 minutes.
function _G.dev_workstation.wait_for_jobs()
  return (vim.wait(900000, function()
    for _, channel in ipairs(vim.api.nvim_list_chans()) do
      if channel.stream == "job" then
        return false
      end
    end
    return true
  end, 200))
end

-- LazyVim compiles the parsers of nvim-treesitter in the background: the
-- missing ones when it loads the plugin, and the old ones after an update.
-- These are no jobs either, so Neovim would end in the middle of it. This
-- keeps LazyVim from starting that, and install_parsers does it instead.
-- Called once the configuration is loaded, before anything is installed.
function _G.dev_workstation.hold_parsers()
  -- Not there yet when LazyVim itself is still to be installed.
  if _G.LazyVim then
    LazyVim.treesitter.build = function() end
  end
end

-- Installs every parser that the configuration asks for, or that is there
-- already, unless it is complete and the one that the plugin is made for. With
-- queries newer than the parser, a file opens with an error and without
-- colours. Returns the names of those that are still not right after two
-- tries.
function _G.dev_workstation.install_parsers()
  local plugin = require("lazy.core.config").plugins["nvim-treesitter"]
  if not plugin or not plugin._.installed then
    return {}
  end
  local treesitter = require("nvim-treesitter")
  local config = require("nvim-treesitter.config")
  -- The one from before an update could still be loaded.
  package.loaded["nvim-treesitter.parsers"] = nil
  local parsers = require("nvim-treesitter.parsers")

  -- By the files, in the order they are written: the parser, its revision, the
  -- queries. What the installation returns does not tell, because it can be a
  -- success after a download that failed.
  local function complete(name)
    local info = parsers[name].install_info
    if info then
      local parser = vim.uv.fs_stat(config.get_install_dir("parser") .. "/" .. name .. ".so")
      local file = config.get_install_dir("parser-info") .. "/" .. name .. ".revision"
      local revision = vim.uv.fs_stat(file) and vim.fn.readfile(file)[1]
      if not parser or parser.size == 0 or not revision or info.revision and info.revision ~= revision then
        return false
      end
    end
    local queries = vim.uv.fs_realpath(config.get_install_dir("queries") .. "/" .. name)
    if info and info.queries then
      -- A copy from the source code of the parser.
      return queries ~= nil
    end
    -- A link into the plugin, which has none for some.
    local source = vim.uv.fs_realpath(plugin.dir .. "/runtime/queries/" .. name)
    return source == nil or queries == source
  end

  local names = vim.list_extend({}, LazyVim.opts("nvim-treesitter").ensure_installed or {})
  vim.list_extend(names, config.get_installed())
  -- With those that others need, and without those the plugin does not know.
  names = config.norm_languages(names, { unsupported = true })
  local function wrong()
    return vim.tbl_filter(function(name)
      return not complete(name)
    end, names)
  end
  for _ = 1, 2 do
    local languages = wrong()
    if #languages > 0 then
      -- Four at once, like the plugins, for a slow link and a small machine.
      pcall(function()
        treesitter.install(languages, { force = true, max_jobs = 4 }):wait()
      end)
    end
  end
  local left = wrong()
  table.sort(left)
  return left
end

-- The download of markdown-preview.nvim, see wait_for_jobs, can also fail
-- without a word. So the program is started, and downloaded once more when it
-- is missing or was cut off. Returns whether it works, or is not needed
-- because the plugin is not there.
function _G.dev_workstation.check_markdown_preview()
  local name = "markdown-preview.nvim"
  local plugin = require("lazy.core.config").plugins[name]
  if not plugin or not plugin._.installed then
    return true
  end
  local function works()
    -- In its place, because it looks for the folder of the plugin in its own
    -- path.
    for _, program in ipairs(vim.fn.glob(plugin.dir .. "/app/bin/markdown-preview-*", true, true)) do
      local started, process = pcall(vim.system, { program, "--version" }, { timeout = 30000 })
      -- One that was cut off can be ended by a signal, and the code is 0 then.
      local result = started and process:wait()
      if result and result.code == 0 and result.signal == 0 then
        return true
      end
    end
    return false
  end
  if works() then
    return true
  end
  require("lazy").build({ plugins = { name }, wait = true, show = false })
  return _G.dev_workstation.wait_for_jobs() and works()
end
