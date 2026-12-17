--[[
	QR.lua – QR-Schatzsuche in der Offenen Welt.
	In jedem Biom hängt ein QR-Schild. Mit dem Scanner (Knopf „QR“ unten rechts)
	auf den Code zielen, kurz halten -> Belohnung. Jeder Code nur einmal pro Spieler.
]]

local QR = {}

QR.ScanRange = 55 -- so weit darf das Schild entfernt sein (Studs)
QR.HoldTime = 1.2 -- so lange muss man draufzielen (Sekunden)

-- Belohnung pro gefundenem Code (steigt mit der Anzahl gefundener Codes)
function QR.Reward(foundCount: number)
	return { c = 800 + foundCount * 150, g = 6 + foundCount, xp = 400 }
end

-- Bonus, wenn ALLE Codes gefunden sind
QR.CompleteBonus = { c = 15000, g = 250, s = 2 }

return QR
