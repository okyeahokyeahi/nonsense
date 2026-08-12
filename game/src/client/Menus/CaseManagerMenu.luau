--[[
	CaseManagerMenu.luau
	---------------------------------------------------------------------------
	Port of case-manager-menu.tsx - the CASE MANAGER's terminal. Same
	station-bar geometry as the clinical terminals. Accent: pink.

	THE AXIS IS THE EXIT
	---------------------------------------------------------------------------
	Every other terminal in the building optimises what happens INSIDE it.
	The nurse gets through the shift, the psychiatrist gets the diagnosis
	right, the pharmacist keeps the drugs safe, security keeps the doors
	shut.

	The case manager's entire job is getting people OUT. And the thing that
	makes the role interesting is that the blocker is almost never clinical.
	People sit in psychiatric beds, well enough to leave, for months,
	because:

	    housing     there is nowhere for them to live
	    funding     nobody will pay for the placement
	    placement   the right kind of placement does not exist near here
	    family      the people they lived with will not take them back
	    court       a legal process has not finished

	None of those are fixable from inside the facility. So this is the only
	terminal whose work is mostly CHASING other organisations, and entries
	carry a `blocker` tag naming what is actually in the way, plus an
	`external` mark for work that lives outside the building entirely. A
	player looking at this menu should feel the difference between a problem
	they can solve and a problem they can only phone somebody about.

	THE COUNTER MEASURES A FAILURE OUTSIDE THE BUILDING
	---------------------------------------------------------------------------
	DELAYED DISCHARGE - people who are clinically ready to leave and cannot.
	Reported in BED-DAYS, because that is how it is really measured, and
	because bed-days convert to money, which lands on administration's
	budget. It is the one counter in the game that is nobody in the
	building's fault and still everybody in the building's problem.

	WHAT THIS ROLE CANNOT DO
	---------------------------------------------------------------------------
	    fit for discharge   psychiatrist declares  ->  case manager: locked
	    care plan           psychiatrist owns      ->  case manager: locked
	    medication          psychiatrist owns      ->  not present
	    the discharge date  case manager PROPOSES, psychiatry signs

	So the shape is: you cannot say someone is well, and you cannot make the
	outside world ready. You work in the gap between those two facts.

	mount(props): parent, worker { name, team, caseloadFull }, counts,
	onAction(dottedId). Returns the Terminal handle { destroy, ... }.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Theme = UI.Theme

local M = {}

-- Bands are the mono squared stamps, not the rounded count chips - a kind of
-- obstacle, not a number.
local BAND = { mono = true, radius = 3 }

-- The blocker tag names what is in the way. Deliberately NOT tone-coloured
-- by severity - a blocker is not more or less urgent, it is a different KIND
-- of obstacle, so they all read at the same weight, in the case manager's
-- own pink (pink-900/70, -950/40, -300/90 - Theme does not name these).
local BLOCKER_STYLE = {
	border = Color3.fromHex("#831843"),
	borderT = 0.3,
	bg = Color3.fromHex("#500724"),
	bgT = 0.6,
	text = Color3.fromHex("#f9a8d4"),
	textT = 0.1,
}

-- `clinical` reads "needs psych": the one blocker that lives inside the
-- building, and even that one belongs to somebody else.
local BLOCKER_LABEL = {
	housing = "housing",
	funding = "funding",
	placement = "placement",
	family = "family",
	court = "court",
	clinical = "needs psych",
}

-- Marks work that lives outside the building, where you have no authority.
-- Washed almost to nothing (white/12 border, white/3 bg, white/40 text):
-- outside is the default state of this job, not an alarm.
local EXTERNAL_STYLE = {
	border = Theme.WHITE,
	borderT = 0.88,
	bg = Theme.WHITE,
	bgT = 0.97,
	text = Theme.WHITE,
	textT = Theme.whiteT(40),
}

-- An omitted count means NO chip, never a "0".
local function n(v)
	return v ~= nil and tostring(v) or nil
end

------------------------------------------------------------- menu content ----

local function buildNav(c)
	return {
		{
			id = "caseload",
			label = "Caseload",
			badge = n(c.clients),
			columns = {
				{
					title = "My people",
					entries = {
						{
							id = "caseload.list",
							label = "Active cases",
							description = "Everyone you are coordinating",
							icon = "Users",
							badge = n(c.clients),
						},
						{
							id = "caseload.new",
							label = "New referrals",
							description = "Admitted, not yet allocated to anyone",
							icon = "Inbox",
							badge = n(c.newReferrals),
							tone = "warn",
						},
						{
							id = "caseload.longstay",
							label = "Long stay",
							description = "Here over six months. Ask why, monthly",
							icon = "Hourglass",
							tone = "warn",
						},
					},
				},
				{
					title = "Clinical picture",
					entries = {
						{
							id = "caseload.fit",
							label = "Fit for discharge",
							description = "Psychiatry declares this. You cannot",
							icon = "Lock",
							readOnly = true,
						},
						{
							id = "caseload.plan",
							label = "Care plan",
							description = "Authored by psychiatry - you contribute the outside",
							icon = "FileText",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "discharge",
			label = "Discharge",
			badge = n(c.delayedDischarges),
			tone = (c.delayedDischarges or 0) > 0 and "crit" or nil,
			columns = {
				{
					title = "Ready and stuck",
					entries = {
						{
							id = "discharge.delayed",
							label = "Delayed discharges",
							description = "Well enough to go. Nowhere to go",
							icon = "DoorOpen",
							badge = n(c.delayedDischarges),
							tone = "crit",
						},
						{
							id = "discharge.beddays",
							label = "Bed-days lost",
							description = "The number administration sees as money",
							icon = "TrendingUp",
							badge = n(c.bedDaysLost),
							tone = "crit",
						},
						{
							id = "discharge.blockers",
							label = "Blocker breakdown",
							description = "What is in the way, case by case",
							icon = "ClipboardList",
						},
					},
				},
				{
					title = "Move it forward",
					entries = {
						{
							id = "discharge.plan",
							label = "Draft a discharge plan",
							description = "Where they go, who sees them, what day",
							icon = "Calendar",
						},
						{
							id = "discharge.propose",
							label = "Propose a date",
							description = "You propose. Psychiatry signs it off",
							icon = "Send",
							blocker = "clinical",
						},
						{
							id = "discharge.aftercare",
							label = "Aftercare arrangements",
							description = "A legal duty once they leave, not a nice-to-have",
							icon = "HeartHandshake",
							weighty = true,
						},
						{
							id = "discharge.transport",
							label = "Book transport",
							description = "Getting them there is also your job",
							icon = "Bus",
						},
					},
				},
			},
		},

		{
			id = "housing",
			label = "Housing & money",
			-- The one badge that is a SUM, and (unlike every other counter) it
			-- always renders - the addition yields a number even when both
			-- inputs are omitted, exactly as the web component behaved.
			badge = n((c.awaitingHousing or 0) + (c.awaitingFunding or 0)),
			tone = (c.awaitingHousing or 0) + (c.awaitingFunding or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Somewhere to live",
					entries = {
						{
							id = "housing.search",
							label = "Find accommodation",
							description = "Supported, shared, or their own front door",
							icon = "Home",
							badge = n(c.awaitingHousing),
							blocker = "housing",
							external = true,
						},
						{
							id = "housing.placement",
							label = "Residential placement",
							description = "Higher support. Waiting lists are long",
							icon = "Building2",
							blocker = "placement",
							external = true,
						},
						{
							id = "housing.tenancy",
							label = "Protect their tenancy",
							description = "They still have a flat. Do not let them lose it",
							icon = "MapPin",
							tone = "warn",
						},
						{
							id = "housing.homeless",
							label = "Homelessness referral",
							description = "No fixed address on admission",
							icon = "TriangleAlert",
							tone = "crit",
							blocker = "housing",
							external = true,
						},
					},
				},
				{
					title = "Somebody has to pay",
					entries = {
						{
							id = "housing.funding",
							label = "Apply for funding",
							description = "A placement nobody funds is not a placement",
							icon = "Banknote",
							badge = n(c.awaitingFunding),
							blocker = "funding",
							external = true,
							weighty = true,
						},
						{
							id = "housing.benefits",
							label = "Benefits and claims",
							description = "Stopped on admission. Restart before discharge",
							icon = "Wallet",
							external = true,
						},
						{
							id = "housing.appeal",
							label = "Appeal a refusal",
							description = "They said no. Say why they are wrong",
							icon = "Coins",
							blocker = "funding",
							external = true,
						},
						{
							id = "housing.debt",
							label = "Debt and arrears",
							description = "What accumulated while they were in here",
							icon = "FileText",
						},
					},
				},
			},
		},

		{
			id = "community",
			label = "Community",
			columns = {
				{
					title = "Who picks them up",
					entries = {
						{
							id = "community.cmht",
							label = "Community team handover",
							description = "The team that holds them after discharge",
							icon = "Users",
							external = true,
						},
						{
							id = "community.gp",
							label = "Register with a GP",
							description = "Physical health does not stop at the door",
							icon = "UserPlus",
							external = true,
						},
						{
							id = "community.crisis",
							label = "Crisis plan",
							description = "What they do at 3am in six weeks' time",
							icon = "Phone",
							weighty = true,
						},
					},
				},
				{
					title = "Life outside",
					entries = {
						{
							id = "community.work",
							label = "Employment and study",
							description = "A job held open, or a course to go back to",
							icon = "Briefcase",
							external = true,
						},
						{
							id = "community.daysupport",
							label = "Day services",
							description = "Somewhere to be, so the flat is not the only place",
							icon = "MapPin",
							external = true,
						},
						{
							id = "community.followup",
							label = "Follow-up within 72 hours",
							description = "The highest-risk window after any discharge",
							icon = "Clock",
							tone = "crit",
							weighty = true,
						},
					},
				},
			},
		},

		{
			id = "legal",
			label = "Legal & family",
			badge = n(c.tribunals),
			tone = (c.tribunals or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Process",
					entries = {
						{
							id = "legal.tribunal",
							label = "Tribunal",
							description = "They are appealing their detention",
							icon = "Gavel",
							badge = n(c.tribunals),
							blocker = "court",
							external = true,
							weighty = true,
						},
						{
							id = "legal.advocate",
							label = "Arrange an advocate",
							description = "Someone whose only job is their side of it",
							icon = "Scale",
							external = true,
						},
						{
							id = "legal.court",
							label = "Court proceedings",
							description = "Criminal or family matters, running in parallel",
							icon = "Landmark",
							blocker = "court",
							external = true,
						},
						{
							id = "legal.deputy",
							label = "Finances and deputyship",
							description = "Who signs when they cannot",
							icon = "Coins",
							weighty = true,
						},
					},
				},
				{
					title = "The people around them",
					entries = {
						{
							id = "legal.family",
							label = "Family liaison",
							description = "Keep them informed, within what is permitted",
							icon = "HeartHandshake",
						},
						{
							id = "legal.carer",
							label = "Carer's assessment",
							description = "The person doing the caring needs support too",
							icon = "Users",
							external = true,
						},
						{
							id = "legal.refusal",
							label = "Family will not take them",
							description = "A common blocker, and never a quick conversation",
							icon = "Home",
							blocker = "family",
							tone = "warn",
						},
						{
							id = "legal.children",
							label = "Dependent children",
							description = "Who is looking after them right now",
							icon = "TriangleAlert",
							tone = "crit",
							external = true,
							weighty = true,
						},
					},
				},
			},
		},
	}
end

-- Render the exit axis: `blocker` becomes its named band, `external` becomes
-- the washed "outside" band, in that order, on the label line.
local function renderBlockers(nav)
	for _, item in ipairs(nav) do
		for _, col in ipairs(item.columns or {}) do
			for _, entry in ipairs(col.entries) do
				local pills = {}
				if entry.blocker then
					table.insert(pills, { text = BLOCKER_LABEL[entry.blocker], style = BLOCKER_STYLE, opts = BAND })
				end
				if entry.external then
					table.insert(pills, { text = "outside", style = EXTERNAL_STYLE, opts = BAND })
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
	local worker = props.worker or {}

	local pills = {}
	if worker.team then
		table.insert(pills, { text = worker.team })
	end
	if worker.caseloadFull then
		table.insert(pills, { text = "at capacity", style = "warn" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "CaseManagerMenu",
		accent = Tokens.ROLES.caseManager.color,
		identity = { icon = "DoorOpen", title = Tokens.ROLES.caseManager.label, pills = pills },
		signedIn = {
			name = worker.name or "Case manager",
			subtitle = "Works the outside",
			icon = "Send",
		},
		nav = renderBlockers(buildNav(props.counts or {})),
		onAction = props.onAction,
	})
end

-- The values the demo scene uses (the web usage example).
function M.demo()
	return {
		worker = { name = "P. Okonjo", team = "Community links" },
		counts = {
			clients = 19,
			delayedDischarges = 4,
			bedDaysLost = 112,
			awaitingFunding = 2,
			awaitingHousing = 3,
			tribunals = 2,
			newReferrals = 3,
		},
	}
end

return M
