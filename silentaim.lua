if not game:IsLoaded() then game.Loaded:Wait() end

local SilentAimSettings = {
    Enabled      = false,
    TeamCheck    = false,
    VisibleCheck = false,
    TargetPart   = "HumanoidRootPart",
    FOVRadius    = 130,
    FOVVisible   = false,
    HitChance    = 100,
    WCDebug      = false,
}

local WallCheckSettings = {
    MaxDist   = 400,
    Tolerance = 1.5,
    Recheck   = 0.06,
}

local Camera = workspace.CurrentCamera
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local GetPlayers = Players.GetPlayers
local WorldToViewportPoint = Camera.WorldToViewportPoint
local FindFirstChild = game.FindFirstChild
local unpack = unpack or table.unpack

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

--================ WALL CHECK (Igual ao da V1) ================
local visibilityCache = {}
local debugParts = {}

local function getOrigin()
    local myChar = LocalPlayer.Character
    local myHead = myChar and myChar:FindFirstChild("Head")
    if myHead then return myHead.Position end
    return Camera.CFrame.Position
end

local function getSampleParts(char)
    local parts = {}
    local head = FindFirstChild(char, "Head")
    local hrp  = FindFirstChild(char, "HumanoidRootPart")
    local torso = FindFirstChild(char, "UpperTorso") or FindFirstChild(char, "Torso")
    if head  then table.insert(parts, head)  end
    if hrp   then table.insert(parts, hrp)   end
    if torso then table.insert(parts, torso) end
    return parts
end

local function rayClear(targetChar, part)
    local origin = getOrigin()
    local dir = part.Position - origin
    local dist = dir.Magnitude
    if dist > WallCheckSettings.MaxDist or dist < 0.1 then return false end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    params.RespectCanCollide = true

    local ignore = { targetChar }
    if LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
    table.insert(ignore, Camera)
    params.FilterDescendantsInstances = ignore

    local rayDir = dir.Unit * (dist + WallCheckSettings.Tolerance)
    local hit = workspace:Raycast(origin, rayDir, params)

    if SilentAimSettings.WCDebug then
        local beam = Instance.new("Part")
        beam.Anchored = true
        beam.CanCollide = false
        beam.CanQuery = false
        beam.CastShadow = false
        beam.Material = Enum.Material.Neon
        beam.Color = hit and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(60, 255, 60)
        beam.Size = Vector3.new(0.12, 0.12, dist)
        beam.CFrame = CFrame.lookAt(origin + dir.Unit * (dist / 2), part.Position)
        beam.Parent = workspace
        table.insert(debugParts, beam)
    end

    if not hit then return true end
    return hit.Instance:IsDescendantOf(targetChar)
end

local function IsPlayerVisible(Player)
    local char = Player.Character
    if not char then return false end
    local hum = FindFirstChild(char, "Humanoid")
    if not hum or hum.Health <= 0 then return false end

    local cached = visibilityCache[Player]
    if cached and (tick() - cached.t) < WallCheckSettings.Recheck then
        return cached.v
    end

    local ok = false
    for _, part in ipairs(getSampleParts(char)) do
        if rayClear(char, part) then ok = true break end
    end

    visibilityCache[Player] = { v = ok, t = tick() }
    return ok
end

RunService.RenderStepped:Connect(function()
    if #debugParts > 0 then
        for _, p in ipairs(debugParts) do p:Destroy() end
        debugParts = {}
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    visibilityCache = {}
end)

--================ SELEÇÃO DE ALVO (OTIMIZADA PARA NÃO TRAVAR) ================
local CachedTarget = nil

RunService.RenderStepped:Connect(function()
    if not SilentAimSettings.Enabled then
        CachedTarget = nil
        return
    end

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
                        local AimPart
                        
                        -- Proteção: Garante que a parte existe e é uma peça física (evita travar no "Head" se for acessório)
                        if SilentAimSettings.TargetPart == "Random" then
                            local randomPartName = ValidTargetParts[math.random(1, #ValidTargetParts)]
                            local part = Character:FindFirstChild(randomPartName)
                            if part and part:IsA("BasePart") then AimPart = part end
                        else
                            local part = Character:FindFirstChild(SilentAimSettings.TargetPart)
                            if part and part:IsA("BasePart") then 
                                AimPart = part 
                            else
                                -- Fallback seguro se a parte escolhida não for válida
                                AimPart = Character:FindFirstChild("HumanoidRootPart") 
                            end
                        end

                        if AimPart then
                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, AimPart.Position)
                            if OnScreen then
                                local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude
                                if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                    if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then
                                        -- ignorado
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
    CachedTarget = ClosestPart
end)

--================ HOOK (LÓGICA DA V1 + PROTEÇÃO SIMPLES DE CÂMERA) ================
local ValidMethods = {
    Raycast = true,
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    if not ValidMethods[Method] then return oldNamecall(...) end
    if not SilentAimSettings.Enabled then return oldNamecall(...) end

    local Arguments = {...}
    if Arguments[1] ~= workspace then return oldNamecall(...) end

    -- PROTEÇÃO SIMPLES: O raio da câmera é CURTO (distância até o jogador).
    -- O raio da arma é LONGO. Se for menor que 15 studs, deixamos a câmera em paz.
    local rayLength = 0
    if Method == "Raycast" and typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
        rayLength = Arguments[3].Magnitude
    elseif typeof(Arguments[2]) == "Ray" then
        rayLength = Arguments[2].Direction.Magnitude
    end

    if rayLength > 0 and rayLength < 15 then
        return oldNamecall(...) -- É a câmera, não mexe.
    end

    -- Pega o alvo já calculado (sem travar o jogo)
    local HitPart = CachedTarget
    if not HitPart then return oldNamecall(...) end

    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    -- Lógica EXATA da sua Versão 1
    if Method == "Raycast" then
        if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
            local dist = (HitPart.Position - Arguments[2]).Magnitude
            Arguments[3] = (HitPart.Position - Arguments[2]).Unit * (dist + 25)
            return oldNamecall(unpack(Arguments))
        end
    else
        if typeof(Arguments[2]) == "Ray" then
            local A_Ray = Arguments[2]
            local dist = (HitPart.Position - A_Ray.Origin).Magnitude
            Arguments[2] = Ray.new(A_Ray.Origin, (HitPart.Position - A_Ray.Origin).Unit * (dist + 25))
            return oldNamecall(unpack(Arguments))
        end
    end

    return oldNamecall(...)
end))

--================ UI ================
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "Versão 1 Estabilizada",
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

MainTab:CreateToggle({
    Name = "WallCheck Debug (raio)",
    CurrentValue = false,
    Flag = "SA_WCDebug",
    Callback = function(Value) SilentAimSettings.WCDebug = Value end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Carregado! Lógica V1 com estabilidade total.",
    Duration = 5,
})
