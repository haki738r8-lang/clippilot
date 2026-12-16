--[[
	BeamCleanup.lua – entfernt die schrägen, blassgelben Lichtbalken (z. B. am Riesenschädel)
	aus der offenen Welt. Erkannt werden nur nicht-kollidierende, halbtransparente,
	lange und dünne Teile in warmem Weiß/Gelb – Bäume, Wasserfälle und Gebäude bleiben.
]]

local BeamCleanup = {}

local BEAM_MATERIALS = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
	[Enum.Material.SmoothPlastic] = true,
	[Enum.Material.Plastic] = true,
}

function BeamCleanup.IsBeam(part: BasePart): boolean
	if part.CanCollide or not BEAM_MATERIALS[part.Material] then
		return false
	end
	if part.Transparency < 0.3 or part.Transparency >= 0.98 then
		return false
	end
	local s = part.Size
	local long = math.max(s.X, s.Y, s.Z)
	local thin = math.min(s.X, s.Y, s.Z)
	local mid = s.X + s.Y + s.Z - long - thin
	if long < 28 or mid > 14 or thin > 8 then
		return false
	end
	local c = part.Color
	-- warmes Weiß/Gelb: rot und grün hoch, blau deutlich niedriger als grün (Wasser ist blau-weiß)
	if c.R < 0.85 or c.G < 0.72 or c.B > c.G - 0.04 then
		return false
	end
	-- Model mit Humanoid (Spieler/NPC) nie anfassen
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return false
	end
	return true
end

function BeamCleanup.Sweep(root: Instance): number
	local removed = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and BeamCleanup.IsBeam(d) then
			d:Destroy()
			removed += 1
		end
	end
	return removed
end

-- mehrere Durchläufe, weil die Welt schrittweise aufgebaut wird
function BeamCleanup.Run(delays: { number }?)
	task.spawn(function()
		local total = 0
		for _, t in ipairs(delays or { 2, 15, 45, 120 }) do
			task.wait(t)
			total += BeamCleanup.Sweep(workspace)
		end
		if total > 0 then
			print("[OpenWorldUpdate] Lichtbalken entfernt:", total)
		end
	end)
end

return BeamCleanup
