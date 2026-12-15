--[[
	TextSanitizer.lua – Entfernt Glyphen, die die Spielschriften nicht darstellen
	können (Emoji, Symbole, Private-Use). Ursache des „▯ BOSS-QUEST •“-Fehlers:
	ein Emoji im Titel wurde von FredokaOne als Ersatzkästchen gerendert.
]]

local TextSanitizer = {}

local ALLOWED_EXTRA = {
	[0x00C4] = true, [0x00D6] = true, [0x00DC] = true, -- Ä Ö Ü
	[0x00E4] = true, [0x00F6] = true, [0x00FC] = true, -- ä ö ü
	[0x00DF] = true, [0x2013] = true, [0x2014] = true, -- ß – —
	[0x00B7] = true, [0x2022] = false, [0x00D7] = true, -- · • ×
	[0x201E] = true, [0x201C] = true, [0x00AB] = true, [0x00BB] = true,
}

function TextSanitizer.IsSupported(cp: number): boolean
	if cp >= 0x20 and cp <= 0x7E then
		return true
	end
	if ALLOWED_EXTRA[cp] ~= nil then
		return ALLOWED_EXTRA[cp]
	end
	-- Latin-1 Buchstaben/Satzzeichen sind ok, alles darüber (Emoji, Dingbats, Formen) nicht
	return cp >= 0xA0 and cp <= 0xFF
end

function TextSanitizer.Clean(text: string): string
	if type(text) ~= "string" or text == "" then
		return text
	end
	local ok, result = pcall(function()
		local out = {}
		for _, cp in utf8.codes(text) do
			if TextSanitizer.IsSupported(cp) then
				table.insert(out, utf8.char(cp))
			end
		end
		return table.concat(out)
	end)
	if not ok then
		return (text:gsub("[\128-\255]", ""))
	end
	-- doppelte/führende Leerzeichen und verwaiste Trenner entfernen
	result = result:gsub("%s+", " "):gsub("^[%s%-]+", ""):gsub("[%s%-]+$", "")
	return result
end

function TextSanitizer.NeedsCleaning(text: string): boolean
	if type(text) ~= "string" then
		return false
	end
	local ok, needs = pcall(function()
		for _, cp in utf8.codes(text) do
			if not TextSanitizer.IsSupported(cp) then
				return true
			end
		end
		return false
	end)
	return ok and needs or false
end

return TextSanitizer
