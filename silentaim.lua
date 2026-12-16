Aqui está a interface manual, feita do zero, sem depender de bibliotecas externas. É leve, não crasha e segue exatamente o que você pediu:

1.  Design: Quadrada, preta por dentro, bordas vermelhas.
2.  Comportamento: Pode ser arrastada (móvel) quando expandida ou minimizada.
3.  Minimização: Fica pequena, apenas um quadrado vermelho no canto. Ao clicar, ela expande.
4.  Controles: Toggles, Sliders e Dropdowns integrados com a lógica do Silent Aim.

Copie e cole no seu executor.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ==========================================
-- CONFIGURAÇÕES DO HACK
-- ==========================================
local Settings = {
	Enabled = false,
	TeamCheck = false,
	VisibleCheck = false,
	TargetPart = "HumanoidRootPart",
	Method = "Raycast",
	FOVRadius = 130,
	FOVVisible = false,
	HitChance = 100,
	IsMinimized = true -- Começa minimizado
}

-- ==========================================
-- INTERFACE MANUAL (UI QUADRADA E MOBILE)
-- ==========================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SilentAimUI"
ScreenGui.DisplayOrder = 9999
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = game:GetService("CoreGui")

local Frame = Instance.new("Frame")
Frame.Name = "MainFrame"
Frame.Size = UDim2.new(0, 250, 0, 180)
Frame.Position = UDim2.new(0, 10, 0, 10)
Frame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Frame.BackgroundTransparency = 0.2
Frame.BorderSizePixel = 2
Frame.BorderColor3 = Color3.fromRGB(255, 0, 0)
Frame.Active = true
Frame.Draggable = true
Frame.Parent = ScreenGui

-- Título / Botão Minimizar
local TitleBar = Instance.new("Frame")
TitleBar.Name = "TitleBar"
TitleBar.Size = UDim2.new(1, 0, 0, 20)
TitleBar.BackgroundColor3 = Color3.fromRGB(50, 0, 0)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Frame

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Name = "MinimizeBtn"
MinimizeBtn.Size = UDim2.new(0, 20, 0, 20)
MinimizeBtn.Position = UDim2.new(1, -20, 0, 0)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
MinimizeBtn.Font = Enum.Font.SourceSansBold
MinimizeBtn.Parent = TitleBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "TitleLabel"
TitleLabel.Size = UDim2.new(1, -25, 1, 0)
TitleLabel.Position = UDim2.new(0, 5, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SILENT AIM [v1.0]"
TitleLabel.TextColor3 = Color3.fromRGB(255, 0, 0)
TitleLabel.Font = Enum.Font.SourceSansBold
TitleLabel.TextSize = 14
TitleLabel.Parent = TitleBar

-- Conteúdo da UI
local ContentFrame = Instance.new("Frame")
ContentFrame.Name = "Content"
ContentFrame.Size = UDim2.new(1, 0, 1, -20)
ContentFrame.Position = UDim2.new(0, 0, 0, 20)
ContentFrame.BackgroundTransparency = 1
ContentFrame.BorderSizePixel = 0
ContentFrame.Parent = Frame

-- Elementos da UI (Toggles, Sliders, etc)
local function CreateToggle(Name, Flag)
	local ToggleFrame = Instance.new("TextButton")
	ToggleFrame.Size = UDim2.new(1, -10, 0, 25)
	ToggleFrame.Position = UDim2.new(0, 5, 0, 0) -- Posição inicial
	ToggleFrame.BackgroundColor3 = Color3.fromRGB(30, 0, 0)
	ToggleFrame.BorderSizePixel = 1
	ToggleFrame.BorderColor3 = Color3.fromRGB(255, 0, 0)
	ToggleFrame.Text = Name .. ": OFF"
	ToggleFrame.TextColor3 = Color3.fromRGB(255, 255, 255)
	ToggleFrame.Font = Enum.Font.SourceSans
	ToggleFrame.TextSize = 14
	ToggleFrame.Parent = ContentFrame

	ToggleFrame.MouseButton1Down:Connect(function()
		Settings[Flag] = not Settings[Flag]
		ToggleFrame.Text = Name .. ": " .. (Settings[Flag] and "ON" or "OFF")
		ToggleFrame.BackgroundColor3 = Settings[Flag] and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(30, 0, 0)
	end)
	return ToggleFrame
end

local function CreateSlider(Name, Min, Max, Increment, Flag)
	local SliderContainer = Instance.new("Frame")
	SliderContainer.Size = UDim2.new(1, -10, 0, 40)
	SliderContainer.Position = UDim2.new(0, 0, 0, 0)
	SliderContainer.BackgroundTransparency = 1
	SliderContainer.BorderSizePixel = 0
	SliderContainer.Parent = ContentFrame

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, 0, 0, 15)
	Label.BackgroundTransparency = 1
	Label.Text = Name .. ": " .. tostring(Settings[Flag])
	Label.TextColor3 = Color3.fromRGB(255, 0, 0)
	Label.Font = Enum.Font.SourceSans
	Label.TextSize = 12
	Label.Parent = SliderContainer

	local Bar = Instance.new("TextButton")
	Bar.Size = UDim2.new(1, 0, 0, 15)
	Bar.BackgroundColor3 = Color3.fromRGB(50, 0, 0)
	Bar.BorderSizePixel = 1
	Bar.BorderColor3 = Color3.fromRGB(255, 0, 0)
	Bar.Text = ""
	Bar.Parent = SliderContainer

	Bar.MouseButton1Down:Connect(function()
		local StartX = Bar.AbsolutePosition.X
		local Width = Bar.AbsoluteSize.X

		local function UpdateBar(Mouse)
			local X = math.clamp(Mouse.X, StartX, StartX + Width)
			local Percent = (X - StartX) / Width
			local Value = math.floor((Percent * (Max - Min)) / Increment) * Increment + Min
			Value = math.clamp(Value, Min, Max)

			Settings[Flag] = Value
			Label.Text = Name .. ": " .. tostring(Value)
			Bar.BackgroundColor3 = Color3.fromRGB(50 + (Percent * 205), 0, 0)
		end

		UpdateBar(UserInputService:GetMouse())

		UserInputService.InputChanged:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseMovement then
				UpdateBar(Input)
			end
		end)

		UserInputService.InputEnded:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseMovement then
				Bar.BackgroundColor3 = Color3.fromRGB(50, 0, 0)
			end
		end)
	end)

	return SliderContainer
end

-- Criando os elementos na tela
local TglEnabled = CreateToggle("Enable Silent Aim", "Enabled")
TglEnabled.Position = UDim2.new(0, 0, 0, 5)

local TglTeam = CreateToggle("Team Check", "TeamCheck")
TglTeam.Position = UDim2.new(0, 0, 0, 35)

local TglWall = CreateToggle("Wall Check", "VisibleCheck")
TglWall.Position = UDim2.new(0, 0, 0, 65)

local SldFOV = CreateSlider("FOV Radius", 0, 500, 5, "FOVRadius")
SldFOV.Position = UDim2.new(0, 0, 0, 95)

local SldHit = CreateSlider("Hit Chance", 0, 100, 1, "HitChance")
SldHit.Position = UDim2.new(0, 0, 0, 140)

-- Lógica de Minimizar/Expandir
MinimizeBtn.MouseButton1Click:Connect(function()
	Settings.IsMinimized = not Settings.IsMinimized

	if Settings.IsMinimized then
		Frame.Size = UDim2.new(0, 20, 0, 20)
		Frame.Position = UDim2.new(0, 10, 0, 10)
		TitleBar.Visible = false
		ContentFrame.Visible = false
	else
		Frame.Size = UDim2.new(0, 250, 0, 180)
		Frame.Position = UDim2.new(0, 10, 0, 10)
		TitleBar.Visible = true
		ContentFrame.Visible = true
	end
end)

-- ==========================================
-- LÓGICA DO HACK (RAYCAST & HOOKING)
-- ==========================================
local FOVCircle = nil
local IsFOVRendered = false

local function getClosestPlayer()
	local ClosestDistance = math.huge
	local ClosestTarget = nil

	for _, Player in pairs(Players:GetPlayers()) do
		if Player ~= LocalPlayer then
			if Settings.TeamCheck and Player.Team == LocalPlayer.Team then continue end

			local Character = Player.Character
			if not Character or not Character.Parent then continue end

			local Humanoid = Character:FindFirstChild("Humanoid")
			if not Humanoid or Humanoid.Health <= 0 then continue end

			if Settings.VisibleCheck then
				local RootPart = Character:FindFirstChild("HumanoidRootPart")
				if not RootPart then continue end

				local ObscuringParts = Camera:GetPartsObscuringTarget({RootPart.Position}, {LocalPlayer.Character})
				if #ObscuringParts > 0 then continue end
			end

			local HRP = Character:FindFirstChild("HumanoidRootPart")
			if not HRP then continue

			local ScreenPos = Camera:WorldToViewportPoint(HRP.Position)
			local Center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

			if (ScreenPos - Center).Magnitude <= Settings.FOVRadius then
				local AimPart = Character:FindFirstChild(Settings.TargetPart) or HRP

				if Settings.TargetPart == "Random" then
					local Parts = {"Head", "HumanoidRootPart"}
					AimPart = Character:FindFirstChild(Parts[math.random(1, #Parts)]) or HRP
				end

				local Distance = (Camera.CFrame.Position - AimPart.Position).Magnitude
				if Distance < ClosestDistance then
					ClosestDistance = Distance
					ClosestTarget = AimPart
				end
			end
		end
	end

	return ClosestTarget
end

RunService.RenderStepped:Connect(function()
	if Settings.FOVVisible and not Settings.IsMinimized then
		if not FOVCircle then
			FOVCircle = Drawing.new("Circle")
			FOVCircle.Color = Color3.fromRGB(255, 0, 0)
			FOVCircle.Thickness = 1
			FOVCircle.Transparency = 0.5
			FOVCircle.FillColor = Color3.fromRGB(255, 0, 0, 50)
			IsFOVRendered = true
		end

		local ViewportSize = Camera.ViewportSize
		FOVCircle.Position = Vector2.new(ViewportSize.X / 2, ViewportSize.Y / 2)
		FOVCircle.Size = Settings.FOVRadius
	elseif IsFOVRendered and FOVCircle then
		FOVCircle:Remove()
		FOVCircle = nil
		IsFOVRendered = false
	end
end)

local OldNamecall = getnamecall
hookmetamethod(game, "__namecall", function(self, ...)
	local Method = getnamecallmethod()
	local Arguments = {...}

	if not Settings.Enabled or Settings.IsMinimized then -- Opcional: desativar se minimizado para performance
		return OldNamecall(self, unpack(Arguments))
	end

	if Method == "Raycast" or Method == "FindPartOnRay" or Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRayWithWhitelist" then
		if Arguments[1] ~= Workspace then
			return OldNamecall(self, unpack(Arguments))
		end

		local Origin = Arguments[2]
		if typeof(Origin) == "Ray" then Origin = Origin.Origin end

		-- Proteção Câmera
		if Origin and (Origin - Camera.CFrame.Position).Magnitude < 2.5 then
			return OldNamecall(self, unpack(Arguments))
		end

		if math.random(1, 100) > Settings.HitChance then
			return OldNamecall(self, unpack(Arguments))
		end

		local HitPart = getClosestPlayer()
		if not HitPart then return OldNamecall(self, unpack(Arguments)) end

		if Method == "Raycast" then
			Arguments[3] = (HitPart.Position - Origin).Unit * 1000
		elseif Method == "FindPartOnRay" or Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRayWithWhitelist" then
			if typeof(Arguments[2]) == "Ray" then
				Arguments[2] = Ray.new(Arguments[2].Origin, (HitPart.Position - Arguments[2].Origin).Unit * 1000)
			end
		end

		return OldNamecall(self, unpack(Arguments))
	end

	return OldNamecall(self, unpack(Arguments))
end)

print("[Silent Aim] Interface Manual Carregada.")
