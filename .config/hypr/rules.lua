-- Docs: https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- To check class name, open the app and run:
-- hyprctl clients

-- Opacity for all windows except fullscreen.
-- The user's value is in state/opacity.lua (written by opacity.sh);
-- 0.9 is only the fallback when that file doesn't exist yet.
local opacity_file = os.getenv("HOME") .. "/.config/quickshell/state/opacity.lua"
if not pcall(dofile, opacity_file) then
    hl.window_rule({
        match = { class = ".*" },
        opacity = "0.9 override",
    })
end

hl.window_rule({
    match = { class = ".*", fullscreen = true },
    opacity = "1.0 override",
})

hl.layer_rule({
    match = { namespace = "quickshell|sidepanel" },
    blur = true,
    ignore_alpha = 0.01,
})
--hl.window_rule({
--    name = "brave",
--    match = { class = "^brave-browser$" },
--    opacity = "1.0 override",
--})


-- Quickshell media OSD in "window mode" (title set in FloatingWindow)
hl.window_rule({
    name = "mediaosd-window",
    match = { title = "^mediaosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    border_size = 0,
})
-- Quickshell lyrics in "window mode"
hl.window_rule({
    name = "lyricsosd-window",
    match = { title = "^lyricsosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    no_blur = true,
    no_anim = true,
    border_size = 0,
})
-- Quickshell visualizer in "window mode"
hl.window_rule({
    name = "visualizerosd-window",
    match = { title = "^visualizerosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    no_blur = true,
    no_anim = true,
    border_size = 0,
})
-- Quickshell clock in "window mode"
hl.window_rule({
    name = "clockosd-window",
    match = { title = "^clockosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    no_blur = true,
    border_size = 0,
})

hl.window_rule({
    match = { class = "kitty" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "file-picker-float",
    match = { class = "^(xdg-desktop-portal-gtk)$" },
    float = true,
    center = true,
    size = "900 600",
})

hl.window_rule({
    name = "float-pavucontrol",
    match = { class = "^(pavucontrol)$" },
    float = true,
})

hl.window_rule({
    name = "float-nm-connection-editor",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
})

hl.window_rule({
    name = "float-blueman-manager",
    match = { class = "^(blueman-manager)$" },
    float = true,
})

hl.window_rule({
    name = "float-open-file",
    match = { title = "^(Open File)$" },
    float = true,
})

hl.window_rule({
    name = "float-save-file",
    match = { title = "^(Save File)$" },
    float = true,
})

hl.layer_rule({
    match = { namespace = "wallpaper-picker" },
    blur = true,
    ignore_alpha = 0.95,
})
