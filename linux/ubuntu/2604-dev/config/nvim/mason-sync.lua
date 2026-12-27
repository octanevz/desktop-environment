-- Installs the language servers, linters, formatters and debuggers the
-- LazyVim configuration asks for, and updates those already there. LazyVim
-- does the first on its own, but only in an interactive session; nothing does
-- the second. Run by setup-04-lazyvim.sh and update-all.sh:
--
--   nvim --headless "+luafile mason-sync.lua"
--
-- Ends Neovim itself, with 1 when something is missing or out of date
-- afterwards.
local function out(text)
  io.stdout:write(text .. "\n")
end

local function sync()
  -- The options have to be read before mason.nvim loads and starts on them.
  local wanted = {}
  for _, tool in ipairs(LazyVim.opts("mason.nvim").ensure_installed or {}) do
    wanted[tool] = true
  end
  require("lazy").load({ plugins = { "mason.nvim", "mason-lspconfig.nvim" } })
  local registry = require("mason-registry")

  local refreshed
  registry.refresh(function(success)
    refreshed = success
  end)
  vim.wait(120000, function()
    return refreshed ~= nil
  end, 100)
  assert(refreshed, "could not download the list of Mason packages")

  -- The servers, by the rule LazyVim itself uses to pick them.
  local packages = require("mason-lspconfig.mappings").get_mason_map().lspconfig_to_package
  for server, opts in pairs(LazyVim.opts("nvim-lspconfig").servers) do
    opts = opts == true and {} or opts or { enabled = false }
    if packages[server] and opts.enabled ~= false and opts.mason ~= false then
      wanted[packages[server]] = true
    end
  end
  for _, name in ipairs(registry.get_installed_package_names()) do
    wanted[name] = true
  end

  local function current(pkg)
    return pkg:is_installed() and pkg:get_installed_version() == pkg:get_latest_version()
  end

  local pending = {}
  for name in pairs(wanted) do
    local pkg = registry.get_package(name)
    if not current(pkg) then
      out(("  %s %s"):format(name, pkg:get_latest_version()))
      pending[name] = pkg
      if not pkg:is_installing() then
        pkg:install()
      end
    end
  end
  vim.wait(20 * 60 * 1000, function()
    for _, pkg in pairs(pending) do
      if pkg:is_installing() then
        return false
      end
    end
    return true
  end, 500)

  local failed = {}
  for name, pkg in pairs(pending) do
    if not current(pkg) then
      failed[#failed + 1] = name
    end
  end
  table.sort(failed)
  assert(#failed == 0, "could not install " .. table.concat(failed, ", "))
  out(("  %d tools are installed and up to date."):format(vim.tbl_count(wanted)))
end

local ok, err = xpcall(sync, function(e)
  return tostring(e):gsub("^.-:%d+: ", "")
end)
if not ok then
  out("  Error: " .. err)
end
vim.cmd(ok and "qall!" or "cquit 1")
