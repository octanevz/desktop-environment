-- Updates the LazyVim plugins, and installs those that are missing. Then it
-- brings the treesitter parsers to the versions nvim-treesitter is made for.
-- ":Lazy update" does the first, but run headlessly Neovim then ends with 0
-- even when a plugin could not be updated. Run by update-all.sh, with
-- headless.lua:
--
--   nvim --headless "+luafile lazy-update.lua"
--
-- FAILED_BUILDS  the file with the plugins whose build step has failed. lazy
--                only builds a plugin that has changed, so the next run would
--                find such a one up to date. It is built again here, and only
--                taken off the list when that has worked
--
-- Ends Neovim itself, with 1 when a plugin failed or is not installed.
local ok, err = pcall(function()
  local config = require("lazy.core.config")
  local lazy = require("lazy")
  _G.dev_workstation.record_failures()
  _G.dev_workstation.hold_parsers()

  local missing, failed = {}, {}
  local unbuilt = {}
  if vim.uv.fs_stat(vim.env.FAILED_BUILDS) then
    for _, name in ipairs(vim.fn.readfile(vim.env.FAILED_BUILDS)) do
      -- One that is not configured any more is forgotten.
      unbuilt[name] = config.plugins[name] ~= nil or nil
    end
  end
  local function save_unbuilt()
    local names = vim.tbl_keys(unbuilt)
    table.sort(names)
    if #names > 0 then
      vim.fn.writefile(names, vim.env.FAILED_BUILDS)
    else
      vim.fn.delete(vim.env.FAILED_BUILDS)
    end
  end
  -- Called after each pass, because the next one forgets the tasks.
  local function note_builds(names)
    for _, name in ipairs(names) do
      if _G.dev_workstation.build_failed(config.plugins[name]) then
        failed[name] = true
        unbuilt[name] = true
      end
    end
    save_unbuilt()
  end

  for name, plugin in pairs(config.plugins) do
    if not plugin._.installed then
      missing[#missing + 1] = name
    end
  end
  if #missing > 0 then
    -- As in lazy-install.lua.
    require("lazy.core.cache").reset()
    lazy.install({ plugins = missing, wait = true, show = false })
    note_builds(missing)
  end
  local has_errors = require("lazy.core.plugin").has_errors
  lazy.update({ wait = true, show = false })
  for name, plugin in pairs(config.plugins) do
    if has_errors(plugin) or not plugin._.installed then
      failed[name] = true
    end
  end
  note_builds(vim.tbl_keys(config.plugins))

  local again = {}
  for name in pairs(unbuilt) do
    if not failed[name] then
      again[#again + 1] = name
    end
  end
  if #again > 0 then
    lazy.build({ plugins = again, wait = true, show = false })
    for _, name in ipairs(again) do
      if not has_errors(config.plugins[name]) then
        unbuilt[name] = nil
      else
        failed[name] = true
      end
    end
    save_unbuilt()
  end

  local ended = _G.dev_workstation.wait_for_jobs()
  if ended and not _G.dev_workstation.check_markdown_preview() then
    failed["markdown-preview.nvim (the download of its program)"] = true
  end
  local parsers = _G.dev_workstation.install_parsers()
  if #parsers > 0 then
    failed["nvim-treesitter (the parsers " .. table.concat(parsers, " ") .. ")"] = true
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
