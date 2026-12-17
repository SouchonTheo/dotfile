-- nvim 0.12 minimal config, plugins managed by vim.pack.
--
-- Load order is constrained:
--   options       leader must be set before any plugin loads
--   plugins       vim.pack.add, puts plugins on rtp
--   setup.coding  before lsp (blink capabilities, treesitter)
--   setup.ide     before lsp (codesettings registers a before_init hook)

require("options")
require("plugins")

require("setup.mini")
require("setup.coding")
require("setup.editor")
require("setup.ide")

require("lsp")
require("autocmds")
require("keymaps")

-- Modus Operandi Tinted (light) by day, Modus Vivendi Tinted (dark) at night.
-- Do NOT set vim.o.background anywhere: nvim reads it from the terminal at
-- startup (OSC 11) and again whenever the terminal switches theme (mode 2031),
-- and the "modus" colorscheme reloads by itself in the matching variant.
local ok_modus, modus = pcall(require, "modus-themes")
if ok_modus then
  modus.setup({
    style = "auto", -- modus_operandi when 'background' is light, modus_vivendi when dark
    variants = { modus_operandi = "tinted", modus_vivendi = "tinted" },
    styles = { comments = { italic = false }, keywords = { italic = false } },
    on_colors = function(colors)
      -- the tinted variants paint comments red; keep red for errors only
      colors.comment = colors.fg_dim
    end,
    on_highlights = function(hl, c)
      -- YAML / JSON / TOML: keys and string values were two close blues, so a
      -- whole file read as one blue block. Keys in the text colour, bold: the
      -- structure stands out and only the values keep a colour.
      for _, lang in ipairs({ "yaml", "json", "toml" }) do
        hl["@property." .. lang] = { fg = c.fg_main, bold = true }
      end
    end,
  })
  pcall(vim.cmd.colorscheme, "modus")
else
  pcall(vim.cmd.colorscheme, "catppuccin-mocha")
end
