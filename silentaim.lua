local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    SilentAim = false,
    ShowFOV = false,
    FOVRadius = 130,
    TargetPart = "Head",
    TeamCheck = false,
    WallCheck = false,
    ForceFieldCheck = false,
    IgnoreFriends = false,
    HitChance = 100,
    ESP = false,
    NoClip = false,
    JumpPower = 50,
    WalkSpeed = 16,
    InfinityJump = false
}

local AIM_PARTS = {"Head", "HumanoidRootPart", "Random"}

local function getTeamList()
    local list = {"Nenhum"}
    for _, team in ipairs(Teams:GetTeams()) do
        table.insert(list, team.Name)
    end
    return list
end

local function hasForceField(character)
    return character:FindFirstChildOfClass("ForceField") ~= nil
end

local function isVisible(targetPart)
    if not LocalPlayer.Character then return false end
    local ignoreList = {LocalPlayer.Character, targetPart.Parent}
    local obscuring = Camera:GetPartsObscuringTarget({targetPart.Position}, ignoreList)
    return #obscuring == 0
end

local function getAimPart(character, partName)
    if partName == "Random" then
        return character[AIM_PARTS[math.random(1, #AIM_PARTS)]] or character.PrimaryPart
    end
    return character:FindFirstChild(partName) or character.PrimaryPart
end

local function getClosestTarget()
    local closestEnemy = nil
    local smallestScreenDistance = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local character = player.Character
        if not character then continue end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then continue end

        if CONFIG.TeamCheck and player.Team == LocalPlayer.Team then continue end
        if CONFIG.ForceFieldCheck and hasForceField(character) then continue end

        local targetPart = getAimPart(character, CONFIG.TargetPart)
        if not targetPart then continue end

        local screenPos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
        if not onScreen then continue end

        local centerX = Camera.ViewportSize.X / 2
        local centerY = Camera.ViewportSize.Y / 2
        local distFromCenter = math.sqrt((screenPos.X - centerX)^2 + (screenPos.Y - centerY)^2)

        if distFromCenter <= CONFIG.FOVRadius then
            if CONFIG.WallCheck and not isVisible(targetPart) then continue end
            if distFromCenter < smallestScreenDistance then
                smallestScreenDistance = distFromCenter
                closestEnemy = targetPart
            end
        end
    end
    return closestEnemy
end

local function calculateChance(percentage)
    percentage = math.floor(percentage)
    local chance = math.floor(Random.new():NextNumber(0, 1) * 100) / 100
    return chance <= percentage / 100
end

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local method = getnamecallmethod()
    local args = {...}

    if CONFIG.SilentAim and calculateChance(CONFIG.HitChance) then
        if method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" then
            local hitPart = getClosestTarget()
            if hitPart then
                local origin = args[2]
                local direction = (hitPart.Position - origin).Unit * 1000
                return oldNamecall(args[1], origin, direction, args[4])
            end
        elseif method == "ViewportPointToRay" or method == "ScreenPointToRay" then
            local hitPart = getClosestTarget()
            if hitPart then
                local origin = Camera.CFrame.p
                return Ray.new(origin, (hitPart.Position - origin).Unit * 1000)
            end
        end
    end

    return oldNamecall(...)
end))

-- CÍRCULO DO FOV
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 100
fovCircle.Radius = CONFIG.FOVRadius
fovCircle.Filled = false
fovCircle.Visible = CONFIG.ShowFOV
fovCircle.ZIndex = 999
fovCircle.Transparency = 1
fovCircle.Color = Color3.fromRGB(54, 57, 241)

RunService.RenderStepped:Connect(function()
    fovCircle.Radius = CONFIG.FOVRadius
    fovCircle.Visible = CONFIG.ShowFOV
    fovCircle.Position = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
end)

RunService.Stepped:Connect(function()
    if CONFIG.NoClip and LocalPlayer.Character then
        for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
    if LocalPlayer.Character then
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.JumpPower = CONFIG.JumpPower
            humanoid.WalkSpeed = CONFIG.WalkSpeed
        end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if CONFIG.InfinityJump and LocalPlayer.Character then
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

local Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source"))()

local Window = Rayfield:CreateWindow({
    Name = "MVSD Silent Aim",
    LoadingTitle = "Carregando...",
    LoadingSubtitle = "por MVSD",
    Theme = "Default"
})

local TabCombate = Window:CreateTab("Combate")
local TabMovimento = Window:CreateTab("Movimento")
local TabVisual = Window:CreateTab("Visual")

TabCombate:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.SilentAim = value
    end
})

TabCombate:CreateToggle({
    Name = "Mostrar FOV",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.ShowFOV = value
    end
})

TabCombate:CreateSlider({
    Name = "Tamanho do FOV",
    Range = {0, 500},
    CurrentValue = 130,
    Increment = 1,
    Callback = function(value)
        CONFIG.FOVRadius = value
    end
})

TabCombate:CreateDropdown({
    Name = "Parte do Alvo",
    Options = AIM_PARTS,
    CurrentValue = "Head",
    Callback = function(value)
        CONFIG.TargetPart = value
    end
})

TabCombate:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.WallCheck = value
    end
})

TabCombate:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.TeamCheck = value
    end
})

TabCombate:CreateToggle({
    Name = "Force Field Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.ForceFieldCheck = value
    end
})

TabCombate:CreateSlider({
    Name = "Hit Chance",
    Range = {0, 100},
    CurrentValue = 100,
    Increment = 1,
    Callback = function(value)
        CONFIG.HitChance = value
    end
})

TabMovimento:CreateToggle({
    Name = "No Clip",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.NoClip = value
    end
})

TabMovimento:CreateSlider({
    Name = "Jump Power",
    Range = {1, 200},
    CurrentValue = 50,
    Increment = 1,
    Callback = function(value)
        CONFIG.JumpPower = value
    end
})

TabMovimento:CreateSlider({
    Name = "Walk Speed",
    Range = {1, 200},
    CurrentValue = 16,
    Increment = 1,
    Callback = function(value)
        CONFIG.WalkSpeed = value
    end
})

TabMovimento:CreateToggle({
    Name = "Infinity Jump",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.InfinityJump = value
    end
})

TabVisual:CreateToggle({
    Name = "ESP",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.ESP = value
    end
})
``
