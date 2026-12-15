if not game:IsLoaded() then game.Loaded:Wait() end

local SilentAimSettings = {
    Enabled      = false,
    TeamCheck    = false,
    VisibleCheck = false,
    TargetPart   = "HumanoidRootPart", -- "Head" | "HumanoidRootPart" | "Random"
    Method       = "Raycast",          -- "Raycast" | "FindPartOnRay"
    FOVRadius    = 130,
    FOVVisible   = false,
    HitChance    = 100,
}

local Camera = workspace.CurrentCamera
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local GetPlayers = Players.GetPlayers
local WorldToViewportPoint = Camera.WorldToViewportPoint
local GetPartsObscuringTarget = Camera.GetPartsObscuringTarget
local FindFirstChild = game.FindFirstChild

local ValidTargetParts = { "Head", "HumanoidRootPart" }

local fov_circle = Drawing.new("Circle")
fov_circle.Thickness = 1
fov_circle.NumSides = 100
fov_circle.Radius = SilentAimSettings.FOVRadius
fov_circle.Filled = false
fov_circle.Visible = false
fov_circle.Transparency = 0.8
fov_circle.Color = Color3.fromRGB(255, 255, 255)

RunService.RenderStepped:Connect(function()
    fov_circle.Radius = SilentAimSettings.FOVRadius
    fov_circle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    fov_circle.Visible = SilentAimSettings.FOVVisible and SilentAimSettings.Enabled
end)

local function getScreenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end

    local PlayerRoot = FindFirstChild(PlayerCharacter, SilentAimSettings.TargetPart)
        or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return false end

    local Obscuring = GetPartsObscuringTarget(Camera,
        { PlayerRoot.Position, LocalPlayerCharacter, PlayerCharacter },
        { LocalPlayerCharacter, PlayerCharacter })
    return #Obscuring == 0
end

--// CACHE PARA MODO RANDOM
local CachedRandomPart = nil
local LastRandomUpdate = 0
local RANDOM_UPDATE_INTERVAL = 0.15

--// FUNÇÃO DE SELEÇÃO DE ALVO (FOV RÍGIDO + PRIORIDADE 3D)
local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return nil end
    
    local Closest = nil
    local Closest3DDistance = math.huge
    local Center = getScreenCenter()

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    local currentTime = tick()
    if SilentAimSettings.TargetPart == "Random" then
        if currentTime - LastRandomUpdate >= RANDOM_UPDATE_INTERVAL then
            CachedRandomPart = ValidTargetParts[math.random(1, #ValidTargetParts)]
            LastRandomUpdate = currentTime
        end
    end

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    local Humanoid = Character:FindFirstChild("Humanoid")
                    if Humanoid and Humanoid.Health > 0 then
                        
                        local AimPart
                        if SilentAimSettings.TargetPart == "Random" then
                            AimPart = Character:FindFirstChild(CachedRandomPart)
                        else
                            AimPart = Character:FindFirstChild(SilentAimSettings.TargetPart)
                        end
                        
                        if not AimPart then
                            AimPart = Character:FindFirstChild("HumanoidRootPart")
                        end
                        
                        if AimPart then
                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, AimPart.Position)
                            
                            if OnScreen then
                                local ScreenDistance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                                
                                -- FOV RÍGIDO
                                if ScreenDistance <= SilentAimSettings.FOVRadius then
                                    
                                    -- Distância 3D real
                                    local Real3DDistance = (AimPart.Position - myRoot.Position).Magnitude
                                    
                                    -- VisibleCheck por último
                                    if not SilentAimSettings.VisibleCheck or IsPlayerVisible(Player) then
                                        
                                        if Real3DDistance < Closest3DDistance then
                                            Closest = AimPart
                                            Closest3DDistance = Real3DDistance
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return Closest
end

--// ====== HOOK ======
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    if not ValidMethods[Method] then
        return oldNamecall(...)
    end

    if not SilentAimSettings.Enabled then
        return oldNamecall(...)
    end

    local Arguments = {...}
    if Arguments[1] ~= workspace then
        return oldNamecall(...)
    end

    -- PROTEÇÃO INFALÍVEL DA CÂMERA:
    -- O raycast de colisão da câmera do Roblox SEMPRE ignora o personagem do jogador local.
    -- Verificamos isso para garantir que NUNCA mexeremos na câmera, evitando que ela flutue.
    if Method == "Raycast" and typeof(Arguments[4]) == "RaycastParams" then
        local params = Arguments[4]
        if params.FilterDescendantsInstances and table.find(params.FilterDescendantsInstances, LocalPlayer.Character) then
            return oldNamecall(...) -- É a câmera, deixa passar sem mexer
        end
    elseif Method == "FindPartOnRay" or Method == "FindPartOnRayWithIgnoreList" then
        local ignoreList = typeof(Arguments[3]) == "table" and Arguments[3] or typeof(Arguments[4]) == "table" and Arguments[4]
        if ignoreList and table.find(ignoreList, LocalPlayer.Character) then
            return oldNamecall(...) -- É a câmera, deixa passar sem mexer
        end
    end

    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    local HitPart = getClosestPlayer()
    if not HitPart then
        return oldNamecall(...)
    end

    if Method == "Raycast" then
        if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
            Arguments[3] = (HitPart.Position - Arguments[2]).Unit * 1000
            return oldNamecall(unpack(Arguments))
        end
    else
        if typeof(Arguments[2]) == "Ray" then
            local A_Ray = Arguments[2]
            Arguments[2] = Ray.new(A_Ray.Origin, (HitPart.Position - A_Ray.Origin).Unit * 1000)
            return oldNamecall(unpack(Arguments))
        end
    end

    return oldNamecall(...)
end))

--// ====== UI ======
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = " Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "2026",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

MainTab:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Flag = "SA_Enabled",
    Callback = function(Value) SilentAimSettings.Enabled = Value end,
})

MainTab:CreateDropdown({
    Name = "Aim Part",
    Options = { "Head", "HumanoidRootPart", "Random" },
    CurrentOption = "HumanoidRootPart",
    Flag = "SA_Part",
    Callback = function(Value) SilentAimSettings.TargetPart = Value end,
})

MainTab:CreateDropdown({
    Name = "tiro Method",
    Options = { "Raycast", "FindPartOnRay" },
    CurrentOption = "Raycast",
    Flag = "SA_Method",
    Callback = function(Value) SilentAimSettings.Method = Value end,
})

MainTab:CreateSlider({
    Name = "FOV",
    Range = {0, 500},
    Increment = 5,
    CurrentValue = 130,
    Flag = "SA_FOV",
    Callback = function(Value) SilentAimSettings.FOVRadius = Value end,
})

MainTab:CreateToggle({
    Name = "Show FOV",
    CurrentValue = false,
    Flag = "SA_ShowFOV",
    Callback = function(Value) SilentAimSettings.FOVVisible = Value end,
})

MainTab:CreateSlider({
    Name = "Hit Chance ",
    Range = {0, 100},
    Increment = 1,
    CurrentValue = 100,
    Flag = "SA_Chance",
    Callback = function(Value) SilentAimSettings.HitChance = Value end,
})

MainTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = false,
    Flag = "SA_Team",
    Callback = function(Value) SilentAimSettings.TeamCheck = Value end,
})

MainTab:CreateToggle({
    Name = "WallCheck",
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})
