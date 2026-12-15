--[[
	UiCleanupController.lua – Fix „▯ BOSS-QUEST • Moos-Golem“ im bestehenden HUD.

	Ursache: Der Titel enthielt ein Emoji, das die Spielschrift nicht darstellen kann
	(-> Ersatzkästchen „▯“). Dieser Controller bereinigt ALLE Texte in PlayerGui
	(TextLabel/TextButton/TextBox), sobald sie gesetzt werden: nicht darstellbare
	Zeichen raus, doppelte Trenner weg. Die neue Boss-Leiste (BossController)
	verwendet ohnehin nur saubere Namen.

	Wenn ihr die alte Boss-Quest-Anzeige komplett ersetzen wollt: HIDE_OLD_BOSS_QUEST = true.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TextSanitizer = require(ReplicatedStorage.Shared.TextSanitizer)
local World = require(ReplicatedStorage.Shared.Config.World)

local UiCleanupController = {}

local HIDE_OLD_BOSS_QUEST = false
local OWN_GUIS = { OpenWorldUI = true, OpenWorldCutscene = true, OpenWorldCardOpening = true, OpenWorldRankUp = true, OpenWorldTeleport = true }

local function isOwn(inst: Instance): boolean
	local gui = inst:FindFirstAncestorOfClass("ScreenGui")
	return gui ~= nil and OWN_GUIS[gui.Name] == true
end

-- Alte PvP-Anfrage-Fenster ausblenden (werden durch PvPRequestController ersetzt)
local OLD_PVP_KEYS = { "pvprequest", "pvpanfrage", "pvpinvite", "pvpchallenge", "duelrequest", "duellanfrage", "challengerequest", "pvpprompt", "pvpaccept" }
local function hideOldPvP(obj: Instance)
	if not (obj:IsA("ScreenGui") or obj:IsA("GuiObject")) or isOwn(obj) or OWN_GUIS[obj.Name] then
		return
	end
	local n = string.lower(obj.Name):gsub("[%s_%-]", "")
	for _, key in ipairs(OLD_PVP_KEYS) do
		if n:find(key, 1, true) then
			if obj:IsA("ScreenGui") then
				obj.Enabled = false
				obj:GetPropertyChangedSignal("Enabled"):Connect(function()
					obj.Enabled = false
				end)
			else
				(obj :: GuiObject).Visible = false
				obj:GetPropertyChangedSignal("Visible"):Connect(function()
					(obj :: GuiObject).Visible = false
				end)
			end
			return
		end
	end
end

local function fix(obj: Instance)
	hideOldPvP(obj)
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
		return
	end
	if isOwn(obj) then
		return
	end
	local busy = false
	local function apply()
		if busy then
			return
		end
		local text = (obj :: TextLabel).Text
		if HIDE_OLD_BOSS_QUEST and text:upper():find("BOSS%-QUEST") then
			local container = obj.Parent
			if container and container:IsA("GuiObject") then
				container.Visible = false
			else
				(obj :: TextLabel).Visible = false
			end
			return
		end
		-- nur Boss-Titel bzw. Texte, die bereits Ersatzkästchen enthalten (fremde UI sonst unangetastet)
		local relevant = text:upper():find("BOSS") or text:find("\u{25AF}") or text:find("\u{FFFD}")
		if relevant and TextSanitizer.NeedsCleaning(text) then
			local cleaned = TextSanitizer.Clean((text:gsub("\u{2022}", "\u{00B7}")))
			for pattern, replacement in pairs(World.Cleanup.TitleFixes) do
				cleaned = cleaned:gsub("^[%s%p]*" .. pattern, replacement)
			end
			busy = true;
			(obj :: TextLabel).Text = cleaned
			busy = false
		end
	end
	apply()
	obj:GetPropertyChangedSignal("Text"):Connect(apply)
end

function UiCleanupController.Init()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, d in ipairs(pg:GetDescendants()) do
		fix(d)
	end
	pg.DescendantAdded:Connect(fix)
	-- BillboardGuis über Köpfen/Bossen in der Welt (z. B. alte Boss-Titel)
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("TextLabel") and d:FindFirstAncestorWhichIsA("BillboardGui") then
			fix(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("TextLabel") then
			task.defer(function()
				if d.Parent and d:FindFirstAncestorWhichIsA("BillboardGui") then
					fix(d)
				end
			end)
		end
	end)
end

return UiCleanupController
