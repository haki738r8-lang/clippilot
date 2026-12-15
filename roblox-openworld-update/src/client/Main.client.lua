--[[
	Main.client.lua – Client-Bootstrap (StarterPlayerScripts/OpenWorldClient)
	Reihenfolge: Zustand/Netz zuerst, danach UI-Controller, zuletzt Welt-Effekte.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("OpenWorldRemotes", 30)

local Controllers = script.Parent:WaitForChild("Controllers")

local order = {
	"ClientState",
	"UiCleanupController",
	"TeleportController",
	"HudController",
	"ShopController",
	"RankController",
	"MapController",
	"PvPRequestController",
	"BossController",
	"GolemController",
	"RigAnimationController",
}

for _, name in ipairs(order) do
	local module = Controllers:FindFirstChild(name)
	if not module then
		warn("[OpenWorldClient] Controller fehlt:", name)
		continue
	end
	local ok, err = pcall(function()
		local controller = require(module)
		if controller.Init then
			controller.Init()
		end
	end)
	if not ok then
		warn("[OpenWorldClient] Init fehlgeschlagen:", name, err)
	end
end
