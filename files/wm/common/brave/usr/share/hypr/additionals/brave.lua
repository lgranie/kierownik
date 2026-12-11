---------------------------
---- BRAVE WINDOW RULES ----
---------------------------

-- Brave windows start on workspace 2.
-- Hyprland >= 0.57: window-rule `workspace` property parses but is never
-- applied (dead effect), so move new Brave windows to workspace 2 on open.
-- Dialogs (class `brave-...-Default`) are left on the focused workspace;
-- the rule below floats/centers them.
hl.on("window.open", function(w)
	if w.class and w.class:match("^brave") and not w.class:match("-Default$") then
		hl.dispatch(hl.dsp.focus({ window = w }))
		hl.dispatch(hl.dsp.window.move({ workspace = "2" }))
	end
end)

-- Brave file dialogs
hl.window_rule({
	name = "brave-dialogs",
	match = {
		class = "^brave-.*-Default$"
	},
	float = true,
	center = true,
})
