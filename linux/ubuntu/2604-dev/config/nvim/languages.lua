-- What the LazyVim extras enabled by setup-04-lazyvim.sh leave open for the
-- languages used here. Installed as lua/plugins/languages.lua.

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

        -- Only in Angular projects, not in every TypeScript or HTML file.
        angularls = { workspace_required = true },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(tool)
        return tool ~= "fantomas" -- the F# formatter
      end, opts.ensure_installed or {})
      -- The Python debugger, otherwise only downloaded when first needed.
      table.insert(opts.ensure_installed, "debugpy")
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
