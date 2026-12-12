local wezterm = require("wezterm")
local act = wezterm.action

local config = wezterm.config_builder()

config.window_background_opacity = 1.0

config.initial_rows = 35
config.initial_cols = 150

if wezterm.target_triple == "x86_64-pc-windows-msvc" then
  config.default_prog = { "pwsh.exe", "-NoLogo" }
end

config.window_decorations = "RESIZE"
config.enable_tab_bar = false

config.color_scheme = "Tokyo Night Storm"

config.colors = {
  indexed = { [241] = "#65bcff" },
}

config.window_frame = {
  border_left_width = 0,
  border_right_width = 0,
  border_top_height = 0,
  border_bottom_height = 0,
}

config.window_padding = {
  left = "5pt",
  right = 0,
  top = "8pt",
  bottom = 0,
}

config.leader = { key = "Space", mods = "SHIFT", timeout_milliseconds = 1500 }

config.keys = {
  { key = "Space", mods = "SHIFT", action = act.DisableDefaultAssignment },
  { key = "q", mods = "LEADER", action = act.QuitApplication },
  { key = "m", mods = "LEADER", action = act.Hide },
  { key = "f", mods = "LEADER", action = act.ToggleFullScreen },
  { key = "h", mods = "LEADER|SHIFT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
  { key = "v", mods = "LEADER|SHIFT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
  { key = "h", mods = "LEADER", action = act.ActivatePaneDirection("Left") },
  { key = "l", mods = "LEADER", action = act.ActivatePaneDirection("Right") },
  { key = "k", mods = "LEADER", action = act.ActivatePaneDirection("Up") },
  { key = "j", mods = "LEADER", action = act.ActivatePaneDirection("Down") },
  { key = "LeftArrow", mods = "LEADER", action = act.AdjustPaneSize({ "Left", 5 }) },
  { key = "RightArrow", mods = "LEADER", action = act.AdjustPaneSize({ "Right", 5 }) },
  { key = "UpArrow", mods = "LEADER", action = act.AdjustPaneSize({ "Up", 5 }) },
  { key = "DownArrow", mods = "LEADER", action = act.AdjustPaneSize({ "Down", 5 }) },
  { key = "p", mods = "LEADER", action = act.ActivateCommandPalette },
  { key = "d", mods = "LEADER", action = act.ShowLauncherArgs({ flags = "DOMAINS|FUZZY" }) },
  {
    key = "i",
    mods = "LEADER",
    action = wezterm.action_callback(function(window, pane)
      local vars = pane:get_user_vars()
      local parts = {}
      for k, v in pairs(vars) do
        table.insert(parts, k .. "=" .. v)
      end
      local summary = #parts > 0 and table.concat(parts, "  ") or "(no user vars)"
      window:toast_notification("user vars on pane", summary, nil, 5000)
      wezterm.log_info(summary)
    end),
  },
}

config.mouse_bindings = {
  {
    event = { Down = { streak = 1, button = "Left" } },
    mods = "CTRL",
    action = act.StartWindowDrag,
  },
  {
    event = { Down = { streak = 1, button = "Left" } },
    mods = "CTRL|SHIFT",
    action = act.StartWindowDrag,
  },
}

config.bold_brightens_ansi_colors = true
config.font_rules = {
  {
    intensity = "Bold",
    italic = true,
    font = wezterm.font({ family = "Maple Mono NF", weight = "Bold", style = "Italic" }),
  },
  {
    italic = true,
    intensity = "Half",
    font = wezterm.font({ family = "Maple Mono NF", weight = "DemiBold", style = "Italic" }),
  },
  {
    italic = true,
    intensity = "Normal",
    font = wezterm.font({ family = "Maple Mono NF", style = "Italic" }),
  },
}

return config
