--[[
	PlayerData.lua – Sichere Speicherung (DataStore) mit Session-Lock,
	Retry/Backoff, Autosave, BindToClose und Schema-Migration.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local PlayerData = {}

local STORE_NAME = "OpenWorldUpdate_Profiles_v1"
local SCHEMA_VERSION = 1
local AUTOSAVE_INTERVAL = 60
local LOCK_EXPIRE = 1800 -- Sekunden: verwaiste Locks (Server-Crash) werden danach übernommen
local MAX_RETRIES = 5

local DEFAULT_PROFILE = {
	Version = SCHEMA_VERSION,
	Coins = 500,
	Gems = 10,
	XP = 0,
	RankPoints = 0,
	Items = {}, -- [itemId] = Anzahl
	GolemClaims = {}, -- [golemId] = "YYYY-MM-DD"
	GolemBlessing = "", -- Tag der letzten Runensegnung
	ChestClaims = {}, -- [chestId] = unix-Zeit
	BossKills = {}, -- [bossId] = Anzahl
	Boosts = {}, -- [stat] = { Multiplier, Expires }
	Stats = { CardsOpened = 0, PvPWins = 0 },
}

local store = nil
local okStore, storeErr = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not okStore then
	warn("[PlayerData] DataStore nicht verfügbar (Studio ohne API-Zugriff?):", storeErr)
end

local profiles: { [Player]: { [string]: any } } = {}
local loadedEvent = Instance.new("BindableEvent")
local changedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event -- (player, profile)
PlayerData.Changed = changedEvent.Event -- (player, profile)

local function deepCopy(t)
	local c = {}
	for k, v in pairs(t) do
		c[k] = type(v) == "table" and deepCopy(v) or v
	end
	return c
end

local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = type(v) == "table" and deepCopy(v) or v
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function migrate(data)
	data.Version = data.Version or 0
	-- Beispiel für spätere Migrationen:
	-- if data.Version < 2 then ... data.Version = 2 end
	data.Version = SCHEMA_VERSION
	return data
end

local IS_STUDIO = game:GetService("RunService"):IsStudio()
local studioOffline = false -- Studio ohne API-Zugriff: Daten nur im Speicher

local function withRetries(fn)
	local delay = 1
	for attempt = 1, MAX_RETRIES do
		if studioOffline then
			return false, nil
		end
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		local msg = tostring(result)
		if IS_STUDIO and (msg:find("StudioAccessToApisNotAllowed") or msg:find("API Services") or msg:find("not allowed")) then
			studioOffline = true
			warn("[PlayerData] Studio ohne API-Zugriff: Testdaten werden NICHT gespeichert (Game Settings > Security > Enable Studio Access to API Services).")
			return false, nil
		end
		warn(string.format("[PlayerData] Versuch %d fehlgeschlagen: %s", attempt, msg))
		if attempt < MAX_RETRIES then
			task.wait(delay)
			delay = math.min(delay * 2, 16)
		end
	end
	return false, nil
end

local function key(player: Player)
	return "Player_" .. player.UserId
end

local function loadProfile(player: Player)
	if not store then
		local p = deepCopy(DEFAULT_PROFILE)
		return p
	end
	-- In Studio immer dieselbe Kennung: sonst sperrt ein abgebrochener Test den nächsten aus
	local jobId = game.JobId ~= "" and game.JobId or "Studio"
	for _ = 1, 6 do
		local lockedElsewhere = false
		local ok, data = withRetries(function()
			return store:UpdateAsync(key(player), function(old)
				lockedElsewhere = false
				old = old or deepCopy(DEFAULT_PROFILE)
				local lock = old._lock
				if lock and lock.JobId ~= jobId and os.time() - (lock.Time or 0) < LOCK_EXPIRE then
					lockedElsewhere = true
					return nil -- nicht schreiben
				end
				old._lock = { JobId = jobId, Time = os.time() }
				return old
			end)
		end)
		if not ok then
			return nil
		end
		if not lockedElsewhere and data then
			data._lock = nil
			reconcile(data, DEFAULT_PROFILE)
			return migrate(data)
		end
		-- anderer Server hält noch das Profil (z. B. Serverwechsel): kurz warten
		task.wait(5)
		if not player.Parent then
			return nil
		end
	end
	return nil
end

local noSave = {}
local dirty = {}
local function saveProfile(player: Player, release: boolean)
	local profile = profiles[player]
	if not profile or not store or studioOffline then
		return true
	end
	if noSave[player] then
		return false
	end
	dirty[player] = nil
	local jobId = game.JobId ~= "" and game.JobId or "Studio"
	local snapshot = deepCopy(profile)
	local ok = withRetries(function()
		store:UpdateAsync(key(player), function(old)
			if old and old._lock and old._lock.JobId ~= jobId and game.JobId ~= "" then
				-- Profil wurde von anderem Server übernommen: nicht überschreiben
				return nil
			end
			snapshot._lock = (not release) and { JobId = jobId, Time = os.time() } or nil
			return snapshot
		end)
	end)
	return ok
end

function PlayerData.Get(player: Player)
	return profiles[player]
end

-- Wartet bis das Profil geladen ist (max. timeout)
function PlayerData.WaitFor(player: Player, timeout: number?)
	local deadline = os.clock() + (timeout or 20)
	while not profiles[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	return profiles[player]
end

function PlayerData.MarkChanged(player: Player)
	local p = profiles[player]
	if p then
		dirty[player] = dirty[player] or os.clock()
		changedEvent:Fire(player, p)
	end
end

local function onPlayerAdded(player: Player)
	local profile = loadProfile(player)
	if not player.Parent then
		return
	end
	if not profile and (IS_STUDIO or game:GetService("ReplicatedStorage"):FindFirstChild("WeltDaten")) then
		-- Studio-Test / RunenRift: mit Startprofil weiterspielen statt rauszuwerfen – aber dann NICHT speichern,
		-- damit kein leeres Profil den echten Spielstand überschreibt
		profile = deepCopy(DEFAULT_PROFILE)
		noSave[player] = true
	end
	if not profile then
		player:Kick("Deine Spieldaten konnten nicht geladen werden. Bitte versuche es gleich erneut.")
		return
	end
	profiles[player] = profile
	loadedEvent:Fire(player, profile)
end

local function onPlayerRemoving(player: Player)
	if profiles[player] then
		saveProfile(player, true)
		profiles[player] = nil
	end
	noSave[player] = nil
	dirty[player] = nil
end

function PlayerData.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end
	-- Änderungen nach wenigen Sekunden speichern (nicht erst beim nächsten Autosave)
	task.spawn(function()
		while true do
			task.wait(2)
			for player, since in pairs(dirty) do
				if profiles[player] and os.clock() - since >= 6 then
					dirty[player] = nil
					task.spawn(saveProfile, player, false)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in pairs(profiles) do
				task.spawn(saveProfile, player, false)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				saveProfile(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return PlayerData
