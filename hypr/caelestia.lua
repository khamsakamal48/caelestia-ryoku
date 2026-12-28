-- >>> caelestia-ryoku >>>
-- Caelestia (Kamal) keybinds (added by caelestia-ryoku's install.sh; delete
-- this block to undo). They are routes on Ryoku's surface bus, which the item
-- maps to its shortcuts (`caelestia#<name>`); under another shell they do nothing.
local function caelestia(name)
    return hl.dsp.exec_cmd("ryoku-shell ipc call shell openSurface '' 'caelestia#" .. name .. "'")
end
hl.bind("SUPER + G", caelestia("sidebar"))             -- notification sidebar
hl.bind("SUPER + I", caelestia("nexus"))               -- Nexus settings
hl.bind("SUPER + SHIFT + B", caelestia("breaknow"))    -- take a movement break now
hl.bind("SUPER + SHIFT + K", caelestia("wirelessdisplay")) -- show the screen on a TV (Miracast)
-- Held while a movement break is committed: a submap whose only bind is the
-- break shortcut (a no-op mid-break; Hyprland drops an empty submap), so no
-- other shortcut reaches the desktop under the break screen. The shell resets it.
hl.define_submap("caelestia-break", function()
    hl.bind("SUPER + SHIFT + B", caelestia("breaknow"))
end)
-- Nexus (Super+I) floats, centred, like a settings dialog.
hl.window_rule({
    name   = "caelestia-nexus-float",
    match  = { class = "org\\.quickshell", title = "Nexus.*" },
    float  = true,
    center = true,
})
-- Caelestia's file pickers float too, or they tile behind the floating Nexus.
hl.window_rule({
    name   = "caelestia-file-dialog-float",
    match  = { class = "org\\.quickshell", title = "Select an? .*" },
    float  = true,
    center = true,
})
-- <<< caelestia-ryoku <<<
