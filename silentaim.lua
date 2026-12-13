--// MVSD Silent Aim | Base: hook no modulo RayCast do jogo
--// UI: Rayfield (Mobile Friendly)
getgenv().toggled = false -- estado do silent aim (true/false)

--// guarda a funcao original do modulo (so uma vez)
getgenv().old = getgenv().old or
    require(game:GetService("ReplicatedStorage").Module.RayCast).RayIgnoreNonCollideWithIgnoreList

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local Camera     = workspace.CurrentCamera

--// Config da UI
local Config = {
    FOV             = 100,   -- 0 a 500
    HitChance       = 100,   -- 0 a 100
    ShowFOV         = true,
    TeamCheck       = false,
    ForceFieldCheck = false,
    WallCheck       = false,
}

--// scripts que disparam tiro (o hook so mexe neles)
local SHOOTER_SCRIPTS = { "BulletEmitter", "Taser" }

--// parte mirada
local AIM_PART = "HumanoidRootPart" -- o base mira no HRP; pode trocar pra "Head"

--// FOV Circle (branco, fixo no centro)
local Circle = Drawing.new("Circle")
Circle.Thickness = 1.5
Circle.NumSides = 100
Circle.Radius = Config.FOV
Circle.Filled = false
Circle.Color = Color3.fromRGB(255, 255, 255)
Circle.Transparency = 0.8
Circle.Visible = false

RunService.RenderStepped:Connect(function()
    Circle.Radius = Config.FOV
    Circle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    Circle.Visible = Config.ShowFOV and getgenv().toggled
end)

--// Checks
local function TeamCheck(targetPlayer)
    if not Config.TeamCheck then return true end
    return targetPlayer.Team ~= LocalPlayer.Team
end

local function ForceFieldCheck(targetChar)
    if not Config.ForceFieldCheck then return true end
    if targetChar:FindFirstChildOfClass("ForceField") then return false end
    for _, obj in ipairs(targetChar:GetDescendants()) do
        local n = string.lower(obj.Name)
        if n:find("soul") or n:find("imortal") or n:find("immortal")
           or n:find("forcefield") or n:find("invincible") then
            return false
        end
    end
    if targetChar:GetAttribute("Soul") or targetChar:GetAttribute("Invincible") then return false end
    return true
end

local function WallCheck(targetChar)
    if not Config.WallCheck then return true end
    local myChar = LocalPlayer.Character
    if not myChar then return false end
    local targetPart = targetChar.PrimaryPart or targetChar:FindFirstChild("HumanoidRootPart")
    if not targetPart then return false end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = {myChar, targetChar}

    local result = workspace:Raycast(Camera.CFrame.Position, targetPart.Position - Camera.CFrame.Position, rayParams)
    return result == nil
end

--// alvo mais proximo do CENTRO DA TELA dentro do FOV
local function GetClosestTarget()
    local closest, closestDist = nil, Config.FOV
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

    for _, v in ipairs(Players:GetPlayers()) do
        if v ~= LocalPlayer
        and TeamCheck(v)
        and v.Character
        and v.Character:FindFirstChild("Humanoid")
        and v.Character.Humanoid.Health > 0
        and ForceFieldCheck(v.Character) then

            local part = v.Character:FindFirstChild(AIM_PART) or v.Character:FindFirstChild("HumanoidRootPart")
            if part and WallCheck(v.Character) then
                local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                    if dist < closestDist then
                        closestDist = dist
                        closest = v
                    end
                end
            end
        end
    end
    return closest
end

--// HOOK PRINCIPAL: troca o RESULTADO do ray do modulo do jogo
local function hookModule()
    local module = require(game:GetService("ReplicatedStorage").Module.RayCast)
    module.RayIgnoreNonCollideWithIgnoreList = function(...)
        if not getgenv().toggled then
            return getgenv().old(...)
        end

        local nearestDistance, nearestEnemy = 600, nil

        for i, v in pairs(Players:GetPlayers()) do
            if v ~= LocalPlayer
            and TeamCheck(v)
            and v.Character
            and v.Character:FindFirstChild("HumanoidRootPart") then
                local d = (v.Character.HumanoidRootPart.Position
                    - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                if d < nearestDistance then
                    nearestDistance, nearestEnemy = d, v
                end
            end
        end

        local arg = {getgenv().old(...)}

        local callerScript = tostring(getfenv(2).script)
        local isShooter = false
        for _, name in ipairs(SHOOTER_SCRIPTS) do
            if callerScript == name then isShooter = true break end
        end

        if isShooter and nearestEnemy
        and math.random(1, 100) <= Config.HitChance then
            -- aplica FOV: so redireciona se o alvo tiver um part valido
            local target = GetClosestTarget()
            if target then
                arg[1] = target.Character:FindFirstChild(AIM_PART) or target.Character.HumanoidRootPart
                arg[2] = arg[1].Position
            end
        end

        return unpack(arg)
    end
end
hookModule()

--// UI
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "MVSD | Silent Aim",
    LoadingTitle = "MVSD",
    LoadingSubtitle = "Mobile Edition",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

MainTab:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Flag = "SilentAimToggle",
    Callback = function(Value)
        getgenv().toggled = Value
    end,
})

MainTab:CreateSlider({
    Name = "FOV",
    Range = {0, 500},
    Increment = 1,
    Suffix = "px",
    CurrentValue = 100,
    Flag = "FOVSlider",
    Callback = function(Value)
        Config.FOV = Value
    end,
})

MainTab:CreateSlider({
    Name = "Hit Chance",
    Range = {0, 100},
    Increment = 1,
    Suffix = "%",
    CurrentValue = 100,
    Flag = "HitChanceSlider",
    Callback = function(Value)
        Config.HitChance = Value
    end,
})

MainTab:CreateToggle({
    Name = "Show FOV",
    CurrentValue = true,
    Flag = "ShowFOVToggle",
    Callback = function(Value)
        Config.ShowFOV = Value
    end,
})

local ChecksTab = Window:CreateTab("Checks", 4483362458)

ChecksTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Flag = "TeamCheck",
    Callback = function(Value) Config.TeamCheck = Value end,
})

ChecksTab:CreateToggle({
    Name = "ForceField Check (imortal/SOUL)",
    CurrentValue = false,
    Flag = "ForceFieldCheck",
    Callback = function(Value) Config.ForceFieldCheck = Value end,
})

ChecksTab:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Flag = "WallCheck",
    Callback = function(Value) Config.WallCheck = Value end,
})

Rayfield:Notify({
    Title = "MVSD Silent Aim",
    Content = "Carregado! Hook no modulo RayCast do jogo.",
    Duration = 5,
})
