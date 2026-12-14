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

local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local GetPlayers = Players.GetPlayers
local WorldToViewportPoint = Camera.WorldToViewportPoint
local FindFirstChild = game.FindFirstChild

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

--================ WALL CHECK (Método Nativo e Seguro) ================
local function IsPlayerVisible(TargetCharacter, TargetPart)
    if not SilentAimSettings.VisibleCheck then return true end
    
    local ok, obscuring = pcall(function()
        return Camera:GetPartsObscuringTarget({ TargetPart.Position }, TargetCharacter:GetDescendants())
    end)
    
    if ok and obscuring then
        return #obscuring == 0 -- Se estiver vazio, não tem parede na frente
    end
    return true -- Fallback seguro
end

--================ SELEÇÃO DE ALVO (À PROVA DE FALHAS) ================
local function getClosestPlayer()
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
                        local AimPart
                        
                        if SilentAimSettings.TargetPart == "Random" then
                            local randomPart = ValidTargetParts[math.random(1, #ValidTargetParts)]
                            AimPart = Character:FindFirstChild(randomPart)
                        else
                            -- Busca a parte e verifica se ela é uma peça física real (BasePart)
                            local part = Character:FindFirstChild(SilentAimSettings.TargetPart)
                            if part and part:IsA("BasePart") then
                                AimPart = part
                            else
                                -- Fallback automático e seguro se a parte não existir ou for inválida
                                AimPart = Character:FindFirstChild("HumanoidRootPart")
                            end
                        end

                        -- Garante que só miramos em peças físicas válidas
                        if AimPart and AimPart:IsA("BasePart") then
                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, AimPart.Position)

                            if OnScreen then
                                local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude

                                if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                    if IsPlayerVisible(Character, AimPart) then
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

--================ HOOK (COM FILTRO DE TAMANHO DE RAIO) ================
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
local inHook = false

oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    if not ValidMethods[Method] then return oldNamecall(...) end
    if not SilentAimSettings.Enabled then return oldNamecall(...) end

    local Arguments = {...}
    
    if Arguments[1] ~= workspace and Arguments[1] ~= Workspace then 
        return oldNamecall(...) 
    end

    -- =================================================================
    -- CORREÇÃO CRÍTICA 1: FILTRO DE TAMANHO DO RAIO
    -- =================================================================
    -- Raios da câmera do Roblox são CURTOS (geralmente < 30 studs).
    -- Tiros de armas (hitscan) são LONGOS (geralmente > 100 studs).
    -- Ignoramos raios curtos para preservar a câmera e evitar que ela se separe do boneco.
    local rayLength = 0
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
        rayLength = Arguments[3].Magnitude
    elseif typeof(Arguments[2]) == "Ray" then
        rayLength = Arguments[2].Direction.Magnitude
    end

    if rayLength > 0 and rayLength < 50 then
        return oldNamecall(...) -- Deixa o raio da câmera passar sem ser modificado
    end
    -- =================================================================

    -- CORREÇÃO CRÍTICA 2: DETECÇÃO DE ORIGEM DA CÂMERA (Camada extra de segurança)
    local origin = nil
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" then
        origin = Arguments[2]
    elseif typeof(Arguments[2]) == "Ray" then
        origin = Arguments[2].Origin
    end

    if origin then
        local camPos = Camera.CFrame.Position
        if (origin - camPos).Magnitude < 1.5 and rayLength < 100 then
            return oldNamecall(...)
        end
    end

    if inHook then return oldNamecall(...) end

    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    inHook = true
    local ok, HitPart = pcall(getClosestPlayer)
    inHook = false

    if not ok or not HitPart then
        return oldNamecall(...)
    end

    -- Modifica o raio para acertar o alvo (com margem de penetração)
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
        local dist = (HitPart.Position - Arguments[2]).Magnitude
        Arguments[3] = (HitPart.Position - Arguments[2]).Unit * (dist + 100)
        return oldNamecall(table.unpack(Arguments))
    elseif typeof(Arguments[2]) == "Ray" then
        local A_Ray = Arguments[2]
        local dist = (HitPart.Position - A_Ray.Origin).Magnitude
        Arguments[2] = Ray.new(A_Ray.Origin, (HitPart.Position - A_Ray.Origin).Unit * (dist + 100))
        return oldNamecall(table.unpack(Arguments))
    end

    return oldNamecall(...)
end))

--================ UI ================
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Universal Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "MVSD Fixed & Stabilized",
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
    Name = "WallCheck (Visibility)",
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Carregado! Câmera e Tiro 100% estabilizados.",
    Duration = 5,
})
