-- ~/.config/rex/init.lua
-- Layers: Alt = Rift (never reaches Rex) · Cmd = Rex defaults (macOS habits) ·
-- ctrl+b> = multiplexer, same keys as tmux on the Linux box · Ctrl+hjkl = move
-- across Rex panes and Neovim splits · Space = Neovim leader.
-- Settings > Terminal > Keyboard > "Show key sequence hints": lists what can follow ctrl+b.
-- After editing: `rex config check && rex config reload`, then `rex keymap`.

local TERM = "com.superlogical.terminal"
local SHELL = TERM .. ".shell"
local HOME = os.getenv("HOME")
local BREW = "/opt/homebrew/bin/" -- the server runs with a bare PATH
local prefix = "ctrl+b>"

-- ─── Prefix passthrough ───────────────────────────────────────────────────
rex.bind(prefix .. "ctrl+b", "pane.send_key", { key = "ctrl+b" })
rex.bind(prefix .. "ctrl+l", "pane.send_key", { key = "ctrl+l" }) -- clear the shell

-- ─── Panes (tmux: | v - z x) ──────────────────────────────────────────────
rex.bind(prefix .. "shift+\\", "pane.split", { direction = "right" })
rex.bind(prefix .. "v", "pane.split", { direction = "right" })
rex.bind(prefix .. "-", "pane.split", { direction = "down" })
rex.bind(prefix .. "z", "pane.zoom")
rex.bind(prefix .. "x", "pane.close")
rex.bind(prefix .. "=", "pane.balance")
rex.bind(prefix .. "[", "pane.copy_mode.enter")

local directions = { h = "left", j = "down", k = "up", l = "right" }
for key, direction in pairs(directions) do
  rex.bind(prefix .. key, "pane.focus", { direction = direction })
  rex.bind(prefix .. "shift+" .. key, "pane.resize", { direction = direction, amount = 5 })
end

-- Resize mode (stands in for tmux `bind -r`): ctrl+b ctrl+r enters, h/j/k/l
-- resize (Shift = bigger steps), Enter or Escape leaves. Exclusive: no key
-- leaks to the shell while it is on. The mouse (drag the divider) is faster.
rex.mode("resize", { exclusive = true })
rex.bind(prefix .. "ctrl+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
for key, direction in pairs(directions) do
  rex.bind("resize/" .. key, "pane.resize", { direction = direction, amount = 5 })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = direction, amount = 15 })
end

-- ─── Ctrl+hjkl: one grid for Rex panes and Neovim splits ──────────────────
-- A Rex binding runs before the program sees the key. Returning false lets the
-- key through, so Neovim (and anything Rex cannot see into) keeps Ctrl+hjkl.
-- Neovim hands over to Rex at its own edge (see `navigate` in keymaps.lua).
local keeps_ctrl_hjkl = {
  nvim = true, vim = true, fzf = true, lazygit = true,
  docker = true, devcontainer = true, devc = true, ssh = true, orb = true,
}
local function program_keeps_key(ctx)
  if ctx.block_id == nil then
    return false
  end
  local reply = rex.block.call(TERM, "process", { block_id = ctx.block_id })
  local fg = reply and reply.foreground
  if not fg then
    return false
  end
  -- `name` is not always the executable's name, so check argv0 too
  local names = { fg.name or "", (fg.argv0 or ""):match("[^/]*$") or "" }
  for _, name in ipairs(names) do
    if keeps_ctrl_hjkl[name] then
      return true
    end
  end
  return false
end
for key, direction in pairs(directions) do
  rex.bind("ctrl+" .. key, function(ctx)
    if program_keeps_key(ctx) then
      return false
    end
    rex.session.focus_direction({ direction = direction, wrap = false })
    return true
  end)
end

-- ─── Tabs (tmux windows: c n p 1-9 ,) ─────────────────────────────────────
rex.bind(prefix .. "c", "client.tab.new")
rex.bind(prefix .. "n", "client.tab.next")
rex.bind(prefix .. "p", "client.tab.previous")
rex.bind(prefix .. ",", "client.tab.rename")
rex.bind(prefix .. "tab", "client.navigate.back") -- where I was just before
for index = 1, 9 do
  rex.bind(prefix .. index, "client.tab.goto", { index = index })
end

-- ─── Sessions: one project = one session ──────────────────────────────────
rex.bind(prefix .. "w", "session.switch") -- same picker as cmd+k
rex.bind(prefix .. "shift+n", "session.new")
rex.bind(prefix .. "shift+4", "session.rename") -- $ as in tmux
rex.bind(prefix .. "o", "project") -- tmux prefix+o: sessions + zoxide dirs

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

-- ─── Floating panes (tmux popups: g = lazygit, t = scratch) ───────────────
local function pane_cwd(block_id)
  local reply = block_id and rex.block.call(TERM, "process", { block_id = block_id })
  local fg = reply and reply.foreground
  return (fg and fg.cwd) or HOME
end

rex.action({
  name = "lazygit",
  title = "Lazygit (floating)",
  category = "Pane",
  run = function(ctx)
    local layer, err = rex.session.new_layer({
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block({
        flavor = SHELL,
        -- through fish so PATH, EDITOR and LG_CONFIG_FILE are the usual ones
        options = { command = { BREW .. "fish", "-c", "lazygit" }, cwd = pane_cwd(ctx.block_id) },
      }),
    })
    if layer == nil then
      error(err, 0)
    end
  end,
})
rex.bind(prefix .. "g", "lazygit")
rex.bind(prefix .. "t", "pane.minimize_floating") -- hide / bring back the scratch pane
rex.bind(prefix .. "shift+t", "pane.new_floating") -- create it

-- ─── Help: surface the keys instead of memorising them ────────────────────
rex.bind(prefix .. "shift+;", "client.palette.toggle") -- : as in tmux
rex.bind(prefix .. "shift+/", "cheatsheet") -- ?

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
  echo "== REX =="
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

-- ─── Font size per screen (the setting itself lives in Settings > Terminal) ─
local function font_size(points)
  return function()
    rex.client.queue("client.setting.terminal.typography.size", { value = points })
  end
end
rex.action({ name = "font_desk", title = "Font Size: External Displays (16)", category = "View", run = font_size(16) })
rex.action({ name = "font_laptop", title = "Font Size: Laptop (14)", category = "View", run = font_size(14) })

-- ─── Misc ─────────────────────────────────────────────────────────────────
rex.bind(prefix .. "r", "client.config.reload")

-- Bring Neovim back with its session after a Rex server restart or upgrade.
-- Neovim reports `nvim -S <session>` (autocmds.lua); trusted only for session
-- files written by mini.sessions, because -S runs the file as a script.
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under("~/.local/share/nvim/session") },
})
