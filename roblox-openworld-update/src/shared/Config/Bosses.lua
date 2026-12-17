--[[
	Bosses.lua – Drei Open-World-Bosse (Wüste, Dschungel, Vulkan) nach den Referenzbögen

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
		Id = "DuneshardWarden",
		Name = "Duneshard Warden",
		Epithet = "Wächter der Wüstenruinen",
		Biome = "Wueste",
		Rig = "DuneshardWarden",
		Style = "Floating",
		Level = 40,
		MaxHealth = 16000,
		WalkSpeed = 15,
		Scale = 0.62,
		AggroRadius = 55,
		ArenaRadius = 70,
		RespawnSeconds = 240,
		Color = Color3.fromRGB(236, 200, 120),
		AccentColor = Color3.fromRGB(40, 225, 200),
		RankMultiplier = 1.8,
		Rewards = { Coins = 4500, XP = 5000, Gems = 18, SplitterChance = 0.04 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Sandgleiten", Name = "Sandwirbel-Gleiten", Kind = "Charge", Anim = "Charge", Duration = 1.0, DashTime = 0.95, Telegraph = 0.9, Fx = "Sand",
				Length = 50, Width = 10, Damage = 27, Knockback = 75, Cooldown = 7, Color = Color3.fromRGB(245, 215, 140), Accent = Color3.fromRGB(40, 225, 200) },
			{ Id = "Duenenfaust", Name = "Dünenfaust", Kind = "Cone", Anim = "Punch", Telegraph = 0.75, Fx = "Gold",
				Range = 19, Angle = 80, Damage = 29, Knockback = 60, Cooldown = 4.5, Hits = 2, HitGap = 0.4, Color = Color3.fromRGB(255, 205, 90), Accent = Color3.fromRGB(40, 225, 200) },
			{ Id = "Sandsturmwelle", Name = "Sandsturm-Schockwelle", Kind = "RingWave", Anim = "Slam", Telegraph = 1.3, Fx = "Sand",
				Waves = 4, WaveGap = 0.4, StartRadius = 4, RingWidth = 5, WaveStep = 7, Damage = 24, Cooldown = 10, Color = Color3.fromRGB(240, 205, 130), Accent = Color3.fromRGB(40, 225, 200) },
		},
		EnrageAttack = { Id = "Wuestensog", Name = "Wüstensog", Kind = "Vortex", Anim = "Cast", Telegraph = 1.0, Fx = "Sand",
			Radius = 30, Duration = 3.5, Pull = 28, TickDamage = 7, TickRate = 0.5, Cooldown = 12, Color = Color3.fromRGB(240, 210, 140) },
	},
	{
		Id = "QuetzalstoneWarden",
		Name = "Quetzalstone Warden",
		Epithet = "Hüter des Dschungeltempels",
		Biome = "Steinberge",
		Rig = "QuetzalstoneWarden",
		Style = "Biped",
		Level = 48,
		MaxHealth = 22000,
		WalkSpeed = 14,
		Scale = 0.62,
		AggroRadius = 55,
		ArenaRadius = 70,
		RespawnSeconds = 270,
		Color = Color3.fromRGB(240, 190, 70),
		AccentColor = Color3.fromRGB(40, 200, 190),
		RankMultiplier = 2.1,
		Rewards = { Coins = 6500, XP = 7000, Gems = 25, SplitterChance = 0.06 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Goldansturm", Name = "Goldwind-Ansturm", Kind = "Charge", Anim = "Charge", Duration = 1.0, DashTime = 0.95, Telegraph = 1.0, Fx = "Gold",
				Length = 46, Width = 9, Damage = 31, Knockback = 85, Cooldown = 8, Color = Color3.fromRGB(255, 210, 90), Accent = Color3.fromRGB(40, 220, 200) },
			{ Id = "Tempelhammer", Name = "Tempelhammer", Kind = "Slam", Anim = "Slam", Telegraph = 1.1, Fx = "Gold",
				Radius = 12, Offset = 7, Damage = 36, Knockback = 90, Cooldown = 6.5, Color = Color3.fromRGB(255, 200, 70), Accent = Color3.fromRGB(40, 220, 200) },
			{ Id = "Drachenstrahl", Name = "Drachenstrahl", Kind = "Breath", Anim = "Breath", Telegraph = 1.0, Fx = "Dragon", Source = "DragonMouth",
				Range = 43, Angle = 26, Duration = 1.8, TickDamage = 10, TickRate = 0.25, Cooldown = 11, Color = Color3.fromRGB(255, 215, 90), Accent = Color3.fromRGB(60, 240, 210) },
		},
		EnrageAttack = { Id = "Federsturm", Name = "Quetzal-Federsturm", Kind = "Beams", Anim = "Roar", Telegraph = 1.3,
			Beams = 4, Range = 43, Width = 5, Duration = 5, RotSpeed = 55, TickDamage = 11, TickRate = 0.3, Cooldown = 14, Color = Color3.fromRGB(50, 220, 200) },
	},
	{
		Id = "PyrocladCrusher",
		Name = "Pyroclad Crusher",
		Epithet = "Schmied des Vulkanherzens",
		Biome = "Vulkan",
		Rig = "PyrocladCrusher",
		Style = "Biped",
		Level = 55,
		MaxHealth = 30000,
		WalkSpeed = 12,
		Scale = 0.66,
		AggroRadius = 58,
		ArenaRadius = 72,
		RespawnSeconds = 300,
		Color = Color3.fromRGB(255, 110, 30),
		AccentColor = Color3.fromRGB(52, 46, 56),
		RankMultiplier = 2.5,
		Rewards = { Coins = 9000, XP = 9500, Gems = 35, SplitterChance = 0.08 },
		Animations = { Idle = "", Walk = "" },
		Attacks = {
			{ Id = "Feueransturm", Name = "Feuer-Ansturm", Kind = "Charge", Anim = "Charge", Duration = 1.0, DashTime = 0.95, Telegraph = 1.0, Fx = "Fire",
				Length = 43, Width = 10, Damage = 35, Knockback = 85, Cooldown = 8, Burn = true, Color = Color3.fromRGB(255, 120, 30), Accent = Color3.fromRGB(255, 210, 80) },
			{ Id = "Vulkanhammer", Name = "Vulkanhammer", Kind = "Slam", Anim = "Slam", Telegraph = 1.1, Fx = "Fire",
				Radius = 14, Offset = 8, Damage = 41, Knockback = 95, Cooldown = 6.5, Burn = true, Color = Color3.fromRGB(255, 90, 20), Accent = Color3.fromRGB(255, 200, 70) },
			{ Id = "Magmaatem", Name = "Magma-Atem", Kind = "Breath", Anim = "Breath", Telegraph = 1.0, Fx = "Fire", Source = "Mouth",
				Range = 34, Angle = 40, Duration = 2.2, TickDamage = 10, TickRate = 0.25, Cooldown = 10, Burn = true, Color = Color3.fromRGB(255, 120, 30), Accent = Color3.fromRGB(255, 220, 90) },
		},
		EnrageAttack = { Id = "Ausbruch", Name = "Vulkanausbruch", Kind = "Meteors", Anim = "Roar", Telegraph = 1.5,
			Count = 12, Radius = 6, Spread = 28, Damage = 31, Cooldown = 12, Burn = true, Color = Color3.fromRGB(255, 100, 20) },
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
