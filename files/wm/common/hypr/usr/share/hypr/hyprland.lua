-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/Configuring/Start/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")

package.path = package.path .. ";/usr/share/hypr/?.lua"

require("animations")
require("autostart")
require("bindings")
require("envs")
require("input")
require("looknfeel")
require("perm")
require("windows")

hl.config({
    debug = {
        disable_logs = true,
        enable_stdout_logs = false
    },

	ecosystem = {
        no_update_news = true,
		no_donation_nag = true,
    },

	misc = {
		force_default_wallpaper = 0, -- Set to 0 or 1 to disable the anime mascot wallpapers
		disable_hyprland_logo = true, -- If true disables the random hyprland logo / anime girl background. :(
		bell_sound = "none", -- Mute Hyprland system bell

		-- Wake
		key_press_enables_dpms = true,  -- key press will trigger wake
        mouse_move_enables_dpms = true, -- mouse move will trigger wake
	},

    xwayland = {
		enabled = true,
        force_zero_scaling = true,
	},
})

require("additionals")

-- User override: ~/.config/hypr/local.lua is loaded last, so its values
-- win. The image never writes to it, so it survives updates.
local local_cfg, local_err = loadfile((os.getenv("HOME") or "") .. "/.config/hypr/local.lua")
if local_cfg then
    local ok, err = pcall(local_cfg)
    if not ok then print("Hyprland: ~/.config/hypr/local.lua error: " .. tostring(err)) end
elseif local_err then print("Hyprland: ~/.config/hypr/local.lua: " .. tostring(local_err)) end
