-- Installs the language servers, linters, formatters and debuggers the
-- LazyVim configuration asks for, and updates those already there. LazyVim
-- does the first on its own, but only in an interactive session; nothing does
-- the second. Run by setup-04-lazyvim.sh and update-all.sh:
--
--   nvim --headless "+luafile mason-sync.lua"
--
-- Prints the old and the new version of each tool it has replaced, so that the
-- log of update-all.sh has the one to go back to.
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

  -- Not registry.refresh, which downloads nothing for 24 hours after the last
  -- time and still reports success.
  local updated
  registry.update(function(success)
    updated = success
  end)
  vim.wait(120000, function()
    return updated ~= nil
  end, 100)
  assert(updated, "could not download the list of Mason packages")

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

  -- nil when it is not installed, or when its version cannot be read. Mason
  -- raises an error for a damaged receipt.
  local function installed_version(pkg)
    local ok, version = pcall(pkg.get_installed_version, pkg)
    return ok and pkg:is_installed() and version or nil
  end
  -- The links of a package, by its receipt: the names in the folder "bin" of
  -- Mason. Without one, the program does not start, although the package is
  -- there.
  local bin = vim.fn.stdpath("data") .. "/mason/bin/"
  local function links(pkg)
    local names = {}
    pcall(function()
      pkg:get_receipt():if_present(function(receipt)
        names = vim.tbl_keys(receipt:get_links().bin or {})
      end)
    end)
    return names
  end
  local function complete(pkg)
    for _, name in ipairs(links(pkg)) do
      -- Follows the link, so one that leads nowhere counts as missing.
      if not vim.uv.fs_stat(bin .. name) then
        return false
      end
    end
    return true
  end
  local function current(pkg)
    return installed_version(pkg) == pkg:get_latest_version() and complete(pkg)
  end

  -- For check-setup.sh, which does not start Neovim.
  local names = vim.tbl_keys(wanted)
  table.sort(names)
  vim.fn.mkdir(vim.fn.stdpath("data") .. "/mason", "p")
  vim.fn.writefile(names, vim.fn.stdpath("data") .. "/mason/wanted-tools")

  -- One that Mason does not know, after it was renamed for example, must not
  -- keep the others from being installed.
  local pending, old, failed = {}, {}, {}
  for _, name in ipairs(names) do
    local ok, err = pcall(function()
      local pkg = registry.get_package(name)
      if not current(pkg) then
        out(("  %s..."):format(name))
        -- One that is being installed already was missing when Neovim started:
        -- LazyVim begins with those by itself.
        if not pkg:is_installing() then
          local version = installed_version(pkg)
          old[name] = version or pkg:is_installed() and "unknown version" or nil
          -- Mason goes by the receipt to remove the links of the old version.
          -- Without a readable one, they would be in the way.
          pkg:install({ force = version == nil or not complete(pkg) })
        end
        pending[name] = pkg
      end
    end)
    if not ok then
      out(("  %s: %s"):format(name, tostring(err):gsub("^.-:%d+: ", "")))
      failed[#failed + 1] = name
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

  for _, name in ipairs(names) do
    local pkg = pending[name]
    if pkg and current(pkg) then
      local new = pkg:get_latest_version()
      local change = new .. " (first installation)"
      if old[name] == new then
        change = new .. " (repaired)"
      elseif old[name] then
        change = old[name] .. " -> " .. new
      end
      out(("  %s %s"):format(name, change))
    elseif pkg then
      failed[#failed + 1] = name
    end
  end
  -- Also for check-setup.sh.
  local wanted_links = {}
  for _, name in ipairs(names) do
    local ok, pkg = pcall(registry.get_package, name)
    if ok and pkg:is_installed() then
      vim.list_extend(wanted_links, links(pkg))
    end
  end
  table.sort(wanted_links)
  vim.fn.writefile(wanted_links, vim.fn.stdpath("data") .. "/mason/wanted-links")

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
