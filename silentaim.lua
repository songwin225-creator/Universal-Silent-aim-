-- // ============================================================
-- //  UNIVERSAL SILENT AIM + ESP  (TESTE DE ANTI-CHEAT) — MOBILE FIX
-- //  Arma + faca (raycast) | tiro direto | Rayfield UI
-- //  FOV regulavel 0-500 | Hit Chance 0-100
-- // ============================================================

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local lp         = Players.LocalPlayer
local camera     = Workspace.CurrentCamera

-- // ============ CONFIG ============
local CONFIG = {
    Enabled         = false,
    AimPart         = "Head",    -- "Head" | "Torso" | "Random"
    FOVRadius       = 120,
    HitChance       = 100,
    CheckTeam       = true,
    CheckDead       = true,
    CheckForceField = true,
    WallCheck       = true,
    EspEnabled      = false,
}

local AIM_PARTS = { "Head", "Torso", "Random" }

-- // ============ ESP FOLDER (CoreGui com fallback — NÃO crasha em mobile) ============
local ESPFolder = Instance.new("Folder")
ESPFolder.Name = "ESP_Highlights"
local okGui = pcall(function() ESPFolder.Parent = game:GetService("CoreGui") end)
if not okGui or not ESPFolder.Parent then
    ESPFolder.Parent = lp:WaitForChild("PlayerGui")
end

-- // ============ FOV CIRCLE (protegido — se Drawing não existir, desativa sem erro) ============
local FOVCircle = nil
local okDraw = pcall(function()
    FOVCircle = Drawing.new("Circle")
end)
if okDraw and FOVCircle then
    FOVCircle.Thickness = 2
    FOVCircle.NumSides = 64
    FOVCircle.Radius = CONFIG.FOVRadius
    FOVCircle.Filled = false
    FOVCircle.Color = Color3.fromRGB(255, 255, 255)
    FOVCircle.Transparency = 0.7
    FOVCircle.Visible = true
    RunService.RenderStepped:Connect(function()
        FOVCircle.Position = camera.ViewportSize / 2
        FOVCircle.Radius   = CONFIG.FOVRadius
    end)
end

-- // ============ RAYFIELD (protegido — se falhar, script continua e funciona) ============
local Rayfield = nil
local okUI, errUI = pcall(function()
    Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)

if okUI and Rayfield then
    local Window = Rayfield:CreateWindow({
        Name = "Universal Silent Aim",
        LoadingTitle = "Universal Silent Aim",
        LoadingSubtitle = "Teste de Anti-Cheat",
        ConfigurationSaving = { Enabled = false },
    })

    local TabAim = Window:CreateTab("Silent Aim", 4483362458)
    local TabVis = Window:CreateTab("Visual", 4483362458)

    TabAim:CreateToggle({
        Name = "Silent Aim (ON/OFF)",
        CurrentValue = false,
        Flag = "SilentAim",
        Callback = function(v) CONFIG.Enabled = v end,
    })

    TabAim:CreateDropdown({
        Name = "Aim Part (onde atira)",
        Options = AIM_PARTS,
        CurrentOption = {"Head"},  -- CORRIGIDO: tabela, não string
        Flag = "AimPart",
        Callback = function(v) CONFIG.AimPart = (typeof(v) == "table" and v[1]) or v or "Head" end,
    })

    TabAim:CreateSlider({
        Name = "FOV Radius (0-500)",
        Range = {0, 500},
        Increment = 5,
        CurrentValue = 120,
        Flag = "FOV",
        Callback = function(v) CONFIG.FOVRadius = v end,
    })

    TabAim:CreateSlider({
        Name = "Hit Chance (%)",
        Range = {0, 100},
        Increment = 1,
        CurrentValue = 100,
        Flag = "HitChance",
        Callback = function(v) CONFIG.HitChance = v end,
    })

    TabAim:CreateToggle({
        Name = "Team Check",
        CurrentValue = true,
        Flag = "TeamCheck",
        Callback = function(v) CONFIG.CheckTeam = v end,
    })

    TabAim:CreateToggle({
        Name = "Dead Check",
        CurrentValue = true,
        Flag = "DeadCheck",
        Callback = function(v) CONFIG.CheckDead = v end,
    })

    TabAim:CreateToggle({
        Name = "ForceField Check (imortal/SOUL)",
        CurrentValue = true,
        Flag = "FFCheck",
        Callback = function(v) CONFIG.CheckForceField = v end,
    })

    TabAim:CreateToggle({
        Name = "Wall Check (parede)",
        CurrentValue = true,
        Flag = "WallCheck",
        Callback = function(v) CONFIG.WallCheck = v end,
    })

    TabAim:CreateParagraph({
        Title = "Info",
        Content = "Silent aim redireciona arma e faca para a parte escolhida do alvo mais proximo do centro da FOV. Tiro direto, sem predicao."
    })

    TabVis:CreateToggle({
        Name = "ESP (raio-x, ve atras da parede)",
        CurrentValue = false,
        Flag = "Esp",
        Callback = function(v)
            CONFIG.EspEnabled = v
            for _, d in ipairs(ESPFolder:GetChildren()) do
                d.Enabled = v
            end
        end,
    })

    TabVis:CreateParagraph({
        Title = "ESP",
        Content = "Mostra todos os inimigos atraves de paredes e objetos (Highlight vermelho)."
    })
else
    warn("[SILENT-AIM] Rayfield falhou (" .. tostring(errUI) .. ") — ajuste CONFIG manualmente no topo")
    CONFIG.Enabled = true -- fallback: liga sem UI pra nao travar o teste
end

-- // ============ ESP ============
local function getESP(plr)
    local h = ESPFolder:FindFirstChild(plr.Name)
    if not h then
        h = Instance.new("Highlight")
        h.Name = plr.Name
        h.FillColor = Color3.fromRGB(255, 0, 0)
        h.OutlineColor = Color3.fromRGB(255, 255, 255)
        h.FillTransparency = 0.6
        h.Enabled = CONFIG.EspEnabled
        h.Parent = ESPFolder
    end
    return h
end

local function bindESP(plr)
    if plr == lp then return end
    plr.CharacterAdded:Connect(function(char)
        local h = getESP(plr)
        h.Adornee = char
        h.Enabled = CONFIG.EspEnabled
    end)
    if plr.Character then
        local h = getESP(plr)
        h.Adornee = plr.Character
        h.Enabled = CONFIG.EspEnabled
    end
end

for _, plr in ipairs(Players:GetPlayers()) do bindESP(plr) end
Players.PlayerAdded:Connect(bindESP)
Players.PlayerRemoving:Connect(function(plr)
    local h = ESPFolder:FindFirstChild(plr.Name)
    if h then h:Destroy() end
end)

-- // ============ CHECKS ============
local function isForceFieldActive(char)
    if not char then return false end
    if char:FindFirstChildOfClass("ForceField") then return true end
    for _, obj in ipairs(char:GetDescendants()) do
        local n = string.lower(obj.Name)
        if n:find("soul") or n:find("imortal") or n:find("immortal")
           or n:find("forcefield") or n:find("invincible") then
            return true
        end
    end
    if char:GetAttribute("Soul") or char:GetAttribute("Invincible") then return true end
    return false
end

local function getAimPart(char)
    if CONFIG.AimPart == "Head" then
        return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    elseif CONFIG.AimPart == "Torso" then
        return char:FindFirstChild("Torso")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("HumanoidRootPart")
    else
        local parts = {}
        for _, p in ipairs(char:GetChildren()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                table.insert(parts, p)
            end
        end
        return #parts > 0 and parts[math.random(1, #parts)] or char:FindFirstChild("HumanoidRootPart")
    end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function wallBlocks(shooterChar, targetPart)
    if not shooterChar or not shooterChar:FindFirstChild("HumanoidRootPart") then return true end
    rayParams.FilterDescendantsInstances = { shooterChar, targetPart.Parent }
    local origin = shooterChar.HumanoidRootPart.Position
    local dir = targetPart.Position - origin
    if dir.Magnitude <= 0 then return true end
    local result = Workspace:Raycast(origin, dir, rayParams)
    if result and result.Instance and not result.Instance:IsDescendantOf(targetPart.Parent) then
        return true
    end
    return false
end

local function isValidTarget(plr)
    if not plr or plr == lp then return false end
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if CONFIG.CheckDead and (not hum or hum.Health <= 0) then return false end
    if CONFIG.CheckTeam and plr.Team and plr.Team == lp.Team then return false end
    if CONFIG.CheckForceField and isForceFieldActive(char) then return false end
    local part = getAimPart(char)
    if not part then return false end
    if CONFIG.WallCheck and wallBlocks(lp.Character, part) then return false end
    return true
end

local function getClosestTarget()
    local best, bestDist = nil, CONFIG.FOVRadius
    local center = camera.ViewportSize / 2
    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidTarget(plr) then
            local part = getAimPart(plr.Character)
            if part then
                local pos, onScreen = camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local dist = (Vector2.new(pos.X, pos.Y) - center).Magnitude
                    if dist <= bestDist then
                        best, bestDist = part, dist
                    end
                end
            end
        end
    end
    return best
end

-- // ============ SILENT AIM CORE ============
local function redirect(origin, direction)
    -- valida antes de calcular (evita NaN que travava o jogo)
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return nil end
    local mag = direction.Magnitude
    if mag ~= mag or mag == math.huge or mag < 5 then return nil end

    local target = getClosestTarget()
    if not target then return nil end

    local delta = target.Position - origin
    if delta.Magnitude <= 0 then return nil end

    return delta.Unit * mag
end

-- // ============ HOOK (protegido — se falhar, avisa em vez de crashar) ============
local okHook, hookErr = pcall(function()
    local oldIndex
    oldIndex = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()

        if method ~= "FindPartOnRay" and method ~= "FindPartOnRayWithIgnoreList"
            and method ~= "Raycast" then
            return oldIndex(self, ...)
        end

        if not CONFIG.Enabled or math.random(1, 100) > CONFIG.HitChance then
            return oldIndex(self, ...)
        end

        local args = {...}

        -- ARMA e FACA: FindPartOnRay / FindPartOnRayWithIgnoreList
        if method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" then
            local ray = args[1]
            if typeof(ray) == "Ray" then
                local newDir = redirect(ray.Origin, ray.Direction)
                if newDir then
                    args[1] = Ray.new(ray.Origin, newDir)
                    return oldIndex(self, unpack(args))
                end
            end
        end

        -- ARMA e FACA: workspace:Raycast
        if method == "Raycast" then
            local origin, dir = args[1], args[2]
            if typeof(origin) == "Vector3" and typeof(dir) == "Vector3" then
                local newDir = redirect(origin, dir)
                if newDir then
                    args[2] = newDir
                    return oldIndex(self, unpack(args))
                end
            end
        end

        return oldIndex(self, ...)
    end)
end)

if not okHook then
    warn("[SILENT-AIM] hook nao suportado: " .. tostring(hookErr))
end

print("[SILENT-AIM] carregado | arma + faca | tiro direto | FOV 0-500 | abas: Silent Aim / Visual")
