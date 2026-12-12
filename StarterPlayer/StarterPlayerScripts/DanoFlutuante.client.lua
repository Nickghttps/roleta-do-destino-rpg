-- DanoFlutuante.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: mostra os números de dano flutuantes. Ouve o RemoteEvent
-- RE_DanoFlutuante (criado pelo EventInit) e, para cada dano causado,
-- cria um BillboardGui na posição do golpe com o valor: o número sobe
-- e some em cerca de 1 segundo. Dano normal é branco; dano crítico é
-- amarelo e maior, com o texto "CRIT".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local jogador = Players.LocalPlayer

-- Espera a pasta de remotes e o RE_DanoFlutuante aparecerem.
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	warn("[DanoFlutuante] A pasta ReplicatedStorage/Remotes nao foi encontrada.")
	return
end
local eventoDano = pastaRemotes:WaitForChild("RE_DanoFlutuante", 30)
if eventoDano == nil then
	warn("[DanoFlutuante] O RemoteEvent RE_DanoFlutuante nao foi encontrado.")
	return
end

-- Mostra um número flutuante numa posição do mundo.
local function MostrarNumero(posicao, valor, foiCritico)
	local ancora = Instance.new("Part")
	ancora.Name = "AncoraDanoFlutuante"
	ancora.Size = Vector3.new(0.2, 0.2, 0.2)
	ancora.Transparency = 1
	ancora.CanCollide = false
	ancora.Anchored = true
	ancora.CFrame = CFrame.new(posicao + Vector3.new(math.random(-1, 1), 1, 0))
	ancora.Parent = workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 120, 0, 50)
	gui.StudsOffset = Vector3.new(0, 0, 0)
	gui.AlwaysOnTop = true
	gui.Parent = ancora

	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundTransparency = 1
	texto.Font = Enum.Font.GothamBlack
	if foiCritico then
		texto.TextSize = 32
		texto.TextColor3 = Color3.fromRGB(255, 215, 0)
		texto.Text = tostring(valor) .. " CRIT!"
	else
		texto.TextSize = 22
		texto.TextColor3 = Color3.fromRGB(255, 255, 255)
		texto.Text = tostring(valor)
	end
	texto.TextStrokeTransparency = 0
	texto.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	texto.Parent = gui

	-- Sobe e some suavemente em 1 segundo.
	local subir = TweenService:Create(ancora, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = ancora.CFrame + Vector3.new(0, 3, 0),
	})
	subir:Play()
	local sumir = TweenService:Create(texto, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	sumir:Play()

	Debris:AddItem(ancora, 1.1)
end

-- Args do servidor: jogador que causou o dano, posição, valor, foiCritico.
eventoDano.OnClientEvent:Connect(function(jogadorQueCausou, posicao, valor, foiCritico)
	if typeof(posicao) ~= "Vector3" or type(valor) ~= "number" then
		return
	end
	MostrarNumero(posicao, valor, foiCritico == true)
end)
