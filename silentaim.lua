-- ==========================================
-- IMPORTS & SETUP
-- ==========================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Carrega o Rayfield (Sirius)
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- ==========================================
-- CONFIGURAÇÕES GERAIS
-- ==========================================
local Config = {
	SilentAim = false,
	ShowFOV = true, -- Se False, não desenha nem calcula agressivamente
	TeamCheck = false,
	WallCheck = false,
	ForceFieldCheck = false,
	
	AimPart = "HumanoidRootPart", -- Head, HumanoidRootPart, Torso
	
	FOVRadius = 130,
	HitChance = 100,
	
	ESP = false,
	ESPFilterTeam = true,
	ServerBoost = false
}

-- Variáveis Internas
local FOVCircle = nil
local ESPBoxes = {} -- Tabela para guardar as caixas do ESP
local IsInitialized = false

-- Função auxiliar segura para obter serviços
local function getService(name)
	local s = pcall(function() return game:GetService(name) end)
	if s then return game:GetService(name) else return nil end
end

-- ==========================================
-- LÓGICA DO SILENT AIM
-- ==========================================

-- Verifica se o alvo tem ForceField
local function hasForceField(character)
	if not Config.ForceFieldCheck then return false end
	for _, child in pairs(character:GetChildren()) do
		if child:IsA("ForceField") and child.Enabled then
			return true
		end
	end
	return false
end

-- Calcula o melhor alvo dentro do FOV
local function getClosestTarget()
	local BestTarget = nil
	local MinDistance = math.huge
	
	-- Itera sobre todos os jogadores
	for _, Player in pairs(Players:GetPlayers()) do
		if Player == LocalPlayer then continue end
		
		-- Team Check
		if Config.TeamCheck and Player.TeamColor == LocalPlayer.TeamColor then
			continue
		end
		
		local Character = Player.Character
		if not Character or not Character.Parent then continue end
		
		local Humanoid = Character:FindFirstChild("Humanoid")
		if not Humanoid or Humanoid.Health <= 0 then continue end
		
		-- Force Field Check
		if hasForceField(Character) then continue end
		
		local RootPart = Character:FindFirstChild("HumanoidRootPart")
		if not RootPart then continue end
		
		-- Wall Check (Raycast simples entre câmera e target)
		if Config.WallCheck then
			local Params = RaycastParams.new()
			Params.FilterDescendantsInstances = {LocalPlayer.Character}
			Params.FilterType = Enum.RaycastFilterType.Exclude
			
			local Hit = Workspace:Raycast(Camera.CFrame.Position, (RootPart.Position - Camera.CFrame.Position), Params)
			if Hit then 
				-- Se algo bateu antes do player, ele está escondido
				if (Hit.Position - Camera.CFrame.Position).Magnitude < (RootPart.Position - Camera.CFrame.Position).Magnitude then
					continue 
				end
			end
		end
		
		-- Cálculo de Projeção na Tela (Screen Space)
		local Success, ScreenPos = pcall(function()
			return Camera:WorldToViewportPoint(RootPart.Position)
		end)
		
		if not Success then continue end
		
		-- Só processa se estiver dentro da tela
		if ScreenPos.Z > 0 then -- Z positivo significa que está na frente da câmera
			local Center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
			local DistanceOnScreen = (Vector2.new(ScreenPos.X, ScreenPos.Y) - Center).Magnitude
			
			if DistanceOnScreen <= Config.FOVRadius then
				-- Distância Real 3D para prioridade
				local RealDist = (Camera.CFrame.Position - RootPart.Position).Magnitude
				
				if RealDist < MinDistance then
					MinDistance = RealDist
					
					-- Escolhe a parte final do tiro
					local AimPartObj = Character:FindFirstChild(Config.AimPart) or RootPart
					
					BestTarget = {
						Object = AimPartObj,
						Player = Player,
						Distance = RealDist
					}
				end
			end
		end
	end
	
	return BestTarget
end

-- Hook do Namecall para interceptar o Raycast
hookmetamethod(game, "__namecall", function(self, ...)
	local Method = getnamecallmethod()
	local Args = {...}
	
	-- Só roda se Silent Aim estiver ON
	if not Config.SilentAim then 
		return rawget(getgenv(), "__orig_namecall")(self, ...) 
	end
	
	-- Intercepta apenas métodos de disparo/raio
	if Method == "FireServer" or Method == "InvokeServer" then
		-- Tenta identificar se é um evento de tiro comum (ex: Arsenal, Blade Ball, etc)
		-- Mas vamos focar no Raycast direto do cliente ou eventos que chamam raycast
	end
	
	-- Interceptação direta de Raycast (Método Robust)
	if Method == "Raycast" then
		-- Raycast(origin, direction, params?) ou Raycast(workspace, origin, params)
		
		-- Ignora se não for workspace ou se origem for nula
		local Origin = self
		local Direction = Args[1]
		
		-- Adaptação para diferentes assinaturas de chamada
		if typeof(self) == "Instance" and self.Name == "Workspace" then
			Origin = Args[1]
			Direction = Args[2]
		elseif typeof(self) == "Vector3" then
			Origin = self
			Direction = Args[1]
		else
			-- Se não reconhecer o formato padrão, ignora para evitar crash
			return rawget(getgenv(), "__orig_namecall")(self, ...)
		end
		
		-- Proteção contra travamento de câmera (se a origem for muito perto da camera atual)
		if Origin and (Origin - Camera.CFrame.Position).Magnitude < 2 then
			return rawget(getgenv(), "__orig_namecall")(self, unpack(Args))
		end
		
		-- Chance de Acerto
		if math.random(1, 100) > Config.HitChance then
			return rawget(getgenv(), "__orig_namecall")(self, unpack(Args))
		end
		
		-- Pega o alvo
		local TargetData = getClosestTarget()
		
		if TargetData then
			local TargetPos = TargetData.Object.Position
			
			-- Redireciona o raio para o alvo
			local NewDirection = (TargetPos - Origin).Unit * 10000 -- Raio longo para garantir impacto
			Args[#Args + 1] = NewDirection -- Adiciona/modifica direção dependendo da assinatura
			
			-- Reajusta argumentos baseado no método exato
			-- Método 1: Workspace:Raycast(Origin, Params) -> Modifica Params? Não, Raycast puro usa vetor.
			-- O método correto para sobrescrever é passar o novo vetor como último argumento ou substituir o existinge.
			
			-- Correção específica para Raycast(Vector3, Vector3, RaycastParams)
			if #Args >= 2 then
				Args[2] = NewDirection -- Assume que o segundo arg é direção ou ajusta conforme necessidade
			end
		end
		
		return rawget(getgenv(), "__orig_namecall")(self, unpack(Args))
	end
	
	-- Fallback genérico para outros namecalls (como FireServer de armas)
	if Method == "FireServer" then
		-- Muitos jogos mobile usam FireServer para atirar.
		-- Se o jogo usar Raycast interno no servidor, isso pode não ser suficiente,
		-- mas para Silent Aim Client-Side visual, o hook acima é o principal.
	end
	
	return rawget(getgenv(), "__orig_namecall")(self, ...)
end, true)


-- ==========================================
-- INTERFACE RAYFIELD (3 ABAS)
-- ==========================================

-- Janela Principal
local Window = Rayfield:CreateWindow({
	Name = "Silent Aim [Mobile]",
	Title = "Silent Aim",
	SubTitle = "v2.0 • Delta Optimized",
	Theme = "Default",
	Draggable = true,
	DraggingTimeout = 10,
	MainFocus = Enum.Focus.Center
})

-- --- ABA 1: COMBAT ---
local TabCombat = Window:CreateTab("Combat", 4439875366)

TabCombat:CreateToggle({
	Name = "Silent Aim",
	CurrentValue = Config.SilentAim,
	Flag = "SA_Enable",
	Callback = function(Value)
		Config.SilentAim = Value
		if not Value then
			-- Limpa ESP se desligar
			for _, box in pairs(ESPBoxes) do
				pcall(function() box:Remove() end)
			end
			table.clear(ESPBoxes)
		end
	end
})

TabCombat:CreateToggle({
	Name = "Show FOV",
	CurrentValue = Config.ShowFOV,
	Flag = "SA_FOV",
	Callback = function(Value)
		Config.ShowFOV = Value
		if Value and not FOVCircle then
			FOVCircle = Drawing.new("Circle")
			FOVCircle.Color = Color3.fromRGB(255, 50, 50)
			FOVCircle.Thickness = 2
			FOVCircle.Transparency = 0.4
			FOVCircle.FillColor = Color3.fromRGB(255, 50, 50, 0.1)
		elseif not Value and FOVCircle then
			FOVCircle:Remove()
			FOVCircle = nil
		end
	end
})

TabCombat:CreateDropdown({
	Name = "Aim Part",
	Options = {"HumanoidRootPart", "Head", "Torso"},
	Current = Config.AimPart,
	MultiSelect = false,
	Flag = "SA_Part",
	Callback = function(Value)
		Config.AimPart = Value
	end
})

TabCombat:CreateSlider({
	Name = "FOV Radius",
	Range = {0, 500},
	Increment = 5,
	Value = Config.FOVRadius,
	Suffix = " studs",
	Flag = "SA_FOV_Range",
	Callback = function(Value)
		Config.FOVRadius = Value
	end
})

TabCombat:CreateSlider({
	Name = "Hit Chance",
	Range = {0, 100},
	Increment = 1,
	Value = Config.HitChance,
	Suffix = "%",
	Flag = "SA_Hit",
	Callback = function(Value)
		Config.HitChance = Value
	end
})

-- --- ABA 2: SECURITY ---
local TabSecurity = Window:CreateTab("Security", 4439875366)

TabSecurity:CreateToggle({
	Name = "Wall Check",
	CurrentValue = Config.WallCheck,
	Flag = "Sec_Wall",
	Callback = function(Value)
		Config.WallCheck = Value
	end
})

TabSecurity:CreateToggle({
	Name = "Team Check",
	CurrentValue = Config.TeamCheck,
	Flag = "Sec_Team",
	Callback = function(Value)
		Config.TeamCheck = Value
	end
})

TabSecurity:CreateToggle({
	Name = "Ignore ForceField",
	CurrentValue = Config.ForceFieldCheck,
	Flag = "Sec_FF",
	Callback = function(Value)
		Config.ForceFieldCheck = Value
	end
})

-- --- ABA 3: VISUAL & OPTIMIZATION ---
local TabVisual = Window:CreateTab("Visual", 4439875366)

TabVisual:CreateToggle({
	Name = "ESP Box",
	CurrentValue = Config.ESP,
	Flag = "Vis_ESP",
	Callback = function(Value)
		Config.ESP = Value
		if not Value then
			for _, box in pairs(ESPBoxes) do
				pcall(function() box:Remove() end)
			end
			table.clear(ESPBoxes)
		end
	end
})

TabVisual:CreateToggle({
	Name = "Filter Team ESP",
	CurrentValue = Config.ESPFilterTeam,
	Flag = "Vis_Filter",
	Callback = function(Value)
		Config.ESPFilterTeam = Value
	end
})

TabVisual:CreateToggle({
	Name = "Server Boost (Low Graphics)",
	CurrentValue = Config.ServerBoost,
	Flag = "Vis_Boost",
	Callback = function(Value)
		Config.ServerBoost = Value
		if Value then
			-- Remove texturas pesadas
			Workspace.Lighting.BloomEffect.Enabled = false
			Workspace.Lighting.EnvironmentShadowLevel = 0
			-- Desativa partículas globais
			for _, obj in pairs(Workspace:GetDescendants()) do
				if obj:IsA("ParticleEmitter") or obj:IsA("Fire") or obj:IsA("Sparkles") then
					obj.Enabled = false
				end
			end
		else
			-- Restaura básico (apenas o que conseguimos)
			Workspace.Lighting.BloomEffect.Enabled = true
		end
	end
})


-- ==========================================
-- RENDERIZAÇÃO E LOOP PRINCIPAL
-- ==========================================

-- Loop de Renderização (FOV e ESP)
RunService.RenderStepped:Connect(function()
	if not Config.SilentAim and not Config.ShowFOV and not Config.ESP then return end
	
	-- Atualiza FOV Circle
	if Config.ShowFOV and FOVCircle then
		local VP = Camera.ViewportSize
		FOVCircle.Position = Vector2.new(VP.X / 2, VP.Y / 2)
		FOVCircle.Size = Config.FOVRadius
		FOVCircle.Visible = true
	end
	
	if not Config.SilentAim then return end -- Se desligado, para de gastar CPU no ESP
	
	-- ESP Logic
	if Config.ESP then
		for _, Player in pairs(Players:GetPlayers()) do
			if Player == LocalPlayer then continue end
			
			-- Team Filter
			if Config.ESPFilterTeam and Player.TeamColor == LocalPlayer.TeamColor then continue end
			
			local Char = Player.Character
			if not Char or not Char.Parent then continue end
			
			local HRP = Char:FindFirstChild("HumanoidRootPart")
			if not HRP then continue end
			
			-- Checa se está no FOV para desenhar (Opcional: desenhar tudo ou só no FOV)
			-- Vamos desenhar se estiver no FOV para economizar performance
			local Success, Pos = pcall(function()
				return Camera:WorldToViewportPoint(HRP.Position)
			end)
			
			if Success and Pos.Z > 0 then
				local Center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
				local Dist = (Vector2.new(Pos.X, Pos.Y) - Center).Magnitude
				
				if Dist <= Config.FOVRadius then
					-- Desenha caixa
					local Key = Player.UserId
					if not ESPBoxes[Key] then
						ESPBoxes[Key] = Drawing.new("Square")
						ESPBoxes[Key].Thickness = 1
						ESPBoxes[Key].FillColor = Color3.fromRGB(0, 0, 0, 0)
						ESPBoxes[Key].LineThickness = 1
					end
					
					-- Projeta cantos da caixa (simplificado para ponto central + tamanho fixo)
					-- Para mobile, uma linha cruzada ou quadrado pequeno ao redor do head funciona melhor
					local Head = Char:FindFirstChild("Head")
					if Head then
						local HPos = Camera:WorldToViewportPoint(Head.Position)
						if HPos.Z > 0 then
							ESPBoxes[Key].Position = Vector2.new(HPos.X, HPos.Y)
							ESPBoxes[Key].Size = Vector2.new(40, 40) -- Tamanho fixo pequeno
							ESPBoxes[Key].Filled = false
							ESPBoxes[Key].Color = Color3.fromRGB(255, 255, 255)
							ESPBoxes[Key].Transparency = 0
							ESPBoxes[Key].Visible = true
						else
							if ESPBoxes[Key] then ESPBoxes[Key].Visible = false end
						end
					end
				else
					if ESPBoxes[Player.UserId] then
						ESPBoxes[Player.UserId].Visible = false
					end
				end
			end
		end
	end
end)

print("[Silent Aim] Script carregado no Delta. Use a interface para configurar.")
