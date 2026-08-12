--[[
	PsychServer
	---------------------------------------------------------------------------
	Receives every UI action as (actionId, context) over one RemoteEvent and
	keeps a ledger. The menus themselves hold no game state - they report a
	dotted id ("section.entry") and nothing else, exactly like the web
	components' onAction. Wire real behaviour by switching on the id here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = Instance.new("RemoteEvent")
remote.Name = "PsychAction"
remote.Parent = ReplicatedStorage

local ledger = {}

remote.OnServerEvent:Connect(function(player, actionId, context)
	if type(actionId) ~= "string" or #actionId > 128 then
		return
	end
	if context ~= nil and (type(context) ~= "string" or #context > 128) then
		return
	end
	table.insert(ledger, {
		at = os.clock(),
		player = player.Name,
		id = actionId,
		context = context,
	})
	print(("[PsychAction] %s -> %s%s"):format(
		player.Name,
		actionId,
		context and (" (" .. context .. ")") or ""
	))
end)
