--[[
	Syntax lint. Run:  lune run game/tests/lint.luau
	Compiles every .luau under game/src with the real Luau parser (the same
	one Roblox runs), so anything that passes here parses in Studio. The
	cargo-built selene binary available in this container cannot parse Luau
	syntax (+=, type annotations), so this is the authoritative syntax gate.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local checked, failed = 0, {}

local function walk(dir)
	for _, entry in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			walk(path)
		elseif entry:match("%.luau$") then
			checked += 1
			local src = fs.readFile(path)
			local ok, err = pcall(function()
				luau.load(src, { debugName = path })
			end)
			if not ok then
				table.insert(failed, path .. "\n    " .. tostring(err):sub(1, 200))
			end
		end
	end
end

walk("game/src")
walk("game/tests")

if #failed > 0 then
	print(("lint: %d files checked, %d FAILED to parse:"):format(checked, #failed))
	for _, f in ipairs(failed) do
		print("  " .. f)
	end
	error("lint failed", 0)
end
print(("lint: %d files checked, all parse as Luau"):format(checked))
