--[[
	HostBridge.lua – Verbindung zum Hauptspiel (RunenRift).

	Erkennt das Hauptspiel an ReplicatedStorage.WeltDaten. Dann gilt:
	  * Die Offene Welt (Terrain) wird vom Hauptspiel erst beim ersten Betreten
	    erzeugt -> Bosse, Golems, Schlucht und Himmelsinseln entstehen danach.
	  * Die Lobby-Portale des Hauptspiels bleiben (keine zweiten Portale).
	  * Euer Kampfsystem trifft die neuen Bosse über _G.OpenWorldTreffer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HostBridge = {}

function HostBridge.IsHost(): boolean
	return ReplicatedStorage:FindFirstChild("WeltDaten") ~= nil
end

-- Wartet, bis die Offene Welt des Hauptspiels fertig erzeugt ist.
function HostBridge.WaitForWorld()
	if not HostBridge.IsHost() then
		return
	end
	while (tonumber(workspace:GetAttribute("WeltFortschritt")) or 0) < 1 or not workspace:FindFirstChild("OffeneWelt") do
		task.wait(1)
	end
	task.wait(2)
end

-- Wird vom Kampfsystem des Hauptspiels aufgerufen (Schwert, Wirbel, Fähigkeiten ...)
-- damage: function() -> (Schaden, Krit)
function HostBridge.InstallCombatHook(BossService)
	(_G :: any).OpenWorldTreffer = function(player: Player, pos: Vector3, radius: number, damage: () -> (number, boolean?))
		if typeof(pos) ~= "Vector3" or type(radius) ~= "number" or type(damage) ~= "function" then
			return 0, {}
		end
		return BossService.HitInRadius(player, pos, radius, damage)
	end
	-- Himmelswaffe-Ulti: Bosse im Radius verlieren einen Anteil ihrer max. Lebenspunkte
	(_G :: any).OpenWorldBossAnteil = function(player: Player, pos: Vector3, radius: number, frac: number)
		if typeof(pos) ~= "Vector3" or type(radius) ~= "number" or type(frac) ~= "number" then
			return 0, {}
		end
		return BossService.HitFraction(player, pos, radius, math.clamp(frac, 0, 0.6))
	end
	-- Auto-Zielen (Bogen/Stab/Scharfschütze) auf die Biom-Bosse
	(_G :: any).OpenWorldBossZiel = function(_player: Player, root: BasePart)
		if typeof(root) ~= "Instance" or not root:IsA("BasePart") then
			return nil
		end
		return BossService.NearestTarget(root.Position, 40)
	end
end

return HostBridge
