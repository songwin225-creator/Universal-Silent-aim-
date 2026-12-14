--// UNIVERSAL SILENT AIM (LITE MOBILE) | Rayfield
if not game:IsLoaded() then game.Loaded:Wait() end

local SilentAimSettings = {
    Enabled      = false,
    TeamCheck    = false,
    VisibleCheck = false,
    TargetPart   = "HumanoidRootPart",
    Method       = "Raycast",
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
local unpack = unpack or table.unpack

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

--// Centro da tela
local function getScreenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

--// WALL CHECK (CORRIGIDO: agora passa apenas Vector3, não Instâncias)
local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end

    local PlayerRoot = FindFirstChild(PlayerCharacter, SilentAimSettings.TargetPart)
        or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return false end

    -- Correção: O primeiro argumento deve ser APENAS posições (Vector3)
    local Obscuring = GetPartsObscuringTarget(Camera,
        { PlayerRoot.Position },
        { LocalPlayerCharacter, PlayerCharacter })
    return #Obscuring == 0
end

--// SELEÇÃO DE ALVO (CORRIGIDA: agora pega o MAIS PRÓXIMO de verdade e tem fallback para Torso)
local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return nil end
    local Closest = nil
    local ClosestDist = math.huge
    local Center = getScreenCenter()

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    local Humanoid = FindFirstChild(Character, "Humanoid")
                    if Humanoid and Humanoid.Health > 0 then
                        
                        if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then
                            continue
                        end

                        local HRP = FindFirstChild(Character, "HumanoidRootPart")
                        if not HRP then continue end

                        local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, HRP.Position)
                        if OnScreen then
                            local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                            
                            -- Correção: Verifica se é o mais próximo (Distance < ClosestDist)
                            if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                local AimPart
                                
                                if SilentAimSettings.TargetPart == "Random" then
                                    AimPart = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                                elseif SilentAimSettings.TargetPart == "Torso" then
                                    -- Fallback seguro para R6 e R15
                                    AimPart = FindFirstChild(Character, "UpperTorso") or FindFirstChild(Character, "Torso") or HRP
                                else
                                    AimPart = FindFirstChild(Character, SilentAimSettings.TargetPart) or HRP
                                end

                                -- Garante que é uma parte física antes de definir como alvo
                                if AimPart and AimPart:IsA("BasePart") then
                                    ClosestDist = Distance
                                    Closest = AimPart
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

--// ====== HOOK (Com proteção inHook para não crashar) ======
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
local inHook = false -- Proteção crítica contra loop infinito

oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    if not ValidMethods[Method] then return oldNamecall(...) end
    if not SilentAimSettings.Enabled then return oldNamecall(...) end
    if inHook then return oldNamecall(...) end

    local Arguments = {...}
    if Arguments[1] ~= workspace then return oldNamecall(...) end

    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    inHook = true
    local ok, HitPart = pcall(getClosestPlayer)
    inHook = false

    if not ok or not HitPart then return oldNamecall(...) end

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

--// ====== UI: RAYFIELD ======
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "",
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
    Options = { "Head", "HumanoidRootPart", "Torso", "Random" },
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
    Name = "WallCheck",
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Script carregado.",
    Duration = 3,
})
