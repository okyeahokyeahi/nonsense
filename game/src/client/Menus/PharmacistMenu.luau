--[[
	PharmacistMenu.luau
	---------------------------------------------------------------------------
	Port of pharmacist-menu.tsx - the PHARMACIST's terminal. Same station-bar
	geometry as the clinical terminals. Accent: lime.

	WHY LIME: the green pharmacy cross. It is the one role in the building
	with a real-world colour of its own, so it gets used.

	THE AXIS IS THE VETO
	---------------------------------------------------------------------------
	Every other role in the game ADDS something. The psychiatrist writes an
	order, the nurse administers it, the therapist runs a session, security
	moves a body, administration spends money.

	The pharmacist does none of that. The pharmacist sits between the
	prescriber and the person swallowing the tablet and can STOP things. The
	verb is not "do" - it is "clear", "query" or "refuse". So the terminal is
	built as a queue with exactly three exits, and every screening item
	leaves by one of them:

	    clear    it is safe, it goes ahead
	    query    something is wrong, prescriber must answer before it moves
	    refuse   it does not leave this room, and you say why in writing

	Nothing else in the game has a tri-state outcome, and it is the shape of
	the role: you are a gate, not a source. Entries carry `outcome`, and it
	renders as a mono band verb - readable without opening anything.

	THE ONLY UPWARD VETO IN THE BUILDING
	---------------------------------------------------------------------------
	A pharmacist can refuse a consultant psychiatrist's prescription. That is
	the single place in the whole authority structure where a role can
	hard-stop someone senior to it, and it is real - a professional
	obligation, not a courtesy. Entries that can do this are marked `blocks`
	and wear a lime "stops psych" band; it is worth making a noise about,
	because a player who does not notice it will misunderstand the role.

	    prescribing       psychiatrist owns  ->  pharmacist can REFUSE it
	    administration    nursing owns       ->  pharmacist reads what was given
	    diagnosis         psychiatrist owns  ->  pharmacist: locked

	THE ARITHMETIC OBLIGATION
	---------------------------------------------------------------------------
	Every other role's urgent counter is a queue length - how many things are
	waiting. The pharmacist's is a DIFFERENCE THAT MUST BE ZERO: the
	controlled drug register balance. Two numbers, physical stock and
	recorded stock, and a discrepancy is a legal event rather than a clinical
	one. Nobody gets hurt when it is wrong; somebody gets investigated.

	So this terminal carries two counters with different temperatures:
	    interactions   clinical harm, red, act now
	    cd balance     legal exposure, amber, and it never resolves itself
	The CD tone rule is therefore `~= 0`, not `> 0` - a register that reads
	minus one is exactly as reportable as one that reads plus one.

	mount(props): parent, pharmacist { name, scope, independent }, counts,
	onAction(dottedId). Returns the Terminal handle { destroy, ... }.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Theme = UI.Theme

local M = {}

-- Bands are the mono squared stamps, not the rounded count chips - a verb,
-- not a number.
local BAND = { mono = true, radius = 3 }

-- The outcome band: three exits from the queue, rendered as a verb rather
-- than a count, because this is the shape of the role and it should be
-- readable without opening anything. Theme tone hues at the washed band
-- alphas (border /70, bg /40, text /90).
local OUTCOME_BANDS = {
	clear = {
		border = Theme.toneChip.good.border,
		borderT = 0.3,
		bg = Theme.toneChip.good.bg,
		bgT = 0.6,
		text = Theme.toneChip.good.text,
		textT = 0.1,
	},
	query = {
		border = Theme.toneChip.warn.border,
		borderT = 0.3,
		bg = Theme.toneChip.warn.bg,
		bgT = 0.6,
		text = Theme.toneChip.warn.text,
		textT = 0.1,
	},
	refuse = {
		border = Theme.toneChip.crit.border,
		borderT = 0.3,
		bg = Theme.toneChip.crit.bg,
		bgT = 0.6,
		text = Theme.toneChip.crit.text,
		textT = 0.1,
	},
}

-- Marks the only upward veto in the building. The pharmacist's own lime
-- family (lime-800/70, lime-950/40, lime-300/90 - Theme does not name these)
-- so it reads as this role's power, never as a severity.
local STOPS_PSYCH = {
	border = Color3.fromHex("#3f6212"),
	borderT = 0.3,
	bg = Color3.fromHex("#1a2e05"),
	bgT = 0.6,
	text = Color3.fromHex("#bef264"),
	textT = 0.1,
}

-- An omitted count means NO chip, never a "0".
local function n(v)
	return v ~= nil and tostring(v) or nil
end

------------------------------------------------------------- menu content ----

local function buildNav(c)
	return {
		{
			id = "screen",
			label = "Screening",
			badge = n(c.screening),
			tone = (c.interactions or 0) > 0 and "crit" or ((c.screening or 0) > 0 and "warn" or nil),
			columns = {
				{
					title = "The queue",
					entries = {
						{
							id = "screen.new",
							label = "New prescriptions",
							description = "Written by psychiatry, not yet checked",
							icon = "ClipboardCheck",
							badge = n(c.screening),
							tone = "warn",
						},
						{
							id = "screen.interactions",
							label = "Interactions flagged",
							description = "Two drugs that should not meet",
							icon = "TriangleAlert",
							badge = n(c.interactions),
							tone = "crit",
						},
						{
							id = "screen.dose",
							label = "Dose verification",
							description = "Above BNF maximum, or wrong for their weight",
							icon = "Scale",
							tone = "warn",
						},
						{
							id = "screen.allergy",
							label = "Allergy cross-check",
							description = "Against what is actually recorded for them",
							icon = "FileWarning",
							tone = "crit",
						},
					},
				},
				{
					title = "Three ways out",
					entries = {
						{
							id = "screen.clear",
							label = "Clear it",
							description = "Safe as written. Nursing can give it",
							icon = "ShieldCheck",
							outcome = "clear",
							tone = "good",
						},
						{
							id = "screen.query",
							label = "Query it",
							description = "Held until the prescriber answers you",
							icon = "HelpCircle",
							outcome = "query",
							tone = "warn",
							blocks = true,
						},
						{
							id = "screen.refuse",
							label = "Refuse to dispense",
							description = "It does not leave. State your reasons in writing",
							icon = "Ban",
							outcome = "refuse",
							tone = "crit",
							weighty = true,
							blocks = true,
						},
					},
				},
				{
					title = "Context you read",
					entries = {
						{
							id = "screen.given",
							label = "What was actually given",
							description = "Nursing records it - you check it matches",
							icon = "Eye",
							readOnly = true,
						},
						{
							id = "screen.diagnosis",
							label = "Working diagnosis",
							description = "Psychiatry owns it. Explains the choice, not yours",
							icon = "Lock",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "dispense",
			label = "Dispense",
			badge = n(c.ttoDue),
			columns = {
				{
					title = "Supply",
					entries = {
						{
							id = "dispense.ward",
							label = "Ward supply",
							description = "Top up the clinic room for the week",
							icon = "Package",
						},
						{
							id = "dispense.named",
							label = "Named patient supply",
							description = "Dispensed for one person, labelled for them",
							icon = "PackageCheck",
						},
						{
							id = "dispense.tto",
							label = "Discharge medication",
							description = "To take out - the last thing before they leave",
							icon = "Truck",
							badge = n(c.ttoDue),
							tone = (c.ttoDue or 0) > 0 and "warn" or nil,
						},
						{
							id = "dispense.depot",
							label = "Depot injection",
							description = "Prepare it. Nursing gives it",
							icon = "Syringe",
						},
					},
				},
				{
					title = "Special cases",
					entries = {
						{
							id = "dispense.unlicensed",
							label = "Unlicensed or off-label",
							description = "Needs a written justification on file",
							icon = "FileWarning",
							badge = n(c.unlicensed),
							weighty = true,
						},
						{
							id = "dispense.compound",
							label = "Compound a liquid",
							description = "For someone who will not take tablets",
							icon = "FlaskConical",
						},
						{
							id = "dispense.covert",
							label = "Covert administration",
							description = "Hidden in food. Needs a best-interests decision",
							icon = "Ban",
							tone = "crit",
							weighty = true,
							blocks = true,
						},
					},
				},
			},
		},

		{
			id = "cd",
			label = "Controlled drugs",
			badge = n(c.cdDiscrepancy),
			-- The difference must be ZERO. Any non-zero balance - either sign -
			-- is a legal event, so the rule is ~= 0, never > 0.
			tone = (c.cdDiscrepancy or 0) ~= 0 and "crit" or "good",
			columns = {
				{
					title = "The register must balance",
					entries = {
						{
							id = "cd.balance",
							label = "Reconcile the register",
							description = "Physical count against recorded count",
							icon = "Calculator",
							badge = n(c.cdDiscrepancy),
							tone = (c.cdDiscrepancy or 0) ~= 0 and "crit" or "good",
							weighty = true,
						},
						{
							id = "cd.discrepancy",
							label = "Report a discrepancy",
							description = "Legally reportable. Not a clinical incident",
							icon = "ScrollText",
							tone = "crit",
							weighty = true,
						},
						{
							id = "cd.witness",
							label = "Witness a destruction",
							description = "Two signatures, or it did not happen",
							icon = "Users",
							weighty = true,
						},
					},
				},
				{
					title = "Movement",
					entries = {
						{
							id = "cd.receive",
							label = "Receive a delivery",
							description = "Sign it in, count it in front of the driver",
							icon = "Truck",
						},
						{
							id = "cd.transfer",
							label = "Transfer between wards",
							description = "Both registers have to agree afterwards",
							icon = "ArrowRightLeft",
							weighty = true,
						},
						{
							id = "cd.access",
							label = "CD cupboard access",
							description = "Who holds the key, and when they opened it",
							icon = "Lock",
						},
					},
				},
			},
		},

		{
			id = "stock",
			label = "Stock",
			badge = n(c.outOfStock),
			tone = (c.outOfStock or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Shelves",
					entries = {
						{
							id = "stock.levels",
							label = "Stock levels",
							description = "Everything held, and how long it lasts",
							icon = "Boxes",
						},
						{
							id = "stock.out",
							label = "Out of stock",
							description = "Someone will not get a dose because of this",
							icon = "Ban",
							badge = n(c.outOfStock),
							tone = "warn",
						},
						{
							id = "stock.expiring",
							label = "Expiring soon",
							description = "Use it, move it, or destroy it",
							icon = "Thermometer",
							badge = n(c.expiring),
						},
						{
							id = "stock.order",
							label = "Place an order",
							description = "Administration sees the cost of this",
							icon = "Truck",
						},
					},
				},
				{
					title = "Conditions",
					entries = {
						{
							id = "stock.fridge",
							label = "Fridge temperature log",
							description = "Out of range for an hour ruins the contents",
							icon = "Snowflake",
							tone = "warn",
						},
						{
							id = "stock.recall",
							label = "Manufacturer recall",
							description = "Pull it off every ward today",
							icon = "FileWarning",
							tone = "crit",
							weighty = true,
						},
					},
				},
			},
		},

		{
			id = "review",
			label = "Review",
			columns = {
				{
					title = "Clinical pharmacy",
					entries = {
						{
							id = "review.roundup",
							label = "Medication review",
							description = "Walk the ward, read every chart",
							icon = "ClipboardCheck",
						},
						{
							id = "review.polypharmacy",
							label = "Polypharmacy check",
							description = "Six drugs where three would do",
							icon = "Pill",
							tone = "warn",
						},
						{
							id = "review.highdose",
							label = "High-dose antipsychotic",
							description = "Above licensed limits - needs monitoring in place",
							icon = "TriangleAlert",
							tone = "crit",
							blocks = true,
						},
						{
							id = "review.deprescribe",
							label = "Recommend stopping",
							description = "You recommend. Psychiatry decides",
							icon = "ArrowRightLeft",
						},
					},
				},
				{
					title = "Reference",
					entries = {
						{
							id = "review.formulary",
							label = "Formulary",
							description = "What this facility is allowed to hold",
							icon = "BookOpen",
						},
						{
							id = "review.advice",
							label = "Give advice",
							description = "A nurse or doctor asked you a question",
							icon = "HelpCircle",
						},
						{
							id = "review.counsel",
							label = "Counsel a patient",
							description = "Explain their own medication to them",
							icon = "Users",
						},
					},
				},
			},
		},
	}
end

-- Render the veto vocabulary: `outcome` becomes its exit-verb band and
-- `blocks` becomes the "stops psych" band, in that order, on the label line.
local function renderVeto(nav)
	for _, item in ipairs(nav) do
		for _, col in ipairs(item.columns or {}) do
			for _, entry in ipairs(col.entries) do
				local pills = {}
				if entry.outcome then
					table.insert(pills, { text = entry.outcome, style = OUTCOME_BANDS[entry.outcome], opts = BAND })
				end
				if entry.blocks then
					table.insert(pills, { text = "stops psych", style = STOPS_PSYCH, opts = BAND })
				end
				if #pills > 0 then
					entry.pills = pills
				end
			end
		end
	end
	return nav
end

------------------------------------------------------------------- module ----

function M.mount(props)
	props = props or {}
	local pharmacist = props.pharmacist or {}

	local pills = {}
	if pharmacist.scope then
		table.insert(pills, { text = pharmacist.scope })
	end
	if pharmacist.independent then
		-- Independent prescriber: can adjust within an agreed protocol.
		table.insert(pills, { text = "independent prescriber", style = "accent" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "PharmacistMenu",
		accent = Tokens.ROLES.pharmacist.color,
		identity = { icon = "Pill", title = Tokens.ROLES.pharmacist.label, pills = pills },
		signedIn = {
			name = pharmacist.name or "Pharmacist",
			subtitle = "Can refuse a consultant",
			icon = "FlaskConical",
		},
		nav = renderVeto(buildNav(props.counts or {})),
		onAction = props.onAction,
	})
end

-- The values the demo scene uses (the web usage example).
function M.demo()
	return {
		pharmacist = { name = "S. Duarte", scope = "Mental health", independent = true },
		counts = {
			screening = 7,
			interactions = 2,
			cdDiscrepancy = 1,
			outOfStock = 2,
			ttoDue = 3,
			unlicensed = 1,
			expiring = 4,
		},
	}
end

return M
