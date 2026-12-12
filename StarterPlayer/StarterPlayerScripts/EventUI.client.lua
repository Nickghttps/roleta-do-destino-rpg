-- EventUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: a faixa de eventos no topo da tela. Mostra o evento ativo
-- no momento (XP em Dobro, Torneio Aberto ou Torneio em Andamento) e o
-- tempo restante, com contagem regressiva. Quando a fila do torneio
-- está aberta, aparece um botão para entrar no torneio
-- (RF_EntrarTorneio). O servidor envia o estado pelo RE_EventoStatus
-- (criado pelo EventService) a cada 10 segundos e nas mudanças.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	warn("[EventUI] A pasta ReplicatedStorage/Remotes nao foi encontrada.")
	return
end

local reEventoStatus = pastaRemotes:WaitForChild("RE_EventoStatus", 15)
local rfEntrarTorneio = pastaRemotes:WaitForChild("RF_EntrarTorneio", 15)

-- Aviso na tela: usa a notificação do ClientMain quando ela existe.
local function Avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		pcall(_G.MostrarNotificacao, texto)
	end
end

-- Estado atual, vindo do servidor.
local eventoAtivo = nil
local tempoRestante = 0
local torneioAberto = false
local ultimaAtualizacao = 0

-- ---------------------------------------------------------------------------
-- Interface: faixa no topo + botão do torneio.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "EventGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 60
gui.Parent = playerGui

local faixa = Instance.new("Frame")
faixa.Name = "FaixaEvento"
faixa.AnchorPoint = Vector2.new(0.5, 0)
faixa.Position = UDim2.new(0.5, 0, 0, 8)
faixa.Size = UDim2.new(0, 460, 0, 40)
faixa.BackgroundColor3 = Color3.fromRGB(90, 50, 140)
faixa.BackgroundTransparency = 0.15
faixa.BorderSizePixel = 0
faixa.Visible = false
faixa.Parent = gui

local cantoFaixa = Instance.new("UICorner")
cantoFaixa.CornerRadius = UDim.new(0, 10)
cantoFaixa.Parent = faixa

local textoEvento = Instance.new("TextLabel")
textoEvento.Name = "TextoEvento"
textoEvento.Size = UDim2.new(1, -20, 1, 0)
textoEvento.Position = UDim2.new(0, 10, 0, 0)
textoEvento.BackgroundTransparency = 1
textoEvento.Font = Enum.Font.GothamBlack
textoEvento.TextSize = 16
textoEvento.TextColor3 = Color3.fromRGB(255, 255, 255)
textoEvento.Text = ""
textoEvento.Parent = faixa

local botaoTorneio = Instance.new("TextButton")
botaoTorneio.Name = "BotaoTorneio"
botaoTorneio.AnchorPoint = Vector2.new(0.5, 0)
botaoTorneio.Position = UDim2.new(0.5, 0, 0, 54)
botaoTorneio.Size = UDim2.new(0, 240, 0, 40)
botaoTorneio.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
botaoTorneio.Font = Enum.Font.GothamBlack
botaoTorneio.TextSize = 16
botaoTorneio.TextColor3 = Color3.fromRGB(40, 20, 0)
botaoTorneio.Text = "🏆 Entrar no Torneio"
botaoTorneio.Visible = false
botaoTorneio.Parent = gui

local cantoBotaoTorneio = Instance.new("UICorner")
cantoBotaoTorneio.CornerRadius = UDim.new(0, 10)
cantoBotaoTorneio.Parent = botaoTorneio

-- Formata segundos como "MM:SS".
local function FormatarTempo(segundos)
	segundos = math.max(0, math.floor(segundos))
	local minutos = math.floor(segundos / 60)
	local resto = segundos - minutos * 60
	if resto < 10 then
		return minutos .. ":0" .. resto
	end
	return minutos .. ":" .. resto
end

-- Redesenha a faixa com o estado atual.
local function AtualizarFaixa()
	if eventoAtivo == nil then
		faixa.Visible = false
	else
		faixa.Visible = true
		local texto = "✨ " .. eventoAtivo
		if tempoRestante > 0 then
			texto = texto .. "  •  " .. FormatarTempo(tempoRestante)
		end
		textoEvento.Text = texto
	end
	botaoTorneio.Visible = torneioAberto
end

-- Contagem regressiva local: diminui o tempo restante a cada segundo,
-- entre os envios do servidor.
task.spawn(function()
	while true do
		task.wait(1)
		if eventoAtivo ~= nil and tempoRestante > 0 then
			tempoRestante = tempoRestante - 1
			if tempoRestante <= 0 then
				tempoRestante = 0
			end
			AtualizarFaixa()
		end
	end
end)

if reEventoStatus ~= nil then
	reEventoStatus.OnClientEvent:Connect(function(dados)
		if type(dados) ~= "table" then
			return
		end
		if dados.Tipo ~= "Status" then
			return
		end
		eventoAtivo = dados.EventoAtivo
		tempoRestante = dados.TempoRestante or 0
		torneioAberto = dados.TorneioAberto == true
		ultimaAtualizacao = tick()
		AtualizarFaixa()
	end)
end

botaoTorneio.MouseButton1Click:Connect(function()
	if rfEntrarTorneio == nil then
		return
	end
	local ok, resultado = pcall(function()
		return rfEntrarTorneio:InvokeServer()
	end)
	if ok and type(resultado) == "table" then
		Avisar(resultado.Mensagem or "")
		if resultado.Sucesso then
			botaoTorneio.Visible = false
		end
	end
end)
