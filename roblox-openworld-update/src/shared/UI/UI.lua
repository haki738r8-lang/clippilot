--[[
	UI.lua – Einheitlicher UI-Baukasten (Stil passend zu den Screenshots:
	runde Formen, kräftige Outlines, FredokaOne, Verläufe, weiche Schatten).
	Alle Panels/Buttons/Icons der neuen Systeme laufen hierüber -> einheitlicher Look.
]]

local TweenService = game:GetService("TweenService")

local UI = {}

UI.Font = Enum.Font.FredokaOne
UI.FontBody = Enum.Font.GothamBold

UI.Colors = {
	Panel = Color3.fromRGB(28, 30, 48),
	PanelLight = Color3.fromRGB(44, 48, 74),
	PanelDark = Color3.fromRGB(16, 17, 30),
	Stroke = Color3.fromRGB(10, 10, 18),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(184, 190, 214),
	Green = Color3.fromRGB(88, 214, 92),
	GreenDark = Color3.fromRGB(46, 150, 60),
	Red = Color3.fromRGB(240, 70, 80),
	RedDark = Color3.fromRGB(170, 34, 50),
	Gold = Color3.fromRGB(255, 200, 60),
	Purple = Color3.fromRGB(150, 100, 255),
	Blue = Color3.fromRGB(70, 160, 255),
	Coins = Color3.fromRGB(255, 206, 64),
	Gems = Color3.fromRGB(90, 220, 255),
}

function UI.New(className: string, props: { [string]: any }?, children: { Instance }?)
	local inst = Instance.new(className)
	if props then
		local parent = props.Parent
		for k, v in pairs(props) do
			if k ~= "Parent" then
				(inst :: any)[k] = v
			end
		end
		if children then
			for _, c in ipairs(children) do
				c.Parent = inst
			end
		end
		if parent then
			inst.Parent = parent
		end
	end
	return inst
end

function UI.Corner(parent: Instance, radius: number | UDim?)
	local c = Instance.new("UICorner")
	if typeof(radius) == "UDim" then
		c.CornerRadius = radius
	else
		c.CornerRadius = UDim.new(0, radius or 12)
	end
	c.Parent = parent
	return c
end

function UI.Stroke(parent: Instance, thickness: number?, color: Color3?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 3
	s.Color = color or UI.Colors.Stroke
	s.Transparency = transparency or 0
	if parent:IsA("TextLabel") or parent:IsA("TextBox") then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

function UI.Gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

function UI.Padding(parent: Instance, px: number)
	return UI.New("UIPadding", {
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), Parent = parent,
	})
end

-- Text mit dicker Outline (Spielstil)
function UI.Label(props: { [string]: any })
	local label = UI.New("TextLabel", {
		BackgroundTransparency = 1,
		Font = props.Font or UI.Font,
		Text = props.Text or "",
		TextColor3 = props.Color or UI.Colors.Text,
		TextScaled = props.TextScaled ~= false,
		TextSize = props.TextSize or 24,
		TextXAlignment = props.XAlign or Enum.TextXAlignment.Center,
		TextYAlignment = props.YAlign or Enum.TextYAlignment.Center,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		ZIndex = props.ZIndex or 1,
		RichText = props.RichText or false,
		Name = props.Name or "Label",
		Parent = props.Parent,
	})
	if props.Stroke ~= false then
		local s = Instance.new("UIStroke")
		s.Thickness = props.StrokeThickness or 2.5
		s.Color = props.StrokeColor or UI.Colors.Stroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = label
	end
	if props.MaxTextSize then
		UI.New("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize, MinTextSize = props.MinTextSize or 8, Parent = label })
	end
	return label
end

-- Panel mit Verlauf, Rand, Innenglanz und weichem Schlagschatten
function UI.Panel(props: { [string]: any })
	local holder = UI.New("Frame", {
		Name = props.Name or "Panel",
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromOffset(300, 200),
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	local z = props.ZIndex or 1
	local shadow = UI.New("Frame", {
		Name = "Shadow", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55,
		Size = UDim2.new(1, 0, 1, 0), Position = UDim2.fromOffset(0, 6), ZIndex = z, Parent = holder,
	})
	UI.Corner(shadow, props.Radius or 18)
	local body = UI.New("Frame", {
		Name = "Body", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder,
	})
	UI.Corner(body, props.Radius or 18)
	UI.Gradient(body, props.Top or UI.Colors.PanelLight, props.Bottom or UI.Colors.Panel)
	UI.Stroke(body, props.StrokeThickness or 3.5, props.StrokeColor or UI.Colors.Stroke)
	local shine = UI.New("Frame", {
		Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9,
		Size = UDim2.new(1, -12, 0.42, 0), Position = UDim2.fromOffset(6, 5), ZIndex = z, Parent = body,
	})
	UI.Corner(shine, (props.Radius or 18) - 4)
	UI.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = 90, Parent = shine,
	})
	return holder, body
end

-- „Juicy“ Button: Verlauf, Unterkante (3D), Hover-/Press-Tweens
function UI.Button(props: { [string]: any })
	local base = props.Color or UI.Colors.Green
	local dark = props.DarkColor or base:Lerp(Color3.new(0, 0, 0), 0.35)
	local z = props.ZIndex or 2
	local holder = UI.New("Frame", {
		Name = props.Name or "Button", BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromOffset(160, 54), Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero, ZIndex = z, LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	local under = UI.New("Frame", {
		Name = "Under", BackgroundColor3 = dark, Size = UDim2.new(1, 0, 1, 0), Position = UDim2.fromOffset(0, 5), ZIndex = z, Parent = holder,
	})
	UI.Corner(under, props.Radius or 14)
	UI.Stroke(under, 3, UI.Colors.Stroke)
	local button = UI.New("TextButton", {
		Name = "Face", AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = holder,
	})
	UI.Corner(button, props.Radius or 14)
	local grad = UI.Gradient(button, base:Lerp(Color3.new(1, 1, 1), 0.22), base)
	UI.Stroke(button, 3, UI.Colors.Stroke)
	local label = UI.Label({
		Text = props.Text or "", Size = UDim2.new(1, -16, 0.7, 0), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 2, Parent = button, MaxTextSize = props.MaxTextSize or 28,
	})
	local scale = UI.New("UIScale", { Parent = holder })

	local enabled = true
	local function setEnabled(on: boolean)
		enabled = on
		local c = on and base or Color3.fromRGB(110, 110, 120)
		grad.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.22), c)
		label.TextTransparency = on and 0 or 0.35
	end

	button.MouseEnter:Connect(function()
		if enabled then
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1.05 }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
		TweenService:Create(button, TweenInfo.new(0.08), { Position = UDim2.fromOffset(0, 0) }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		if enabled then
			TweenService:Create(button, TweenInfo.new(0.06), { Position = UDim2.fromOffset(0, 4) }):Play()
		end
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Position = UDim2.fromOffset(0, 0) }):Play()
	end)
	button.Activated:Connect(function()
		if enabled and props.OnClick then
			TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.94 }):Play()
			task.delay(0.07, function()
				TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end)
			props.OnClick()
		end
	end)

	return holder, {
		Button = button, Label = label, SetEnabled = setEnabled,
		SetText = function(t: string) label.Text = t end,
		SetColor = function(c: Color3)
			base = c
			under.BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.35)
			setEnabled(enabled)
		end,
	}
end

function UI.Tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Pop-In für Panels (Skalierung + Transparenz)
function UI.PopIn(frame: GuiObject, time: number?)
	local scale = frame:FindFirstChildOfClass("UIScale") or UI.New("UIScale", { Parent = frame })
	scale.Scale = 0.6
	frame.Visible = true
	UI.Tween(scale, time or 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

function UI.PopOut(frame: GuiObject, time: number?, callback: (() -> ())?)
	local scale = frame:FindFirstChildOfClass("UIScale") or UI.New("UIScale", { Parent = frame })
	local t = UI.Tween(scale, time or 0.2, { Scale = 0.6 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	t.Completed:Once(function()
		frame.Visible = false
		scale.Scale = 1
		if callback then
			callback()
		end
	end)
end

function UI.FormatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if formatted:sub(1, 1) == "." then
		formatted = formatted:sub(2)
	end
	return formatted
end

function UI.FormatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

--[[ Prozedurale Glyph-Icons (keine fremden Bild-Assets nötig) ]]
function UI.GlyphIcon(kind: string, color: Color3, parent: Instance, zIndex: number?)
	local z = zIndex or 3
	local root = UI.New("Frame", { Name = "Glyph_" .. kind, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = parent })
	UI.New("UIAspectRatioConstraint", { Parent = root })
	local function block(size: UDim2, pos: UDim2, rot: number, c: Color3, radius: number?)
		local f = UI.New("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1), Size = size, Position = pos, AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = rot, ZIndex = z, Parent = root,
		})
		UI.Corner(f, UDim.new(radius or 0.18, 0))
		UI.Gradient(f, c:Lerp(Color3.new(1, 1, 1), 0.35), c, 90)
		UI.Stroke(f, 2.5, UI.Colors.Stroke)
		return f
	end
	if kind == "Cards" then
		block(UDim2.fromScale(0.5, 0.7), UDim2.fromScale(0.38, 0.52), -14, color:Lerp(Color3.new(0, 0, 0), 0.25))
		local front = block(UDim2.fromScale(0.5, 0.7), UDim2.fromScale(0.6, 0.48), 10, color)
		local star = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(255, 230, 140), Size = UDim2.fromScale(0.36, 0.26), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = z, Parent = front })
		UI.Stroke(star, 2, UI.Colors.Stroke)
	elseif kind == "Sword" then
		block(UDim2.fromScale(0.18, 0.72), UDim2.fromScale(0.56, 0.42), 45, Color3.fromRGB(220, 230, 245), 0.4)
		block(UDim2.fromScale(0.5, 0.14), UDim2.fromScale(0.36, 0.62), 45, color, 0.4)
		block(UDim2.fromScale(0.14, 0.28), UDim2.fromScale(0.25, 0.75), 45, Color3.fromRGB(120, 80, 50), 0.4)
	elseif kind == "Star" then
		block(UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), 0, color, 0.12)
		block(UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), 45, color, 0.12)
		block(UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.5, 0.5), 45, Color3.fromRGB(255, 255, 255), 0.5)
	elseif kind == "Gem" then
		block(UDim2.fromScale(0.64, 0.64), UDim2.fromScale(0.5, 0.52), 45, color, 0.14)
		block(UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.42, 0.44), 45, Color3.fromRGB(255, 255, 255), 0.2).BackgroundTransparency = 0.2
	elseif kind == "Coin" then
		block(UDim2.fromScale(0.78, 0.78), UDim2.fromScale(0.5, 0.5), 0, UI.Colors.Coins, 0.5)
		block(UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 0, Color3.fromRGB(255, 236, 140), 0.5)
	elseif kind == "Map" then
		block(UDim2.fromScale(0.8, 0.66), UDim2.fromScale(0.5, 0.5), -6, Color3.fromRGB(240, 226, 190), 0.12)
		block(UDim2.fromScale(0.22, 0.22), UDim2.fromScale(0.6, 0.42), 0, Color3.fromRGB(235, 60, 60), 0.5)
		block(UDim2.fromScale(0.2, 0.14), UDim2.fromScale(0.36, 0.6), 0, Color3.fromRGB(80, 170, 255), 0.5)
	elseif kind == "Rank" then
		block(UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.5, 0.5), 45, color, 0.12)
		block(UDim2.fromScale(0.18, 0.5), UDim2.fromScale(0.22, 0.5), -20, Color3.fromRGB(255, 214, 110), 0.4)
		block(UDim2.fromScale(0.18, 0.5), UDim2.fromScale(0.78, 0.5), 20, Color3.fromRGB(255, 214, 110), 0.4)
	elseif kind == "Skull" then
		block(UDim2.fromScale(0.7, 0.6), UDim2.fromScale(0.5, 0.44), 0, color, 0.35)
		block(UDim2.fromScale(0.46, 0.24), UDim2.fromScale(0.5, 0.76), 0, color, 0.2)
		block(UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.36, 0.46), 0, UI.Colors.Stroke, 0.5)
		block(UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.64, 0.46), 0, UI.Colors.Stroke, 0.5)
	elseif kind == "Golem" then
		block(UDim2.fromScale(0.7, 0.5), UDim2.fromScale(0.5, 0.6), 0, Color3.fromRGB(150, 150, 156), 0.2)
		block(UDim2.fromScale(0.42, 0.32), UDim2.fromScale(0.5, 0.3), 0, Color3.fromRGB(110, 200, 80), 0.2)
		block(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.38, 0.56), 0, color, 0.5)
		block(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.62, 0.56), 0, color, 0.5)
	elseif kind == "Portal" then
		block(UDim2.fromScale(0.66, 0.84), UDim2.fromScale(0.5, 0.52), 0, Color3.fromRGB(110, 106, 130), 0.45)
		block(UDim2.fromScale(0.42, 0.62), UDim2.fromScale(0.5, 0.58), 0, color, 0.45)
	elseif kind == "Chest" then
		block(UDim2.fromScale(0.8, 0.46), UDim2.fromScale(0.5, 0.62), 0, Color3.fromRGB(160, 100, 50), 0.15)
		block(UDim2.fromScale(0.8, 0.3), UDim2.fromScale(0.5, 0.32), 0, Color3.fromRGB(190, 120, 60), 0.3)
		block(UDim2.fromScale(0.18, 0.22), UDim2.fromScale(0.5, 0.5), 0, UI.Colors.Gold, 0.2)
	else
		block(UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.5, 0.5), 0, color, 0.3)
	end
	return root
end

return UI
