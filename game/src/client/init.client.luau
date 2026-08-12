--[[
	PsychClient
	---------------------------------------------------------------------------
	Client bootstrap: one ScreenGui, then the dev harness takes over.
	See DevHarness/RoleSwitcher.luau for the scene's keys and rules.
]]

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen = Instance.new("ScreenGui")
screen.Name = "PsychUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true -- the terminal bars own the true top edge
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local RoleSwitcher = require(script.DevHarness.RoleSwitcher)
RoleSwitcher.start(screen)
