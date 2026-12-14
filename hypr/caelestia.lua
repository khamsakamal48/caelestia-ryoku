-- >>> caelestia-ryoku >>>
-- Caelestia bar style keybinds (added by caelestia-ryoku's install.sh).
-- Delete this block to undo; the shortcuts are Caelestia's global names.
hl.bind("SUPER + G", hl.dsp.global("caelestia:sidebar"))        -- notification sidebar
hl.bind("SUPER + I", hl.dsp.global("caelestia:nexus"))          -- Nexus settings
hl.bind("SUPER + SHIFT + B", hl.dsp.global("caelestia:breaknow")) -- take a movement break now
-- Held while a movement break is committed: a submap whose only bind is the
-- break shortcut (a no-op mid-break; Hyprland drops an empty submap), so no
-- other shortcut reaches the desktop under the break screen. The shell resets it.
hl.define_submap("caelestia-break", function()
    hl.bind("SUPER + SHIFT + B", hl.dsp.global("caelestia:breaknow"))
end)
hl.window_rule({
    name   = "caelestia-nexus-float",
    match  = { class = "org\\.quickshell", title = "Nexus.*" },
    float  = true,
    center = true,
})
-- <<< caelestia-ryoku <<<
