--[[
	Floors.luau
	---------------------------------------------------------------------------
	The building's vertical model. Nurses are differentiated BY FLOOR: each
	floor is a ward with its own named nurse and its own station workload, and
	the nurse terminal you get is the one for the floor you are physically
	standing on. Climb the truss to Floor 2 and the station signs you in as
	that floor's nurse, with that floor's counts.

	Floor 3 is the ACUTE ward - the destination of GameState's transfer rule
	(a patient assessed as a danger to themself is sent to Acute).

	Geometry: the demo tower's platforms sit FLOOR_HEIGHT studs apart (see
	Workspace in default.project.json); fromY() maps a character's height to
	a floor index, clamped to the building.
]]

local Floors = {}

Floors.FLOOR_HEIGHT = 14

Floors.LIST = {
	{
		index = 1,
		name = "Ground",
		ward = "Ward A",
		nurse = { name = "N. Okafor", shift = "Day" },
		-- a quiet admissions ward
		nurseCounts = { medsDue = 2, checksDue = 1, unreadOrders = 1, patientsOnWard = 14 },
	},
	{
		index = 2,
		name = "Floor 2",
		ward = "Ward B",
		nurse = { name = "J. Ellison", shift = "Day" },
		-- the README example workload
		nurseCounts = { medsDue = 4, medsOverdue = 1, checksDue = 2, unreadOrders = 3, patientsOnWard = 18 },
	},
	{
		index = 3,
		name = "Floor 3",
		ward = "Acute",
		nurse = { name = "R. Adeyemi", shift = "Day" },
		-- acute runs hot: more meds, tighter observation schedule
		nurseCounts = { medsDue = 6, medsOverdue = 2, checksDue = 5, unreadOrders = 4, patientsOnWard = 9 },
	},
}

Floors.ACUTE_INDEX = 3

-- Character height -> floor index, clamped to the building.
function Floors.fromY(y)
	local idx = math.floor(y / Floors.FLOOR_HEIGHT) + 1
	return math.clamp(idx, 1, #Floors.LIST)
end

function Floors.get(index)
	return Floors.LIST[math.clamp(index, 1, #Floors.LIST)]
end

-- The identity block the nurse station shows for a floor:
-- "J. Ellison — Ward B / Floor 2, Day shift".
function Floors.nurseIdentity(index)
	local f = Floors.get(index)
	return {
		name = f.nurse.name,
		ward = f.ward .. " / " .. f.name,
		shift = f.nurse.shift,
	}
end

function Floors.nurseCounts(index)
	return Floors.get(index).nurseCounts
end

return Floors
