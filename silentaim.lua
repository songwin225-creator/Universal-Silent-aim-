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

--// ✅ FILTRO DE ORIGEM: só redireciona raio que sai do MEU personagem!
local function isFromMyCharacter(origin)
    local char = LocalPlayer.Character
    if not char then return false end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    return (origin - hrp.Position).Magnitude <= 10
end

--// ✅ CORRIGIDO: só passa PONTOS (Vector3), não instâncias!
local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end

    local PlayerRoot = FindFirstChild(PlayerCharacter, SilentAimSettings.TargetPart)
        or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return false end

    local LocalHRP = LocalPlayerCharacter:FindFirstChild("HumanoidRootPart")
    if not LocalHRP then return false end

    local Obscuring = GetPartsObscuringTarget(Camera,
        { PlayerRoot.Position, LocalHRP.Position },
        { LocalPlayerCharacter, PlayerCharacter })
    return #Obscuring == 0
end

local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return nil end
    local Closest
    local Center = getScreenCenter()

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    if not (SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player)) then
                        local Humanoid = FindFirstChild(Character, "Humanoid")
                        if Humanoid and Humanoid.Health > 0 then
                            local ScreenPosition, OnScreen =
                                WorldToViewportPoint(Camera, Character.HumanoidRootPart.Position)
                            if OnScreen then
                                local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                                if Distance <= SilentAimSettings.FOVRadius then
                                    if SilentAimSettings.TargetPart == "Random" then
                                        Closest = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                                    else
                                        Closest = Character[SilentAimSettings.TargetPart] or Character.HumanoidRootPart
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

--// ====== HOOK (otimizado + filtro de origem) ======
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    -- saída instantânea: 99% das chamadas não passam daqui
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

    -- HitChance com random reutilizado (sem criar objeto novo a cada tiro)
    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    -- ✅ FILTRO DE ORIGEM: só redireciona se sair do meu personagem!
    local rayOrigin
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" then
        rayOrigin = Arguments[2]
    elseif typeof(Arguments[2]) == "Ray" then
        rayOrigin = Arguments[2].Origin
    end
    if not rayOrigin or not isFromMyCharacter(rayOrigin) then
        return oldNamecall(...)
    end

    local HitPart = getClosestPlayer()
    if not HitPart then
        return oldNamecall(...)
    end

    if Method == "Raycast" then
        -- workspace:Raycast(origin, direction, params)
        if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
            Arguments[3] = (HitPart.Position - Arguments[2]).Unit * 1000
            return oldNamecall(unpack(Arguments))
        end
    else
        -- FindPartOnRay(ray, ...)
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
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "Lite Mobile",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

--// ✅ TIRAMOS O (ON/OFF)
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
    Callback = function(Value)
        --// ✅ CORRIGIDO: Rayfield retorna tabela, pega o primeiro valor!
        if typeof(Value) == "table" then
            SilentAimSettings.TargetPart = Value[1]
        else
            SilentAimSettings.TargetPart = Value
        end
    end,
})

MainTab:CreateDropdown({
    Name = "Metodo de tiro",
    Options = { "Raycast", "FindPartOnRay" },
    CurrentOption = "Raycast",
    Flag = "SA_Method",
    Callback = function(Value)
        if typeof(Value) == "table" then
            SilentAimSettings.Method = Value[1]
        else
            SilentAimSettings.Method = Value
        end
    end,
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
