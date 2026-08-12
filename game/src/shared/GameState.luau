--[[
	GameState.luau
	---------------------------------------------------------------------------
	The demo scene's live state. The menus stay pure presentation - they fire
	dotted action ids and nothing else - and this module is the reducer those
	ids land in. It owns the patient roster and the rules that make actions
	visibly DO something:

	THE ACUTE RULE (the point of this module)
	    A patient assessed as a danger to themself is sent to the Acute ward
	    (Floor 3) automatically: ward reassigned, observation raised to 1:1,
	    and the transfer logged. "Danger to themself" is what a risk
	    assessment concludes for an agitated patient - run "Risk assessment"
	    on one and watch the header change from Ward B to Acute.

	The smaller rules exist so cause and effect are playable:
	    deescalate          steps mood down one rung (agitated -> distressed
	                        -> withdrawn -> calm); talking works
	    risk (assessment)   re-derives risk from presentation; may trigger
	                        the acute transfer
	    obs.raise           general -> 15-min -> 1:1
	    restrain.authorise  the patient ends up withdrawn, on 1:1 - restraint
	                        is never a neutral act
	    discharge           only completes for a voluntary, low-risk patient

	Subscribe with onEvent(fn) to narrate state changes (the action log does).
]]

local Floors = require(script.Parent.Floors)

local GameState = {}
GameState.__index = GameState

local MOOD_LADDER = { calm = 0, withdrawn = 1, distressed = 2, agitated = 3 }
local MOOD_BY_LEVEL = { [0] = "calm", "withdrawn", "distressed", "agitated" }
local OBS_UP = { ["general"] = "15-min", ["15-min"] = "1:1", ["1:1"] = "1:1" }

-- Escalation pacing: a distressed patient left alone worsens one rung after
-- this many seconds; any attention (deescalate/talk/restraint) resets the
-- clock. Calm and withdrawn patients do not spontaneously escalate.
local ESCALATE_AFTER = 45

function GameState.new()
	local self = setmetatable({}, GameState)
	self.patients = {
		["PT-0412"] = {
			id = "PT-0412",
			name = "Marcus Webb",
			age = 34,
			ward = "Ward B",
			room = "12",
			floor = 2,
			risk = "moderate",
			legal = "involuntary",
			mood = "distressed",
			obs = "15-min",
			alerts = { "Penicillin allergy", "History of absconding" },
			dayCount = 17,
		},
		["PT-0398"] = {
			id = "PT-0398",
			name = "Lena Ortiz",
			age = 27,
			ward = "Ward A",
			room = "4",
			floor = 1,
			risk = "low",
			legal = "voluntary",
			mood = "withdrawn",
			obs = "general",
			alerts = {},
			dayCount = 5,
		},
		["PT-0355"] = {
			id = "PT-0355",
			name = "Tomas Beck",
			age = 51,
			ward = "Ward A",
			room = "9",
			floor = 1,
			risk = "low",
			legal = "voluntary",
			mood = "calm",
			obs = "general",
			alerts = {},
			dayCount = 41,
		},
	}
	self.primaryId = "PT-0412"
	self._listeners = {}
	self._escalation = {} -- patientId -> seconds distressed without attention
	return self
end

-- Advance the scene clock. Call with real dt; distress left untreated
-- escalates one rung per ESCALATE_AFTER seconds, so aggression EMERGES
-- during play instead of being the starting state.
function GameState:tick(dt)
	for id, p in pairs(self.patients) do
		if p.mood == "distressed" and not p.discharged then
			local t = (self._escalation[id] or 0) + dt
			if t >= ESCALATE_AFTER then
				p.mood = "agitated"
				self._escalation[id] = 0
				self:_emit(("escalate %s — distress untreated for %ds; now agitated"):format(id, ESCALATE_AFTER))
			else
				self._escalation[id] = t
			end
		else
			self._escalation[id] = nil
		end
	end
end

function GameState:onEvent(fn)
	table.insert(self._listeners, fn)
end

function GameState:_emit(line)
	for _, fn in ipairs(self._listeners) do
		fn(line)
	end
end

function GameState:primaryPatient()
	return self.patients[self.primaryId]
end

-- A danger-to-themself presentation, as a risk assessment would conclude it.
local function assessedRisk(p)
	if p.mood == "agitated" then
		return "high"
	elseif p.mood == "distressed" then
		return "moderate"
	end
	return "low"
end

-- THE ACUTE RULE. Idempotent: a patient already on Acute stays put.
function GameState:_maybeTransferToAcute(p, reason)
	if p.risk ~= "high" or p.ward == "Acute" then
		return false
	end
	local acute = Floors.get(Floors.ACUTE_INDEX)
	p.ward = acute.ward
	p.floor = acute.index
	p.room = "A" .. tostring(math.random(1, 9))
	p.obs = "1:1"
	self:_emit(("transfer.acute %s — %s; sent to %s (%s), observation 1:1"):format(p.id, reason, acute.ward, acute.name))
	return true
end

-- The reducer. actionId is the dotted id a menu fired; patientId optional
-- (patient-scoped actions pass it, terminal actions usually don't).
function GameState:applyAction(actionId, patientId)
	local p = patientId and self.patients[patientId]
	if not p then
		return
	end

	-- any patient-directed attention resets the escalation clock
	self._escalation[p.id] = 0

	if actionId == "risk" then
		local before = p.risk
		p.risk = assessedRisk(p)
		if p.risk ~= before then
			self:_emit(("assess %s — risk %s -> %s"):format(p.id, before, p.risk))
		else
			self:_emit(("assess %s — risk confirmed %s"):format(p.id, p.risk))
		end
		self:_maybeTransferToAcute(p, "assessed as a danger to themself")
	elseif actionId == "deescalate" then
		local level = MOOD_LADDER[p.mood] or 0
		if level > 0 then
			p.mood = MOOD_BY_LEVEL[level - 1]
			self:_emit(("deescalate %s — now %s"):format(p.id, p.mood))
		end
	elseif actionId == "obs.raise" then
		local before = p.obs
		p.obs = OBS_UP[p.obs] or p.obs
		if p.obs ~= before then
			self:_emit(("obs %s — %s -> %s"):format(p.id, before, p.obs))
		end
	elseif actionId == "restrain.authorise" then
		p.mood = "withdrawn"
		p.obs = "1:1"
		self:_emit(("restraint %s — authorised; patient withdrawn, on 1:1"):format(p.id))
	elseif actionId == "discharge" then
		if p.legal == "voluntary" and p.risk == "low" then
			p.discharged = true
			self:_emit(("discharge %s — begun, with follow-up"):format(p.id))
		end
	end
end

-- One shared instance per client session.
local singleton
function GameState.get()
	if not singleton then
		singleton = GameState.new()
	end
	return singleton
end

return GameState
