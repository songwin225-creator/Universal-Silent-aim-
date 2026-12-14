if not game:IsLoaded() then game.Loaded:Wait() end

local SilentAimSettings = {
    Enabled      = false,
    TeamCheck    = false,
    VisibleCheck = false,
    TargetPart   = "HumanoidRootPart",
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

local ValidTargetParts = {"Head", "HumanoidRootPart"}

--// FOV Circle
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

--// WALL CHECK (Leve e nativo, não interfere no hook)
local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end
    
    local PlayerRoot = FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return false end 
    
    local Obscuring = GetPartsObscuringTarget(Camera, {PlayerRoot.Position}, PlayerCharacter:GetDescendants())
    return #Obscuring == 0
end

--// SELEÇÃO DE ALVO (Lógica Averiias, à prova de falhas)
local function getClosestPlayer()
    local ClosestPart = nil
    local ClosestDist = math.huge
    local Center = getScreenCenter()

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    local Humanoid = FindFirstChild(Character, "Humanoid")
                    if Humanoid and Humanoid.Health > 0 then
                        
                        -- 1. Verifica parede primeiro (mais leve)
                        if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then
                            continue
                        end

                        -- 2. Calcula distância sempre pelo HumanoidRootPart (padrão Averiias)
                        local HRP = FindFirstChild(Character, "HumanoidRootPart")
                        if not HRP then continue end

                        local ScreenPos, OnScreen = WorldToViewportPoint(Camera, HRP.Position)
                        if OnScreen then
                            local Distance = (Center - Vector2.new(ScreenPos.X, ScreenPos.Y)).Magnitude
                            if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                
                                -- 3. Define a parte do tiro com fallback automático (NUNCA retorna nil)
                                local AimPart = nil
                                if SilentAimSettings.TargetPart == "Random" then
                                    AimPart = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                                elseif SilentAimSettings.TargetPart == "Head" then
                                    AimPart = FindFirstChild(Character, "Head")
                                elseif SilentAimSettings.TargetPart == "Torso" then
                                    AimPart = FindFirstChild(Character, "UpperTorso") or FindFirstChild(Character, "Torso")
                                else
                                    AimPart = FindFirstChild(Character, SilentAimSettings.TargetPart)
                                end

                                -- Fallback de segurança: se a parte escolhida não existir, usa o HRP
                                if not AimPart or not AimPart:IsA("BasePart") then
                                    AimPart = HRP
                                end

                                ClosestDist = Distance
                                ClosestPart = AimPart
                            end
                        end
                    end
                end
            end
        end
    end
    return ClosestPart
end

--// ====== HOOK (Puro, sem bloquear a câmera em 1ª pessoa) ======
local oldNamecall
local inHook = false -- ÚNICA proteção necessária para não crashar

oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    if Method ~= "Raycast" then return oldNamecall(...) end
    if not SilentAimSettings.Enabled then return oldNamecall(...) end
    if inHook then return oldNamecall(...) end

    local Arguments = {...}
    if Arguments[1] ~= workspace then return oldNamecall(...) end

    -- Hit Chance correto (0 a 100)
    if math.random(1, 100) > SilentAimSettings.HitChance then
        return oldNamecall(...)
    end

    inHook = true
    local ok, HitPart = pcall(getClosestPlayer)
    inHook = false

    if not ok or not HitPart then return oldNamecall(...) end

    -- === LÓGICA DE RAYCAST EXATA DO AVERIIAS ===
    if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
        Arguments[3] = (HitPart.Position - Arguments[2]).Unit * 1000
        return oldNamecall(unpack(Arguments))
    end
    -- ===========================================

    return oldNamecall(...)
end))

--// ====== UI ======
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
    Options = { "Head", "HumanoidRootPart", "Random" },
    CurrentOption = "HumanoidRootPart",
    Flag = "SA_Part",
    Callback = function(Value) SilentAimSettings.TargetPart = Value end,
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
