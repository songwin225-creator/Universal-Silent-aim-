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

--================ WALL CHECK (3 metodos, auto-selecao) ================

-- Metodo 1: GetPartsObscuringTarget
local function IsVisible_Obscuring(TargetCharacter, TargetPart)
    local ok, obscuring = pcall(function()
        return Camera:GetPartsObscuringTarget({ TargetPart.Position }, TargetCharacter:GetDescendants())
    end)
    if ok and obscuring then
        return #obscuring == 0
    end
    return true
end

-- Metodo 2: Workspace:Raycast
local function IsVisible_Raycast(TargetCharacter, TargetPart)
    local myChar = LocalPlayer.Character
    if not myChar then return false end

    local head = myChar:FindFirstChild("Head")
    local origin = (head and head.Position) or myChar.HumanoidRootPart.Position
    local delta = TargetPart.Position - origin
    local direction = delta.Unit * delta.Magnitude

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { myChar, TargetCharacter }

    local hit = Workspace:Raycast(origin, direction, params)
    return not hit
end

-- Metodo 3: FindPartOnRay
local function IsVisible_FindPartOnRay(TargetCharacter, TargetPart)
    local myChar = LocalPlayer.Character
    if not myChar then return false end

    local head = myChar:FindFirstChild("Head")
    local origin = (head and head.Position) or myChar.HumanoidRootPart.Position
    local ray = Ray.new(origin, (TargetPart.Position - origin).Unit * 1000)

    local hit = Workspace:FindPartOnRay(ray, myChar, false, true)
    return not hit or hit:IsDescendantOf(TargetCharacter)
end

local WALL_METHODS = {
    { name = "Obscuring",     fn = IsVisible_Obscuring },
    { name = "Raycast",       fn = IsVisible_Raycast },
    { name = "FindPartOnRay", fn = IsVisible_FindPartOnRay },
}

local ActiveWallMethod = nil

local function pickWallMethod()
    local testChar, testPart
    local myChar = LocalPlayer.Character
    if myChar and myChar:FindFirstChild("HumanoidRootPart") then
        testChar, testPart = myChar, myChar.HumanoidRootPart
    else
        for _, p in ipairs(GetPlayers(Players)) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                testChar, testPart = p.Character, p.Character.HumanoidRootPart
                break
            end
        end
    end
    if not (testChar and testPart) then return nil end

    for _, m in ipairs(WALL_METHODS) do
        local ok, result = pcall(m.fn, testChar, testPart)
        if ok and typeof(result) == "boolean" then
            print("[WallCheck] metodo selecionado:", m.name)
            return m
        end
    end
    return nil
end

local inHook = false

local function WallCheck(TargetCharacter, TargetPart)
    if not SilentAimSettings.VisibleCheck then return true end
    if not ActiveWallMethod then return true end
    local ok, result = pcall(ActiveWallMethod.fn, TargetCharacter, TargetPart)
    if ok then return result end
    ActiveWallMethod = pickWallMethod()
    return true
end

--================ SELEÇÃO DE ALVO ================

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
                            AimPart = Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]
                        else
                            AimPart = Character[SilentAimSettings.TargetPart] or Character.HumanoidRootPart
                        end

                        if AimPart then
                            local ScreenPosition, OnScreen = WorldToViewportPoint(Camera, AimPart.Position)

                            if OnScreen then
                                local Distance = (Center - Vector2.new(ScreenPosition.X, ScreenPosition.Y)).Magnitude

                                if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                    if WallCheck(Character, AimPart) then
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

--================ HOOK ================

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
    if inHook then return oldNamecall(...) end

    local Arguments = {...}
    if Arguments[1] ~= Workspace then return oldNamecall(...) end

    -- CORREÇÃO CRÍTICA: Evitar hijack do raycast de colisão da câmera (causa zoom / separação)
    local origin = nil
    if Method == "Raycast" then
        origin = Arguments[2]
    elseif typeof(Arguments[2]) == "Ray" then
        origin = Arguments[2].Origin
    end

    if origin then
        local camPos = Camera.CFrame.Position
        local myChar = LocalPlayer.Character
        
        if myChar then
            local hrp = myChar:FindFirstChild("HumanoidRootPart")
            local head = myChar:FindFirstChild("Head")
            local charPos = hrp and hrp.Position or (head and head.Position)
            
            if charPos then
                local distToChar = (origin - charPos).Magnitude
                local distToCam = (origin - camPos).Magnitude
                
                -- Assinatura clássica de raycast de colisão da câmera:
                -- Origem está próxima da câmera, mas distante do personagem
                if distToCam < 3 and distToChar > 8 then
                    return oldNamecall(...)
                end
            end
        end
    end

    if math.random() > SilentAimSettings.HitChance / 100 then
        return oldNamecall(...)
    end

    inHook = true
    local ok, HitPart = pcall(getClosestPlayer)
    inHook = false
    
    if not ok or not HitPart then
        return oldNamecall(...)
    end

    if Method == "Raycast" then
        if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
            local dist = (HitPart.Position - Arguments[2]).Magnitude
            Arguments[3] = (HitPart.Position - Arguments[2]).Unit * (dist + 25)
            return oldNamecall(table.unpack(Arguments))
        end
    else
        if typeof(Arguments[2]) == "Ray" then
            local A_Ray = Arguments[2]
            local dist = (HitPart.Position - A_Ray.Origin).Magnitude
            Arguments[2] = Ray.new(A_Ray.Origin, (HitPart.Position - A_Ray.Origin).Unit * (dist + 25))
            return oldNamecall(table.unpack(Arguments))
        end
    end

    return oldNamecall(...)
end))

--================ UI ================

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "Fixed Version",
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
    Callback = function(Value)
        SilentAimSettings.VisibleCheck = Value
        if Value then
            inHook = true
            ActiveWallMethod = pickWallMethod()
            inHook = false
            if ActiveWallMethod then
                Rayfield:Notify({
                    Title = "WallCheck",
                    Content = "Metodo: " .. ActiveWallMethod.name,
                    Duration = 4,
                })
            else
                SilentAimSettings.VisibleCheck = false
                Rayfield:Notify({
                    Title = "WallCheck",
                    Content = "Nenhum metodo disponivel, reative depois",
                    Duration = 4,
                })
            end
        else
            ActiveWallMethod = nil
        end
    end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Carregado e Corrigido!",
    Duration = 5,
})
