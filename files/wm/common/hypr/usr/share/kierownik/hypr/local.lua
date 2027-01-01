-- Kierownik Hyprland user overrides.
-- Loaded by the system config after all managed settings, so values set
-- here win. The image never writes to this file, so it survives
-- updates.

-- Animation preset: uncomment exactly ONE (last one wins).
-- ===== Preset: smooth-spring (Apple-like, springs, slidefade workspaces) =====
-- require("/usr/share/hypr/animations/smooth-spring")
-- ===== Preset: material3 (Android Material 3, crisp decel curves) =====
-- require("/usr/share/hypr/animations/material3")
-- ===== Preset: bouncy (playful overshoot on open + workspace) =====
-- require("/usr/share/hypr/animations/bouncy")

-- Single-setting example:
-- hl.config({ misc = { bell_sound = "none" } })
