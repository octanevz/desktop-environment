-- Checks that all LazyVim plugins are installed. ":Lazy sync" and ":Lazy
-- install" end a headless Neovim with 0 even when one could not be cloned.
-- Run by setup-04-lazyvim.sh:
--
--   nvim --headless "+luafile lazy-missing.lua"
--
-- Ends Neovim itself, with 1 when a plugin is missing. Each is printed to
-- stderr as "missing: <name>", to tell it from Neovim's own messages.
local ok, missing = pcall(function()
  local names = {}
  for name, plugin in pairs(require("lazy.core.config").plugins) do
    if not plugin._.installed then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  return names
end)
if not ok then
  missing = { "all (" .. tostring(missing) .. ")" }
end
for _, name in ipairs(missing) do
  io.stderr:write("\nmissing: " .. name .. "\n")
end
vim.cmd(#missing == 0 and "qall!" or "cquit 1")
