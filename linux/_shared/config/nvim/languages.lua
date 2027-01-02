-- What the LazyVim extras enabled by setup-04-lazyvim.sh leave open for the
-- languages used here, and which files Copilot leaves out. Installed as
-- lua/plugins/languages.lua.

-- Compose files get their own language server in addition to the YAML one,
-- which goes by this file type.
vim.filetype.add({
  filename = {
    ["compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["docker-compose.yml"] = "yaml.docker-compose",
  },
})

local has_rust = vim.fn.executable("rust-analyzer") == 1

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- C#: the lang.dotnet extra brings OmniSharp and the F# tools.
        -- csharp-ls is used instead: setup-01-devtools.sh installs it,
        -- update-all.sh keeps it current, and Claude Code uses the same one.
        -- The debugger, formatter and test runner of the extra stay.
        omnisharp = { enabled = false },
        fsautocomplete = { enabled = false },
        csharp_ls = { mason = false },

        -- HTML, which the extras only format.
        html = {},

        -- CSS and SCSS, which no extra covers outside of Tailwind. The rules
        -- of Tailwind, such as @apply, are unknown to this server and would
        -- all be marked as mistakes.
        cssls = {
          settings = {
            css = { lint = { unknownAtRules = "ignore" } },
            scss = { lint = { unknownAtRules = "ignore" } },
          },
        },
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      -- Only in Angular projects, not in every TypeScript or HTML file. The
      -- server comes with the lang.angular extra, and naming it without that
      -- would install it.
      if opts.servers.angularls then
        opts.servers.angularls.workspace_required = true
      end
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "css", "scss" } },
  },
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(tool)
        return tool ~= "fantomas" -- the F# formatter
          and (has_rust or tool ~= "codelldb") -- the Rust debugger
      end, opts.ensure_installed or {})
      -- The Python debugger, otherwise only downloaded when first needed.
      table.insert(opts.ensure_installed, "debugpy")
    end,
  },

  -- Rust is compiled in containers, so this machine has no toolchain. Without
  -- rust-analyzer only the parts that work alone are used: highlighting and
  -- the crate versions in Cargo.toml. Where it is installed, as in a
  -- development container with this configuration, the rest comes with it.
  {
    "mrcjkb/rustaceanvim",
    enabled = has_rust,
    opts = {
      server = {
        default_settings = {
          -- The extra turns on every feature of a crate at once. Those of a
          -- Solana program exclude each other: "no-entrypoint" removes its
          -- entry point, and a program that is never built would be checked.
          ["rust-analyzer"] = { cargo = { allFeatures = false } },
        },
      },
    },
  },
  {
    "nvim-neotest/neotest",
    optional = true,
    opts = function(_, opts)
      if not has_rust then
        opts.adapters["rustaceanvim.neotest"] = nil
      end
    end,
  },

  -- SQL: the lang.sql extra always formats as ANSI SQL. Told the name of the
  -- file instead of the dialect, sqlfluff looks for a .sqlfluff file in the
  -- directories above it and falls back to ~/.config/sqlfluff/.sqlfluff, which
  -- setup-04-lazyvim.sh writes.
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = function(_, opts)
      opts.formatters.sqlfluff = {
        args = { "format", "--stdin-filename", "$FILENAME", "-" },
      }
    end,
  },
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = {
      linters = {
        sqlfluff = {
          args = {
            "lint",
            "--format=json",
            "--stdin-filename",
            function()
              return vim.api.nvim_buf_get_name(0)
            end,
            "-",
          },
        },
      },
    },
  },

  -- Copilot sends the content of a file along as context, so it stays out of
  -- those that hold passwords and keys: .env, .env.local, .envrc, prod.env. By
  -- the name it is given and not by the current buffer, because it decides
  -- later, nor by the file type, which can be "sh" for .env.local.
  {
    "zbirenbaum/copilot.lua",
    optional = true,
    opts = {
      should_attach = function(buf, name)
        local file = vim.fs.basename(name)
        if vim.startswith(file, ".env") or vim.endswith(file, ".env") then
          return false
        end
        return require("copilot.config.should_attach").default(buf, name)
      end,
    },
  },

  -- CSV and TSV files as aligned columns with a sticky header.
  {
    "hat0uma/csvview.nvim",
    ft = { "csv", "tsv" },
    cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" },
    keys = {
      { "<leader>uv", "<cmd>CsvViewToggle<cr>", desc = "Toggle CSV Columns", ft = { "csv", "tsv" } },
    },
    opts = { view = { display_mode = "border" } },
  },
}
