-- Your own Hyprland extras, loaded by hypr/hyprland.lua from ~/.config/hypr/rice-personal.lua
-- (install.sh --personal copies it there). Kept by hand; rice-snapshot leaves it as it is.
return function(hl, rice)
    -- SUPER+SHIFT+M: back up the Brave profiles to ~/MEGA/Brave Profiles now
    -- (personal/brave-mega/; it does nothing when there is no ~/MEGA folder)
    local backup = rice.home .. "/.local/bin/brave-mega-backup"
    local f = io.open(backup)
    if f then
        f:close()
        hl.bind(rice.mod .. " + SHIFT + M", hl.dsp.exec_cmd(backup .. " --notify"))
    end
end
