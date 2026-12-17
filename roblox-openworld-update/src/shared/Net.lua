--[[
	Net.lua – Zentrale Remote-Registry. Der Server legt alle Remotes in
	ReplicatedStorage/OpenWorldRemotes an, Clients warten darauf.
	Jeder Remote wird serverseitig validiert (siehe Services) – der Client
	sendet nur Absichten, niemals Ergebnisse (Preise, Loot, Schaden).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local EVENTS = {
	"ProfileUpdated", -- S->C  Profil-Snapshot (Währungen, Rang, Claims)
	"Notify", -- S->C  Toast-Benachrichtigung
	"RankChanged", -- S->C  Rangaufstieg/-abstieg -> Animation
	"BossTelegraph", -- S->C  Attacke angekündigt (Form, Zeit)
	"BossImpact", -- S->C  Treffer-/Einschlag-VFX
	"BossCutscene", -- S->C  Intro / Phase2 / Defeat
	"BossReward", -- S->C  Beute nach Bosskill
	"Knockback", -- S->C  eigener Charakter wird gestoßen/gezogen
	"GolemLoot", -- S->C  Golem-Tagesloot erhalten
	"GolemRideInput", -- C->S  Reit-Eingabe (Throttle/Steer)
	"ChestOpened", -- S->C  Himmelsinsel-Truhe geöffnet
	"PvPRequestIncoming", -- S->C  jemand fordert dich heraus
	"PvPRequestState", -- S->C  Status deiner/einer Anfrage
	"PvPRespond", -- C->S  Annehmen/Ablehnen
	"PvPCancel", -- C->S  eigene Anfrage zurückziehen
	"TeleportBegin", -- S->C  Überblendung starten
	"TeleportArrived", -- S->C  Ziel erreicht, Überblendung beenden
	"TeleportGroundReady", -- C->S  Boden unter Spieler geladen
}

local FUNCTIONS = {
	"GetProfile", -- C->S  initiales Profil
	"PurchaseCards", -- C->S  (cardId, amount) -> Ergebnisse
	"ShopPurchase", -- C->S  (itemId) -> ok
	"GetLeaderboard", -- C->S  Ranked-Bestenliste
	"QRScan", -- C->S  (qrId) -> ok, Nachricht, Belohnung, gefunden, gesamt
	"QRStatus", -- C->S  -> gefunden, gesamt
}

local FOLDER_NAME = "OpenWorldRemotes"
local folder: Folder? = nil

local function ensureFolder(): Folder
	if folder then
		return folder
	end
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not f then
			f = Instance.new("Folder")
			f.Name = FOLDER_NAME
			f.Parent = ReplicatedStorage
		end
		for _, name in ipairs(EVENTS) do
			if not f:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = f
			end
		end
		for _, name in ipairs(FUNCTIONS) do
			if not f:FindFirstChild(name) then
				local r = Instance.new("RemoteFunction")
				r.Name = name
				r.Parent = f
			end
		end
		folder = f
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
	return folder :: Folder
end

function Net.Event(name: string): RemoteEvent
	local f = ensureFolder()
	return (f:FindFirstChild(name) or f:WaitForChild(name)) :: RemoteEvent
end

function Net.Function(name: string): RemoteFunction
	local f = ensureFolder()
	return (f:FindFirstChild(name) or f:WaitForChild(name)) :: RemoteFunction
end

function Net.Init()
	ensureFolder()
end

return Net
