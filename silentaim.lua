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

-- Para o "Random", usamos as partes que sempre existem e registram dano
local ValidTargetParts = { "Head", "HumanoidRootPart" }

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

local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end

    -- Busca a parte alvo, com fallback para garantir que ache algo
    local TargetName = SilentAimSettings.TargetPart
    local PlayerRoot = FindFirstChild(PlayerCharacter, TargetName) 
                    or FindFirstChild(PlayerCharacter, "UpperTorso") 
                    or FindFirstChild(PlayerCharacter, "Torso") 
                    or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
                    
    if not PlayerRoot then return false end

    local Obscuring = GetPartsObscuringTarget(Camera,
        { PlayerRoot.Position },
        { LocalPlayerCharacter, PlayerCharacter })
    return #Obscuring == 0
end

local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return nil end
    local ClosestPart
    local ClosestDist = math.huge
    local Center = getScreenCenter()

    for _, Player in next, GetPlayers(Players) do
        if Player ~= LocalPlayer then
            if not (SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team) then
                local Character = Player.Character
                if Character then
                    local Humanoid = FindFirstChild(Character, "Humanoid")
                    if Humanoid and Humanoid.Health > 0 then
                        
                        -- Lógica de seleção de parte (Corrigida para R6 e R15)
                        local AimPart
                        if SilentAimSettings.TargetPart == "Random" then
                            AimPart = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                        elseif SilentAimSettings.TargetPart == "Torso" then
                            -- Tenta achar Torso (R6), se não, UpperTorso (R15), se não, HRP
                            AimPart = Character:FindFirstChild("Torso") or Character:FindFirstChild("UpperTorso") or Character:FindFirstChild("HumanoidRootPart")
                        else
                            AimPart = Character[SilentAimSettings.TargetPart] or Character:FindFirstChild("HumanoidRootPart")
                        end

                        -- Garante que é uma parte física real antes de tentar mirar
                        if AimPart and AimPart:IsA("BasePart") then
                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, AimPart.Position)
                            if OnScreen then
                                local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                                if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                    if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then
                                        -- Bloqueado por parede, ignora
                                    else
                                        ClosestDist = Distance
                                        ClosestPart = AimPart
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return ClosestPart
end

--// ====== HOOK ======
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
local inHook = false -- Impede crash por loop infinito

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

    -- Redirecionamento exato que funcionava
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
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

MainTab:CreateToggle({
    Name = "Silent Aim", -- Nome corrigido
    CurrentValue = false,
    Flag = "SA_Enabled",
    Callback = function(Value) SilentAimSettings.Enabled = Value end,
})

MainTab:CreateDropdown({
    Name = "Aim Part",
    Options = { "Head", "Torso", "Random" },
    CurrentOption = "Torso",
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
    Name = "WallCheck", -- Nome corrigido
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Script carregado.",
    Duration = 3,
})
