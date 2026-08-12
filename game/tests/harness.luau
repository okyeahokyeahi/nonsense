--[[
	tests/harness.luau  (a lune library, not a Roblox script)
	---------------------------------------------------------------------------
	Loads the game's Luau sources into a virtual DataModel and executes them
	with Roblox module semantics, headless:

	    - every dir with init.luau  -> a ModuleScript with children
	    - every other dir           -> a Folder
	    - every .luau file          -> a ModuleScript
	    - require(instance)         -> compiles and runs the file's source in
	                                   an environment where `script`, `game`
	                                   and the Roblox datatypes exist

	Events aren't implemented by lune; production code routes every connection
	through PsychUI.Create.connect, which records handlers in Create.registry.
	Tests fire them with Create.fire(instance, "Activated"), which is exactly
	what a click does in-game.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local task = require("@lune/task")

local Harness = {}

local Instance = roblox.Instance

-- WaitForChild has no scheduler headless; resolve immediately.
roblox.implementMethod("Instance", "WaitForChild", function(inst, name)
	local found = inst:FindFirstChild(name)
	if not found then
		error(("WaitForChild(%s): not present in the virtual tree"):format(tostring(name)))
	end
	return found
end)

----------------------------------------------------------------- fs -> tree --

local pathOf = {} -- ModuleScript -> file path

local function buildNode(diskPath, name)
	if fs.isDir(diskPath) then
		local initPath = diskPath .. "/init.luau"
		local node
		if fs.isFile(initPath) then
			node = Instance.new("ModuleScript")
			pathOf[node] = initPath
		elseif fs.isFile(diskPath .. "/init.client.luau") then
			node = Instance.new("LocalScript")
			pathOf[node] = diskPath .. "/init.client.luau"
		elseif fs.isFile(diskPath .. "/init.server.luau") then
			node = Instance.new("Script")
			pathOf[node] = diskPath .. "/init.server.luau"
		else
			node = Instance.new("Folder")
		end
		node.Name = name
		for _, entry in ipairs(fs.readDir(diskPath)) do
			if entry ~= "init.luau" and entry ~= "init.client.luau" and entry ~= "init.server.luau" then
				local child = buildNode(diskPath .. "/" .. entry, (entry:gsub("%.luau$", ""):gsub("%.client$", ""):gsub("%.server$", "")))
				if child then
					child.Parent = node
				end
			end
		end
		return node
	elseif diskPath:match("%.luau$") then
		local class = "ModuleScript"
		if diskPath:match("%.client%.luau$") then
			class = "LocalScript"
		elseif diskPath:match("%.server%.luau$") then
			class = "Script"
		end
		local node = Instance.new(class)
		node.Name = name
		pathOf[node] = diskPath
		return node
	end
	return nil
end

------------------------------------------------------------------- require --

local loaded = {} -- ModuleScript -> result
local env -- forward decl

local function customRequire(target)
	if type(target) == "string" then
		error("string require inside game sources is not supported: " .. target)
	end
	if loaded[target] ~= nil then
		return loaded[target]
	end
	local path = pathOf[target]
	assert(path, "require of an instance with no backing file: " .. tostring(target))
	local src = fs.readFile(path)
	local fn = luau.load(src, {
		debugName = path,
		environment = env(target),
		injectGlobals = true,
	})
	local result = fn()
	assert(result ~= nil, "module returned nil: " .. path)
	loaded[target] = result
	return result
end

local sharedGame = Instance.new("DataModel")

env = function(scriptInst)
	return {
		script = scriptInst,
		require = customRequire,
		game = sharedGame,
		task = task,
		-- Roblox datatypes lune keeps on its module rather than as globals
		Instance = roblox.Instance,
		Enum = roblox.Enum,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		Color3 = roblox.Color3,
		Rect = roblox.Rect,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		Font = roblox.Font,
		CFrame = roblox.CFrame,
	}
end

------------------------------------------------------------------ assemble --

-- Build PsychShared into ReplicatedStorage and return the pieces tests use.
function Harness.load(root)
	root = root or "game/src"
	local rs = sharedGame:GetService("ReplicatedStorage")
	local shared = buildNode(root .. "/shared", "PsychShared")
	shared.Parent = rs

	local clientNode = nil
	if fs.isDir(root .. "/client") then
		clientNode = buildNode(root .. "/client", "PsychClient")
		-- parked outside StarterPlayer; tests require menu modules directly
		clientNode.Parent = rs
	end

	local PsychUI = customRequire(shared:FindFirstChild("PsychUI"))
	local Tokens = customRequire(shared:FindFirstChild("Tokens"))

	return {
		game = sharedGame,
		shared = shared,
		client = clientNode,
		PsychUI = PsychUI,
		Tokens = Tokens,
		require = customRequire,
		newScreen = function()
			local sg = Instance.new("ScreenGui")
			sg.Name = "TestScreen"
			return sg
		end,
	}
end

----------------------------------------------------------------- test bits --

local passCount, failCount = 0, 0
local failures = {}

function Harness.check(label, ok, detail)
	if ok then
		passCount += 1
	else
		failCount += 1
		table.insert(failures, label .. (detail and (" -- " .. tostring(detail)) or ""))
		print("  FAIL " .. label .. (detail and (" -- " .. tostring(detail)) or ""))
	end
end

function Harness.finish(suiteName)
	print(("%s: %d passed, %d failed"):format(suiteName, passCount, failCount))
	if failCount > 0 then
		print("failures:")
		for _, f in ipairs(failures) do
			print("  - " .. f)
		end
		error(suiteName .. " failed", 0)
	end
end

return Harness
