--[[
	Installer.server.lua – EIN-KLICK-EINBAU
	Den kompletten Ordner "OpenWorldUpdate" in ServerScriptService ziehen. Fertig.
	Beim Serverstart verschiebt dieses Skript:
	  Shared          -> ReplicatedStorage.Shared
	  OpenWorldClient -> StarterPlayer.StarterPlayerScripts.OpenWorldClient
	Der Server-Teil (OpenWorldServer) bleibt hier in ServerScriptService und startet selbst.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local root = script.Parent

local shared = root:FindFirstChild("Shared")
if shared and not ReplicatedStorage:FindFirstChild("Shared") then
	shared.Parent = ReplicatedStorage
elseif shared then
	warn("[OpenWorldUpdate] ReplicatedStorage.Shared existiert bereits – vorhandene Version wird genutzt.")
end

local client = root:FindFirstChild("OpenWorldClient")
if client then
	local sps = StarterPlayer:WaitForChild("StarterPlayerScripts")
	-- Spieler, die schon da sind (z. B. Studio-Test), bekommen den Client sofort
	for _, p in ipairs(Players:GetPlayers()) do
		local ps = p:FindFirstChild("PlayerScripts")
		if ps and not ps:FindFirstChild("OpenWorldClient") then
			client:Clone().Parent = ps
		end
	end
	client.Parent = sps
end

print("[OpenWorldUpdate] Installiert.")
