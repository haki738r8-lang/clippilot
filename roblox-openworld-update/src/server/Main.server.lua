--[[
	Main.server.lua – Bootstrap aller Server-Systeme des Updates.
	Reihenfolge ist wichtig: Remotes -> Daten -> Bereinigung -> Welt -> Spawns.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Beim Einbau per Installer wird "Shared" erst nach ReplicatedStorage verschoben
ReplicatedStorage:WaitForChild("Shared")

local Net = require(ReplicatedStorage.Shared.Net)
Net.Init()

local Services = script.Parent.Services
local PlayerData = require(Services.PlayerData)
local Economy = require(Services.Economy)
local RankService = require(Services.RankService)
local CardService = require(Services.CardService)
local ShopService = require(Services.ShopService)
local TeleporterService = require(Services.TeleporterService)
local PvPRequestService = require(Services.PvPRequestService)
local WorldCleanup = require(Services.WorldCleanup)
local WorldBuilder = require(Services.WorldBuilder)
local BossService = require(Services.BossService)
local GolemService = require(Services.GolemService)
local TestWorldBuilder = require(Services.TestWorldBuilder)
local HostBridge = require(Services.HostBridge)
local IS_HOST = HostBridge.IsHost()

local function step(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(string.format("[OpenWorldUpdate] %s fehlgeschlagen: %s", name, tostring(err)))
	end
end

step("PlayerData", PlayerData.Init)
step("Economy", Economy.Init)
step("RankService", RankService.Init)
step("CardService", CardService.Init)
step("ShopService", ShopService.Init)
step("TeleporterService", TeleporterService.Init)
step("PvPRequestService", PvPRequestService.Init)

-- Eigene generierte Inhalte vor der Bereinigung schützen
local generated = workspace:FindFirstChild("OpenWorldGenerated") or Instance.new("Folder")
generated.Name = "OpenWorldGenerated"
generated.Parent = workspace

local function protectSpawnFolders()
	for _, name in ipairs({ "OpenWorldBosses", "SpawnGolems" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			WorldCleanup.Protect(f)
		end
	end
end

if IS_HOST then
	-- RunenRift: Fixes sind direkt im Haupt-Script eingebaut, keine Heuristik-Bereinigung
	-- (würde sonst eure Hub-Deko anfassen). Lobby-Portale bleiben eure eigenen.
	-- Neue Biom-Bosse (Duneshard Warden, Quetzalstone Warden, Pyroclad Crusher) + Schlucht & Himmelsinseln.
	-- Die alten Update-Golems bleiben entfernt.
	local G: any = _G
	G.OpenWorldPvPAnfrage = function(from: Player, to: Player)
		PvPRequestService.Send(from, to)
	end
	local QRService = require(Services.QRService)
	step("QR-Schatzsuche", QRService.Init)
	task.spawn(function()
		HostBridge.WaitForWorld()
		step("QR-Schilder", QRService.Build)
		step("Schlucht & Himmelsinseln", require(Services.WorldBuilder).BuildCanyonAndIslands)
		step("Boss-Arenen (flache Kampfplätze)", require(Services.BossArena).Prepare)
		step("BossService", BossService.Init)
		protectSpawnFolders()
		step("Boss-Kampf-Brücke", function()
			HostBridge.InstallCombatHook(BossService)
		end)
		step("Boss-Spawns", BossService.Start)
		print("[OpenWorldUpdate] Offene Welt bereit: Bosse, Schlucht und Himmelsinseln aktiv.")
		require(game:GetService("ReplicatedStorage").Shared.Util.BeamCleanup).Run()
	end)
else
	WorldCleanup.Protect(generated)
	step("WorldCleanup", WorldCleanup.Init)

	-- Nur in der mitgelieferten Testwelt: Map gestalten (in eurem Spiel passiert nichts)
	local testFolder = workspace:FindFirstChild("Testwelt")
	if testFolder then
		WorldCleanup.Protect(testFolder)
	end
	step("TestWorldBuilder", TestWorldBuilder.Init)

	step("WorldBuilder", WorldBuilder.Init)
	step("BossService", BossService.Init)
	step("GolemService", GolemService.Init)
	protectSpawnFolders()
	step("Boss-Spawns", BossService.Start)
	step("Golem-Spawns", GolemService.Start)
end

-- Öffentliche API für bestehende Systeme (z. B. euer Kampf-/PvP-System)
-- Bewusst kein _G – ModuleScripts direkt requiren:
-- require(ServerScriptService.OpenWorldServer.Services.BossService).DamageBoss(player, bossModel, amount)
-- require(ServerScriptService.OpenWorldServer.Services.RankService).AddPoints(player, 35)

print("[OpenWorldUpdate] Server bereit.")
