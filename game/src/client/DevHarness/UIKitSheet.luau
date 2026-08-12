--[[
	UIKitSheet.luau
	---------------------------------------------------------------------------
	The in-game equivalent of demos/ui-kit-sheet.tsx (F9): every button in
	every state, frozen side by side. Hold states are set by hand - that is
	the only way to actually SEE 50% held.

	The live components the web sheet replicated statically (terminal bars,
	patient header, edge tab) are one keypress away in this scene, so their
	sections here point at the real thing instead of duplicating it.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Create, Theme, Widgets, GlowButton, Icons = UI.Create, UI.Theme, UI.Widgets, UI.GlowButton, UI.Icons

local UIKitSheet = {}

local function caption(text)
	return Create.text({
		Name = "Caption",
		Text = text,
		Font = Theme.FONT_MONO,
		TextSize = 10,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(40),
	})
end

local function item(child, label)
	return Create.frame({
		Name = "Item",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Vertical", gap = 6, hAlign = "Left" },
		children = { child, caption(label) },
	})
end

local function section(n, title, note, children)
	local head = Create.frame({
		Name = "Head",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 10, vAlign = "Center" },
		children = {
			Create.text({
				Name = "N",
				Text = n,
				Font = Theme.FONT_MONO,
				TextSize = Theme.TEXT.xs11,
				TextColor3 = Theme.WHITE,
				TextTransparency = Theme.whiteT(30),
			}),
			Create.text({
				Name = "Title",
				Text = title,
				Font = Theme.FONT_BOLD,
				TextSize = Theme.TEXT.xl,
				TextColor3 = Theme.WHITE,
			}),
			Create.text({
				Name = "Note",
				Text = note or "",
				Font = Theme.FONT,
				TextSize = Theme.TEXT.t13,
				TextColor3 = Theme.WHITE,
				TextTransparency = Theme.whiteT(35),
			}),
		},
	})
	return Create.frame({
		Name = "Section_" .. title,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		layout = { dir = "Vertical", gap = 14 },
		children = {
			Create.el("Frame", {
				Name = "Rule",
				BackgroundColor3 = Theme.WHITE,
				BackgroundTransparency = Theme.whiteT(7),
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 1),
			}),
			head,
			Create.frame({
				Name = "Body",
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				layout = { dir = "Horizontal", gap = 18, wraps = true, vAlign = "Top" },
				children = children,
			}),
		},
	})
end

local function frozenGlow(label, opts)
	local gb = GlowButton.new({
		label = label,
		keyHint = opts.keyHint ~= nil and opts.keyHint or "E",
		interactive = false,
	})
	if opts.progress then
		gb.setProgress(opts.progress, opts.holding ~= false)
	end
	if opts.hovered then
		gb.setHovered(true)
	end
	if opts.disabled then
		gb.setDisabled(true)
	end
	return gb.root
end

function UIKitSheet.mount(props)
	local sections = {}

	-- 01 glow button, every hold state
	table.insert(sections, section("01", "Glow button", "hold progress drives the glow", {
		item(frozenGlow("Inspect", {}), "rest · progress 0"),
		item(frozenGlow("Inspect", { progress = 0.25 }), "held 25%"),
		item(frozenGlow("Inspect", { progress = 0.5 }), "held 50% · leading edge"),
		item(frozenGlow("Inspect", { progress = 0.75 }), "held 75%"),
		item(frozenGlow("Inspect", { hovered = true }), "hover · full glow, no fill"),
		item(frozenGlow("Inspect", { disabled = true }), "out of range · disabled"),
	}))

	-- 02 the hold-length ladder: time encodes consequence
	table.insert(sections, section("02", "Interaction prompts", "hold time encodes consequence", {
		item(frozenGlow("Talk", { keyHint = "E" }), "tap · 0ms · conversation"),
		item(frozenGlow("Take vitals", { keyHint = "E", progress = 0.4 }), "quick · 300-600ms · the workhorse"),
		item(frozenGlow("De-escalate", { keyHint = "E", progress = 0.6 }), "deliberate · 900ms"),
		item(frozenGlow("Request restraint", { keyHint = "E", progress = 0.8 }), "consequential · 1400ms"),
		item(frozenGlow("Authorise restraint", { keyHint = "E", progress = 0.95 }), "consequential · 2200ms · logged"),
	}))

	-- 03 status tags (the patient header vocabulary)
	table.insert(sections, section("03", "Status tags", "risk / legal / mood / observation", {
		item(Widgets.tag("low risk", "good"), "risk low"),
		item(Widgets.tag("moderate risk", "warn"), "risk moderate"),
		item(Widgets.tag("high risk", "crit"), "risk high"),
		item(Widgets.tag("voluntary", "outline"), "legal voluntary"),
		item(Widgets.tag("involuntary", "violet"), "legal involuntary"),
		item(Widgets.tag("calm", "good"), "mood calm"),
		item(Widgets.tag("withdrawn", "outline"), "mood withdrawn"),
		item(Widgets.tag("distressed", "warn"), "mood distressed"),
		item(Widgets.tag("agitated", "crit"), "mood agitated"),
		item(Widgets.tag("1:1 obs", "outline"), "observation"),
	}))

	-- 04 count chips
	local chipItems = {}
	for _, tone in ipairs({ "neutral", "good", "warn", "crit" }) do
		table.insert(chipItems, item(Widgets.chip("7", tone), tone .. " · " .. Tokens.SEVERITY[tone].meaning))
	end
	table.insert(sections, section("04", "Count chips", "severity, never a role accent", chipItems))

	-- 05 action rows (the shared dropdown entry)
	table.insert(sections, section("05", "Action rows", "hover inverts the tile", {
		item(Widgets.entryRow({
			id = "kit.plain",
			label = "Read chart",
			description = "History, plan, recent notes",
			icon = "ClipboardList",
		}, {}), "plain"),
		item(Widgets.entryRow({
			id = "kit.weighty",
			label = "Authorise restraint",
			description = "Reviewed, time-limited, recorded",
			icon = "ShieldAlert",
			tone = "crit",
			weighty = true,
		}, {}), "weighty · crit tone"),
		item(Widgets.entryRow({
			id = "kit.locked",
			label = "Nursing observations",
			description = "Checks and behaviour logs",
			icon = "Eye",
			readOnly = true,
		}, {}), "read-only · another role owns it"),
		item(Widgets.entryRow({
			id = "kit.badged",
			label = "Urgent reviews",
			description = "Nurses have paged you",
			icon = "Inbox",
			badge = "3",
			tone = "crit",
		}, {}), "badged"),
	}))

	-- 06 the live components (real, not replicas)
	table.insert(sections, section("06", "Live components", "the web sheet drew static replicas; here the real ones are a keypress away", {
		item(caption("terminal bars — keys 1-8, one role each"), "eight bars"),
		item(caption("patient header + gated hold rows — key P"), "patient action menu"),
		item(caption("edge tab + slideout — key 4, left edge"), "administration"),
	}))

	-- 07 icon set
	local iconItems = {}
	for _, name in ipairs(Icons.names()) do
		local tile = Create.el("Frame", {
			Name = "I_" .. name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 34, 0, 34),
			corner = Theme.RADIUS.md,
			stroke = { color = Theme.WHITE, transparency = Theme.whiteT(20) },
		})
		Icons.label(name, 13, Theme.WHITE, Theme.whiteT(80)).Parent = tile
		table.insert(iconItems, item(tile, name))
	end
	table.insert(sections, section("07", "Icon set", "glyphs + monograms, tintable, no image assets", iconItems))

	-- 08 palette
	local palItems = {}
	for _, key in ipairs({ "nurse", "psychiatrist", "medicalOfficer", "administration", "therapist", "pharmacist", "caseManager", "security" }) do
		local t = Tokens.ROLES[key]
		local sw = Create.el("Frame", {
			Name = "Swatch_" .. key,
			BackgroundColor3 = t.color,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 72, 0, 40),
			corner = Theme.RADIUS.md,
		})
		table.insert(palItems, item(sw, t.label .. " " .. t.hex))
	end
	for _, key in ipairs({ "neutral", "good", "warn", "crit" }) do
		local s = Tokens.SEVERITY[key]
		local sw = Create.el("Frame", {
			Name = "Sev_" .. key,
			BackgroundColor3 = s.color,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 72, 0, 24),
			corner = Theme.RADIUS.md,
		})
		table.insert(palItems, item(sw, "severity " .. key))
	end
	table.insert(sections, section("08", "Palette", "a role accent and a severity colour never occupy the same slot", palItems))

	local root = Create.el("ScrollingFrame", {
		Name = "UIKitSheet",
		BackgroundColor3 = Theme.BG,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Visible = false,
		ZIndex = 60,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		padding = 24,
		layout = { dir = "Vertical", gap = 26 },
		children = (function()
			local kids = {
				Create.text({
					Name = "SheetTitle",
					Text = "psych-ui kit — every state, frozen side by side (F9 to close)",
					Font = Theme.FONT_BOLD,
					TextSize = Theme.TEXT.xl,
					TextColor3 = Theme.WHITE,
				}),
			}
			for _, s in ipairs(sections) do
				table.insert(kids, s)
			end
			return kids
		end)(),
		Parent = props.parent,
	})

	return {
		root = root,
		toggle = function()
			root.Visible = not root.Visible
		end,
		destroy = function()
			root:Destroy()
		end,
	}
end

return UIKitSheet
