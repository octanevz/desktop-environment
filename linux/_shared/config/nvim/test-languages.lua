-- Opens the example files of test-languages.sh and compares what Neovim offers
-- for each with the list below. Run by that script, in the folder with a copy
-- of the examples, with headless.lua:
--
--   nvim --headless "+luafile test-languages.lua"
--
-- Ends Neovim itself, with 1 when something is missing.

-- file       the example
-- servers    the language servers that have to attach
-- parser     the treesitter parser that has to colour the file
-- formatters the programs that format the file, or else the language server
--
-- Rust and Solidity need a toolchain for the rest, which is not on the machine.
local LANGUAGES = {
  { file = "python/main.py", servers = { "pyright", "ruff" }, parser = "python", formatters = { "ruff" } },
  { file = "csharp/Program.cs", servers = { "csharp_ls" }, parser = "c_sharp", formatters = { "csharpier" } },
  { file = "typescript/main.ts", servers = { "vtsls", "eslint" }, parser = "typescript", formatters = { "prettier" } },
  { file = "react/App.tsx", servers = { "vtsls", "tailwindcss" }, parser = "tsx", formatters = { "prettier" } },
  { file = "react/app.css", servers = { "cssls", "tailwindcss" }, parser = "css", formatters = { "prettier" } },
  { file = "angular/app.component.ts", servers = { "angularls", "vtsls" }, parser = "typescript", formatters = { "prettier" } },
  { file = "angular/app.component.html", servers = { "angularls" }, parser = "angular", formatters = { "prettier" } },
  { file = "html/index.html", servers = { "html" }, parser = "html", formatters = { "prettier" } },
  { file = "css/style.css", servers = { "cssls" }, parser = "css", formatters = { "prettier" } },
  { file = "css/style.scss", servers = { "cssls" }, parser = "scss", formatters = { "prettier" } },
  { file = "sql/query.sql", servers = {}, parser = "sql", formatters = { "sqlfluff" } },
  { file = "rust/src/main.rs", servers = {}, parser = "rust", formatters = {} },
  { file = "rust/Cargo.toml", servers = { "taplo" }, parser = "toml", formatters = { "taplo" } },
  { file = "solidity/Counter.sol", servers = { "solidity_ls" }, parser = "solidity", formatters = {} },
  { file = "docker/Dockerfile", servers = { "dockerls" }, parser = "dockerfile", formatters = { "dockerls" } },
  { file = "docker/compose.yaml", servers = { "docker_compose_language_service", "yamlls" }, parser = "yaml", formatters = { "prettier" } },
  { file = "data/example.json", servers = { "jsonls" }, parser = "json", formatters = { "prettier" } },
  { file = "data/example.yaml", servers = { "yamlls" }, parser = "yaml", formatters = { "prettier" } },
  { file = "data/example.md", servers = { "marksman" }, parser = "markdown", formatters = { "prettier" } },
  { file = "shell/hello.sh", servers = { "bashls" }, parser = "bash", formatters = { "shfmt" } },
  { file = "shell/init.lua", servers = { "lua_ls" }, parser = "lua", formatters = { "stylua" } },
}

-- Nothing may be installed or repaired here, or a missing tool would go
-- unnoticed. LazyVim does both when it loads these two plugins, which happens
-- with the first file. Copilot is not tested and would ask for a login.
local function install_nothing()
  local plugins = require("lazy.core.config").plugins
  local function replace_config(name, config)
    -- The extra that brings the plugin may have been removed.
    if plugins[name] then
      plugins[name].config = config
    end
  end
  replace_config("mason.nvim", function(_, opts)
    require("mason").setup(opts)
  end)
  replace_config("copilot.lua", function() end)
  require("lazyvim.util.treesitter").build = function() end
end

-- The servers that have answered, without those that have ended since.
local function servers(buf)
  local names = {}
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if client.initialized and not client:is_stopped() then
      names[#names + 1] = client.name
    end
  end
  return names
end

local function parser(buf)
  local highlighter = vim.treesitter.highlighter.active[buf]
  return highlighter and highlighter.tree:lang()
end

-- What LazyVim would format the file with: the programs conform.nvim has for
-- it, without those that are not there, or else a language server. Not asked of
-- LazyVim, which only registers conform.nvim once a window is shown.
local function formatters(buf)
  local names = vim.tbl_map(function(formatter)
    return formatter.name
  end, require("conform").list_formatters(buf))
  if #names == 0 then
    -- Goes by the current buffer.
    vim.api.nvim_buf_call(buf, function()
      names = LazyVim.lsp.formatter().sources(buf)
    end)
  end
  return names
end

-- The entries of wanted that are not in found.
local function missing(wanted, found)
  return vim.tbl_filter(function(name)
    return not vim.tbl_contains(found, name)
  end, wanted)
end

local function out(text)
  io.stdout:write(text .. "\n")
end

local function test()
  install_nothing()
  for _, language in ipairs(LANGUAGES) do
    vim.cmd.edit(vim.fn.fnameescape(language.file))
    language.buf = vim.api.nvim_get_current_buf()
  end

  -- All of them start at the same time, so this is one wait for all. It takes a
  -- few seconds unless something is missing.
  vim.wait(30000, function()
    return vim.iter(LANGUAGES):all(function(language)
      return #missing(language.servers, servers(language.buf)) == 0
        and #missing(language.formatters, formatters(language.buf)) == 0
    end)
  end, 200)

  local failures = 0
  for _, language in ipairs(LANGUAGES) do
    local problems = {}
    for _, name in ipairs(missing(language.servers, servers(language.buf))) do
      problems[#problems + 1] = "the language server " .. name
    end
    if parser(language.buf) ~= language.parser then
      problems[#problems + 1] = "the parser " .. language.parser
    end
    for _, name in ipairs(missing(language.formatters, formatters(language.buf))) do
      problems[#problems + 1] = "the formatter " .. name
    end
    if #problems == 0 then
      out(("  \27[32m✓\27[0m %s"):format(language.file))
    else
      out(("  \27[31m✗ %s: missing %s\27[0m"):format(language.file, table.concat(problems, ", ")))
      failures = failures + 1
    end
  end
  return failures == 0
end

local ok, result = xpcall(test, debug.traceback)
if not ok then
  out("  Error: " .. tostring(result))
end
-- The server of Solidity outlives Neovim here and keeps a core busy, also when
-- it is asked to stop. So all of them are ended by force.
for _, client in ipairs(vim.lsp.get_clients()) do
  client:stop(true)
end
vim.wait(5000, function()
  return #vim.lsp.get_clients() == 0
end, 100)
vim.cmd(ok and result and "qall!" or "cquit 1")
