--[[
	Game-state tests. Run:  lune run game/tests/state.spec.luau
	The two scene mechanics: floor-assigned nurses, and the acute rule
	(a patient assessed as a danger to themself is sent to Acute).
]]

local H = require("./harness")
local T = H.load("game/src")

local Floors = T.require(T.shared:FindFirstChild("Floors"))
local GameState = T.require(T.shared:FindFirstChild("GameState"))

-------------------------------------------------------------------- floors ---
do
	H.check("floors: ground at y=0", Floors.fromY(0) == 1, Floors.fromY(0))
	H.check("floors: y=5 still ground", Floors.fromY(5) == 1)
	H.check("floors: y=15 is floor 2", Floors.fromY(15) == 2)
	H.check("floors: y=29 is floor 3", Floors.fromY(29) == 3)
	H.check("floors: clamped above the roof", Floors.fromY(400) == 3)
	H.check("floors: clamped below ground", Floors.fromY(-50) == 1)

	-- each floor is a different nurse with a different workload
	local n1, n2, n3 = Floors.nurseIdentity(1), Floors.nurseIdentity(2), Floors.nurseIdentity(3)
	H.check("floors: three distinct nurses", n1.name ~= n2.name and n2.name ~= n3.name and n1.name ~= n3.name)
	H.check("floors: ward in the identity", n2.ward == "Ward B / Floor 2", n2.ward)
	H.check("floors: distinct workloads", Floors.nurseCounts(1).medsDue ~= Floors.nurseCounts(3).medsDue)
	H.check("floors: acute is floor 3", Floors.get(Floors.ACUTE_INDEX).ward == "Acute")
end

---------------------------------------------------------------- escalation ---
do
	local GS = GameState.new()
	local events = {}
	GS:onEvent(function(line)
		table.insert(events, line)
	end)
	local p = GS:primaryPatient()

	H.check("state: patient starts distressed, not agitated", p.mood == "distressed", p.mood)
	H.check("state: patient starts below high risk", p.risk == "moderate", p.risk)

	-- aggression EMERGES: untreated distress escalates after 45s
	GS:tick(30)
	H.check("state: 30s untreated, still distressed", p.mood == "distressed")
	GS:tick(20)
	H.check("state: 50s untreated -> agitated", p.mood == "agitated", p.mood)
	H.check("state: escalation narrated", #events == 1 and events[1]:find("escalate") ~= nil, events[1])

	-- attention resets the clock
	local GS2 = GameState.new()
	local p2 = GS2:primaryPatient()
	GS2:tick(40)
	GS2:applyAction("deescalate", p2.id) -- distressed -> withdrawn
	H.check("state: de-escalation steps mood down", p2.mood == "withdrawn", p2.mood)
	GS2:tick(60)
	H.check("state: withdrawn does not spontaneously escalate", p2.mood == "withdrawn", p2.mood)
end

---------------------------------------------------------------- acute rule ---
do
	local GS = GameState.new()
	local events = {}
	GS:onEvent(function(line)
		table.insert(events, line)
	end)
	local p = GS:primaryPatient()

	-- moderate presentation: assessment does NOT transfer
	GS:applyAction("risk", p.id)
	H.check("acute: distressed assessment stays moderate", p.risk == "moderate", p.risk)
	H.check("acute: no transfer below high risk", p.ward == "Ward B", p.ward)

	-- let distress become agitation, then assess: danger to themself
	GS:tick(45)
	H.check("acute: escalated to agitated", p.mood == "agitated", p.mood)
	GS:applyAction("risk", p.id)
	H.check("acute: agitated assessment concludes high risk", p.risk == "high", p.risk)
	H.check("acute: SENT TO ACUTE", p.ward == "Acute", p.ward)
	H.check("acute: on the acute floor", p.floor == Floors.ACUTE_INDEX, p.floor)
	H.check("acute: observation raised to 1:1", p.obs == "1:1", p.obs)
	local transferLine
	for _, e in ipairs(events) do
		if e:find("transfer.acute", 1, true) then
			transferLine = e
		end
	end
	H.check("acute: transfer narrated with the reason", transferLine ~= nil and transferLine:find("danger to themself") ~= nil, transferLine)

	-- idempotent: assessing again does not move them anywhere
	local ward = p.ward
	GS:applyAction("risk", p.id)
	H.check("acute: second assessment is idempotent", p.ward == ward)
end

------------------------------------------------------------- smaller rules ---
do
	local GS = GameState.new()
	local marcus = GS.patients["PT-0412"]
	local tomas = GS.patients["PT-0355"]

	GS:applyAction("obs.raise", marcus.id)
	H.check("rules: obs ladder 15-min -> 1:1", marcus.obs == "1:1", marcus.obs)
	GS:applyAction("obs.raise", marcus.id)
	H.check("rules: 1:1 is the ceiling", marcus.obs == "1:1")

	GS:applyAction("restrain.authorise", marcus.id)
	H.check("rules: restraint leaves the patient withdrawn on 1:1", marcus.mood == "withdrawn" and marcus.obs == "1:1")

	GS:applyAction("discharge", tomas.id)
	H.check("rules: voluntary low-risk discharge begins", tomas.discharged == true)
	GS:applyAction("discharge", marcus.id)
	H.check("rules: involuntary patient cannot be discharged", marcus.discharged ~= true)
end

H.finish("state.spec")
