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

-- That download can also fail without a word. So the program is started, and
-- downloaded once more when it is missing or was cut off. Returns whether it
-- works, or is not needed because the plugin is not there.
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
