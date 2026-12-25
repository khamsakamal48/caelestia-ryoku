-- >>> idle-screen >>>
-- A monitor that drops off HDMI in deep standby comes back powered on. Turn it
-- off again if the screens are meant to be idle-off (caelestia-ryoku fix 26).
-- Delete this block to undo.
hl.on("monitor.added", function()
    hl.exec_cmd([[r="$HOME/.local/lib/ryoku-fixes/idle/ryoku-idle"; grep -q output-sync /usr/bin/ryoku-idle || { [ -x "$r" ] && "$r" output-sync; }]])
end)
-- <<< idle-screen <<<
