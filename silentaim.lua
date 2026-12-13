-- init
if not game:IsLoaded() then
    game.Loaded:Wait()
end

if not syn or not protectgui then
    getgenv().protectgui = function() end
end

local SilentAimSettings = {
    Enabled = false,

    ToggleKey = "RightAlt",

    TeamCheck = false,
    VisibleCheck = false,
    TargetPart = "HumanoidRootPart",
    SilentAimMethod = "Raycast",

    FOVRadius = 130,
    FOVVisible = false,
    ShowSilentAimTarget = false,

    MouseHitPrediction = false,
    MouseHitPredictionAmount = 0.165,
    HitChance = 100
}

-- variables
getgenv().SilentAimSettings = SilentAimSettings
local MainFileName = "UniversalSilentAim"

local Camera = workspace.CurrentCamera
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

local GetPlayers = Players.GetPlayers
local WorldToViewportPoint = Camera.WorldToViewportPoint
local GetPartsObscuringTarget = Camera.GetPartsObscuringTarget
local FindFirstChild = game.FindFirstChild
local RenderStepped = RunService.RenderStepped
local GetMouseLocation = UserInputService.GetMouseLocation

local resume = coroutine.resume
local create = coroutine.create

local ValidTargetParts = {"Head", "HumanoidRootPart"}
local PredictionAmount = 0.165

local mouse_box = Drawing.new("Square")
mouse_box.Visible = false
mouse_box.ZIndex = 999
mouse_box.Color = Color3.fromRGB(255, 255, 255)
mouse_box.Thickness = 20
mouse_box.Size = Vector2.new(20, 20)
mouse_box.Filled = true

local fov_circle = Drawing.new("Circle")
fov_circle.Thickness = 1
fov_circle.NumSides = 100
fov_circle.Radius = SilentAimSettings.FOVRadius
fov_circle.Filled = false
fov_circle.Visible = false
fov_circle.ZIndex = 999
fov_circle.Transparency = 1
fov_circle.Color = Color3.fromRGB(255, 255, 255)

local ExpectedArguments = {
    FindPartOnRayWithIgnoreList = {
        ArgCountRequired = 3,
        Args = { "Instance", "Ray", "table", "boolean", "boolean" }
    },
    FindPartOnRayWithWhitelist = {
        ArgCountRequired = 3,
        Args = { "Instance", "Ray", "table", "boolean" }
    },
    FindPartOnRay = {
        ArgCountRequired = 2,
        Args = { "Instance", "Ray", "Instance", "boolean", "boolean" }
    },
    Raycast = {
        ArgCountRequired = 3,
        Args = { "Instance", "Vector3", "Vector3", "RaycastParams" }
    }
}

function CalculateChance(Percentage)
    Percentage = math.floor(Percentage)
    local chance = math.floor(Random.new():NextNumber(0, 1) * 100) / 100
    return chance <= Percentage / 100
end

-- file handling
do
    if not isfolder(MainFileName) then
        makefolder(MainFileName)
    end
    if not isfolder(string.format("%s/%s", MainFileName, tostring(game.PlaceId))) then
        makefolder(string.format("%s/%s", MainFileName, tostring(game.PlaceId)))
    end
end

local Files = listfiles(string.format("%s/%s", "UniversalSilentAim", tostring(game.PlaceId)))

local function GetFiles()
    local out = {}
    for i = 1, #Files do
        local file = Files[i]
        if file:sub(-4) == '.lua' then
            local pos = file:find('.lua', 1, true)
            local start = pos
            local char = file:sub(pos, pos)
            while char ~= '/' and char ~= '\\' and char ~= '' do
                pos = pos - 1
                char = file:sub(pos, pos)
            end
            if char == '/' or char == '\\' then
                table.insert(out, file:sub(pos + 1, start - 1))
            end
        end
    end
    return out
end

local function UpdateFile(FileName)
    assert(FileName and FileName ~= "", "nome de arquivo invalido")
    writefile(string.format("%s/%s/%s.lua", MainFileName, tostring(game.PlaceId), FileName), HttpService:JSONEncode(SilentAimSettings))
end

local function LoadFile(FileName)
    assert(FileName and FileName ~= "", "nome de arquivo invalido")
    local File = string.format("%s/%s/%s.lua", MainFileName, tostring(game.PlaceId), FileName)
    local ConfigData = HttpService:JSONDecode(readfile(File))
    for Index, Value in next, ConfigData do
        SilentAimSettings[Index] = Value
    end
end

local function getPositionOnScreen(Vector)
    local Vec3, OnScreen = WorldToViewportPoint(Camera, Vector)
    return Vector2.new(Vec3.X, Vec3.Y), OnScreen
end

local function ValidateArguments(Args, RayMethod)
    local Matches = 0
    if #Args < RayMethod.ArgCountRequired then
        return false
    end
    for Pos, Argument in next, Args do
        if typeof(Argument) == RayMethod.Args[Pos] then
            Matches = Matches + 1
        end
    end
    return Matches >= RayMethod.ArgCountRequired
end

local function getDirection(Origin, Position)
    return (Position - Origin).Unit * 1000
end

-- MUDANCA: centro da tela fixo (antes era a posicao do mouse)
local function getScreenCenter()
    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function IsPlayerVisible(Player)
    local PlayerCharacter = Player.Character
    local LocalPlayerCharacter = LocalPlayer.Character

    if not (PlayerCharacter or LocalPlayerCharacter) then return end

    local PlayerRoot = FindFirstChild(PlayerCharacter, SilentAimSettings.TargetPart) or FindFirstChild(PlayerCharacter, "HumanoidRootPart")
    if not PlayerRoot then return end

    local CastPoints, IgnoreList = {PlayerRoot.Position, LocalPlayerCharacter, PlayerCharacter}, {LocalPlayerCharacter, PlayerCharacter}
    local ObscuringObjects = #GetPartsObscuringTarget(Camera, CastPoints, IgnoreList)

    return ObscuringObjects == 0
end

-- MUDANCA: mira medida do CENTRO DA TELA, comparando sempre com o raio do FOV
local function getClosestPlayer()
    if not SilentAimSettings.TargetPart then return end
    local Closest
    local DistanceToCenter
    local Center = getScreenCenter()

    for _, Player in next, GetPlayers(Players) do
        if Player == LocalPlayer then continue end
        if SilentAimSettings.TeamCheck and Player.Team == LocalPlayer.Team then continue end

        local Character = Player.Character
        if not Character then continue end

        if SilentAimSettings.VisibleCheck and not IsPlayerVisible(Player) then continue end

        local HumanoidRootPart = FindFirstChild(Character, "HumanoidRootPart")
        local Humanoid = FindFirstChild(Character, "Humanoid")
        if not HumanoidRootPart or not Humanoid or Humanoid.Health <= 0 then continue end

        local ScreenPosition, OnScreen = getPositionOnScreen(HumanoidRootPart.Position)
        if not OnScreen then continue end

        local Distance = (Center - ScreenPosition).Magnitude
        if Distance <= SilentAimSettings.FOVRadius then
            Closest = ((SilentAimSettings.TargetPart == "Random" and Character[ValidTargetParts[math.random(1, #ValidTargetParts)]]) or Character[SilentAimSettings.TargetPart])
            DistanceToCenter = Distance
        end
    end
    return Closest
end

--// UI: RAYFIELD (no lugar da Linoria)
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "Universal Silent Aim",
    LoadingTitle = "Universal Silent Aim",
    LoadingSubtitle = "",
    ConfigurationSaving = { Enabled = false }
})

local MainTab = Window:CreateTab("Main", 4483362458)

MainTab:CreateToggle({
    Name = "Enabled (Silent Aim)",
    CurrentValue = SilentAimSettings.Enabled,
    Flag = "aim_Enabled",
    Callback = function(Value)
        SilentAimSettings.Enabled = Value
        mouse_box.Visible = Value
    end,
})

MainTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = SilentAimSettings.TeamCheck,
    Flag = "TeamCheck",
    Callback = function(Value) SilentAimSettings.TeamCheck = Value end,
})

MainTab:CreateToggle({
    Name = "Visible Check",
    CurrentValue = SilentAimSettings.VisibleCheck,
    Flag = "VisibleCheck",
    Callback = function(Value) SilentAimSettings.VisibleCheck = Value end,
})

MainTab:CreateDropdown({
    Name = "Target Part",
    Options = { "Head", "HumanoidRootPart", "Random" },
    CurrentOption = SilentAimSettings.TargetPart,
    Flag = "TargetPart",
    Callback = function(Value) SilentAimSettings.TargetPart = Value end,
})

MainTab:CreateDropdown({
    Name = "Silent Aim Method",
    Options = {
        "Raycast",
        "FindPartOnRay",
        "FindPartOnRayWithWhitelist",
        "FindPartOnRayWithIgnoreList",
        "Mouse.Hit/Target"
    },
    CurrentOption = SilentAimSettings.SilentAimMethod,
    Flag = "Method",
    Callback = function(Value) SilentAimSettings.SilentAimMethod = Value end,
})

MainTab:CreateSlider({
    Name = "Hit Chance (%)",
    Range = {0, 100},
    Increment = 1,
    CurrentValue = SilentAimSettings.HitChance,
    Flag = "HitChance",
    Callback = function(Value) SilentAimSettings.HitChance = Value end,
})

local FovTab = Window:CreateTab("Field Of View", 4483362458)

FovTab:CreateToggle({
    Name = "Show FOV Circle",
    CurrentValue = SilentAimSettings.FOVVisible,
    Flag = "FOVVisible",
    Callback = function(Value)
        SilentAimSettings.FOVVisible = Value
        fov_circle.Visible = Value
    end,
})

FovTab:CreateSlider({
    Name = "FOV Radius (0-500)",
    Range = {0, 500},
    Increment = 1,
    CurrentValue = SilentAimSettings.FOVRadius,
    Flag = "FOVRadius",
    Callback = function(Value)
        SilentAimSettings.FOVRadius = Value
        fov_circle.Radius = Value
    end,
})

FovTab:CreateToggle({
    Name = "Show Silent Aim Target",
    CurrentValue = SilentAimSettings.ShowSilentAimTarget,
    Flag = "ShowSilentAimTarget",
    Callback = function(Value)
        SilentAimSettings.ShowSilentAimTarget = Value
        mouse_box.Visible = Value
    end,
})

local PredictionTab = Window:CreateTab("Miscellaneous", 4483362458)

PredictionTab:CreateToggle({
    Name = "Mouse.Hit/Target Prediction",
    CurrentValue = SilentAimSettings.MouseHitPrediction,
    Flag = "Prediction",
    Callback = function(Value) SilentAimSettings.MouseHitPrediction = Value end,
})

PredictionTab:CreateSlider({
    Name = "Prediction Amount",
    Range = {0, 1},
    Increment = 0.005,
    CurrentValue = SilentAimSettings.MouseHitPredictionAmount,
    Flag = "PredictionAmount",
    Callback = function(Value)
        SilentAimSettings.MouseHitPredictionAmount = Value
        PredictionAmount = Value
    end,
})

local ConfigTab = Window:CreateTab("Configuration", 4483362458)

ConfigTab:CreateInput({
    Name = "Nome da Config",
    PlaceholderText = "File Name here",
    RemoveTextAfterFocusLost = false,
    Flag = "ConfigName",
    Callback = function(Value)
        FileToSave = Value
    end,
})

ConfigTab:CreateButton({
    Name = "Criar / Salvar Config",
    Callback = function()
        if FileToSave and FileToSave ~= "" then
            UpdateFile(FileToSave)
        end
    end,
})

ConfigTab:CreateDropdown({
    Name = "Config para carregar",
    Options = GetFiles(),
    CurrentOption = "",
    Flag = "LoadConfigDropdown",
    Callback = function(Value) end,
})

ConfigTab:CreateButton({
    Name = "Carregar Config selecionada",
    Callback = function()
        local Selected = Rayfield.Flags and Rayfield.Flags.LoadConfigDropdown or nil
        if Selected and table.find(GetFiles(), Selected) then
            LoadFile(Selected)
            fov_circle.Radius = SilentAimSettings.FOVRadius
            fov_circle.Visible = SilentAimSettings.FOVVisible
            mouse_box.Visible = SilentAimSettings.ShowSilentAimTarget
        end
    end,
})

local FileToSave = ""

-- MUDANCA: FOV fixo no CENTRO da tela, todo frame
resume(create(function()
    RenderStepped:Connect(function()
        if SilentAimSettings.ShowSilentAimTarget and SilentAimSettings.Enabled then
            local HitPart = getClosestPlayer()
            if HitPart then
                local Root = HitPart.Parent.PrimaryPart or HitPart
                local RootToViewportPoint, IsOnScreen = WorldToViewportPoint(Camera, Root.Position)
                mouse_box.Visible = IsOnScreen
                mouse_box.Position = Vector2.new(RootToViewportPoint.X, RootToViewportPoint.Y)
            else
                mouse_box.Visible = false
                mouse_box.Position = Vector2.new()
            end
        end

        if SilentAimSettings.FOVVisible then
            fov_circle.Visible = true
            fov_circle.Position = getScreenCenter()
            fov_circle.Radius = SilentAimSettings.FOVRadius
        end
    end)
end))

-- hooks (inalterados na logica)
local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
    local Method = getnamecallmethod()
    local Arguments = {...}
    local self = Arguments[1]
    local chance = CalculateChance(SilentAimSettings.HitChance)
    if SilentAimSettings.Enabled and self == workspace and not checkcaller() and chance == true then
        if Method == "FindPartOnRayWithIgnoreList" and SilentAimSettings.SilentAimMethod == Method then
            if ValidateArguments(Arguments, ExpectedArguments.FindPartOnRayWithIgnoreList) then
                local A_Ray = Arguments[2]
                local HitPart = getClosestPlayer()
                if HitPart then
                    local Origin = A_Ray.Origin
                    local Direction = getDirection(Origin, HitPart.Position)
                    Arguments[2] = Ray.new(Origin, Direction)
                    return oldNamecall(unpack(Arguments))
                end
            end
        elseif Method == "FindPartOnRayWithWhitelist" and SilentAimSettings.SilentAimMethod == Method then
            if ValidateArguments(Arguments, ExpectedArguments.FindPartOnRayWithWhitelist) then
                local A_Ray = Arguments[2]
                local HitPart = getClosestPlayer()
                if HitPart then
                    local Origin = A_Ray.Origin
                    local Direction = getDirection(Origin, HitPart.Position)
                    Arguments[2] = Ray.new(Origin, Direction)
                    return oldNamecall(unpack(Arguments))
                end
            end
        elseif (Method == "FindPartOnRay" or Method == "findPartOnRay") and SilentAimSettings.SilentAimMethod:lower() == Method:lower() then
            if ValidateArguments(Arguments, ExpectedArguments.FindPartOnRay) then
                local A_Ray = Arguments[2]
                local HitPart = getClosestPlayer()
                if HitPart then
                    local Origin = A_Ray.Origin
                    local Direction = getDirection(Origin, HitPart.Position)
                    Arguments[2] = Ray.new(Origin, Direction)
                    return oldNamecall(unpack(Arguments))
                end
            end
        elseif Method == "Raycast" and SilentAimSettings.SilentAimMethod == Method then
            if ValidateArguments(Arguments, ExpectedArguments.Raycast) then
                local A_Origin = Arguments[2]
                local HitPart = getClosestPlayer()
                if HitPart then
                    Arguments[3] = getDirection(A_Origin, HitPart.Position)
                    return oldNamecall(unpack(Arguments))
                end
            end
        end
    end
    return oldNamecall(...)
end))

local oldIndex = nil
oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, Index)
    if self == Mouse and not checkcaller() and SilentAimSettings.Enabled and SilentAimSettings.SilentAimMethod == "Mouse.Hit/Target" then
        local HitPart = getClosestPlayer()
        if HitPart then
            if Index == "Target" or Index == "target" then
                return HitPart
            elseif Index == "Hit" or Index == "hit" then
                return ((SilentAimSettings.MouseHitPrediction and (HitPart.CFrame + (HitPart.Velocity * PredictionAmount))) or (not SilentAimSettings.MouseHitPrediction and HitPart.CFrame))
            elseif Index == "X" or Index == "x" then
                return self.X
            elseif Index == "Y" or Index == "y" then
                return self.Y
            elseif Index == "UnitRay" then
                return Ray.new(self.Origin, (self.Hit - self.Origin).Unit)
            end
        end
    end

    return oldIndex(self, Index)
end))

Rayfield:Notify({
    Title = "Universal Silent Aim",
    Content = "Carregado! FOV fixo no centro da tela.",
    Duration = 5,
})
