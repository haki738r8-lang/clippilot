--[[
	Main.client.lua – Client-Bootstrap (StarterPlayerScripts/OpenWorldClient)
	Reihenfolge: Zustand/Netz zuerst, danach UI-Controller, zuletzt Welt-Effekte.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("OpenWorldRemotes", 30)

local Controllers = script.Parent:WaitForChild("Controllers")

-- Im RunenRift-Spiel (Host-Modus) nutzen wir NUR die Spiel-eigenen Menüs:
-- Karten werden im Rift-Markt gekauft, Ränge im RÄNGE-Fenster – keine Extra-Knöpfe/Fenster.
local hostMode = ReplicatedStorage:FindFirstChild("WeltDaten") ~= nil

local order = hostMode and {
	"ClientState",
	"MapController",
	"PvPRequestController",
	"BossController",
	"RigAnimationController",
	"WorldDetailController",
	"QRController",
} or {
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
	"WorldDetailController",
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

-- Karten-Öffnung, ausgelöst vom Rift-Markt (Bus-Ereignis "PlayCards")
task.spawn(function()
	local ok, err = pcall(function()
		local ClientState = require(Controllers:WaitForChild("ClientState"))
		local CardOpeningController = require(Controllers:WaitForChild("CardOpeningController"))
		ClientState.Bus.PlayCards.Event:Connect(function(cardId, results)
			if type(cardId) == "string" and type(results) == "table" then
				task.spawn(CardOpeningController.Play, cardId, results)
			end
		end)
	end)
	if not ok then
		warn("[OpenWorldClient] Karten-Öffnung nicht verfügbar:", err)
	end
end)

-- Hauptspiel: schräge Lichtbalken (Riesenschädel) auch clientseitig entfernen
if hostMode then
	task.spawn(function()
		local ok, BeamCleanup = pcall(require, ReplicatedStorage.Shared.Util.BeamCleanup)
		if not ok then
			return
		end
		local t0 = os.clock()
		while (workspace:GetAttribute("WeltFortschritt") or 0) < 1 and os.clock() - t0 < 180 do
			task.wait(1)
		end
		BeamCleanup.Run({ 3, 20, 60 })
	end)
end
