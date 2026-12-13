local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    SilentAim = false,
    ShowFOV = false,
    FOVRadius = 130,
    TargetPart = "Head",
    TeamCheck = false,
    WallCheck = false,
    ForceFieldCheck = false,
    HitChance = 100
}

local AIM_PARTS = {"Head", "HumanoidRootPart", "Random"}
local running = false
local rng = Random.new()

local function getCamera()
    return Workspace.CurrentCamera
end

local function hasForceField(character)
    return character:FindFirstChildOfClass("ForceField") ~= nil
end

local function isVisible(targetPart)
    local cam = getCamera()
    if not cam or not LocalPlayer.Character then return false end
    local ignoreList = {LocalPlayer.Character, targetPart.Parent}
    local obscuring = cam:GetPartsObscuringTarget({targetPart.Position}, ignoreList)
    return #obscuring == 0
end

local function getAimPart(character, partName)
    if partName == "Random" then
        return character[AIM_PARTS[rng:NextInteger(1, #AIM_PARTS)]] or character.PrimaryPart
    end
    return character:FindFirstChild(partName) or character.PrimaryPart
end

local function getClosestTarget()
    local cam = getCamera()
    if not cam then return nil end

    local closestEnemy = nil
    local smallestScreenDistance = math.huge
    local centerX = cam.ViewportSize.X / 2
    local centerY = cam.ViewportSize.Y / 2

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

        local screenPos, onScreen = cam:WorldToViewportPoint(targetPart.Position)
        if not onScreen then continue end

        local distFromCenter = math.sqrt((screenPos.X - centerX)^2 + (screenPos.Y - centerY)^2)
        if distFromCenter > CONFIG.FOVRadius then continue end

        if CONFIG.WallCheck and not isVisible(targetPart) then continue end

        if distFromCenter < smallestScreenDistance then
            smallestScreenDistance = distFromCenter
            closestEnemy = targetPart
        end
    end

    return closestEnemy
end

local function calculateChance(percentage)
    percentage = math.floor(percentage)
    local chance = math.floor(rng:NextNumber(0, 1) * 100) / 100
    return chance <= percentage / 100
end

local RAY_METHODS = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true
}

local RAY_OBJECT_METHODS = {
    ViewportPointToRay = true,
    ScreenPointToRay = true
}

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    if checkcaller() then return oldNamecall(...) end

    local method = getnamecallmethod()

    if CONFIG.SilentAim and not running and (RAY_METHODS[method] or RAY_OBJECT_METHODS[method]) then
        running = true
        
        -- ✅ TASK.SPAWN PRA NÃO TRAVAR A TELA!
        local hitPart = nil
        task.spawn(function()
            if calculateChance(CONFIG.HitChance) then
                hitPart = getClosestTarget()
            end
            running = false
        end)

        task.wait()

        if hitPart then
            local cam = getCamera()
            if cam then
                if RAY_METHODS[method] then
                    local origin = select(2, ...)
                    local direction = (hitPart.Position - origin).Unit * 1000
                    return oldNamecall(select(1, ...), origin, direction, select(4, ...))
                else
                    local origin = cam.CFrame.Position
                    return Ray.new(origin, (hitPart.Position - origin).Unit * 1000)
                end
            end
        end
    end

    return oldNamecall(...)
end))

local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 100
fovCircle.Radius = CONFIG.FOVRadius
fovCircle.Filled = false
fovCircle.Visible = false
fovCircle.ZIndex = 999
fovCircle.Transparency = 1
fovCircle.Color = Color3.fromRGB(54, 57, 241)

RunService.RenderStepped:Connect(function()
    local cam = getCamera()
    if not cam then return end
    if CONFIG.ShowFOV then
        fovCircle.Radius = CONFIG.FOVRadius
        fovCircle.Position = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
        fovCircle.Visible = true
    else
        fovCircle.Visible = false
    end
end)

-- ✅ LINK DA RAYFIELD SIRIUS.MENU!!!
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim + FOV",
    LoadingTitle = "Carregando...",
    LoadingSubtitle = "por MVSD",
    Theme = "Default"
})

local TabPrincipal = Window:CreateTab("Principal")

TabPrincipal:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.SilentAim = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Mostrar FOV",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.ShowFOV = value
    end
})

TabPrincipal:CreateSlider({
    Name = "Tamanho do FOV",
    Range = {0, 500},
    CurrentValue = 130,
    Increment = 1,
    Callback = function(value)
        CONFIG.FOVRadius = value
    end
})

TabPrincipal:CreateDropdown({
    Name = "Parte do Alvo",
    Options = AIM_PARTS,
    CurrentValue = "Head",
    Callback = function(value)
        CONFIG.TargetPart = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.WallCheck = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.TeamCheck = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Force Field Check",
    CurrentValue = false,
    Callback = function(value)
        CONFIG.ForceFieldCheck = value
    end
})

TabPrincipal:CreateSlider({
    Name = "Hit Chance",
    Range = {0, 100},
    CurrentValue = 100,
    Increment = 1,
    Callback = function(value)
        CONFIG.HitChance = value
    end
})
