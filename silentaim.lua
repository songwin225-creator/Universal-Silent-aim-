-- Silent Aim Específico — COMPLETO
getgenv().toggled = false
getgenv().maxDistance = 600
getgenv().FOVRadius = 130
getgenv().teamCheck = false
getgenv().wallCheck = false
getgenv().forceFieldCheck = false
getgenv().hitChance = 100

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Camera = Workspace.CurrentCamera
local rng = Random.new()

local RayModule = ReplicatedStorage:WaitForChild("Module"):WaitForChild("RayCast")
getgenv().old = getgenv().old or require(RayModule).RayIgnoreNonCollideWithIgnoreList

local function hasForceField(character)
    return character and character:FindFirstChildOfClass("ForceField") ~= nil
end

local function isVisible(fromPos, toPos)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = {Players.LocalPlayer.Character}
    params.FilterType = Enum.RaycastFilterType.Exclude
    local result = Workspace:Raycast(fromPos, toPos - fromPos, params)
    return not result
end

local function inFOV(targetPos)
    local cam = Workspace.CurrentCamera
    local screenPos, onScreen = cam:WorldToViewportPoint(targetPos)
    if not onScreen then return false end
    local centerX = cam.ViewportSize.X / 2
    local centerY = cam.ViewportSize.Y / 2
    local dist = math.sqrt((screenPos.X - centerX)^2 + (screenPos.Y - centerY)^2)
    return dist <= getgenv().FOVRadius
end

local function calculateChance(percentage)
    return rng:NextNumber() <= percentage / 100
end

getgenv().mainLoop = task.spawn(function()
    while task.wait(0.05) do
        if getgenv().toggled then
            require(RayModule).RayIgnoreNonCollideWithIgnoreList = function(...)
                local args = {...}
                local origin = args[1]
                local nearestDistance = getgenv().maxDistance
                local nearestEnemy = nil
                
                if not calculateChance(getgenv().hitChance) then
                    return getgenv().old(...)
                end
                
                for _, v in pairs(Players:GetPlayers()) do
                    if v == Players.LocalPlayer then continue end
                    local char = v.Character
                    if not char or not char:FindFirstChild("HumanoidRootPart") then continue end
                    
                    if getgenv().teamCheck and v.Team == Players.LocalPlayer.Team then continue end
                    if getgenv().forceFieldCheck and hasForceField(char) then continue end
                    
                    local rootPos = char.HumanoidRootPart.Position
                    local dist = (rootPos - origin).Magnitude
                    
                    if dist < nearestDistance and inFOV(rootPos) then
                        if getgenv().wallCheck and not isVisible(origin, rootPos) then continue end
                        nearestDistance = dist
                        nearestEnemy = rootPos
                    end
                end
                
                if nearestEnemy then
                    args[2] = nearestEnemy
                end
                return getgenv().old(unpack(args))
            end
        else
            require(RayModule).RayIgnoreNonCollideWithIgnoreList = getgenv().old
        end
    end
end)

local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 100
fovCircle.Radius = getgenv().FOVRadius
fovCircle.Filled = false
fovCircle.Visible = false
fovCircle.ZIndex = 999
fovCircle.Transparency = 1
fovCircle.Color = Color3.fromRGB(54, 57, 241)

RunService.RenderStepped:Connect(function()
    fovCircle.Radius = getgenv().FOVRadius
    fovCircle.Visible = getgenv().toggled
    fovCircle.Position = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
end)

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim — MVSD",
    LoadingTitle = "Carregando...",
    LoadingSubtitle = "pronto, Bigode!",
    Theme = "Default"
})

local TabPrincipal = Window:CreateTab("Principal")

TabPrincipal:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Callback = function(value)
        getgenv().toggled = value
    end
})

TabPrincipal:CreateSlider({
    Name = "Tamanho do FOV",
    Range = {0, 500},
    CurrentValue = 130,
    Increment = 1,
    Callback = function(value)
        getgenv().FOVRadius = value
    end
})

TabPrincipal:CreateSlider({
    Name = "Hit Chance",
    Range = {0, 100},
    CurrentValue = 100,
    Increment = 1,
    Callback = function(value)
        getgenv().hitChance = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Callback = function(value)
        getgenv().teamCheck = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Callback = function(value)
        getgenv().wallCheck = value
    end
})

TabPrincipal:CreateToggle({
    Name = "Force Field Check",
    CurrentValue = false,
    Callback = function(value)
        getgenv().forceFieldCheck = value
    end
})
