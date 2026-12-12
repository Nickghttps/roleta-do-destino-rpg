-- RecompensaDiariaUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: o botão "🎁 Recompensa Diária" e a janela com os 7 dias do
-- ciclo. Cada dia mostra a recompensa e se já foi resgatado; o dia
-- atual fica destacado e o botão Resgatar chama a
-- RF_ResgatarRecompensaDiaria. O estado vem da
-- RF_ObterRecompensaDiaria (criadas pelo DailyRewardService).
--
-- Ciclo de 7 dias:
--   Dia 1: 100 ouro | Dia 2: 200 ouro + 50 XP | Dia 3: 1 Poção de Vida
--   Dia 4: 400 ouro + 100 XP | Dia 5: 1 item raro | Dia 6: 800 ouro
--   Dia 7: 1 item épico + 1000 ouro

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local DESCRICOES_DIAS = {
	"100 ouro",
	"200 ouro + 50 XP",
	"1 Poção de Vida",
	"400 ouro + 100 XP",
	"1 item raro",
	"800 ouro",
	"1 item épico + 1000 ouro",
}

local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	warn("[RecompensaDiariaUI] A pasta ReplicatedStorage/Remotes nao foi encontrada.")
	return
end

local rfObter = pastaRemotes:WaitForChild("RF_ObterRecompensaDiaria", 15)
local rfResgatar = pastaRemotes:WaitForChild("RF_ResgatarRecompensaDiaria", 15)

-- Aviso na tela: usa a notificação do ClientMain quando ela existe.
local function Avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		pcall(_G.MostrarNotificacao, texto)
	end
end

-- Chama uma RemoteFunction com pcall. Devolve o resultado ou nil.
local function ChamarRemote(funcao, ...)
	if funcao == nil then
		return nil
	end
	local ok, resultado = pcall(funcao.InvokeServer, funcao, ...)
	if ok then
		return resultado
	end
	return nil
end

-- ---------------------------------------------------------------------------
-- Interface: botão no canto e janela dos 7 dias.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "RecompensaDiariaGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

local botaoPresente = Instance.new("TextButton")
botaoPresente.Name = "BotaoPresente"
botaoPresente.AnchorPoint = Vector2.new(1, 0)
botaoPresente.Position = UDim2.new(1, -12, 0, 116)
botaoPresente.Size = UDim2.new(0, 210, 0, 44)
botaoPresente.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
botaoPresente.Font = Enum.Font.GothamBlack
botaoPresente.TextSize = 16
botaoPresente.TextColor3 = Color3.fromRGB(40, 20, 0)
botaoPresente.Text = "🎁 Recompensa Diária"
botaoPresente.Parent = gui

local cantoBotaoPresente = Instance.new("UICorner")
cantoBotaoPresente.CornerRadius = UDim.new(0, 12)
cantoBotaoPresente.Parent = botaoPresente

local janela = Instance.new("Frame")
janela.Name = "JanelaRecompensa"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 440, 0, 480)
janela.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
janela.BorderSizePixel = 0
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 16)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, 0, 0, 36)
titulo.Position = UDim2.new(0, 0, 0, 14)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
titulo.Text = "🎁 RECOMPENSA DIÁRIA"
titulo.Parent = janela

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.Size = UDim2.new(1, -32, 0, 40)
subtitulo.Position = UDim2.new(0, 16, 0, 50)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 14
subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
subtitulo.TextWrapped = true
subtitulo.Text = "Entre todo dia e resgate! A sequência cresce a cada dia seguido — se errar um dia, volta para o dia 1."
subtitulo.Parent = janela

local listaDias = Instance.new("Frame")
listaDias.Name = "ListaDias"
listaDias.Size = UDim2.new(1, -24, 0, 250)
listaDias.Position = UDim2.new(0, 12, 0, 96)
listaDias.BackgroundTransparency = 1
listaDias.Parent = janela

local layoutDias = Instance.new("UIListLayout")
layoutDias.Padding = UDim.new(0, 6)
layoutDias.SortOrder = Enum.SortOrder.LayoutOrder
layoutDias.Parent = listaDias

-- Linhas dos 7 dias, criadas uma vez e atualizadas a cada abertura.
local linhasDias = {}
for dia = 1, 7 do
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, 0, 0, 30)
	linha.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
	linha.BorderSizePixel = 0
	linha.Parent = listaDias

	local cantoLinha = Instance.new("UICorner")
	cantoLinha.CornerRadius = UDim.new(0, 8)
	cantoLinha.Parent = linha

	local rotulo = Instance.new("TextLabel")
	rotulo.Name = "Texto"
	rotulo.Size = UDim2.new(1, -16, 1, 0)
	rotulo.Position = UDim2.new(0, 8, 0, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.GothamBold
	rotulo.TextSize = 15
	rotulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotulo.TextXAlignment = Enum.TextXAlignment.Left
	rotulo.Text = "Dia " .. dia .. " — " .. DESCRICOES_DIAS[dia]
	rotulo.Parent = linha

	linhasDias[dia] = { Linha = linha, Rotulo = rotulo }
end

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -32, 0, 24)
status.Position = UDim2.new(0, 16, 0, 356)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 14
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = ""
status.Parent = janela

local botaoResgatar = Instance.new("TextButton")
botaoResgatar.Name = "BotaoResgatar"
botaoResgatar.Position = UDim2.new(0, 16, 1, -56)
botaoResgatar.Size = UDim2.new(0, 200, 0, 44)
botaoResgatar.BackgroundColor3 = Color3.fromRGB(60, 180, 80)
botaoResgatar.Font = Enum.Font.GothamBlack
botaoResgatar.TextSize = 17
botaoResgatar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoResgatar.Text = "Resgatar"
botaoResgatar.Parent = janela

local cantoResgatar = Instance.new("UICorner")
cantoResgatar.CornerRadius = UDim.new(0, 10)
cantoResgatar.Parent = botaoResgatar

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -16, 1, -56)
botaoFechar.Size = UDim2.new(0, 200, 0, 44)
botaoFechar.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
botaoFechar.Font = Enum.Font.GothamBlack
botaoFechar.TextSize = 17
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "Fechar"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 10)
cantoFechar.Parent = botaoFechar

-- ---------------------------------------------------------------------------
-- Lógica: estado do dia e resgate.
-- ---------------------------------------------------------------------------
local estadoAtual = nil

local function AtualizarJanela()
	local estado = ChamarRemote(rfObter)
	if type(estado) ~= "table" then
		status.Text = "Não foi possível carregar a recompensa diária."
		botaoResgatar.Visible = false
		return
	end
	estadoAtual = estado

	local diaAtual = estado.Dia or 1
	local sequencia = estado.Sequencia or 0
	for dia = 1, 7 do
		local entrada = linhasDias[dia]
		if dia < diaAtual or (dia == diaAtual and not estado.PodeResgatar) then
			-- Dia já resgatado neste ciclo.
			entrada.Linha.BackgroundColor3 = Color3.fromRGB(50, 90, 50)
			entrada.Rotulo.Text = "Dia " .. dia .. " — " .. DESCRICOES_DIAS[dia] .. "  ✓"
		elseif dia == diaAtual then
			-- Dia de hoje, pronto para resgatar.
			entrada.Linha.BackgroundColor3 = Color3.fromRGB(90, 70, 10)
			entrada.Rotulo.Text = "Dia " .. dia .. " — " .. DESCRICOES_DIAS[dia] .. "  ← HOJE"
		else
			entrada.Linha.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
			entrada.Rotulo.Text = "Dia " .. dia .. " — " .. DESCRICOES_DIAS[dia]
		end
	end

	if estado.PodeResgatar then
		status.Text = "Hoje é o dia " .. diaAtual .. ": " .. (estado.DescricaoHoje or "") .. " (sequência: " .. sequencia .. " dias)"
		botaoResgatar.Visible = true
		botaoResgatar.Text = "Resgatar dia " .. diaAtual
	else
		status.Text = "Você já resgatou hoje. Volte amanhã para o dia " .. diaAtual .. "!"
		botaoResgatar.Visible = false
	end
end

botaoPresente.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		AtualizarJanela()
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

botaoResgatar.MouseButton1Click:Connect(function()
	local resultado = ChamarRemote(rfResgatar)
	if type(resultado) == "table" then
		Avisar(resultado.Mensagem or "")
		AtualizarJanela()
	end
end)
