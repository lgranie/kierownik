-- Kierownik Hyprland entry point (user level).
-- Copied from /etc/skel once, at user creation; image updates never
-- touch this file or the files next to it.
--
-- Personal overrides live in ./local.lua (same directory), loaded by
-- the system config after all managed settings, so its values win.

dofile("/usr/share/hypr/hyprland.lua")
