--[[
	RigAnimationController.lua – Treibt alle Boss-/Golem-Rigs (Tag "ProcAnimRig")
	per ProceduralAnimator an und dreht die Portal-Spiralen (Tag "PortalSwirl").
	Nur Rigs in Sichtweite (≤ 350 Studs) werden animiert -> günstig.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProceduralAnimator = require(ReplicatedStorage.Shared.Rigs.ProceduralAnimator)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)

local RigAnimationController = {}

local MAX_DISTANCE = 350
local animators: { [Model]: any } = {}
local swirls: { [Model]: { parts: { BasePart }, offsets: { CFrame }, axis: CFrame, center: Vector3 } } = {}

local function addRig(model: Instance)
	if not model:IsA("Model") or animators[model] then
		return
	end
	-- warten, bis Motoren repliziert sind
	task.spawn(function()
		-- auch wenn die Wurzel erst später gestreamt wird: Animator sofort anlegen, er sucht selbst nach
		model:WaitForChild("HumanoidRootPart", 3)
		if animators[model] then
			return
		end
		local style = model:GetAttribute("AnimStyle") or "Biped"
		local animations = nil
		local bossId = model:GetAttribute("BossId")
		if bossId and Bosses.ById[bossId] then
			animations = Bosses.ById[bossId].Animations
		end
		animators[model] = ProceduralAnimator.new(model, style, animations)
	end)
end

local function addSwirl(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local parts = {}
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		end
	end
	if #parts == 0 then
		return
	end
	local center = model:GetAttribute("Center") or model:GetPivot().Position
	-- Drehachse = Portal-Normale (Ausrichtung der Spiralsteine)
	local axis = CFrame.new(center) * parts[1].CFrame.Rotation
	local offsets = {}
	for i, p in ipairs(parts) do
		offsets[i] = axis:ToObjectSpace(p.CFrame)
	end
	swirls[model] = { parts = parts, offsets = offsets, axis = axis, center = center }
end

function RigAnimationController.Init()
	for _, m in ipairs(CollectionService:GetTagged("ProcAnimRig")) do
		addRig(m)
	end
	CollectionService:GetInstanceAddedSignal("ProcAnimRig"):Connect(addRig)
	CollectionService:GetInstanceRemovedSignal("ProcAnimRig"):Connect(function(m)
		local a = animators[m]
		if a and a.Destroy then
			a:Destroy()
		end
		animators[m] = nil
	end)
	for _, m in ipairs(CollectionService:GetTagged("PortalSwirl")) do
		addSwirl(m)
	end
	CollectionService:GetInstanceAddedSignal("PortalSwirl"):Connect(function(m)
		task.wait(0.2)
		addSwirl(m)
	end)

	-- Motor6D.Transform vor der Physik setzen (PreSimulation), so wie es der Animator auch macht
	local stepEvent = RunService.PreSimulation or RunService.Stepped
	local lastT = os.clock()
	stepEvent:Connect(function()
		local nowClock = os.clock()
		local dt = math.min(0.1, nowClock - lastT)
		lastT = nowClock
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		local now = workspace:GetServerTimeNow()
		for model, anim in pairs(animators) do
			if not model.Parent then
				animators[model] = nil
			else
				local root = anim.Root or model:FindFirstChild("HumanoidRootPart")
				if root and root.Parent and (root.Position - camPos).Magnitude <= MAX_DISTANCE then
					anim:Step(dt, now)
				end
			end
		end
		-- Portal-Spiralen drehen (lokal, Zentrum fix)
		local t = os.clock()
		for model, s in pairs(swirls) do
			if not model.Parent then
				swirls[model] = nil
			elseif (s.center - camPos).Magnitude < 200 then
				local spin = s.axis * CFrame.Angles(0, 0, t * 1.6)
				for i, p in ipairs(s.parts) do
					p.CFrame = spin * s.offsets[i]
				end
			end
		end
	end)
end

return RigAnimationController
