--[[
	Menu tests. Run:  lune run game/tests/menus.spec.luau
	Mounts all ten ported menus headless and PROVES the features work:
	    - every dotted action id from the source TSX actually fires through
	      onAction when its row is activated (not merely "exists in the file" -
	      audit.py checks that separately)
	    - chips vanish (not zero) when counts are omitted
	    - the patient menu gates by role and shows blocked reasons
	    - the interaction prompt completes a hold end-to-end from a key event
]]

local fs = require("@lune/fs")
local H = require("./harness")
local T = H.load("game/src")

local UI = T.PsychUI
local Create, Tokens = UI.Create, T.Tokens

local Menus = T.client:FindFirstChild("Menus")

local function mountMenu(name, overrides)
	local M = T.require(Menus:FindFirstChild(name))
	local props = M.demo()
	local fired = {}
	props.parent = T.newScreen()
	props.onAction = function(id)
		fired[id] = true
	end
	for k, v in pairs(overrides or {}) do
		props[k] = v
	end
	local handle = M.mount(props)
	return M, handle, fired, props
end

-- fire every Activated handler registered beneath the menu's screen
local function fireEverything(root)
	-- snapshot first: handlers may register new connections while firing
	local targets = {}
	for inst, events in pairs(Create.registry) do
		if events.Activated then
			local ok, isDesc = pcall(function()
				return inst:IsDescendantOf(root) or inst == root
			end)
			if ok and isDesc then
				table.insert(targets, inst)
			end
		end
	end
	for _, inst in ipairs(targets) do
		Create.fire(inst, "Activated")
	end
	return #targets
end

-- dotted ids from a TSX source (the actionable set for terminal menus)
local function dottedIdsFrom(tsxPath)
	local src = fs.readFile(tsxPath)
	local ids = {}
	for id in src:gmatch('id: "([^"]+)"') do
		if id:find("%.") then
			ids[id] = true
		end
	end
	return ids
end

local TERMINALS = {
	{ file = "nurse-station-menu.tsx", module = "NurseStationMenu" },
	{ file = "psychiatrist-menu.tsx", module = "PsychiatristMenu" },
	{ file = "medical-officer-menu.tsx", module = "MedicalOfficerMenu" },
	{ file = "therapist-menu.tsx", module = "TherapistMenu" },
	{ file = "pharmacist-menu.tsx", module = "PharmacistMenu" },
	{ file = "case-manager-menu.tsx", module = "CaseManagerMenu" },
	{ file = "security-menu.tsx", module = "SecurityMenu" },
	{ file = "admin-slideout.tsx", module = "AdminSlideout" },
}

for _, t in ipairs(TERMINALS) do
	local expected = dottedIdsFrom("psych-ui/components/" .. t.file)
	local _, handle, fired, props = mountMenu(t.module)
	fireEverything(props.parent)

	local missing = {}
	local expectedCount = 0
	for id in pairs(expected) do
		expectedCount += 1
		if not fired[id] then
			table.insert(missing, id)
		end
	end
	table.sort(missing)
	H.check(
		("%s: every dotted id fires (%d expected)"):format(t.module, expectedCount),
		#missing == 0,
		#missing > 0 and (#missing .. " missing e.g. " .. table.concat(missing, ", ", 1, math.min(5, #missing))) or nil
	)
	H.check(t.module .. ": handle destroys", (pcall(handle.destroy)) == true)
end

------------------------------------------------- terminals: optional counts --
do
	-- omit every count: no chip may render a zero or appear at all
	local _, handle, _, props = mountMenu("PsychiatristMenu", { counts = {} })
	local zeros = 0
	local function walk(inst)
		for _, child in ipairs(inst:GetChildren()) do
			if child.ClassName == "TextLabel" and child.Name == "Chip" and (child.Text == "0" or child.Text == "nil") then
				zeros += 1
			end
			walk(child)
		end
	end
	walk(props.parent)
	H.check("counts: omitted count -> no zero chips anywhere", zeros == 0, zeros)
	handle.destroy()
end

--------------------------------------------------------------- patient menu --
do
	-- role gating: the same patient, three different action sets
	local function idsFor(role)
		local _, handle, fired, props = mountMenu("PatientActionMenu", { role = role })
		fireEverything(props.parent)
		handle.destroy()
		return fired
	end
	local nurse = idsFor("nurse")
	local psych = idsFor("psychiatrist")
	local orderly = idsFor("orderly")

	H.check("patient: tap actions fire for the nurse", nurse["talk"] == true and nurse["notes"] == true)
	H.check("patient: nurse cannot authorise restraint", nurse["restrain.authorise"] ~= true)
	H.check("patient: orderly cannot read the chart", orderly["notes"] ~= true)
	H.check("patient: orderly can still talk", orderly["talk"] == true)
	H.check("patient: psychiatrist has no vitals row", psych["vitals"] ~= true)

	-- blocked-with-reason: a calm patient makes de-escalation pointless
	local calm = {
		id = "PT-TEST",
		name = "Calm Person",
		risk = "low",
		legal = "voluntary",
		mood = "calm",
		obs = "general",
	}
	local _, handle2, fired2, props2 = mountMenu("PatientActionMenu", { role = "nurse", patient = calm })
	local reasonShown = false
	local function findText(inst)
		for _, child in ipairs(inst:GetChildren()) do
			if child.ClassName == "TextLabel" and tostring(child.Text):find("nothing to de%-escalate") then
				reasonShown = true
			end
			findText(child)
		end
	end
	findText(props2.parent)
	H.check("patient: blocked action shows its reason in-row", reasonShown)
	fireEverything(props2.parent)
	H.check("patient: blocked action cannot fire", fired2["deescalate"] ~= true)
	handle2.destroy()

	-- involuntary discharge block
	local invol = {
		id = "PT-TEST2",
		name = "Held Person",
		risk = "low",
		legal = "involuntary",
		mood = "calm",
		obs = "general",
	}
	local _, handle3, fired3, props3 = mountMenu("PatientActionMenu", { role = "psychiatrist", patient = invol })
	fireEverything(props3.parent)
	H.check("patient: involuntary hold blocks discharge", fired3["discharge"] ~= true)
	handle3.destroy()
end

--------------------------------------------------------- interaction prompt --
do
	local M = T.require(Menus:FindFirstChild("InteractionPrompt"))
	local activations = 0
	local screen = T.newScreen()
	local handle = M.mount({
		parent = screen,
		label = "Inspect",
		hotkey = "E",
		holdMs = 650,
		onActivate = function()
			activations += 1
		end,
	})

	-- full hold from a key event: begin via InputBegan, advance, fire
	local uis = Create.service("UserInputService")
	local fakeKey = { KeyCode = Enum.KeyCode.E, UserInputType = Enum.UserInputType.Keyboard }
	Create.fire(uis, "InputBegan", fakeKey, false)
	handle.hold:_advance(400)
	H.check("prompt: mid-hold, nothing fired yet", activations == 0)
	handle.hold:_advance(300)
	H.check("prompt: hold completes -> activates once", activations == 1, activations)

	-- early release decays instead of firing
	Create.fire(uis, "InputBegan", fakeKey, false)
	handle.hold:_advance(200)
	Create.fire(uis, "InputEnded", fakeKey)
	handle.hold:_advance(2000)
	H.check("prompt: early release never fires", activations == 1, activations)

	-- focus loss cancels the hold (the window.blur guard)
	Create.fire(uis, "InputBegan", fakeKey, false)
	handle.hold:_advance(300)
	Create.fire(uis, "WindowFocusReleased")
	handle.hold:_advance(2000)
	H.check("prompt: alt-tab mid-hold cancels", activations == 1, activations)

	-- typing guard: gameProcessed events are ignored
	Create.fire(uis, "InputBegan", fakeKey, true)
	H.check("prompt: typing guard holds", handle.hold.holding ~= true)

	-- out of range hides and releases
	handle.setInRange(false)
	H.check("prompt: out of range hides", handle.root.Visible == false)
	handle.destroy()
end

H.finish("menus.spec")
