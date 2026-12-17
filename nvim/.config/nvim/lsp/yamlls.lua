-- YAML: pnpm add -g yaml-language-server (brew install yaml-language-server works too).
-- Schemas: SchemaStore matches by file name (.github/workflows/*.yml, docker-compose.yml,
-- .gitlab-ci.yml, Chart.yaml, ...), giving completion, hover docs and validation.
-- For any other file: a `# yaml-language-server: $schema=<url>` modeline on line 1.
-- Formatting: prettier through conform (setup/coding.lua); the server's own
-- formatter is only the fallback when prettier isn't installed (lsp_format = "fallback").
local ok, schemastore = pcall(require, "schemastore")

return {
  cmd = { "yaml-language-server", "--stdio" },
  filetypes = { "yaml", "yaml.docker-compose", "yaml.gitlab" },
  root_markers = { ".git" },
  settings = {
    -- the server asks for this section even when empty, without it: "No settings for redhat"
    redhat = { telemetry = { enabled = false } },
    yaml = {
      schemaStore = { enable = false, url = "" }, -- SchemaStore.nvim provides the list instead
      schemas = ok and schemastore.yaml.schemas() or {},
      validate = true,
      completion = true,
      hover = true,
      keyOrdering = false, -- don't flag keys that aren't sorted alphabetically
      format = { enable = true },
    },
  },
}
