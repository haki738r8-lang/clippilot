--[[
	ProceduralAnimator.lua – Prozedurale Animationen über Motor6D.Transform.

	Läuft auf dem CLIENT (Motor6D.Transform ist lokal, genau wie beim Animator):
	keine Netzwerklast, flüssig mit Bildrate. Der Server steuert nur über
	Attribute am Modell:
	  AnimState : "Idle" | "Walk" | "Attack" | "Dead" | "Intro"
	  AnimPose  : Name der Angriffspose (Slam, Swipe, Punch, Breath, Roar, Cast, Charge, Leap)
	  AnimT0    : Serverzeit (workspace:GetServerTimeNow()) des Posenstarts
	  AnimDur   : Gesamtdauer der Pose in Sekunden
	  AnimWindup: Anteil (0..1) der Ausholbewegung

	Gangarten: Biped, Giant, Quadruped, Turtle, Gorilla, Spider, Floating
	Optional: echte AnimationTracks (Config.Animations.Walk/Idle/<Pose>) haben Vorrang.
]]

local ProceduralAnimator = {}
ProceduralAnimator.__index = ProceduralAnimator

local sin, cos, abs, max, min, clamp = math.sin, math.cos, math.abs, math.max, math.min, math.clamp
local A = CFrame.Angles
local ID = CFrame.identity

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Ausholen (0..windup) -> Schlag (windup..windup+0.12) -> Erholen
local function attackCurve(u: number, windup: number): (number, number)
	if u < windup then
		return smooth(u / windup), 0
	end
	local strikeEnd = min(1, windup + 0.12)
	if u < strikeEnd then
		local k = (u - windup) / (strikeEnd - windup)
		return 1 - k, smooth(k)
	end
	local k = (u - strikeEnd) / max(0.001, 1 - strikeEnd)
	return 0, 1 - smooth(k)
end

-- Charakter je Boss: Gang, Gewicht, Armschwung, Haltung
local PERSONA = {
	-- Magma-Elementar: schwerer Gorilla-Stampfer, gebückt, lange Arme pendeln weit, Körper sackt bei jedem Schritt
	PyrocladCrusher = { amp = 0.58, arm = 0.75, drop = 0.85, sway = 0.42, hunch = 0.2, knee = 1.15, twist = 0.16, armOut = 0.18, freq = 0.85 },
	-- Azteken-Golem: aufrechter Krieger, kontrollierter Schritt, Schultern bleiben ruhig, Kopf fixiert das Ziel
	QuetzalstoneWarden = { amp = 0.66, arm = 0.5, drop = 0.4, sway = 0.2, hunch = 0.04, knee = 1.0, twist = 0.1, armOut = 0.12, freq = 1.0 },
}
local DEFAULT_PERSONA = { amp = 0.6, arm = 0.6, drop = 0.5, sway = 0.25, hunch = 0.1, knee = 1.0, twist = 0.12, armOut = 0.1, freq = 1.0 }

local HOLD_POSES = { Breath = true, Roar = true, Cast = true }

function ProceduralAnimator.new(model: Model, style: string, animations: { [string]: string }?)
	local self = setmetatable({}, ProceduralAnimator)
	self.Model = model
	self.Style = style
	self.Root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	self.Motors = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			self.Motors[d.Name] = d
		end
	end
	-- Streaming: Gelenke, die später ankommen, sofort übernehmen (sonst bewegt sich der Boss nie)
	self.Conn = model.DescendantAdded:Connect(function(d)
		if d:IsA("Motor6D") then
			self.Motors[d.Name] = d
			self.Current[d.Name] = nil
		elseif d.Name == "HumanoidRootPart" and d:IsA("BasePart") then
			self.Root = d
		end
	end)
	self.Phase = 0
	self.Blend = 0
	self.Seed = (#model.Name * 13.37) % 7
	self.Persona = model:GetAttribute("BossId") or model:GetAttribute("Personality") or model.Name
	self.Tracks = {}
	self.ActiveTrack = nil
	self.Current = {}
	if animations then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for key, id in pairs(animations) do
				if type(id) == "string" and id ~= "" then
					local anim = Instance.new("Animation")
					anim.AnimationId = id
					local ok, track = pcall(function()
						return animator:LoadAnimation(anim)
					end)
					if ok and track then
						self.Tracks[key] = track
					end
				end
			end
		end
	end
	return self
end

function ProceduralAnimator:Destroy()
	if self.Conn then
		self.Conn:Disconnect()
		self.Conn = nil
	end
end

function ProceduralAnimator:_set(name: string, cf: CFrame, alpha: number)
	local motor = self.Motors[name]
	if not motor or not motor.Parent then
		return
	end
	local prev = self.Current[name] or ID
	local target = prev:Lerp(cf, alpha)
	self.Current[name] = target
	motor.Transform = target
end

-- Versucht echten AnimationTrack; true = Track übernimmt
function ProceduralAnimator:_track(key: string): boolean
	local track = self.Tracks[key]
	if not track then
		if self.ActiveTrack then
			self.ActiveTrack:Stop(0.25)
			self.ActiveTrack = nil
		end
		return false
	end
	if self.ActiveTrack ~= track then
		if self.ActiveTrack then
			self.ActiveTrack:Stop(0.25)
		end
		track:Play(0.25)
		self.ActiveTrack = track
	end
	return true
end

function ProceduralAnimator:Step(dt: number, now: number)
	local model = self.Model
	local root = self.Root
	if not root or not root.Parent then
		root = model:FindFirstChild("HumanoidRootPart")
		self.Root = root
		if not root then
			return
		end
	end
	local state = model:GetAttribute("AnimState") or "Idle"
	local pose = model:GetAttribute("AnimPose") or ""
	local t0 = model:GetAttribute("AnimT0") or 0
	local dur = model:GetAttribute("AnimDur") or 1
	local windup = model:GetAttribute("AnimWindup") or 0.55

	local vel = root.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local walkRef = model:GetAttribute("WalkRef") or 12
	local targetBlend = clamp(speed / walkRef, 0, 1.4)
	if state == "Dead" then
		targetBlend = 0
	end
	self.Blend += (targetBlend - self.Blend) * min(1, dt * 8)
	local w = self.Blend

	local freq = ({ Giant = 0.32, Biped = 0.5, Quadruped = 0.55, Turtle = 0.9, Gorilla = 0.6, Spider = 0.8, Floating = 0.4 })[self.Style] or 0.5
	local pf = (PERSONA[self.Persona or ""] or DEFAULT_PERSONA).freq
	self.Phase += dt * (2 + speed * freq) * pf
	local p = self.Phase
	local t = now + self.Seed

	local attackU, wind, strike = -1, 0, 0
	if state == "Attack" or state == "Intro" then
		attackU = clamp((now - t0) / max(0.05, dur), 0, 1)
		if HOLD_POSES[pose] then
			-- Dauer-Attacken (Atem, Strahl, Brüllen): nach dem Ausholen halten, am Ende weich lösen
			if attackU < windup then
				wind, strike = smooth(attackU / windup), 0
			elseif attackU < 0.88 then
				local k = smooth((attackU - windup) / 0.08)
				wind, strike = 1 - k, k
			else
				wind, strike = 0, 1 - smooth((attackU - 0.88) / 0.12)
			end
		else
			wind, strike = attackCurve(attackU, windup)
		end
		if attackU >= 1 then
			wind, strike = 0, 0
		end
	end

	-- echte Animationen bevorzugen, wenn vorhanden
	local trackKey = (state == "Attack" and pose) or (w > 0.15 and "Walk") or "Idle"
	if self:_track(trackKey) then
		return
	end

	local alpha = min(1, dt * 14)
	local style = self.Style
	if style == "Biped" or style == "Giant" then
		self:_biped(p, t, w, state, pose, wind, strike, alpha, style == "Giant")
	elseif style == "Quadruped" or style == "Turtle" or style == "Gorilla" then
		self:_quad(p, t, w, state, pose, wind, strike, alpha)
	elseif style == "Spider" then
		self:_spider(p, t, w, state, pose, wind, strike, alpha)
	elseif style == "Floating" then
		self:_floating(p, t, w, state, pose, wind, strike, alpha)
	end
end

function ProceduralAnimator:_biped(p, t, w, state, pose, wind, strike, alpha, giant)
	local P = PERSONA[self.Persona or ""] or DEFAULT_PERSONA
	local id = self.Persona
	local amp = P.amp * (giant and 0.8 or 1)
	local s = sin(p)
	local c = cos(p)
	local breathe = sin(t * 1.6) * 0.05
	-- Auftreten: Körper sackt ab, wenn ein Fuß aufsetzt (|cos| klein = Fuß unten)
	local stomp = (1 - abs(c)) ^ 2
	local look = sin(t * 0.37) * 0.22 * (1 - min(1, w))
	local ww = min(1, w)

	local waist = CFrame.new(s * P.sway * ww, -stomp * P.drop * ww + abs(s) * 0.25 * ww, 0)
		* A(-P.hunch - 0.08 * ww + breathe, s * P.twist * ww, -s * 0.08 * ww)
	local neck = A(-breathe * 0.8 + (P.hunch * 0.6 + 0.06) * ww, -s * P.twist * 0.6 * ww + look, s * 0.05 * ww)
	local lHip, rHip = A(s * amp * w, 0, -0.05 * ww), A(-s * amp * w, 0, 0.05 * ww)
	local lKnee, rKnee = A(-max(0, -c) * P.knee * w - 0.06, 0, 0), A(-max(0, c) * P.knee * w - 0.06, 0, 0)
	-- Arme schwingen gegengleich zu den Beinen, leicht abgespreizt; im Stand ruhiges Atmen
	local lSh = A(-s * P.arm * w + breathe * 1.4, 0, -P.armOut - 0.06 * ww)
	local rSh = A(s * P.arm * w + breathe * 1.4, 0, P.armOut + 0.06 * ww)
	local lEl, rEl = A(0.25 + 0.3 * ww + max(0, s) * 0.35 * w, 0, 0), A(0.25 + 0.3 * ww + max(0, -s) * 0.35 * w, 0, 0)
	local crest = CFrame.new(0, stomp * 0.25 * ww, 0) * A(s * 0.06 * ww, 0, -s * 0.08 * ww)
	local jaw = A(max(0, sin(t * 0.9)) * 0.12, 0, 0)

	if state == "Dead" then
		waist = CFrame.new(0, -2.5, 0) * A(-1.1, 0.2, 0.15)
		neck = A(-0.5, 0, 0.3)
		lSh, rSh = A(0.4, 0, -0.5), A(0.6, 0, 0.6)
		lHip, rHip = A(1.2, 0, -0.1), A(1.0, 0, 0.1)
		lKnee, rKnee = A(-1.6, 0, 0), A(-1.4, 0, 0)
		jaw = A(0.5, 0, 0)
		alpha *= 0.25
	elseif wind > 0 or strike > 0 then
		local k = wind + strike
		if pose == "Slam" and id == "QuetzalstoneWarden" then
			-- Tempelhammer: rechter Arm hoch über den Kopf, Oberkörper dreht ein, dann einarmiger Hammerschlag
			rSh = A(2.9 * wind + 0.7 * strike, 0, 0.35 * wind - 0.1 * strike)
			rEl = A(0.9 * wind - 0.1 * strike, 0, 0)
			lSh = A(-0.6 * wind + 0.5 * strike, 0, -0.5 * wind)
			waist = CFrame.new(0, 0.5 * wind - 1.3 * strike, 0) * A(0.25 * wind - 0.6 * strike, -0.45 * wind + 0.35 * strike, 0)
			neck = A(0.2 * wind - 0.15 * strike, 0.3 * wind, 0)
			lKnee, rKnee = A(-0.2 * wind - 0.8 * strike, 0, 0), A(-0.2 * wind - 0.8 * strike, 0, 0)
			lHip, rHip = A(-0.4 * strike, 0, -0.1), A(0.9 * strike, 0, 0.1) -- Ausfallschritt
		elseif pose == "Slam" then
			-- Vulkanhammer: beide Fäuste verschränkt hoch über den Kopf, dann mit ganzem Gewicht in den Boden
			lSh = A(2.9 * wind + 1.1 * strike, 0, 0.15 * wind)
			rSh = A(2.9 * wind + 1.1 * strike, 0, -0.15 * wind)
			lEl, rEl = A(0.5 * wind, 0, 0), A(0.5 * wind, 0, 0)
			waist = CFrame.new(0, 1.0 * wind * (1 - strike) - 1.9 * strike, 0) * A(0.38 * wind - 0.7 * strike, 0, 0)
			neck = A(0.3 * wind - 0.3 * strike, 0, 0)
			lKnee, rKnee = A(-0.3 * wind - 1.0 * strike, 0, 0), A(-0.3 * wind - 1.0 * strike, 0, 0)
			lHip, rHip = A(0.2 * wind + 0.7 * strike, 0, -0.2 * strike), A(0.2 * wind + 0.7 * strike, 0, 0.2 * strike)
			crest = CFrame.new(0, -0.6 * strike, 0) * A(0.25 * strike, 0, 0)
		elseif pose == "Swipe" then
			rSh = A(1.5 * wind + 1.2 * strike, 0, 1.2 * wind - 0.3 * strike)
			lSh = A(0.6 * strike, 0, -0.5 * strike)
			waist = A(-0.15 * strike, 0.7 * wind - 0.9 * strike, 0)
			rEl = A(0.3 * wind, 0, 0)
		elseif pose == "Roar" and id == "PyrocladCrusher" then
			-- Brusttrommeln: Fäuste schlagen abwechselnd auf die Brust, Kopf nach hinten, Vulkan spuckt
			local beat = sin(t * 14)
			waist = A(0.35 * k * 0.7, 0, sin(t * 7) * 0.06 * strike)
			neck = A(0.45 * k * 0.6 + sin(t * 30) * 0.03 * strike, 0, 0)
			lSh = A(1.3 * k * 0.6 + max(0, beat) * 0.5 * strike, 0, 0.5 * k * 0.5)
			rSh = A(1.3 * k * 0.6 + max(0, -beat) * 0.5 * strike, 0, -0.5 * k * 0.5)
			lEl, rEl = A(1.7 * k * 0.6, 0, 0), A(1.7 * k * 0.6, 0, 0)
			crest = CFrame.new(0, abs(beat) * 0.4 * strike, 0) * A(beat * 0.08 * strike, 0, 0)
			jaw = A(0.5 * k * 0.6, 0, 0)
		elseif pose == "Roar" then
			-- Kriegsschrei: Arme weit auseinander, Brust raus, Drachenmaul offen
			waist = A(0.3 * (wind + strike * 0.6), 0, 0)
			neck = A(0.5 * (wind + strike) * 0.7 + sin(t * 30) * 0.03 * strike, 0, 0)
			lSh = A(0.7 * wind, 0, -1.5 * (wind + strike * 0.8))
			rSh = A(0.7 * wind, 0, 1.5 * (wind + strike * 0.8))
			lEl, rEl = A(1.1 * wind, 0, 0), A(1.1 * wind, 0, 0)
			jaw = A(0.7 * k * 0.6, 0, 0)
		elseif pose == "Cast" then
			local tremble = sin(t * 40) * 0.05 * k
			lSh = A(2.2 * k + tremble, 0, -0.4)
			rSh = A(2.2 * k - tremble, 0, 0.4)
			waist = A(0.15 * wind, 0, 0)
			neck = A(0.35 * wind, 0, 0)
		elseif pose == "Charge" then
			-- Ansturm: tief geduckt, Schultern voran, schnelle Laufbeine (auch wenn der Server die Wurzel schiebt)
			local run = sin(t * 13)
			local kk = wind * 0.5 + strike
			local gorilla = id == "PyrocladCrusher"
			waist = CFrame.new(0, -0.7 * wind - abs(run) * 0.35 * strike, 0) * A(-0.4 * wind - (gorilla and 0.65 or 0.45) * strike, run * 0.12 * strike, 0)
			if gorilla then
				-- Fäuste pumpen wie ein Gorilla nach vorn
				lSh, rSh = A(-0.6 * wind + (0.9 + run * 0.9) * strike, 0, -0.25), A(-0.6 * wind + (0.9 - run * 0.9) * strike, 0, 0.25)
				lEl, rEl = A(0.5, 0, 0), A(0.5, 0, 0)
			else
				lSh, rSh = A(-0.9 * wind + run * 0.9 * strike, 0, -0.35), A(-0.9 * wind - run * 0.9 * strike, 0, 0.35)
				lEl, rEl = A(1.0, 0, 0), A(1.0, 0, 0)
			end
			lHip, rHip = A(0.3 * wind + run * 1.0 * strike, 0, 0), A(0.3 * wind - run * 1.0 * strike, 0, 0)
			lKnee, rKnee = A(-0.5 * wind - max(0, -run) * 1.3 * kk, 0, 0), A(-0.5 * wind - max(0, run) * 1.3 * kk, 0, 0)
			neck = A(-0.3 * wind + 0.3 * strike, 0, 0)
			crest = CFrame.new(0, abs(run) * 0.3 * strike, 0) * A(-0.2 * strike, 0, run * 0.1 * strike)
		elseif pose == "Punch" then
			rSh = A(0.4 * wind + 1.7 * strike, 0, 0.5 * wind)
			rEl = A(1.4 * wind - 1.2 * strike, 0, 0)
			lSh = A(-0.5 * strike, 0, -0.3)
			waist = A(-0.12 * strike, 0.6 * wind - 0.7 * strike, 0)
		elseif pose == "Breath" and id == "QuetzalstoneWarden" then
			-- Drachenstrahl: Schulter mit Drachenkopf nach vorn drehen, Kiefer weit auf, Körper stemmt sich gegen den Rückstoß
			waist = CFrame.new(0, -0.4 * k * 0.5, 0) * A(0.1 * wind - 0.12 * strike, 0.55 * wind + 0.35 * strike, 0)
			rSh = A(0.5 * wind + 0.3 * strike + sin(t * 25) * 0.03 * strike, 0, 0.3 * k * 0.5)
			lSh = A(-0.4 * k * 0.5, 0, -0.6 * k * 0.5)
			lEl, rEl = A(0.9, 0, 0), A(0.5, 0, 0)
			neck = A(0.1 * wind, -0.4 * wind - 0.3 * strike, 0)
			lKnee, rKnee = A(-0.5 * k * 0.5, 0, 0), A(-0.5 * k * 0.5, 0, 0)
			lHip, rHip = A(-0.35 * strike, 0, -0.1), A(0.5 * strike, 0, 0.1)
			jaw = A(0.9 * k * 0.6, 0, 0)
		elseif pose == "Breath" then
			-- Magma-Atem: tief Luft holen (zurücklehnen, Arme auseinander), dann nach vorn speien
			waist = A(0.35 * wind - 0.28 * strike, 0.12 * (wind + strike), 0)
			neck = A(0.45 * wind - 0.35 * strike + sin(t * 28) * 0.025 * strike, 0, 0)
			lSh = A(0.4 * wind - 0.3 * strike, 0, -0.9 * k * 0.6)
			rSh = A(0.4 * wind - 0.3 * strike, 0, 0.9 * k * 0.6)
			lEl, rEl = A(0.8, 0, 0), A(0.8, 0, 0)
			lKnee, rKnee = A(-0.4 * strike, 0, 0), A(-0.4 * strike, 0, 0)
			jaw = A(0.6 * strike, 0, 0)
		elseif pose == "Leap" then
			waist = CFrame.new(0, -1.8 * wind + 1 * strike, 0) * A(-0.3 * wind, 0, 0)
			lKnee, rKnee = A(-1.2 * wind, 0, 0), A(-1.2 * wind, 0, 0)
			lHip, rHip = A(0.9 * wind, 0, 0), A(0.9 * wind, 0, 0)
			lSh, rSh = A(2.6 * strike - 0.6 * wind, 0, -0.3), A(2.6 * strike - 0.6 * wind, 0, 0.3)
		end
	end

	self:_set("Waist", waist, alpha)
	self:_set("Neck", neck, alpha)
	self:_set("LHip", lHip, alpha)
	self:_set("RHip", rHip, alpha)
	self:_set("LKnee", lKnee, alpha)
	self:_set("RKnee", rKnee, alpha)
	self:_set("LShoulder", lSh, alpha)
	self:_set("RShoulder", rSh, alpha)
	self:_set("LElbow", lEl, alpha)
	self:_set("RElbow", rEl, alpha)
	self:_set("Crest", crest, alpha)
	self:_set("DragonJaw", jaw, alpha)
end

function ProceduralAnimator:_quad(p, t, w, state, pose, wind, strike, alpha)
	local style = self.Style
	local amp = style == "Turtle" and 0.35 or (style == "Gorilla" and 0.7 or 0.45)
	local s = sin(p)
	local breathe = sin(t * 1.4) * 0.025
	local body = CFrame.new(0, abs(s) * 0.25 * w, 0) * A(breathe, 0, (style == "Gorilla" and s * 0.08 or s * 0.03) * w)
	local head = A(-breathe + sin(p * 2) * 0.05 * w, sin(t * 0.6) * 0.12 * (1 - w), 0)
	if style == "Turtle" then
		head = CFrame.new(0, 0, -abs(sin(t * 0.8)) * 0.35) * head
	end
	local fl, fr = A(s * amp * w, 0, 0), A(-s * amp * w, 0, 0)
	local bl, br = A(-s * amp * w * 0.8, 0, 0), A(s * amp * w * 0.8, 0, 0)

	if state == "Dead" then
		body = CFrame.new(0, -3, 0) * A(-0.2, 0, 0.35)
		head = A(-0.6, 0, 0.2)
		fl, fr, bl, br = A(1.1, 0, -0.4), A(1.0, 0, 0.4), A(-0.9, 0, -0.3), A(-1, 0, 0.3)
		alpha *= 0.25
	elseif wind > 0 or strike > 0 then
		if pose == "Slam" or pose == "Leap" then
			body = CFrame.new(0, 1.5 * wind - 0.6 * strike, 0) * A(0.55 * wind - 0.18 * strike, 0, 0)
			fl, fr = A(1.1 * wind, 0, 0), A(1.1 * wind, 0, 0)
			head = A(0.3 * wind - 0.3 * strike, 0, 0)
		elseif pose == "Swipe" then
			head = A(-0.2, 0.9 * wind - 1.1 * strike, 0)
			body = A(0, 0.25 * wind - 0.35 * strike, 0)
			fl = A(0.8 * strike, 0, -0.6 * strike)
		elseif pose == "Roar" then
			head = A(0.6 * (wind + strike) + sin(t * 35) * 0.04 * strike, 0, 0)
			body = A(0.15 * wind, 0, 0)
		elseif pose == "Cast" then
			body = CFrame.new(sin(t * 40) * 0.15 * (wind + strike), 0, 0) * A(0.1 * wind, 0, 0)
			head = A(0.4 * wind, 0, 0)
		elseif pose == "Charge" then
			body = A(-0.2 * (wind + strike), 0, 0)
			head = A(-0.45 * (wind + strike), 0, 0)
		end
	end

	self:_set("Body", body, alpha)
	self:_set("Head", head, alpha)
	self:_set("FL", fl, alpha)
	self:_set("FR", fr, alpha)
	self:_set("BL", bl, alpha)
	self:_set("BR", br, alpha)
	-- Blüte dreht sich sanft (beim Zaubern schneller)
	if self.Motors.Bloom then
		local spin = (self._bloomSpin or 0) + (0.3 + (wind + strike) * 4) * (alpha / 14)
		self._bloomSpin = spin
		self.Motors.Bloom.Transform = CFrame.new(0, sin(t * 2) * 0.2, 0) * A(0, spin, 0)
	end
end

function ProceduralAnimator:_spider(p, t, w, state, pose, wind, strike, alpha)
	local groupA = { L1 = true, R2 = true, L3 = true, R4 = true }
	local body = CFrame.new(0, sin(p * 2) * 0.15 * w + sin(t * 1.5) * 0.1, 0)
	local abdomen = A(sin(t * 1.2) * 0.05, sin(t * 0.9) * 0.06, 0)
	local head = A(0, sin(t * 0.7) * 0.1, 0)
	if state == "Dead" then
		body = CFrame.new(0, -3.5, 0) * A(0.1, 0, 0.2)
		alpha *= 0.25
	elseif wind > 0 or strike > 0 then
		if pose == "Leap" or pose == "Slam" then
			body = CFrame.new(0, -1.5 * wind + 1.2 * strike, 0) * A(0.2 * wind, 0, 0)
		elseif pose == "Roar" or pose == "Cast" then
			body = A(0.25 * (wind + strike * 0.5), 0, 0)
			head = A(0.2 * wind + sin(t * 30) * 0.04 * strike, 0, 0)
		elseif pose == "Charge" then
			body = A(-0.2 * wind, 0, 0)
		end
	end
	self:_set("Body", body, alpha)
	self:_set("Abdomen", abdomen, alpha)
	self:_set("Head", head, alpha)
	for i = 1, 4 do
		for _, side in ipairs({ "L", "R" }) do
			local name = side .. i
			local offset = groupA[name] and 0 or math.pi
			local ph = p * 1.4 + offset
			local swing = sin(ph) * 0.35 * w
			local lift = max(0, cos(ph)) * 0.35 * w
			local kneeBend = 0
			if state == "Dead" then
				lift, swing, kneeBend = 0.7, 0, 0.9
			elseif i == 1 and (pose == "Roar" or pose == "Cast" or pose == "Slam") and (wind > 0 or strike > 0) then
				lift = 1.1 * wind - 0.2 * strike + sin(t * 12) * 0.08 * wind
				kneeBend = -0.5 * wind
			elseif pose == "Leap" and (wind > 0 or strike > 0) then
				lift = -0.25 * wind + 0.5 * strike
				kneeBend = 0.3 * wind
			end
			self:_set(name, A(0, swing, lift), alpha)
			self:_set(name .. "k", A(0, 0, kneeBend - lift * 0.6), alpha)
		end
	end
end

function ProceduralAnimator:_floating(p, t, w, state, pose, wind, strike, alpha)
	-- schwebt und gleitet: beim Bewegen lehnt er sich in die Richtung, Arme schwingen nach hinten aus
	local bob = sin(t * 1.6) * 0.7 * (1 - 0.5 * min(1, w))
	local sway = sin(t * 2.2) * 0.06 * w
	local waist = CFrame.new(0, bob, 0) * A(-0.32 * w, sin(t * 0.5) * 0.08, sway)
	local neck = A(sin(t * 0.8) * 0.05 + 0.18 * w, sin(t * 0.6) * 0.12 * (1 - min(1, w)), 0)
	local lSh = A(sin(t * 1.3) * 0.12 - 0.55 * w, 0, -0.2 - 0.15 * w)
	local rSh = A(-sin(t * 1.3) * 0.12 - 0.55 * w, 0, 0.2 + 0.15 * w)
	local lEl, rEl = A(0.4 + 0.3 * w, 0, 0), A(0.4 + 0.3 * w, 0, 0)
	if state == "Dead" then
		waist = CFrame.new(0, -6, 0) * A(-0.6, 0, 0.3)
		lSh, rSh = A(0.3, 0, -0.9), A(0.3, 0, 0.9)
		alpha *= 0.25
	elseif wind > 0 or strike > 0 then
		if pose == "Slam" then
			-- Sandsturm-Schockwelle: Fäuste hoch sammeln, dann mit ausgestreckten Armen um die eigene Achse wirbeln
			local spin = strike > 0.35 and ((t * 11) % (math.pi * 2)) or 0
			lSh = A(2.4 * wind + 0.2 * strike, 0, -0.3 * wind - 1.35 * strike)
			rSh = A(2.4 * wind + 0.2 * strike, 0, 0.3 * wind + 1.35 * strike)
			lEl, rEl = A(1.2 * wind, 0, 0), A(1.2 * wind, 0, 0)
			waist = CFrame.new(0, bob + 1.6 * wind - 1.2 * strike, 0) * A(0.25 * wind - 0.1 * strike, spin, 0)
			neck = A(0.3 * wind - 0.1 * strike, 0, 0)
		elseif pose == "Roar" or pose == "Cast" then
			lSh = A(1.6 * (wind + strike), 0, -1.0 * wind)
			rSh = A(1.6 * (wind + strike), 0, 1.0 * wind)
			neck = A(0.35 * wind, 0, 0)
			waist = CFrame.new(0, bob + 1.5 * wind, 0) * A(0.2 * wind, 0, 0)
		elseif pose == "Charge" then
			-- Sandwirbel-Gleiten: weit vorgebeugt, Fäuste voraus
			waist = CFrame.new(0, bob - 1.2 * strike, 0) * A(-0.45 * wind - 0.4 * strike, sin(t * 9) * 0.05 * strike, 0)
			lSh, rSh = A(-0.9 * wind + 1.5 * strike, 0, -0.45 * wind), A(-0.9 * wind + 1.5 * strike, 0, 0.45 * wind)
			lEl, rEl = A(0.9 * wind, 0, 0), A(0.9 * wind, 0, 0)
			neck = A(0.3 * strike, 0, 0)
		elseif pose == "Punch" or pose == "Swipe" then
			rSh = A(0.4 * wind + 1.7 * strike, 0, 0.5 * wind)
			rEl = A(1.3 * wind - 1.1 * strike, 0, 0)
			lSh = A(1.2 * strike * 0.5, 0, -0.3)
			waist = CFrame.new(0, bob, 0) * A(-0.15 * strike, 0.6 * wind - 0.8 * strike, 0)
		end
	end
	self:_set("Waist", waist, alpha)
	self:_set("Neck", neck, alpha)
	self:_set("LShoulder", lSh, alpha)
	self:_set("RShoulder", rSh, alpha)
	self:_set("LElbow", lEl, alpha)
	self:_set("RElbow", rEl, alpha)
	-- Sandwirbel-Ringe drehen sich gegenläufig, beim Laufen/Angreifen schneller
	local spinBoost = 1 + w * 1.5 + (wind + strike) * 3
	self._ringSpin = (self._ringSpin or 0) + (alpha / 14) * spinBoost
	for i = 1, 5 do
		local motor = self.Motors["Ring" .. i]
		if motor then
			local dir = (i % 2 == 0) and -1 or 1
			motor.Transform = CFrame.new(sin(t * 2 + i) * 0.3, 0, cos(t * 2 + i) * 0.3) * A(0, self._ringSpin * dir * (2.4 - i * 0.25), 0)
		end
	end
end

return ProceduralAnimator
