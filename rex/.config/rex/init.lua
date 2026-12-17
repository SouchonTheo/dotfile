-- ~/.config/rex/init.lua
-- One thumb modifier per layer: Alt = Rift (never reaches Rex) · Cmd = Rex ·
-- Ctrl and the Space leader belong to whatever runs in the pane (zsh, Neovim).
-- No prefix: anything not listed here is a Rex default (cmd+k session picker,
-- cmd+t and cmd+1-9 tabs, cmd+d / shift+cmd+d splits, cmd+w close,
-- shift+cmd+enter zoom, shift+cmd+c copy mode, shift+cmd+p palette).
-- `rex keymap` prints the whole table.
-- After editing: `rex config check && rex config reload`.

local TERM = "com.superlogical.terminal"
local SHELL = TERM .. ".shell"
local HOME = os.getenv("HOME")
local BREW = "/opt/homebrew/bin/" -- the server runs with a bare PATH

-- ─── Cmd+H / Cmd+L: left and right across Rex panes and Neovim splits ─────
-- In a pane running Neovim the move goes to Neovim as F13 / F16 (mapped in
-- keymaps.lua): Neovim moves between its splits and calls `rex focus` at its
-- own edge. Anywhere else Rex moves between panes, without wrapping.
-- Only the horizontal axis gets keys: panes sit side by side, and cmd+k stays
-- Rex's session picker. Up and down: ctrl+j / ctrl+k inside Neovim; in Rex,
-- alt+cmd+arrows, cmd+[ and cmd+] (all defaults) or the mouse.
local nvim_keys = {
  left = "\27[25~", -- F13
  right = "\27[29~", -- F16
}

local function foreground(block_id)
  local reply = block_id and rex.block.call(TERM, "process", { block_id = block_id })
  return reply and reply.foreground
end

local function runs_nvim(block_id)
  local fg = foreground(block_id)
  if not fg then
    return false
  end
  -- `name` is not always the executable's name, so check argv0 too
  return fg.name == "nvim" or (fg.argv0 or ""):match("[^/]*$") == "nvim"
end

rex.action({
  name = "navigate",
  title = "Focus Pane or Neovim Split",
  category = "Pane",
  args = { direction = "string" },
  run = function(ctx, args)
    local key = nvim_keys[args.direction]
    if key == nil then
      error("direction must be left or right", 0)
    end
    if runs_nvim(ctx.block_id) then
      rex.block.call(TERM, "write", { block_id = ctx.block_id, data = key })
    else
      rex.session.focus_direction({ direction = args.direction, wrap = false })
    end
  end,
})
rex.bind("cmd+h", "navigate", { direction = "left" })
rex.bind("cmd+l", "navigate", { direction = "right" })

-- ─── Projects: one project = one session ──────────────────────────────────
-- cmd+k (default) switches between running sessions; cmd+o opens a project.
rex.bind("cmd+o", "project") -- running sessions + zoxide directories

rex.action({
  name = "project",
  title = "Open Project…",
  category = "Session",
  keywords = "sessionizer zoxide",
  run = function()
    local items, taken = {}, {}
    local list = rex.call("session.list", {})
    for _, session in ipairs((list and list.sessions) or {}) do
      local label = session.label or session.session_id
      taken[label:lower()] = true
      table.insert(items, { id = "s:" .. session.session_id, title = label, detail = "session" })
    end
    local zoxide = rex.exec({ BREW .. "zoxide", "query", "-l" })
    if zoxide and zoxide.ok then
      for dir in zoxide.stdout:gmatch("[^\n]+") do
        local name = dir:match("([^/]+)/*$") or dir
        if not taken[name:lower()] and #items < 1000 then -- rex.ui.pick takes 2,000 items at most
          table.insert(items, { id = "d:" .. dir, title = name, subtitle = dir })
        end
      end
    end
    local choice = rex.ui.pick({ title = "Project", placeholder = "session or directory", items = items })
    if choice == nil then
      return
    end
    local kind, value = choice:sub(1, 1), choice:sub(3)
    local session_id = value
    if kind == "d" then
      local created, err = rex.call("session.create", {
        label = value:match("([^/]+)/*$") or value,
        initial_windows = { { layout = rex.layout.block({ flavor = SHELL, options = { cwd = value } }) } },
      })
      if created == nil then
        error(err, 0)
      end
      session_id = created.session_id
    end
    rex.client.queue("session.select", { session_id = session_id })
  end,
})

-- ─── Lazygit in a floating pane ───────────────────────────────────────────
rex.bind("cmd+g", "lazygit") -- takes over Find Next; use cmd+u if you rely on it

rex.action({
  name = "lazygit",
  title = "Lazygit (floating)",
  category = "Pane",
  run = function(ctx)
    local fg = foreground(ctx.block_id)
    local layer, err = rex.session.new_layer({
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block({
        flavor = SHELL,
        -- through an interactive zsh so PATH, EDITOR and LG_CONFIG_FILE come from .zshrc
        options = { command = { "/bin/zsh", "-ic", "lazygit" }, cwd = (fg and fg.cwd) or HOME },
      }),
    })
    if layer == nil then
      error(err, 0)
    end
  end,
})

-- ─── Palette-only actions (shift+cmd+p, then type the name) ───────────────
rex.action({
  name = "cheatsheet",
  title = "Show Keybindings (Rift + Rex)",
  category = "View",
  run = function()
    local script = [[
{
  echo "== RIFT (Alt) =="
  grep -E '^"' "$HOME/.config/rift/config.toml"
  echo
  echo "== REX (Cmd) =="
  rex keymap
} 2>&1 | less -R
]]
    local layer, err = rex.session.new_layer({
      bounds = { 0.15, 0.08, 0.7, 0.84 },
      focus = true,
      layout = rex.layout.block({ flavor = SHELL, options = { command = { "/bin/sh", "-c", script } } }),
    })
    if layer == nil then
      error(err, 0)
    end
  end,
})

-- Font size per screen (the setting itself lives in Settings > Terminal)
local function font_size(points)
  return function()
    rex.client.queue("client.setting.terminal.typography.size", { value = points })
  end
end
rex.action({ name = "font_desk", title = "Font Size: External Displays (16)", category = "View", run = font_size(16) })
rex.action({ name = "font_laptop", title = "Font Size: Laptop (14)", category = "View", run = font_size(14) })

-- ─── Resume ───────────────────────────────────────────────────────────────
-- Bring Neovim back with its session after a Rex server restart or upgrade.
-- Neovim reports `nvim -S <session>` (autocmds.lua); trusted only for session
-- files written by mini.sessions, because -S runs the file as a script.
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under("~/.local/share/nvim/session") },
})
