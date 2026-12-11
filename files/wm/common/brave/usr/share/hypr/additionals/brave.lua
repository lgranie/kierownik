---------------------------
---- BRAVE WINDOW RULES ----
---------------------------

-- Brave windows start on workspace 2
hl.window_rule({
	name = "brave-workspace",
	match = {
		class = "^brave"
	},
	workspace = "2",
})

-- Brave file dialogs
hl.window_rule({
	name = "brave-dialogs",
	match = {
		class = "^brave-.*-Default$"
	},
	float = true,
	center = true,
})
