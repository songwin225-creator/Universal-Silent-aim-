-- Rayfield Loadstring (Copie e cole isso primeiro)
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- Configurações
local Settings = {
    Enabled = false,
    TeamCheck = false,
    VisibleCheck = false,
    TargetPart = "HumanoidRootPart",
    Method = "Raycast",
    FOVRadius = 130, -- Tamanho do círculo
    FOVVisible = true, -- VAI VER O CÍRCULO NO MEIO DA TELA
    HitChance = 100
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local FOVCircle = nil
local IsFOVRendered = false

-- Função para achar o alvo
local function getClosestPlayer()
    local ClosestDistance = math.huge
    local ClosestTarget = nil
    
    for _, Player in pairs(Players:GetPlayers()) do
        if Player ~= LocalPlayer then
            if Settings.TeamCheck and Player.Team == LocalPlayer.Team then continue end
            
            local Character = Player.Character
            if not Character or not Character.Parent then continue end
            
            local Humanoid = Character:FindFirstChild("Humanoid")
            if not Humanoid or Humanoid.Health <= 0 then continue end
            
            if Settings.VisibleCheck then
                local RootPart = Character:FindFirstChild("HumanoidRootPart")
                if not RootPart then continue end
                local ObscuringParts = Camera:GetPartsObscuringTarget({RootPart.Position}, {LocalPlayer.Character})
                if #ObscuringParts > 0 then continue end
            end
            
            local HRP = Character:FindFirstChild("HumanoidRootPart")
            if not HRP then continue end
            
            -- CÁLCULO DO CENTRO EXATO DA TELA
            local ScreenPos = Camera:WorldToViewportPoint(HRP.Position)
            local Center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
            
            -- Se estiver dentro do raio
            if (ScreenPos - Center).Magnitude <= Settings.FOVRadius then
                local AimPart = Character:FindFirstChild(Settings.TargetPart) or HRP
                
                if Settings.TargetPart == "Random" then
                    local Parts = {"Head", "HumanoidRootPart"}
                    AimPart = Character:FindFirstChild(Parts[math.random(1, #Parts)]) or HRP
                end
                
                local Distance = (Camera.CFrame.Position - AimPart.Position).Magnitude
                if Distance < ClosestDistance then
                    ClosestDistance = Distance
                    ClosestTarget = AimPart
                end
            end
        end
    end
    return ClosestTarget
end

-- Interface Rayfield
local Window = Rayfield:CreateWindow({
    Name = "Mobile Silent Aim",
    LoadingTitle = "Carregando...",
    LoadingSubtitle = "Propra sua merda",
    Theme = "Default"
})

local MainTab = Window:CreateTab("Silent Aim", 4439875366) 

MainTab:CreateToggle({
    Name = "Ativar",
    CurrentValue = Settings.Enabled,
    Flag = "Toggle1",
    Callback = function(v) Settings.Enabled = v end
})

MainTab:CreateSlider({
    Name = "Tamanho do FOV",
    Range = {50, 500},
    Increment = 5,
    Value = Settings.FOVRadius,
    Suffix = "px",
    Flag = "FOVSlider",
    Callback = function(v) Settings.FOVRadius = v end
})

-- Renderização FIXA no centro
RunService.RenderStepped:Connect(function()
    if Settings.FOVVisible and not IsFOVRendered then
        FOVCircle = Drawing.new("Circle")
        FOVCircle.Color = Color3.fromRGB(255, 255, 0) -- Amarelo pra você ver sua merda
        FOVCircle.Thickness = 2
        FOVCircle.Transparency = 0.4
        FOVCircle.FillColor = Color3.fromRGB(255, 255, 0, 20)
        IsFOVRendered = true
    elseif not Settings.FOVVisible and IsFOVRendered then
        if FOVCircle then FOVCircle:Remove() end
        FOVCircle = nil
        IsFOVRendered = false
    end

    if IsFOVRendered and FOVCircle then
        -- FORÇA O CÍRCULO PRA FICAR NO MEIO DA TELA SEMPRE
        FOVCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
        FOVCircle.Size = Settings.FOVRadius
    end
end)

-- Hook da Câmera (Bug Fix Anti-Travamento)
local OldNamecall = getnamecall
hookmetamethod(game, "__namecall", function(self, ...)
    if not Settings.Enabled then return OldNamecall(self, ...) end
    
    local Method = getnamecallmethod()
    local Args = {...}
    
    -- Só intercepta tiros no workspace
    if Method == "Raycast" or string.find(Method, "FindPartOnRay") then
        if Args[1] ~= Workspace then return OldNamecall(self, ...) end
        
        -- PROTEÇÃO DE CÂMERA: Se a origem do tiro estiver colada na câmera, deixa normal
        local Origin = Args[2]
        if typeof(Origin) == "Ray" then Origin = Origin.Origin end
        
        -- Se a distância entre a origem do tiro e a câmera for menor que 2 metros, NÃO usa silent aim
        -- Isso resolve o bug da câmera travando quando você dá zoom ou gira rápido
        if Origin and (Origin - Camera.CFrame.Position).Magnitude < 2.5 then
            return OldNamecall(self, ...)
        end
        
        -- Chance de acerto
        if math.random(1, 100) > Settings.HitChance then
            return OldNamecall(self, ...)
        end
        
        local Target = getClosestPlayer()
        if not Target then return OldNamecall(self, ...) end
        
        -- Aplica o tiro
        if Method == "Raycast" then
            Args[3] = (Target.Position - Origin).Unit * 1000
        else
            if typeof(Args[2]) == "Ray" then
                Args[2] = Ray.new(Args[2].Origin, (Target.Position - Args[2].Origin).Unit * 1000)
            end
        end
    end
    
    return OldNamecall(self, unpack(Args))
end)
