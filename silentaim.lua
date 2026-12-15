--// UNIVERSAL SILENT AIM (LITE MOBILE) | Rayfield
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

--// FOV Circle (branco, centro da tela)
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

--// Centro da tela (mobile: mira pelo centro)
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

-- CORREÇÃO: Agora escolhe o mais PRÓXIMO EM DISTÂNCIA 3D (studs), não o mais próximo do centro da tela
local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return nil end
    local Closest = nil
    local ClosestDist = math.huge
    local Center = getScreenCenter()

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    if not (SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player)) then
                        local Humanoid = FindFirstChild(Character, "Humanoid")
                        if Humanoid and Humanoid.Health > 0 then
                            local HRP = FindFirstChild(Character, "HumanoidRootPart")
                            if not HRP then continue end

                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, HRP.Position)
                            if not OnScreen then continue end

                            local ScreenDistance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                            if ScreenDistance > SilentAimSettings.FOVRadius then
                                continue
                            end

                            local Real3DDistance = (HRP.Position - myRoot.Position).Magnitude

                            if Real3DDistance < ClosestDist then
                                if SilentAimSettings.TargetPart == "Random" then
                                    Closest = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                                else
                                    Closest = Character[SilentAimSettings.TargetPart] or HRP
                                end
                                ClosestDist = Real3DDistance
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

    -- CORREÇÃO CRÍTICA: Só redireciona se o Raycast vem do personagem local (é um tiro real)
    local origin = nil
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" then
        origin = Arguments[2]
    elseif typeof(Arguments[2]) == "Ray" then
        origin = Arguments[2].Origin
    end

    if origin then
        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        
        if myRoot then
            -- Se a origem do Raycast está MUITO longe do personagem (mais de 15 studs), é um toque de UI, não um tiro
            local distanceFromPlayer = (origin - myRoot.Position).Magnitude
            if distanceFromPlayer > 15 then
                return oldNamecall(...) -- Deixa passar, não redireciona
            end
        else
            -- Se não tem personagem, não redireciona nada
            return oldNamecall(...)
        end
    end

    -- Proteção de Câmera
    if Method == "Raycast" and typeof(Arguments[4]) == "RaycastParams" then
        local params = Arguments[4]
        if params.FilterDescendantsInstances and table.find(params.FilterDescendantsInstances, LocalPlayer.Character) then
            return oldNamecall(...)
        end
    elseif (Method == "FindPartOnRay" or Method == "FindPartOnRayWithIgnoreList") then
        local ignoreList = typeof(Arguments[3]) == "table" and Arguments[3] or typeof(Arguments[4]) == "table" and Arguments[4]
        if ignoreList and table.find(ignoreList, LocalPlayer.Character) then
            return oldNamecall(...)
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

--// ====== UI: RAYFIELD - UMA ABA SO ======
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Universal Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "Lite Mobile",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

MainTab:CreateToggle({
    Name = "Silent Aim (ON/OFF)",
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
    Name = "Metodo de tiro",
    Options = { "Raycast", "FindPartOnRay" },
    CurrentOption = "Raycast",
    Flag = "SA_Method",
    Callback = function(Value) SilentAimSettings.Method = Value end,
})

MainTab:CreateSlider({
    Name = "FOV (0-500)",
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
    Name = "Hit Chance (%)",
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
    Name = "Visible Check (wall)",
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})
