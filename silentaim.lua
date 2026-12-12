local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local lp = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local CONFIG = {
    SilentAim = false,
    ShowFOV = false,
    FOVSize = 100,
    AimPart = "Cabeça",
    WallCheck = false,
    TeamCheck = false,
    ForceFieldCheck = false,
    IgnoreFriends = false,
    IgnoredTeamName = "Nenhum",
    NoClip = false,
    JumpPower = 50,
    WalkSpeed = 16,
    InfinityJump = false
}

local AIM_PARTS = {"Cabeça", "Torso", "Random"}

local function getTeamList()
    local lista = {"Nenhum"}
    for _, time in ipairs(Teams:GetTeams()) do
        table.insert(lista, time.Name)
    end
    return lista
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function hasForceField(character)
    if not character then return false end
    return character:FindFirstChildOfClass("ForceField") ~= nil
end

local function isSameTeam(player)
    if not lp.Team or not player.Team then return false end
    return lp.Team == player.Team
end

local function isIgnoredTeam(player)
    if CONFIG.IgnoredTeamName == "Nenhum" then return false end
    if not player.Team then return false end
    return player.Team.Name == CONFIG.IgnoredTeamName
end

local function isWallBlocking(startPos, endPos)
    rayParams.FilterDescendantsInstances = {lp.Character}
    local result = Workspace:Raycast(startPos, endPos - startPos, rayParams)
    return result ~= nil
end

local function getAimPartFromCharacter(character, aimPartName)
    if aimPartName == "Cabeça" then
        return character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
    elseif aimPartName == "Torso" then
        return character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
    else
        local parts = {}
        for _, p in ipairs(character:GetChildren()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                table.insert(parts, p)
            end
        end
        return #parts > 0 and parts[math.random(#parts)] or character:FindFirstChild("HumanoidRootPart")
    end
end

local function getAimTarget(worldTouchPosition)
    local closestEnemy = nil
    local smallestDistance = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player == lp then continue end
        local character = player.Character
        if not character then continue end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then continue end

        if CONFIG.TeamCheck and isSameTeam(player) then continue end
        if isIgnoredTeam(player) then continue end
        if CONFIG.ForceFieldCheck and hasForceField(character) then continue end

        local targetPart = getAimPartFromCharacter(character, CONFIG.AimPart)
        if not targetPart then continue end

        if CONFIG.WallCheck and isWallBlocking(lp.Character.HumanoidRootPart.Position, targetPart.Position) then
            continue
        end

        local distance = (targetPart.Position - worldTouchPosition).Magnitude
        if distance < smallestDistance then
            smallestDistance = distance
            closestEnemy = targetPart
        end
    end
    return closestEnemy
end

UserInputService.TouchTapInWorld:Connect(function(touchWorldPosition)
    if not CONFIG.SilentAim then return end

    local target = getAimTarget(touchWorldPosition)
    if target then
        print("[LOCALPLAYER] ARMA/FACA — Toque redirecionado pro alvo!")
    end
end)

-- // NOCLIP LOOP
RunService.Stepped:Connect(function()
    if CONFIG.NoClip and lp.Character then
        for _, p in ipairs(lp.Character:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanCollide = false
            end
        end
    end
    if lp.Character then
        local hum = lp.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.JumpPower = CONFIG.JumpPower
            hum.WalkSpeed = CONFIG.WalkSpeed
        end
    end
end)

-- // INFINITY JUMP
UserInputService.JumpRequest:Connect(function()
    if CONFIG.InfinityJump and lp.Character then
        local hum = lp.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VisualFOV_Gui"
ScreenGui.IgnoreGuiInset = true
ScreenGui.ResetOnSpawn = false

local sucesso = pcall(function()
    ScreenGui.Parent = CoreGui
end)
if not sucesso then
    ScreenGui.Parent = lp:WaitForChild("PlayerGui")
end

local CirculoFOV = Instance.new("Frame")
CirculoFOV.Name = "Circulo"
CirculoFOV.AnchorPoint = Vector2.new(0.5, 0.5)
CirculoFOV.Position = UDim2.new(0.5, 0, 0.5, 0)
CirculoFOV.Size = UDim2.new(0, CONFIG.FOVSize * 2, 0, CONFIG.FOVSize * 2)
CirculoFOV.BackgroundTransparency = 1
CirculoFOV.Visible = CONFIG.ShowFOV
CirculoFOV.Parent = ScreenGui

local BordaRedonda = Instance.new("UICorner")
BordaRedonda.CornerRadius = UDim.new(1, 0)
BordaRedonda.Parent = CirculoFOV

local LinhaBranca = Instance.new("UIStroke")
LinhaBranca.Color = Color3.fromRGB(255, 255, 255)
LinhaBranca.Thickness = 1.5
LinhaBranca.Transparency = 0.2
LinhaBranca.Parent = CirculoFOV

local Window = Rayfield:CreateWindow({
    Name = "MVSD SCRIPT",
    LoadingTitle = "Carregando...",
    LoadingSubtitle = "",
    ConfigurationSaving = {
        Enabled = false
    }
})

local TabCombate = Window:CreateTab("Combate", 4483362458)
local TabPlayer = Window:CreateTab("Player", 4483362458)
local TabVisual = Window:CreateTab("Visual", 4483362458)

TabCombate:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Flag = "SilentAimToggle",
    Callback = function(Value)
        CONFIG.SilentAim = Value
    end,
})

TabCombate:CreateToggle({
    Name = "Mostrar FOV",
    CurrentValue = false,
    Flag = "ToggleFOV",
    Callback = function(Value)
        CONFIG.ShowFOV = Value
        CirculoFOV.Visible = Value
    end,
})

TabCombate:CreateSlider({
    Name = "Tamanho do FOV",
    Range = {0, 500},
    Increment = 1,
    Suffix = "px",
    CurrentValue = 100,
    Flag = "SliderFOV",
    Callback = function(Value)
        CONFIG.FOVSize = Value
        CirculoFOV.Size = UDim2.new(0, Value * 2, 0, Value * 2)
    end,
})

TabCombate:CreateDropdown({
    Name = "Parte pra acertar",
    Options = AIM_PARTS,
    CurrentOption = {"Cabeça"},
    Flag = "AimPartSelect",
    Callback = function(v)
        CONFIG.AimPart = v[1]
    end,
})

TabCombate:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Flag = "WallCheckToggle",
    Callback = function(Value)
        CONFIG.WallCheck = Value
    end,
})

TabCombate:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Flag = "TeamCheckToggle",
    Callback = function(Value)
        CONFIG.TeamCheck = Value
    end,
})

TabCombate:CreateToggle({
    Name = "Force Field Check",
    CurrentValue = false,
    Flag = "ForceFieldCheckToggle",
    Callback = function(Value)
        CONFIG.ForceFieldCheck = Value
    end,
})

TabCombate:CreateDropdown({
    Name = "Ignore Team",
    Options = getTeamList(),
    CurrentOption = {"Nenhum"},
    Flag = "IgnoreTeamDropdown",
    Callback = function(v)
        CONFIG.IgnoredTeamName = v[1]
    end,
})

TabCombate:CreateToggle({
    Name = "Ignore Friends",
    CurrentValue = false,
    Flag = "IgnoreFriendsToggle",
    Callback = function(Value)
        CONFIG.IgnoreFriends = Value
    end,
})

TabPlayer:CreateToggle({
    Name = "NoClip",
    CurrentValue = false,
    Flag = "NoClipToggle",
    Callback = function(Value)
        CONFIG.NoClip = Value
    end,
})

TabPlayer:CreateSlider({
    Name = "Jump Power",
    Range = {0, 300},
    Increment = 1,
    CurrentValue = 50,
    Flag = "JumpPowerSlider",
    Callback = function(Value)
        CONFIG.JumpPower = Value
    end,
})

TabPlayer:CreateSlider({
    Name = "Speed Power",
    Range = {0, 300},
    Increment = 1,
    CurrentValue = 16,
    Flag = "SpeedSlider",
    Callback = function(Value)
        CONFIG.WalkSpeed = Value
    end,
})

TabPlayer:CreateToggle({
    Name = "Infinity Jump",
    CurrentValue = false,
    Flag = "InfinityJumpToggle",
    Callback = function(Value)
        CONFIG.InfinityJump = Value
    end,
})
