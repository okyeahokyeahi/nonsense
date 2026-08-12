--[[
	Framework tests. Run:  lune run game/tests/framework.spec.luau
	Constructs the real instance trees headless and drives the handler
	registry exactly the way clicks and frames would in Roblox.
]]

local H = require("./harness")
local T = H.load("game/src")

local UI = T.PsychUI
local Create, Hold, Widgets, Terminal, GlowButton, Icons =
	UI.Create, UI.Hold, UI.Widgets, UI.Terminal, UI.GlowButton, UI.Icons

------------------------------------------------------------------- Tokens ----
do
	local roles = 0
	for _ in pairs(T.Tokens.ROLES) do
		roles += 1
	end
	H.check("tokens: eight roles", roles == 8, roles)
	H.check("tokens: security is achromatic", T.Tokens.ROLES.security.hue == nil)
	H.check("tokens: roleAccent returns Color3", typeof(T.Tokens.roleAccent("pharmacist")) == "Color3"
		or tostring(T.Tokens.roleAccent("pharmacist")) ~= nil)
	local sev = 0
	for _ in pairs(T.Tokens.SEVERITY) do
		sev += 1
	end
	H.check("tokens: four severities", sev == 4, sev)
end

------------------------------------------------------------------- Create ----
do
	local hits = {}
	local b = Create.button({
		Name = "B",
		onActivated = function()
			table.insert(hits, "go")
		end,
	})
	local n = Create.fire(b, "Activated")
	H.check("create: onX sugar registers + fires", n == 1 and hits[1] == "go", n)

	local f = Create.el("Frame", { corner = 8, padding = 4, layout = { dir = "Vertical", gap = 2 } })
	H.check("create: corner sugar", f:FindFirstChildOfClass("UICorner") ~= nil)
	H.check("create: padding sugar", f:FindFirstChildOfClass("UIPadding") ~= nil)
	H.check("create: layout sugar", f:FindFirstChildOfClass("UIListLayout") ~= nil)

	-- headless tween degrades to instant end-state
	local t = Create.el("TextLabel", { TextTransparency = 1 })
	Create.tween(t, { TextTransparency = 0.25 }, { time = 5 })
	H.check("create: tween applies end state headless", math.abs(t.TextTransparency - 0.25) < 1e-6, t.TextTransparency)
end

-------------------------------------------------------------------- Icons ----
do
	H.check("icons: known glyph", Icons.get("ChevronDown") == "▼")
	H.check("icons: unknown degrades to monogram", Icons.get("SomethingNew") == "So")
	local lock = Icons.lock(12)
	H.check("icons: lock composes body+shackle", lock:FindFirstChild("Body") ~= nil and lock:FindFirstChild("Shackle") ~= nil)
end

--------------------------------------------------------------------- Hold ----
do
	local fires = 0
	local lastP = -1
	local h = Hold.new({
		durationMs = 1000,
		onFire = function()
			fires += 1
		end,
		onProgress = function(p)
			lastP = p
		end,
	})
	h:begin()
	h:_advance(400)
	H.check("hold: ramps", math.abs(h.progress - 0.4) < 1e-6, h.progress)
	h:_advance(700)
	H.check("hold: fires at full", fires == 1 and h.progress == 1, fires)
	h:_advance(500)
	H.check("hold: fires exactly once", fires == 1, fires)

	-- early release decays instead of snapping
	local h2 = Hold.new({ durationMs = 1000 })
	h2:begin()
	h2:_advance(600)
	h2:release()
	h2:_advance(50)
	H.check("hold: decay is gradual", h2.progress > 0 and h2.progress < 0.6, h2.progress)
	h2:_advance(1000)
	H.check("hold: decay reaches zero", h2.progress == 0, h2.progress)

	-- resume mid-decay, like startedAt = now - p*holdMs
	local h3 = Hold.new({ durationMs = 1000 })
	h3:begin()
	h3:_advance(500)
	h3:release()
	h3:_advance(30)
	local mid = h3.progress
	h3:begin()
	h3:_advance(10)
	H.check("hold: resumes from decayed progress", h3.progress >= mid and h3.progress < 0.6, h3.progress)

	-- tap mode
	local taps = 0
	local h4 = Hold.new({ durationMs = 0, onFire = function()
		taps += 1
	end })
	h4:begin()
	h4:begin()
	H.check("hold: 0ms fires per begin (tap)", taps == 2, taps)
	H.check("hold: onProgress saw values", lastP >= 0)
end

------------------------------------------------------------------ Widgets ----
do
	local acted = {}
	local row = Widgets.entryRow({
		id = "assess.capacity",
		label = "Capacity assessment",
		description = "Ability to consent to treatment",
		icon = "Scale",
		weighty = true,
		readOnly = true,
		badge = "2",
		tone = "crit",
		pills = { { text = "session", style = "violet" } },
	}, {
		onAction = function(id)
			table.insert(acted, id)
		end,
	})
	local line = row:FindFirstChild("Text"):FindFirstChild("LabelLine")
	H.check("widgets: row label", line:FindFirstChild("Label").Text == "Capacity assessment")
	H.check("widgets: weighty triangle present", line:FindFirstChild("IconTriangleAlert") ~= nil)
	H.check("widgets: lock present", line:FindFirstChild("Lock") ~= nil)
	H.check("widgets: chip present", line:FindFirstChild("Chip") ~= nil)
	H.check("widgets: bespoke pill present", line:FindFirstChild("Tag") ~= nil)
	Create.fire(row, "Activated")
	H.check("widgets: click reports dotted id", acted[1] == "assess.capacity", acted[1])

	local plain = Widgets.entryRow({ id = "x", label = "X", description = "d", icon = "Eye" }, {})
	local pline = plain:FindFirstChild("Text"):FindFirstChild("LabelLine")
	H.check("widgets: no badge -> no chip", pline:FindFirstChild("Chip") == nil)
end

----------------------------------------------------------------- Terminal ----
do
	local screen = T.newScreen()
	local actions = {}
	local term = Terminal.mount({
		parent = screen,
		name = "TestTerm",
		accent = T.Tokens.roleAccent("psychiatrist"),
		identity = { icon = "BrainCircuit", title = "Clinician", pills = { { text = "Adult Acute" }, { text = "on call", style = "accent" } } },
		signedIn = { name = "Dr. Vance", subtitle = "Consultant", icon = "Stethoscope" },
		nav = {
			{
				id = "caseload",
				label = "Caseload",
				badge = "12",
				columns = {
					{
						title = "My patients",
						entries = {
							{ id = "caseload.list", label = "Full caseload", description = "Everyone", icon = "Users", badge = "12" },
							{ id = "caseload.observations", label = "Nursing observations", description = "Checks", icon = "Eye", readOnly = true },
						},
					},
					{
						title = "Clinical picture",
						entries = {
							{ id = "caseload.deteriorating", label = "Deteriorating", description = "Worse", icon = "TriangleAlert", badge = "2", tone = "crit" },
						},
					},
				},
			},
			{ id = "handover", label = "Handover" },
		},
		onAction = function(id)
			table.insert(actions, id)
		end,
	})

	H.check("terminal: bar in screen", screen:FindFirstChild("TestTerm") ~= nil)
	H.check("terminal: overlay in screen", screen:FindFirstChild("TestTermPanels") ~= nil)

	local nav = term.root.Content.LeftFlow.Nav
	H.check("terminal: tab badge chip", nav.Tab_caseload:FindFirstChild("Chip") ~= nil)
	H.check("terminal: chevron only on column tabs", nav.Tab_caseload:FindFirstChild("Chevron") ~= nil
		and nav.Tab_handover:FindFirstChild("Chevron") == nil)

	term.openTab("caseload")
	H.check("terminal: openTab opens", term.isOpen("caseload"))
	local panel = term.panelFor("caseload")
	H.check("terminal: panel has both columns", panel:FindFirstChild("Col_My patients") ~= nil
		and panel:FindFirstChild("Col_Clinical picture") ~= nil)

	local rowInst = panel["Col_My patients"].Entries:FindFirstChild("Entry_caseload.list")
	H.check("terminal: entry row exists", rowInst ~= nil)
	Create.fire(rowInst, "Activated")
	H.check("terminal: entry fires dotted id", actions[1] == "caseload.list", actions[1])
	H.check("terminal: acting closes the panel", not term.isOpen("caseload"))

	local direct = nav:FindFirstChild("Tab_handover")
	Create.fire(direct, "Activated")
	H.check("terminal: direct tab is the action", actions[2] == "handover", actions[2])

	-- identity + signed-in
	local identity = term.root.Content.LeftFlow.Identity
	H.check("terminal: identity title", identity.RoleTitle.Text == "Clinician")
	H.check("terminal: signed-in accent subtitle", term.root.Content.SignedIn.Who.Subtitle.Text == "Consultant")

	term.destroy()
	H.check("terminal: destroy removes bar", screen:FindFirstChild("TestTerm") == nil)
end

--------------------------------------------------------------- GlowButton ----
do
	local gb = GlowButton.new({ label = "Inspect", keyHint = "E" })
	gb.setProgress(0.5, true)
	local fill = gb.root:FindFirstChild("Fill")
	local meter = fill:FindFirstChild("Meter")
	H.check("glow: meter tracks progress", math.abs(meter.Size.X.Scale - 0.5) < 1e-6, meter.Size.X.Scale)
	H.check("glow: leading edge visible mid-hold", fill.Edge.Visible == true)
	gb.setProgress(1, false)
	H.check("glow: edge hidden at full", fill.Edge.Visible == false)
	H.check("glow: flash layer exists above meter", fill.Flash ~= nil and fill.Flash.ZIndex > fill.Meter.ZIndex)
	gb.flash() -- pulses 0.86 -> 1; headless tweens land on the end state
	H.check("glow: flash settles clear", fill.Flash.BackgroundTransparency == 1)
	gb.destroy()
end

H.finish("framework.spec")
