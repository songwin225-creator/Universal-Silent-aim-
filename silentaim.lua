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

-- Lógica de partes EXATA do script Averiias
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

--// WALL CHECK (Lógica EXATA do script Averiias)
local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character
    if not (PlayerCharacter and LocalPlayerCharacter) then return false end
    
    -- Tenta achar a parte alvo, se não achar, cai no HumanoidRootPart (fallback seguro)
    local PlayerRoot = FindFirstChild(PlayerCharacter, SilentAimSettings.TargetPart) or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return false end 
    
    local Obscuring = GetPartsObscuringTarget(Camera, {PlayerRoot.Position}, PlayerCharacter:GetDescendants())
    return #Obscuring == 0
end

--// SELEÇÃO DE ALVO (Lógica EXATA do script Averiias)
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
                        
                        -- Verifica parede antes de calcular distância (mais leve)
                        if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then
                            continue
                        end

                        -- Calcula a distância baseada no HumanoidRootPart (padrão Averiias para consistência)
                        local ScreenPos, OnScreen = WorldToViewportPoint(Camera, Character.HumanoidRootPart.Position)
                        if OnScreen then
                            local Distance = (Center - Vector2.new(ScreenPos.X, ScreenPos.Y)).Magnitude
                            if Distance <= SilentAimSettings.FOVRadius and Distance < ClosestDist then
                                
                                -- Lógica EXATA de seleção de parte do Averiias:
                                local AimPart = (SilentAimSettings.TargetPart == "Random" and Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]) or Character[SilentAimSettings.TargetPart]
                                
                                -- Garante que é uma parte física antes de retornar
                                if AimPart and AimPart:IsA("BasePart") then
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
    return ClosestPart
end

--// ====== HOOK (Raycast do Averiias + Proteção Anti-Crash) ======
local oldNamecall
local inHook = false -- CRÍTICO: Impede loop infinito e crash do jogo

oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()

    -- Só interceptamos Raycast
    if Method ~= "Raycast" then return oldNamecall(...) end
    if not SilentAimSettings.Enabled then return oldNamecall(...) end
    if inHook then return oldNamecall(...) end -- Segurança anti-crash

    local Arguments = {...}
    if Arguments[1] ~= workspace then return oldNamecall(...) end

    -- Proteção da Câmera: Se o raio nasce na câmera, é o Roblox checando parede. Não mexemos.
    local origin = typeof(Arguments[2]) == "Vector3" and Arguments[2] or (typeof(Arguments[2]) == "Ray" and Arguments[2].Origin)
    if origin and (origin - Camera.CFrame.Position).Magnitude < 3.0 then
        return oldNamecall(...)
    end

    -- Hit Chance
    if math.random() > SilentAimSettings.HitChance then
        return oldNamecall(...)
    end

    inHook = true
    local ok, HitPart = pcall(getClosestPlayer)
    inHook = false

    if not ok or not HitPart then return oldNamecall(...) end

    -- === LÓGICA DE RAYCAST EXATA DO SCRIPT AVERIIAS ===
    if typeof(Arguments[2]) == "Vector3" and typeof(Arguments[3]) == "Vector3" then
        -- Pega a origem do tiro e estica o raio direto para a parte do inimigo com força total (1000)
        Arguments[3] = (HitPart.Position - Arguments[2]).Unit * 1000
        return oldNamecall(unpack(Arguments))
    end
    -- ==================================================

    return oldNamecall(...)
end))

--// ====== UI (Rayfield com nomes limpos) ======
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Silent Aim",
    LoadingTitle = "Silent Aim",
    LoadingSubtitle = "",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Silent Aim", 4483362458)

MainTab:CreateToggle({
    Name = "Silent Aim", -- Nome limpo, sem (ON/OFF)
    CurrentValue = false,
    Flag = "SA_Enabled",
    Callback = function(Value) SilentAimSettings.Enabled = Value end,
})

MainTab:CreateDropdown({
    Name = "Aim Part",
    Options = { "Head", "HumanoidRootPart", "Random" }, -- Opções EXATAS do script Averiias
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
    Name = "WallCheck", -- Nome limpo, sem (wall)
    CurrentValue = false,
    Flag = "SA_Visible",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})

Rayfield:Notify({
    Title = "Silent Aim",
    Content = "Script carregado.",
    Duration = 3,
})
