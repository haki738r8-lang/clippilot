--[[
	WorldCleanup.lua – Entfernt störende Welt- und Platzhalter-Elemente:
	  * unlogische Lichtreihen/-säulen (Namensliste, Tag "RemoveOnLoad", Heuristik)
	  * die Kugel mit „Fangen“-Prompt („Blattling – Fangen“) + vergleichbare Prompts
	  * ungültige Glyphen in Boss-Titeln („▯ BOSS-QUEST •“) -> sauberer Text
	Läuft beim Start UND für später gespawnte Objekte (DescendantAdded).
	Schutz: Alles mit Tag "KeepOnCleanup" (oder in einem so getaggten Ordner) bleibt.
	Jede Entfernung wird im Output protokolliert.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local TextSanitizer = require(ReplicatedStorage.Shared.TextSanitizer)

local WorldCleanup = {}

local cfg = World.Cleanup
local removedCount = 0
local protectedRoots: { Instance } = {}

local nameSet = {}
for _, n in ipairs(cfg.RemoveNames) do
	nameSet[string.lower(n)] = true
end

local function isProtected(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= game do
		if CollectionService:HasTag(cur, cfg.KeepTag) then
			return true
		end
		if Players:GetPlayerFromCharacter(cur) then
			return true
		end
		cur = cur.Parent
	end
	for _, root in ipairs(protectedRoots) do
		if inst:IsDescendantOf(root) then
			return true
		end
	end
	return false
end

function WorldCleanup.Protect(root: Instance)
	table.insert(protectedRoots, root)
end

local function remove(inst: Instance, reason: string)
	if not inst.Parent or isProtected(inst) then
		return
	end
	removedCount += 1
	print(string.format("[WorldCleanup] entfernt (%s): %s", reason, inst:GetFullName()))
	inst:Destroy()
end

local function isYellowish(c: Color3): boolean
	local h, s, v = c:ToHSV()
	return (h >= 0.08 and h <= 0.2 and v > 0.6) or (s < 0.25 and v > 0.85) -- gelb/creme/weißlich
end

local function checkLightPillar(part: BasePart)
	local h = cfg.HeuristicLightPillars
	if not h.Enabled then
		return
	end
	if part.CanCollide or not part.Anchored then
		return
	end
	if part.Material ~= Enum.Material.Neon and part.Material ~= Enum.Material.ForceField and part.Transparency < 0.2 then
		return
	end
	-- Höhe entlang der längsten Achse, Grundfläche aus den zwei anderen
	local s = part.Size
	local dims = { s.X, s.Y, s.Z }
	table.sort(dims)
	local height, footprint = dims[3], dims[2]
	if height >= h.MinHeight and footprint <= h.MaxFootprint and isYellowish(part.Color) then
		-- nicht Teil eines Modells mit Humanoid (Charakter/NPC)
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			return
		end
		if h.Delete then
			remove(part, "Lichtsäule-Heuristik")
		else
			print("[WorldCleanup] Kandidat Lichtsäule (nicht gelöscht):", part:GetFullName())
		end
	end
end

local function matchesPrompt(prompt: ProximityPrompt): boolean
	local texts = { string.lower(prompt.ActionText or ""), string.lower(prompt.ObjectText or "") }
	for _, pattern in ipairs(cfg.PromptTextPatterns) do
		for _, t in ipairs(texts) do
			if string.find(t, pattern) then
				return true
			end
		end
	end
	return false
end

local function handlePrompt(prompt: ProximityPrompt)
	if not matchesPrompt(prompt) or isProtected(prompt) then
		return
	end
	-- Kugel/Modell mit entfernen: oberstes Modell unterhalb von Workspace-Ordnern
	local parent = prompt.Parent
	local model = prompt:FindFirstAncestorOfClass("Model")
	local smallModel = false
	if model and model ~= workspace and not Players:GetPlayerFromCharacter(model) then
		local partCount = 0
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				partCount += 1
			end
		end
		local _, size = model:GetBoundingBox()
		-- nur kleine, eigenständige Objekte (Kugel + Kreatur) – niemals ganze Map-Modelle
		smallModel = partCount <= 60 and size.Magnitude <= 60
	end
	if smallModel then
		remove(model :: Model, "Fang-Prompt-Modell")
	elseif parent and parent:IsA("BasePart") and (parent :: BasePart).Size.Magnitude <= 40 then
		remove(parent, "Fang-Kugel")
	else
		remove(prompt, "Fang-Prompt")
	end
end

local function fixText(label: Instance)
	if not (label:IsA("TextLabel") or label:IsA("TextButton")) then
		return
	end
	local text = (label :: TextLabel).Text
	if TextSanitizer.NeedsCleaning(text) then
		local cleaned = TextSanitizer.Clean(text)
		for pattern, replacement in pairs(cfg.TitleFixes) do
			if string.find(cleaned, pattern) then
				cleaned = string.gsub(cleaned, "^.-(" .. pattern .. ")", replacement)
			end
		end
		(label :: TextLabel).Text = cleaned
	end
end

local function processInstance(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		handlePrompt(inst)
		return
	end
	if nameSet[string.lower(inst.Name)] then
		remove(inst, "Name")
		return
	end
	if CollectionService:HasTag(inst, cfg.RemoveTag) then
		remove(inst, "Tag")
		return
	end
	if inst:IsA("BasePart") then
		checkLightPillar(inst)
	elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
		if inst:FindFirstAncestorOfClass("BillboardGui") or inst:FindFirstAncestorOfClass("SurfaceGui") then
			fixText(inst)
			inst:GetPropertyChangedSignal("Text"):Connect(function()
				fixText(inst)
			end)
		end
	end
end

function WorldCleanup.Run()
	removedCount = 0
	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst.Parent then
			processInstance(inst)
		end
	end
	print(string.format("[WorldCleanup] Bereinigung abgeschlossen – %d Objekte entfernt.", removedCount))
end

function WorldCleanup.Init()
	WorldCleanup.Run()
	workspace.DescendantAdded:Connect(function(inst)
		task.defer(function()
			if inst.Parent then
				processInstance(inst)
			end
		end)
	end)
end

return WorldCleanup
