--[[
	RoleSwitcher.luau
	---------------------------------------------------------------------------
	The in-game equivalent of demos/four-terminals-demo.tsx, for all eight
	roles, plus the demo scene's living rules:

	    1-8   switch role (mounts that role's real menu)
	    P     patient action menu on the live demo patient
	    E     the interaction prompt (hold, early release, alt-tab mid-hold)
	    F8    action log overlay
	    F9    UI kit sheet

	NURSES ARE FLOOR-ASSIGNED. The building's floors each have their own
	nurse and their own workload (Floors.luau). While playing the nurse role,
	the station tracks the height you are standing at: climb the truss to
	another floor and the terminal re-signs-in as THAT floor's nurse, with
	that floor's counts. Other roles keep one terminal for the building.

	ACTIONS LAND IN GAME STATE. Patient-scoped ids route through
	GameState.applyAction, so "Risk assessment" on an agitated patient
	triggers the acute rule (danger to themself -> sent to Acute, Floor 3)
	and the open patient menu refreshes to show the transfer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Floors = require(Shared.Floors)
local GameState = require(Shared.GameState)
local Create, Theme = UI.Create, UI.Theme

local ActionLog = require(script.Parent.ActionLog)
local UIKitSheet = require(script.Parent.UIKitSheet)

local RoleSwitcher = {}

-- README table order; keys 1-8.
local ORDER = {
	"nurse",
	"psychiatrist",
	"medicalOfficer",
	"administration",
	"therapist",
	"pharmacist",
	"caseManager",
	"security",
}

-- What the patient menu understands ("nurse" | "psychiatrist" | "orderly").
-- Security has hands and no clinical read - the orderly gate fits it.
local STAFF_ROLE = {
	psychiatrist = "psychiatrist",
	nurse = "nurse",
	security = "orderly",
}

local KEY_TO_INDEX = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
}

local FLOOR_POLL = 0.25 -- seconds between height checks

function RoleSwitcher.start(screen, menusFolder)
	menusFolder = menusFolder or script.Parent.Parent:WaitForChild("Menus")

	local remote
	pcall(function()
		remote = ReplicatedStorage:WaitForChild("PsychAction", 5)
	end)

	local GS = GameState.get()
	local log = ActionLog.mount({ parent = screen })
	local sheet = UIKitSheet.mount({ parent = screen })

	local self = {
		screen = screen,
		roleKey = nil,
		floor = 1,
		menuHandle = nil,
		patientHandle = nil,
		log = log,
		sheet = sheet,
		_conns = {},
	}

	local function route(source)
		return function(id, context)
			log.push(id, source)
			if remote then
				pcall(function()
					remote:FireServer(id, context or source)
				end)
			end
		end
	end

	------------------------------------------------------------------- HUD --
	local hud = Create.frame({
		Name = "HUD",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		ZIndex = 40,
		layout = { dir = "Vertical", gap = 2 },
		Parent = screen,
	})
	local roleLine = Create.text({
		Name = "Role",
		Text = "",
		Font = Theme.FONT_MEDIUM,
		TextSize = Theme.TEXT.t13,
		TextColor3 = Theme.WHITE,
		Parent = hud,
	})
	local floorLine = Create.text({
		Name = "Floor",
		Text = "",
		Font = Theme.FONT,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(55),
		Parent = hud,
	})
	Create.text({
		Name = "Keys",
		Text = "1-8 roles · P patient · hold E · F8 log · F9 kit",
		Font = Theme.FONT_MONO,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(40),
		Parent = hud,
	})

	local function updateFloorLine()
		local f = Floors.get(self.floor)
		floorLine.Text = ("%s — %s · station nurse %s"):format(f.name, f.ward, f.nurse.name)
	end

	--------------------------------------------------------- patient menu ----
	local function closePatient()
		if self.patientHandle then
			self.patientHandle.destroy()
			self.patientHandle = nil
		end
	end

	local function openPatient()
		local Menu = require(menusFolder:WaitForChild("PatientActionMenu"))
		local send = route("PatientActionMenu")
		self.patientHandle = Menu.mount({
			parent = screen,
			patient = GS:primaryPatient(),
			role = STAFF_ROLE[self.roleKey] or "nurse",
			onAction = function(actionId, patientId)
				send(actionId, patientId)
				GS:applyAction(actionId, patientId)
			end,
			onClose = closePatient,
		})
	end

	local function refreshPatient()
		if self.patientHandle then
			closePatient()
			openPatient()
		end
	end

	function self.togglePatient()
		if self.patientHandle then
			closePatient()
		else
			openPatient()
		end
	end

	-- state changes narrate into the log and refresh the open patient menu
	GS:onEvent(function(line)
		log.push(line, "GameState")
		refreshPatient()
	end)

	------------------------------------------------------------ role mount ----
	function self.setRole(roleKey, force)
		if self.roleKey == roleKey and not force then
			return
		end
		closePatient()
		if self.menuHandle then
			self.menuHandle.destroy()
			self.menuHandle = nil
		end
		self.roleKey = roleKey
		local token = Tokens.ROLES[roleKey]
		local Menu = require(menusFolder:WaitForChild(token.component))
		local props = Menu.demo()
		if roleKey == "nurse" then
			-- floor-assigned: this floor's nurse, this floor's workload
			props.nurse = Floors.nurseIdentity(self.floor)
			props.counts = Floors.nurseCounts(self.floor)
		end
		props.parent = screen
		props.onAction = route(token.component)
		self.menuHandle = Menu.mount(props)
		roleLine.Text = ("%s — %s"):format(token.label, token.axis)
		roleLine.TextColor3 = token.color
		updateFloorLine()
	end

	--------------------------------------------------------- floor tracking --
	local Players = Create.service("Players")
	local elapsed = 0
	self._stopFloorWatch = Create.onRenderStep(function(dt)
		-- the scene clock: untreated distress escalates (GameState pacing)
		GS:tick(dt)
		elapsed += dt
		if elapsed < FLOOR_POLL then
			return
		end
		elapsed = 0
		local y
		pcall(function()
			local char = Players.LocalPlayer.Character
			y = char and char.PrimaryPart and char.PrimaryPart.Position.Y or nil
		end)
		if not y then
			return
		end
		local idx = Floors.fromY(y)
		if idx ~= self.floor then
			self.floor = idx
			updateFloorLine()
			log.push(("floor.enter %d — %s"):format(idx, Floors.get(idx).ward), "Floors")
			if self.roleKey == "nurse" then
				-- the station belongs to the floor: re-sign-in as its nurse
				self.setRole("nurse", true)
			end
		end
	end)

	------------------------------------------------------------ the prompt ----
	local InteractionPrompt = require(menusFolder:WaitForChild("InteractionPrompt"))
	do
		local props = InteractionPrompt.demo()
		props.parent = screen
		props.position = UDim2.new(0.5, 0, 1, -64)
		props.anchor = Vector2.new(0.5, 1)
		props.onActivate = function()
			route("InteractionPrompt")("world.inspect")
		end
		self.prompt = InteractionPrompt.mount(props)
	end

	--------------------------------------------------------------- keybinds --
	local uis = Create.service("UserInputService")
	if uis then
		table.insert(self._conns, Create.connect(uis, "InputBegan", function(input, gameProcessed)
			if gameProcessed then
				return
			end
			local idx = KEY_TO_INDEX[input.KeyCode]
			if idx then
				self.setRole(ORDER[idx])
			elseif input.KeyCode == Enum.KeyCode.P then
				self.togglePatient()
			elseif input.KeyCode == Enum.KeyCode.F8 then
				log.toggle()
			elseif input.KeyCode == Enum.KeyCode.F9 then
				sheet.toggle()
			end
		end))
	end

	self.setRole(ORDER[1])
	return self
end

RoleSwitcher.ORDER = ORDER
RoleSwitcher.STAFF_ROLE = STAFF_ROLE

return RoleSwitcher
