hl.on("hyprland.start", function()
    
hl.exec_cmd("~/.local/bin/backup-home.sh &")
hl.exec_cmd("~/.config/hypr/custom/scripts/hypr-shutdown-daemon &")

-- Auto move fullscreen apps to empty workspace
hl.exec_cmd("~/.config/hypr/custom/scripts/fullscreen-workspace-daemon &")

-- Session restore commands
hl.exec_cmd("~/.config/hypr/custom/scripts/hypr-session-restore restore")
hl.exec_cmd("~/.config/hypr/custom/scripts/hypr-session-restore daemon")
end)
