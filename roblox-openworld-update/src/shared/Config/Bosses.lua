--[[
	Bosses.lua – Sechs neue Open-World-Bosse (1 Boss pro Biom, fester Platz)

	Attack.Kind wird in server/Services/BossAttacks.lua (Hitbox/Schaden) und in
	client/Controllers/BossController.lua (Telegraph/VFX) ausgeführt.
	Attack.Anim -> Pose im ProceduralAnimator (oder echte Animation, wenn
	Animations[Anim] eine AnimationId enthält).

	Animations: Tragt hier hochgeladene Animation-IDs (rbxassetid://...) ein,
	wenn ihr in Studio eigene Animationen erstellt. Leer = prozedurale Animation
	(Motor6D.Transform), die bereits vollständig ausgearbeitet ist.
]]

local Bosses = {}

Bosses.List = {
	{
		Id = "Bluetenbestie",
		Name = "Blütenmoos-Bestie",
		Epithet = "Herz des Blütenmoors",
		Biome = "Bluetenhain",
		Rig = "Bluetenbestie",
		Style = "Quadruped",
		Level = 18,
		MaxHealth = 9000,
		WalkSpeed = 11,
		Scale = 1,
		AggroRadius = 70,
		ArenaRadius = 95,
		RespawnSeconds = 240,
		Color = Color3.fromRGB(255, 120, 190),
		AccentColor = Color3.fromRGB(120, 220, 90),
		RankMultiplier = 1.0,
		Rewards = { Coins = 900, XP = 1600, Gems = 4 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Pollenwolke", Name = "Pollenwolke", Kind = "Cloud", Anim = "Roar", Telegraph = 1.2,
				Radius = 16, Duration = 6, TickDamage = 6, TickRate = 0.5, Count = 2, Cooldown = 9, Color = Color3.fromRGB(255, 210, 90) },
			{ Id = "Rankenpeitsche", Name = "Rankenpeitsche", Kind = "Cone", Anim = "Swipe", Telegraph = 0.9,
				Range = 34, Angle = 100, Damage = 28, Knockback = 55, Cooldown = 5, Color = Color3.fromRGB(110, 230, 80) },
			{ Id = "Bluetennova", Name = "Blütennova", Kind = "RingWave", Anim = "Slam", Telegraph = 1.4,
				Waves = 3, WaveGap = 0.55, StartRadius = 6, RingWidth = 7, WaveStep = 13, Damage = 24, Cooldown = 11, Color = Color3.fromRGB(255, 130, 200) },
		},
		EnrageAttack = { Id = "Bluetensturm", Name = "Blütensturm", Kind = "Meteors", Anim = "Cast", Telegraph = 1.6,
			Count = 10, Radius = 9, Spread = 40, Damage = 34, Cooldown = 14, Color = Color3.fromRGB(255, 90, 170) },
	},
	{
		Id = "Geweihriese",
		Name = "Geweih-Riese",
		Epithet = "Hüter des Uralten Waldes",
		Biome = "Wald",
		Rig = "Geweihriese",
		Style = "Biped",
		Level = 22,
		MaxHealth = 12000,
		WalkSpeed = 12,
		Scale = 1,
		AggroRadius = 75,
		ArenaRadius = 100,
		RespawnSeconds = 270,
		Color = Color3.fromRGB(90, 200, 90),
		AccentColor = Color3.fromRGB(160, 110, 60),
		RankMultiplier = 1.15,
		Rewards = { Coins = 1150, XP = 2000, Gems = 5 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Wurzelfalle", Name = "Wurzelfalle", Kind = "Roots", Anim = "Slam", Telegraph = 1.3,
				Radius = 9, Damage = 30, Root = 1.6, Cooldown = 8, Color = Color3.fromRGB(150, 100, 50) },
			{ Id = "Geweihansturm", Name = "Geweih-Ansturm", Kind = "Charge", Anim = "Charge", Telegraph = 1.1,
				Length = 70, Width = 14, Damage = 36, Knockback = 80, Cooldown = 10, Color = Color3.fromRGB(120, 230, 100) },
			{ Id = "Rankengefaengnis", Name = "Rankengefängnis", Kind = "RingWave", Anim = "Cast", Telegraph = 1.5,
				Waves = 1, WaveGap = 0, StartRadius = 22, RingWidth = 12, WaveStep = 0, Damage = 32, Cooldown = 12, Color = Color3.fromRGB(70, 200, 70) },
		},
		EnrageAttack = { Id = "Waldzorn", Name = "Zorn des Waldes", Kind = "Spikes", Anim = "Slam", Telegraph = 1.0,
			Lines = 5, Steps = 9, StepDistance = 8, StepDelay = 0.12, Radius = 6, Damage = 30, Cooldown = 12, Color = Color3.fromRGB(110, 70, 40) },
	},
	{
		Id = "Tempelspinne",
		Name = "Ruinen-Tempelspinne",
		Epithet = "Weberin der versunkenen Runen",
		Biome = "Tempelruinen",
		Rig = "Tempelspinne",
		Style = "Spider",
		Level = 26,
		MaxHealth = 14500,
		WalkSpeed = 16,
		Scale = 1,
		AggroRadius = 70,
		ArenaRadius = 100,
		RespawnSeconds = 300,
		Color = Color3.fromRGB(60, 150, 255),
		AccentColor = Color3.fromRGB(150, 150, 160),
		RankMultiplier = 1.3,
		Rewards = { Coins = 1400, XP = 2500, Gems = 6 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Netzschuss", Name = "Runennetz", Kind = "Projectile", Anim = "Cast", Telegraph = 0.8,
				Count = 3, Width = 8, Range = 80, Damage = 18, Slow = 0.45, SlowTime = 3, Cooldown = 6, Color = Color3.fromRGB(120, 200, 255) },
			{ Id = "Sprungeinschlag", Name = "Sprung-Einschlag", Kind = "Leap", Anim = "Leap", Telegraph = 1.2,
				Radius = 18, Damage = 38, Knockback = 70, Cooldown = 10, Color = Color3.fromRGB(80, 150, 255) },
			{ Id = "Runenstrahlen", Name = "Runenstrahlen", Kind = "Beams", Anim = "Roar", Telegraph = 1.2,
				Beams = 4, Range = 60, Width = 7, Duration = 4, RotSpeed = 45, TickDamage = 12, TickRate = 0.3, Cooldown = 13, Color = Color3.fromRGB(40, 160, 255) },
		},
		EnrageAttack = { Id = "Brutnest", Name = "Brutnest", Kind = "Meteors", Anim = "Slam", Telegraph = 1.4,
			Count = 12, Radius = 7, Spread = 45, Damage = 28, Cooldown = 12, Color = Color3.fromRGB(100, 220, 255) },
	},
	{
		Id = "Jaguarwaechter",
		Name = "Antiker Jaguar-Wächter",
		Epithet = "Sonnenwacht der Steintempel",
		Biome = "Steinberge",
		Rig = "Jaguarwaechter",
		Style = "Biped",
		Level = 30,
		MaxHealth = 17000,
		WalkSpeed = 14,
		Scale = 1,
		AggroRadius = 75,
		ArenaRadius = 100,
		RespawnSeconds = 320,
		Color = Color3.fromRGB(240, 170, 60),
		AccentColor = Color3.fromRGB(40, 190, 180),
		RankMultiplier = 1.45,
		Rewards = { Coins = 1700, XP = 3000, Gems = 7 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Prankenhieb", Name = "Doppelter Prankenhieb", Kind = "Cone", Anim = "Swipe", Telegraph = 0.7,
				Range = 30, Angle = 120, Damage = 30, Knockback = 50, Cooldown = 4.5, Hits = 2, HitGap = 0.45, Color = Color3.fromRGB(255, 190, 70) },
			{ Id = "Jaguarsprung", Name = "Jaguarsprung", Kind = "Leap", Anim = "Leap", Telegraph = 1.0,
				Radius = 16, Damage = 42, Knockback = 90, Cooldown = 9, Color = Color3.fromRGB(255, 150, 40) },
			{ Id = "Sonnensaeulen", Name = "Sonnensäulen", Kind = "Roots", Anim = "Cast", Telegraph = 1.2,
				Radius = 8, Damage = 34, Root = 0, Cooldown = 9, Extra = 3, Color = Color3.fromRGB(255, 230, 120) },
		},
		EnrageAttack = { Id = "Sonnenfinsternis", Name = "Sonnenfinsternis", Kind = "Beams", Anim = "Roar", Telegraph = 1.4,
			Beams = 6, Range = 70, Width = 8, Duration = 5, RotSpeed = 55, TickDamage = 14, TickRate = 0.3, Cooldown = 15, Color = Color3.fromRGB(60, 220, 200) },
	},
	{
		Id = "Magmagolem",
		Name = "Vulkan-Magmagolem",
		Epithet = "Träger der Flammenkrone",
		Biome = "Vulkan",
		Rig = "Magmagolem",
		Style = "Biped",
		Level = 34,
		MaxHealth = 21000,
		WalkSpeed = 10,
		Scale = 1,
		AggroRadius = 80,
		ArenaRadius = 105,
		RespawnSeconds = 360,
		Color = Color3.fromRGB(255, 110, 30),
		AccentColor = Color3.fromRGB(50, 42, 46),
		RankMultiplier = 1.6,
		Rewards = { Coins = 2100, XP = 3600, Gems = 9 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Lavaregen", Name = "Lavaregen", Kind = "Meteors", Anim = "Cast", Telegraph = 1.5,
				Count = 8, Radius = 10, Spread = 38, Damage = 36, Cooldown = 9, Burn = true, Color = Color3.fromRGB(255, 100, 20) },
			{ Id = "Magmafaust", Name = "Magmafaust", Kind = "Slam", Anim = "Slam", Telegraph = 1.1,
				Radius = 20, Offset = 14, Damage = 48, Knockback = 90, Cooldown = 7, Color = Color3.fromRGB(255, 70, 20) },
			{ Id = "Eruption", Name = "Kronen-Eruption", Kind = "RingWave", Anim = "Roar", Telegraph = 1.6,
				Waves = 4, WaveGap = 0.45, StartRadius = 8, RingWidth = 8, WaveStep = 12, Damage = 30, Cooldown = 12, Color = Color3.fromRGB(255, 160, 40) },
		},
		EnrageAttack = { Id = "Vulkanherz", Name = "Vulkanherz", Kind = "Cloud", Anim = "Roar", Telegraph = 1.3,
			Radius = 22, Duration = 7, TickDamage = 9, TickRate = 0.5, Count = 3, Cooldown = 14, Color = Color3.fromRGB(255, 60, 10) },
	},
	{
		Id = "Pyramidenwaechter",
		Name = "Pyramiden-Wächter",
		Epithet = "Herr des Sandwirbels",
		Biome = "Wueste",
		Rig = "Pyramidenwaechter",
		Style = "Floating",
		Level = 38,
		MaxHealth = 25000,
		WalkSpeed = 15,
		Scale = 1,
		AggroRadius = 80,
		ArenaRadius = 110,
		RespawnSeconds = 400,
		Color = Color3.fromRGB(230, 196, 120),
		AccentColor = Color3.fromRGB(40, 210, 170),
		RankMultiplier = 1.8,
		Rewards = { Coins = 2600, XP = 4300, Gems = 11 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Sandsog", Name = "Sandsog", Kind = "Vortex", Anim = "Cast", Telegraph = 1.0,
				Radius = 45, Duration = 3.5, Pull = 26, TickDamage = 8, TickRate = 0.5, Cooldown = 11, Color = Color3.fromRGB(240, 210, 140) },
			{ Id = "Pyramidenspitzen", Name = "Pyramidenspitzen", Kind = "Spikes", Anim = "Slam", Telegraph = 0.9,
				Lines = 3, Steps = 10, StepDistance = 7, StepDelay = 0.1, Radius = 5, Damage = 32, Cooldown = 8, Color = Color3.fromRGB(230, 180, 90) },
			{ Id = "Wirbeldash", Name = "Sandwirbel-Dash", Kind = "Charge", Anim = "Charge", Telegraph = 0.9,
				Length = 80, Width = 16, Damage = 34, Knockback = 70, Cooldown = 8, Color = Color3.fromRGB(255, 220, 150) },
		},
		EnrageAttack = { Id = "Smaragdblick", Name = "Smaragdblick", Kind = "Beams", Anim = "Roar", Telegraph = 1.3,
			Beams = 3, Range = 80, Width = 9, Duration = 5, RotSpeed = 70, TickDamage = 16, TickRate = 0.3, Cooldown = 14, Color = Color3.fromRGB(40, 230, 170) },
	},
}

Bosses.ById = {}
for _, boss in ipairs(Bosses.List) do
	Bosses.ById[boss.Id] = boss
	boss.AttackById = {}
	for _, attack in ipairs(boss.Attacks) do
		boss.AttackById[attack.Id] = attack
	end
	boss.AttackById[boss.EnrageAttack.Id] = boss.EnrageAttack
end

-- Ab diesem HP-Anteil: Phase 2 (Cutscene + Enrage-Attacke)
Bosses.Phase2Threshold = 0.5
-- Spieler bekommen Beute, wenn sie mindestens so viel Schaden gemacht haben
Bosses.MinContribution = 0.02

return Bosses
