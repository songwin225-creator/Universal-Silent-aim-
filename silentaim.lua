--// MVSD Silent Aim | UI: Rayfield (Mobile Friendly)
--// Arma + faca via namecall hook | tiro direto | sem freeze | sem recursao
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

--// Config
local Config = {
    SilentAim       = false,
    FOV             = 100,   -- 0 a 500
    HitChance       = 100,   -- 0% a 100%
    ShowFOV         = true,
    TeamCheck       = true,
    ForceFieldCheck = true,
    WallCheck       = true,
}

--// Guard: chamadas de ray feitas PELO PROPRIO hook (WallCheck)
--// passam reto, evitando loop aninhado com HitChance 100%
local inHook = false

--// FOV Circle (Drawing)
local Circle = Drawing.new("Circle")
Circle.Thickness = 1.5
Circle.NumSides = 100
Circle.Radius = Config.FOV
Circle.Filled = false
Circle.Color = Color3.fromRGB(255, 255, 255)
Circle.Transparency = 0.8
Circle.Visible = false

--// Centro da tela (fixo)
local function GetScreenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

--// Atualiza o circle todo frame => SEMPRE no centro, parado
RunService.RenderStepped:Connect(function()
    Circle.Radius = Config.FOV
    Circle.Position = GetScreenCenter()
    Circle.Visible = Config.ShowFOV and Config.SilentAim
end)

--// Wall Check
local function WallCheck(targetChar)
    if not Config.WallCheck then return true end

    local origin = Camera.CFrame.Position
    local targetPart = targetChar.PrimaryPart or targetChar:FindFirstChild("HumanoidRootPart")
    if not targetPart then return false end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = {LocalPlayer.Character, targetChar}

    local result = workspace:Raycast(origin, targetPart.Position - origin, rayParams)
    return result == nil
end

--// ForceField Check
local function ForceFieldCheck(targetChar)
    if not Config.ForceFieldCheck then return true end
    return not targetChar:FindFirstChildOfClass("ForceField")
end

--// Team Check
local function TeamCheck(targetPlayer)
    if not Config.TeamCheck then return true end
    return targetPlayer.Team ~= LocalPlayer.Team
end

--// Alvo mais próximo DO CENTRO DA TELA, dentro do FOV
local function GetClosestTarget()
    local closest, closestDist = nil, Config.FOV
    local center = GetScreenCenter()

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer
        and TeamCheck(player)
        and player.Character
        and player.Character:FindFirstChild("Humanoid")
        and player.Character.Humanoid.Health > 0 then

            local char = player.Character
            local part = char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")

            if part
            and ForceFieldCheck(char)
            and WallCheck(char) then

                local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                    if dist < closestDist then
                        closestDist = dist
                        closest = part
                    end
                end
            end
        end
    end
    return closest
end

--// HOOK (namecall): arma + faca
local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local method = getnamecallmethod()

    -- filtro barato: 99% das chamadas saem aqui
    if method ~= "Raycast"
       and method ~= "FindPartOnRay"
       and method ~= "FindPartOnRayWithIgnoreList"
       and method ~= "FindPartOnRayWithWhitelist" then
        return oldNamecall(self, ...)
    end

    -- Raycast so interessa se for no workspace
    if method == "Raycast" and self ~= workspace then
        return oldNamecall(self, ...)
    end

    -- chamada interna (WallCheck): passa reto, sem recursao
    if inHook then
        return oldNamecall(self, ...)
    end

    if not Config.SilentAim then
        return oldNamecall(self, ...)
    end

    local args = {...}

    -- caminho moderno: workspace:Raycast(origin, direction, params)
    if method == "Raycast" then
        if typeof(args[1]) ~= "Vector3" or typeof(args[2]) ~= "Vector3" then
            return oldNamecall(self, ...)
        end
        if math.random(1, 100) <= Config.HitChance then
            inHook = true
            local ok, target = pcall(GetClosestTarget)
            inHook = false
            if ok and target then
                args[2] = (target.Position - args[1]).Unit * args[2].Magnitude
                return oldNamecall(self, unpack(args))
            end
        end
        return oldNamecall(self, ...)

    -- caminho antigo: FindPartOnRay(ray, ...)
    else
        if typeof(args[1]) ~= "Ray" then
            return oldNamecall(self, ...)
        end
        if math.random(1, 100) <= Config.HitChance then
            inHook = true
            local ok, target = pcall(GetClosestTarget)
            inHook = false
            if ok and target then
                local ray = args[1]
                args[1] = Ray.new(ray.Origin, (target.Position - ray.Origin).Unit * ray.Direction.Magnitude)
                return oldNamecall(self, unpack(args))
            end
        end
        return oldNamecall(self, ...)
    end
end))

--// UI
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
        Config.SilentAim = Value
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
    CurrentValue = true,
    Flag = "TeamCheck",
    Callback = function(Value) Config.TeamCheck = Value end,
})

ChecksTab:CreateToggle({
    Name = "ForceField Check",
    CurrentValue = true,
    Flag = "ForceFieldCheck",
    Callback = function(Value) Config.ForceFieldCheck = Value end,
})

ChecksTab:CreateToggle({
    Name = "Wall Check",
    CurrentValue = true,
    Flag = "WallCheck",
    Callback = function(Value) Config.WallCheck = Value end,
})

Rayfield:Notify({
    Title = "MVSD Silent Aim",
    Content = "Carregado! Círculo fixo no centro da tela.",
    Duration = 5,
})
