--[[
	ClientState.lua – Gemeinsamer Client-Zustand: Profil-Cache, Haupt-ScreenGui,
	UI-Bus (OpenShop/OpenMap/OpenRank) und Toast-Benachrichtigungen.

	Eigene, bereits vorhandene Buttons (z. B. „KARTE“ links im HUD) anbinden:
	  local bus = ReplicatedStorage:WaitForChild("OpenWorldUIBus")
	  bus.OpenMap:Fire()   -- bzw. OpenShop / OpenRank
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)

local ClientState = {}
ClientState.Profile = nil :: { [string]: any }?
ClientState.TimeOffset = 0

local changed = Instance.new("BindableEvent")
ClientState.Changed = changed.Event

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local toastHolder: Frame? = nil

function ClientState.Gui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "OpenWorldUI"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 20
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- zusätzliche Ebene über allem (Cutscenes, Karten-Öffnung)
function ClientState.OverlayGui(name: string, order: number): ScreenGui
	local pg = player:WaitForChild("PlayerGui")
	local g = pg:FindFirstChild(name) :: ScreenGui?
	if g then
		return g
	end
	g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = order
	g.Parent = pg
	return g :: ScreenGui
end

-- UI-Bus für andere Skripte
local busFolder = Instance.new("Folder")
busFolder.Name = "OpenWorldUIBus"
ClientState.Bus = {}
for _, name in ipairs({ "OpenShop", "OpenMap", "OpenRank", "CloseAll", "PlayCards" }) do
	local e = Instance.new("BindableEvent")
	e.Name = name
	e.Parent = busFolder
	ClientState.Bus[name] = e
end

function ClientState.ServerNow(): number
	return os.time() + ClientState.TimeOffset
end

local function setProfile(p)
	if not p then
		return
	end
	ClientState.Profile = p
	if p.ServerTime then
		ClientState.TimeOffset = p.ServerTime - os.time()
	end
	changed:Fire(p)
end
ClientState.SetProfile = setProfile

-- Toasts ------------------------------------------------------------------
function ClientState.Notify(data: { [string]: any })
	local root = ClientState.Gui()
	if not toastHolder or not toastHolder.Parent then
		toastHolder = UI.New("Frame", {
			Name = "Toasts", BackgroundTransparency = 1, Size = UDim2.new(0, 460, 1, -260),
			Position = UDim2.new(0.5, 0, 0, 210), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 50, Parent = root,
		})
		UI.New("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = toastHolder })
	end
	local color = data.Color or UI.Colors.Gold
	local height = data.Big and 70 or 54
	local holder, body = UI.Panel({
		Name = "Toast", Size = UDim2.fromOffset(data.Big and 460 or 400, height), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0),
		Top = UI.Colors.PanelLight, Bottom = UI.Colors.PanelDark, Radius = 16, ZIndex = 50, Parent = toastHolder,
	})
	holder.LayoutOrder = os.clock() * 100
	local accent = UI.New("Frame", { BackgroundColor3 = color, Size = UDim2.new(0, 8, 1, -16), Position = UDim2.fromOffset(8, 8), ZIndex = 51, Parent = body })
	UI.Corner(accent, 4)
	local iconHolder = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(height - 16, height - 16), Position = UDim2.fromOffset(24, 8), ZIndex = 51, Parent = body })
	UI.GlyphIcon(data.Icon or "Star", color, iconHolder, 52)
	UI.Label({
		Text = data.Text or "", Size = UDim2.new(1, -(height + 30), 1, -12), Position = UDim2.fromOffset(height + 20, 6),
		XAlign = Enum.TextXAlignment.Left, ZIndex = 52, Parent = body, MaxTextSize = data.Big and 24 or 20, Font = UI.Font,
	})
	UI.PopIn(holder, 0.3)
	task.delay(data.Duration or 3.8, function()
		if holder.Parent then
			UI.PopOut(holder, 0.25, function()
				holder:Destroy()
			end)
		end
	end)
end

function ClientState.Init()
	busFolder.Parent = ReplicatedStorage
	Net.Event("ProfileUpdated").OnClientEvent:Connect(setProfile)
	Net.Event("Notify").OnClientEvent:Connect(ClientState.Notify)
	task.spawn(function()
		local ok, p = pcall(function()
			return Net.Function("GetProfile"):InvokeServer()
		end)
		if ok then
			setProfile(p)
		end
	end)
end

return ClientState
