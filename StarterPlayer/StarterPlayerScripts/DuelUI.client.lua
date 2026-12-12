-- DuelUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: a interface dos duelos de Aethelgard.
--
-- - Painel de duelos (botão "⚔️ Duelos"): seletor de modo (1v1, 2v2,
--   5v5 e 10v10), botão para entrar/sair da fila com o status
--   ("Procurando jogadores... 3/10"), desafio 1v1 por nome e o ranking
--   de duelos do modo selecionado.
-- - Popup de convite recebido: mostra quem desafiou, com Aceitar e
--   Recusar (RF_ResponderDuelo).
-- - Placar do duelo: contagem regressiva de 3 segundos e, durante a
--   luta, as barras de vida dos dois times (azul e vermelho). No fim,
--   mostra VITÓRIA, DERROTA ou EMPATE.
--
-- Remotes usados (criados pelo DuelInit/DuelService): RF_ConvidarDuelo,
-- RF_ResponderDuelo, RF_ObterRankingDuelos (arg: modo), RF_EntrarFilaDuelo,
-- RF_SairFilaDuelo, RE_ConviteDuelo, RE_DueloStatus e RE_FilaDueloStatus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local MODOS = { "1v1", "2v2", "5v5", "10v10" }
local JOGADORES_POR_MODO = { ["1v1"] = 2, ["2v2"] = 4, ["5v5"] = 10, ["10v10"] = 20 }
local COR_AZUL = Color3.fromRGB(60, 120, 255)
local COR_VERMELHO = Color3.fromRGB(255, 60, 60)

local modoSelecionado = "1v1"
local modoNaFila = nil
local dueloAtivo = false
local fimDueloEm = 0

-- ---------------------------------------------------------------------------
-- Remotes: espera a pasta e cada remote do duelo.
-- ---------------------------------------------------------------------------
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	warn("[DuelUI] A pasta ReplicatedStorage/Remotes nao foi encontrada.")
	return
end

local function ObterRemote(nome, tempoLimite)
	return pastaRemotes:WaitForChild(nome, tempoLimite or 15)
end

local rfConvidar = ObterRemote("RF_ConvidarDuelo")
local rfResponder = ObterRemote("RF_ResponderDuelo")
local rfRanking = ObterRemote("RF_ObterRankingDuelos")
local rfEntrarFila = ObterRemote("RF_EntrarFilaDuelo")
local rfSairFila = ObterRemote("RF_SairFilaDuelo")
local reConvite = ObterRemote("RE_ConviteDuelo")
local reStatus = ObterRemote("RE_DueloStatus")
local reFila = ObterRemote("RE_FilaDueloStatus")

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
-- Painel principal de duelos.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "DuelGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 55
gui.Parent = playerGui

local botaoDuelos = Instance.new("TextButton")
botaoDuelos.Name = "BotaoDuelos"
botaoDuelos.AnchorPoint = Vector2.new(1, 0)
botaoDuelos.Position = UDim2.new(1, -12, 0, 64)
botaoDuelos.Size = UDim2.new(0, 150, 0, 44)
botaoDuelos.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
botaoDuelos.Font = Enum.Font.GothamBlack
botaoDuelos.TextSize = 18
botaoDuelos.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoDuelos.Text = "⚔️ Duelos"
botaoDuelos.Parent = gui

local cantoBotaoDuelos = Instance.new("UICorner")
cantoBotaoDuelos.CornerRadius = UDim.new(0, 12)
cantoBotaoDuelos.Parent = botaoDuelos

local janela = Instance.new("Frame")
janela.Name = "JanelaDuelos"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 520, 0, 580)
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
titulo.TextColor3 = Color3.fromRGB(255, 120, 120)
titulo.Text = "DUELOS DE AETHELGARD"
titulo.Parent = janela

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.Size = UDim2.new(1, -32, 0, 36)
subtitulo.Position = UDim2.new(0, 16, 0, 50)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 14
subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
subtitulo.TextWrapped = true
subtitulo.Text = "Venha provar sua força na arena. O time vencedor leva ouro, XP e pontos de duelo!"
subtitulo.Parent = janela

-- Seletor de modo: 4 botões em linha.
local botoesModo = {}
local function CriarBotaoModo(modo, indice)
	local botao = Instance.new("TextButton")
	botao.Name = "BotaoModo_" .. modo
	botao.Size = UDim2.new(0, 110, 0, 40)
	botao.Position = UDim2.new(0, 16 + (indice - 1) * 122, 0, 96)
	botao.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
	botao.Font = Enum.Font.GothamBlack
	botao.TextSize = 18
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.Text = modo
	botao.Parent = janela
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 10)
	canto.Parent = botao
	botoesModo[modo] = botao
	return botao
end
for i, modo in ipairs(MODOS) do
	CriarBotaoModo(modo, i)
end

local function AtualizarBotoesModo()
	for modo, botao in pairs(botoesModo) do
		if modo == modoSelecionado then
			botao.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
		else
			botao.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
		end
	end
end
AtualizarBotoesModo()

-- Status da fila + botão entrar/sair.
local statusFila = Instance.new("TextLabel")
statusFila.Name = "StatusFila"
statusFila.Size = UDim2.new(1, -32, 0, 24)
statusFila.Position = UDim2.new(0, 16, 0, 146)
statusFila.BackgroundTransparency = 1
statusFila.Font = Enum.Font.GothamBold
statusFila.TextSize = 15
statusFila.TextColor3 = Color3.fromRGB(255, 214, 90)
statusFila.TextXAlignment = Enum.TextXAlignment.Left
statusFila.Text = "Escolha um modo e entre na fila!"
statusFila.Parent = janela

local botaoFila = Instance.new("TextButton")
botaoFila.Name = "BotaoFila"
botaoFila.Size = UDim2.new(1, -32, 0, 44)
botaoFila.Position = UDim2.new(0, 16, 0, 174)
botaoFila.BackgroundColor3 = Color3.fromRGB(60, 140, 220)
botaoFila.Font = Enum.Font.GothamBlack
botaoFila.TextSize = 17
botaoFila.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFila.Text = "Entrar na fila"
botaoFila.Parent = janela

local cantoBotaoFila = Instance.new("UICorner")
cantoBotaoFila.CornerRadius = UDim.new(0, 10)
cantoBotaoFila.Parent = botaoFila

-- Desafio 1v1 por nome.
local rotuloDesafio = Instance.new("TextLabel")
rotuloDesafio.Name = "RotuloDesafio"
rotuloDesafio.Size = UDim2.new(1, -32, 0, 24)
rotuloDesafio.Position = UDim2.new(0, 16, 0, 232)
rotuloDesafio.BackgroundTransparency = 1
rotuloDesafio.Font = Enum.Font.GothamBold
rotuloDesafio.TextSize = 15
rotuloDesafio.TextColor3 = Color3.fromRGB(255, 255, 255)
rotuloDesafio.TextXAlignment = Enum.TextXAlignment.Left
rotuloDesafio.Text = "Desafiar para 1v1 (por nome):"
rotuloDesafio.Parent = janela

local caixaNome = Instance.new("TextBox")
caixaNome.Name = "CaixaNome"
caixaNome.Size = UDim2.new(1, -180, 0, 40)
caixaNome.Position = UDim2.new(0, 16, 0, 258)
caixaNome.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
caixaNome.Font = Enum.Font.Gotham
caixaNome.TextSize = 16
caixaNome.TextColor3 = Color3.fromRGB(255, 255, 255)
caixaNome.PlaceholderText = "Nome do jogador..."
caixaNome.ClearTextOnFocus = false
caixaNome.Parent = janela

local cantoCaixaNome = Instance.new("UICorner")
cantoCaixaNome.CornerRadius = UDim.new(0, 10)
cantoCaixaNome.Parent = caixaNome

local botaoDesafiar = Instance.new("TextButton")
botaoDesafiar.Name = "BotaoDesafiar"
botaoDesafiar.AnchorPoint = Vector2.new(1, 0)
botaoDesafiar.Position = UDim2.new(1, -16, 0, 258)
botaoDesafiar.Size = UDim2.new(0, 130, 0, 40)
botaoDesafiar.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
botaoDesafiar.Font = Enum.Font.GothamBlack
botaoDesafiar.TextSize = 16
botaoDesafiar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoDesafiar.Text = "Desafiar"
botaoDesafiar.Parent = janela

local cantoBotaoDesafiar = Instance.new("UICorner")
cantoBotaoDesafiar.CornerRadius = UDim.new(0, 10)
cantoBotaoDesafiar.Parent = botaoDesafiar

-- Ranking do modo selecionado.
local rotuloRanking = Instance.new("TextLabel")
rotuloRanking.Name = "RotuloRanking"
rotuloRanking.Size = UDim2.new(1, -32, 0, 24)
rotuloRanking.Position = UDim2.new(0, 16, 0, 312)
rotuloRanking.BackgroundTransparency = 1
rotuloRanking.Font = Enum.Font.GothamBold
rotuloRanking.TextSize = 15
rotuloRanking.TextColor3 = Color3.fromRGB(255, 214, 90)
rotuloRanking.TextXAlignment = Enum.TextXAlignment.Left
rotuloRanking.Text = "Ranking 1v1"
rotuloRanking.Parent = janela

local listaRanking = Instance.new("ScrollingFrame")
listaRanking.Name = "ListaRanking"
listaRanking.Size = UDim2.new(1, -24, 0, 150)
listaRanking.Position = UDim2.new(0, 12, 0, 340)
listaRanking.BackgroundTransparency = 1
listaRanking.BorderSizePixel = 0
listaRanking.ScrollBarThickness = 6
listaRanking.AutomaticCanvasSize = Enum.AutomaticSize.Y
listaRanking.CanvasSize = UDim2.new(0, 0, 0, 0)
listaRanking.Parent = janela

local layoutRanking = Instance.new("UIListLayout")
layoutRanking.Padding = UDim.new(0, 4)
layoutRanking.SortOrder = Enum.SortOrder.LayoutOrder
layoutRanking.Parent = listaRanking

local statusRanking = Instance.new("TextLabel")
statusRanking.Name = "StatusRanking"
statusRanking.Size = UDim2.new(1, -32, 0, 24)
statusRanking.Position = UDim2.new(0, 16, 1, -84)
statusRanking.BackgroundTransparency = 1
statusRanking.Font = Enum.Font.Gotham
statusRanking.TextSize = 14
statusRanking.TextColor3 = Color3.fromRGB(200, 200, 200)
statusRanking.TextXAlignment = Enum.TextXAlignment.Left
statusRanking.Text = "Sua posição: —"
statusRanking.Parent = janela

local botaoAtualizarRanking = Instance.new("TextButton")
botaoAtualizarRanking.Name = "BotaoAtualizarRanking"
botaoAtualizarRanking.Position = UDim2.new(0, 16, 1, -56)
botaoAtualizarRanking.Size = UDim2.new(0, 200, 0, 44)
botaoAtualizarRanking.BackgroundColor3 = Color3.fromRGB(60, 140, 220)
botaoAtualizarRanking.Font = Enum.Font.GothamBlack
botaoAtualizarRanking.TextSize = 17
botaoAtualizarRanking.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAtualizarRanking.Text = "Atualizar ranking"
botaoAtualizarRanking.Parent = janela

local cantoAtualizarRanking = Instance.new("UICorner")
cantoAtualizarRanking.CornerRadius = UDim.new(0, 10)
cantoAtualizarRanking.Parent = botaoAtualizarRanking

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
-- Ranking do modo selecionado.
-- ---------------------------------------------------------------------------
local function LimparRanking()
	for _, filho in ipairs(listaRanking:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
end

local function CriarLinhaRanking(entrada, souEu)
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, -6, 0, 30)
	if souEu then
		linha.BackgroundColor3 = Color3.fromRGB(90, 70, 10)
	else
		linha.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
	end
	linha.BorderSizePixel = 0
	linha.Parent = listaRanking

	local cantoLinha = Instance.new("UICorner")
	cantoLinha.CornerRadius = UDim.new(0, 8)
	cantoLinha.Parent = linha

	local rotulo = Instance.new("TextLabel")
	rotulo.Size = UDim2.new(1, -16, 1, 0)
	rotulo.Position = UDim2.new(0, 8, 0, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.GothamBold
	rotulo.TextSize = 14
	rotulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotulo.TextXAlignment = Enum.TextXAlignment.Left
	rotulo.Text = entrada.Posicao .. ".  " .. entrada.Nome .. "  •  " .. tostring(entrada.Pontos) .. " pts  •  " .. tostring(entrada.Vitorias) .. " vitórias"
	rotulo.Parent = linha
end

local function AtualizarRanking()
	if rfRanking == nil then
		statusRanking.Text = "Ranking indisponível."
		return
	end
	local resultado = ChamarRemote(rfRanking, modoSelecionado)
	if type(resultado) ~= "table" then
		statusRanking.Text = "Não foi possível carregar o ranking."
		return
	end
	rotuloRanking.Text = "Ranking " .. (resultado.Modo or modoSelecionado)
	LimparRanking()
	local topo = resultado.Top or {}
	if #topo == 0 then
		statusRanking.Text = "Nenhum duelo neste modo ainda. Seja o primeiro!"
	else
		for _, entrada in ipairs(topo) do
			CriarLinhaRanking(entrada, entrada.Nome == jogador.Name)
		end
		if resultado.MinhaPosicao ~= nil then
			statusRanking.Text = "Sua posição: #" .. tostring(resultado.MinhaPosicao) .. "  •  " .. tostring(resultado.MeusPontos or 0) .. " pts"
		else
			statusRanking.Text = "Você ainda não está no ranking " .. (resultado.Modo or modoSelecionado) .. "  •  " .. tostring(resultado.MeusPontos or 0) .. " pts"
		end
	end
end

-- ---------------------------------------------------------------------------
-- Fila: entrar, sair e status.
-- ---------------------------------------------------------------------------
local function AtualizarBotaoFila()
	if modoNaFila ~= nil then
		botaoFila.Text = "Sair da fila (" .. modoNaFila .. ")"
		botaoFila.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
	else
		botaoFila.Text = "Entrar na fila (" .. modoSelecionado .. ")"
		botaoFila.BackgroundColor3 = Color3.fromRGB(60, 140, 220)
	end
end
AtualizarBotaoFila()

botaoFila.MouseButton1Click:Connect(function()
	if modoNaFila ~= nil then
		local resultado = ChamarRemote(rfSairFila)
		if type(resultado) == "table" and resultado.Sucesso then
			modoNaFila = nil
			statusFila.Text = "Você saiu da fila."
			AtualizarBotaoFila()
		elseif type(resultado) == "table" then
			Avisar(resultado.Mensagem or "Não foi possível sair da fila.")
		end
	else
		local resultado = ChamarRemote(rfEntrarFila, modoSelecionado)
		if type(resultado) == "table" and resultado.Sucesso then
			modoNaFila = modoSelecionado
			statusFila.Text = "Procurando jogadores... 1/" .. tostring(JOGADORES_POR_MODO[modoSelecionado])
			AtualizarBotaoFila()
		elseif type(resultado) == "table" then
			Avisar(resultado.Mensagem or "Não foi possível entrar na fila.")
		end
	end
end)

-- Seletor de modo: troca o modo selecionado e atualiza o ranking.
for _, modo in ipairs(MODOS) do
	local botao = botoesModo[modo]
	botao.MouseButton1Click:Connect(function()
		modoSelecionado = modo
		AtualizarBotoesModo()
		AtualizarBotaoFila()
		AtualizarRanking()
	end)
end

botaoDesafiar.MouseButton1Click:Connect(function()
	local nome = caixaNome.Text or ""
	nome = string.gsub(nome, "^%s+", "")
	nome = string.gsub(nome, "%s+$", "")
	if nome == "" then
		Avisar("Digite o nome do jogador que você quer desafiar.")
		return
	end
	local resultado = ChamarRemote(rfConvidar, nome)
	if type(resultado) == "table" then
		Avisar(resultado.Mensagem or "")
	end
end)

botaoAtualizarRanking.MouseButton1Click:Connect(function()
	AtualizarRanking()
end)

botaoDuelos.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		AtualizarRanking()
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

-- Status da fila vindo do servidor.
if reFila ~= nil then
	reFila.OnClientEvent:Connect(function(dados)
		if type(dados) ~= "table" then
			return
		end
		if dados.Tipo ~= "Fila" then
			return
		end
		if dados.Modo ~= modoNaFila then
			return
		end
		statusFila.Text = "Procurando jogadores... " .. tostring(dados.NaFila or 0) .. "/" .. tostring(dados.Necessarios or 0)
	end)
end

-- ---------------------------------------------------------------------------
-- Popup de convite recebido.
-- ---------------------------------------------------------------------------
local popupConvite = Instance.new("Frame")
popupConvite.Name = "PopupConvite"
popupConvite.AnchorPoint = Vector2.new(0.5, 0.5)
popupConvite.Position = UDim2.new(0.5, 0, 0.35, 0)
popupConvite.Size = UDim2.new(0, 420, 0, 180)
popupConvite.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
popupConvite.BorderSizePixel = 0
popupConvite.Visible = false
popupConvite.Parent = gui

local cantoPopup = Instance.new("UICorner")
cantoPopup.CornerRadius = UDim.new(0, 16)
cantoPopup.Parent = popupConvite

local textoConvite = Instance.new("TextLabel")
textoConvite.Name = "TextoConvite"
textoConvite.Size = UDim2.new(1, -24, 0, 70)
textoConvite.Position = UDim2.new(0, 12, 0, 14)
textoConvite.BackgroundTransparency = 1
textoConvite.Font = Enum.Font.GothamBlack
textoConvite.TextSize = 20
textoConvite.TextColor3 = Color3.fromRGB(255, 255, 255)
textoConvite.TextWrapped = true
textoConvite.Text = ""
textoConvite.Parent = popupConvite

local botaoAceitar = Instance.new("TextButton")
botaoAceitar.Name = "BotaoAceitar"
botaoAceitar.Position = UDim2.new(0, 16, 1, -60)
botaoAceitar.Size = UDim2.new(0, 180, 0, 44)
botaoAceitar.BackgroundColor3 = Color3.fromRGB(60, 180, 80)
botaoAceitar.Font = Enum.Font.GothamBlack
botaoAceitar.TextSize = 17
botaoAceitar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAceitar.Text = "Aceitar"
botaoAceitar.Parent = popupConvite

local cantoAceitar = Instance.new("UICorner")
cantoAceitar.CornerRadius = UDim.new(0, 10)
cantoAceitar.Parent = botaoAceitar

local botaoRecusar = Instance.new("TextButton")
botaoRecusar.Name = "BotaoRecusar"
botaoRecusar.AnchorPoint = Vector2.new(1, 0)
botaoRecusar.Position = UDim2.new(1, -16, 1, -60)
botaoRecusar.Size = UDim2.new(0, 180, 0, 44)
botaoRecusar.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
botaoRecusar.Font = Enum.Font.GothamBlack
botaoRecusar.TextSize = 17
botaoRecusar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoRecusar.Text = "Recusar"
botaoRecusar.Parent = popupConvite

local cantoRecusar = Instance.new("UICorner")
cantoRecusar.CornerRadius = UDim.new(0, 10)
cantoRecusar.Parent = botaoRecusar

local convidadorAtual = nil

local function ResponderConvite(aceitou)
	if convidadorAtual == nil then
		return
	end
	local nome = convidadorAtual
	convidadorAtual = nil
	popupConvite.Visible = false
	local resultado = ChamarRemote(rfResponder, nome, aceitou)
	if type(resultado) == "table" then
		Avisar(resultado.Mensagem or "")
	end
end

botaoAceitar.MouseButton1Click:Connect(function()
	ResponderConvite(true)
end)

botaoRecusar.MouseButton1Click:Connect(function()
	ResponderConvite(false)
end)

if reConvite ~= nil then
	reConvite.OnClientEvent:Connect(function(nomeConvidador)
		convidadorAtual = nomeConvidador
		textoConvite.Text = "⚔️ " .. tostring(nomeConvidador) .. " te desafiou para um duelo 1v1!"
		popupConvite.Visible = true
	end)
end

-- ---------------------------------------------------------------------------
-- Placar do duelo (contagem + barras de vida por time).
-- ---------------------------------------------------------------------------
local placar = Instance.new("Frame")
placar.Name = "PlacarDuelo"
placar.AnchorPoint = Vector2.new(0.5, 0)
placar.Position = UDim2.new(0.5, 0, 0, 120)
placar.Size = UDim2.new(0, 560, 0, 150)
placar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
placar.BackgroundTransparency = 0.1
placar.BorderSizePixel = 0
placar.Visible = false
placar.Parent = gui

local cantoPlacar = Instance.new("UICorner")
cantoPlacar.CornerRadius = UDim.new(0, 14)
cantoPlacar.Parent = placar

local textoContagem = Instance.new("TextLabel")
textoContagem.Name = "TextoContagem"
textoContagem.Size = UDim2.new(1, 0, 0, 40)
textoContagem.Position = UDim2.new(0, 0, 0, 6)
textoContagem.BackgroundTransparency = 1
textoContagem.Font = Enum.Font.GothamBlack
textoContagem.TextSize = 26
textoContagem.TextColor3 = Color3.fromRGB(255, 214, 90)
textoContagem.Text = ""
textoContagem.Parent = placar

local timeAzulQuadro = Instance.new("Frame")
timeAzulQuadro.Name = "TimeAzul"
timeAzulQuadro.Size = UDim2.new(0.5, -8, 1, -52)
timeAzulQuadro.Position = UDim2.new(0, 4, 0, 48)
timeAzulQuadro.BackgroundTransparency = 1
timeAzulQuadro.Parent = placar

local tituloAzul = Instance.new("TextLabel")
tituloAzul.Name = "TituloAzul"
tituloAzul.Size = UDim2.new(1, 0, 0, 22)
tituloAzul.BackgroundTransparency = 1
tituloAzul.Font = Enum.Font.GothamBlack
tituloAzul.TextSize = 16
tituloAzul.TextColor3 = COR_AZUL
tituloAzul.Text = "TIME AZUL"
tituloAzul.Parent = timeAzulQuadro

local listaAzul = Instance.new("Frame")
listaAzul.Name = "ListaAzul"
listaAzul.Size = UDim2.new(1, 0, 1, -24)
listaAzul.Position = UDim2.new(0, 0, 0, 24)
listaAzul.BackgroundTransparency = 1
listaAzul.Parent = timeAzulQuadro

local layoutAzul = Instance.new("UIListLayout")
layoutAzul.Padding = UDim.new(0, 3)
layoutAzul.SortOrder = Enum.SortOrder.LayoutOrder
layoutAzul.Parent = listaAzul

local timeVermelhoQuadro = Instance.new("Frame")
timeVermelhoQuadro.Name = "TimeVermelho"
timeVermelhoQuadro.Size = UDim2.new(0.5, -8, 1, -52)
timeVermelhoQuadro.Position = UDim2.new(0.5, 4, 0, 48)
timeVermelhoQuadro.BackgroundTransparency = 1
timeVermelhoQuadro.Parent = placar

local tituloVermelho = Instance.new("TextLabel")
tituloVermelho.Name = "TituloVermelho"
tituloVermelho.Size = UDim2.new(1, 0, 0, 22)
tituloVermelho.BackgroundTransparency = 1
tituloVermelho.Font = Enum.Font.GothamBlack
tituloVermelho.TextSize = 16
tituloVermelho.TextColor3 = COR_VERMELHO
tituloVermelho.Text = "TIME VERMELHO"
tituloVermelho.Parent = timeVermelhoQuadro

local listaVermelho = Instance.new("Frame")
listaVermelho.Name = "ListaVermelho"
listaVermelho.Size = UDim2.new(1, 0, 1, -24)
listaVermelho.Position = UDim2.new(0, 0, 0, 24)
listaVermelho.BackgroundTransparency = 1
listaVermelho.Parent = timeVermelhoQuadro

local layoutVermelho = Instance.new("UIListLayout")
layoutVermelho.Padding = UDim.new(0, 3)
layoutVermelho.SortOrder = Enum.SortOrder.LayoutOrder
layoutVermelho.Parent = listaVermelho

-- Linhas do placar: nome + barra de vida. Chave: nome do jogador.
local linhasPlacar = {}

local function LimparPlacar()
	for _, filho in ipairs(listaAzul:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
	for _, filho in ipairs(listaVermelho:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
	linhasPlacar = {}
end

-- Cria a linha de um jogador no placar do time dele.
local function CriarLinhaPlacar(nome, time)
	local lista = time == "Azul" and listaAzul or listaVermelho
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, -4, 0, 20)
	linha.BackgroundTransparency = 1
	linha.Parent = lista

	local nomeRotulo = Instance.new("TextLabel")
	nomeRotulo.Size = UDim2.new(0, 110, 1, 0)
	nomeRotulo.BackgroundTransparency = 1
	nomeRotulo.Font = Enum.Font.GothamBold
	nomeRotulo.TextSize = 13
	nomeRotulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	nomeRotulo.TextXAlignment = Enum.TextXAlignment.Left
	nomeRotulo.TextTruncate = Enum.TextTruncate.AtEnd
	nomeRotulo.Text = nome
	nomeRotulo.Parent = linha

	local fundoBarra = Instance.new("Frame")
	fundoBarra.Size = UDim2.new(1, -118, 0, 12)
	fundoBarra.Position = UDim2.new(0, 114, 0, 4)
	fundoBarra.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
	fundoBarra.BorderSizePixel = 0
	fundoBarra.Parent = linha

	local preenchimento = Instance.new("Frame")
	preenchimento.Name = "Preenchimento"
	preenchimento.Size = UDim2.new(1, 0, 1, 0)
	preenchimento.BackgroundColor3 = time == "Azul" and COR_AZUL or COR_VERMELHO
	preenchimento.BorderSizePixel = 0
	preenchimento.Parent = fundoBarra

	linhasPlacar[nome] = preenchimento
end

-- Atualiza as barras de vida do placar (lê o Humanoid de cada jogador).
local function AtualizarPlacar()
	for nome, preenchimento in pairs(linhasPlacar) do
		local alvo = Players:FindFirstChild(nome)
		local fracao = 0
		if alvo ~= nil then
			local character = alvo.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid ~= nil and humanoid.MaxHealth > 0 then
				fracao = math.max(0, math.min(1, humanoid.Health / humanoid.MaxHealth))
			end
		end
		if preenchimento.Parent ~= nil then
			preenchimento.Size = UDim2.new(fracao, 0, 1, 0)
		end
	end
end

-- Monta o placar com os dois times do duelo.
local function MontarPlacar(dados)
	LimparPlacar()
	for _, nome in ipairs(dados.TimeAzul or {}) do
		CriarLinhaPlacar(nome, "Azul")
	end
	for _, nome in ipairs(dados.TimeVermelho or {}) do
		CriarLinhaPlacar(nome, "Vermelho")
	end
	-- Ajusta a altura do placar para caber todos os jogadores.
	local maiorTime = math.max(#(dados.TimeAzul or {}), #(dados.TimeVermelho or {}))
	placar.Size = UDim2.new(0, 560, 0, 56 + maiorTime * 23)
	placar.Visible = true
end

if reStatus ~= nil then
	reStatus.OnClientEvent:Connect(function(dados)
		if type(dados) ~= "table" then
			return
		end
		if dados.Tipo == "Contagem" then
			dueloAtivo = true
			fimDueloEm = math.huge
			modoNaFila = nil
			AtualizarBotaoFila()
			statusFila.Text = "Duelo encontrado!"
			MontarPlacar(dados)
			textoContagem.Text = "O duelo (" .. tostring(dados.Modo or "1v1") .. ") começa em " .. tostring(dados.Segundos or 3) .. "..."
		elseif dados.Tipo == "Inicio" then
			dueloAtivo = true
			fimDueloEm = math.huge
			MontarPlacar(dados)
			textoContagem.Text = "LUTEM! (" .. tostring(dados.Modo or "1v1") .. ")"
		elseif dados.Tipo == "Fim" then
			dueloAtivo = false
			MontarPlacar(dados)
			local vencedor = dados.Vencedor
			if vencedor == nil then
				textoContagem.Text = "EMPATE!"
			elseif vencedor == "Time Azul" or vencedor == "Time Vermelho" then
				-- Vitória por time: verifica se o jogador está no time vencedor.
				local meuTime = nil
				for _, nome in ipairs(dados.TimeAzul or {}) do
					if nome == jogador.Name then
						meuTime = "Azul"
					end
				end
				for _, nome in ipairs(dados.TimeVermelho or {}) do
					if nome == jogador.Name then
						meuTime = "Vermelho"
					end
				end
				if ("Time " .. (meuTime or "")) == vencedor then
					textoContagem.Text = "🏆 VITÓRIA! O " .. vencedor .. " venceu!"
				else
					textoContagem.Text = "💀 DERROTA! O " .. vencedor .. " venceu."
				end
			else
				if vencedor == jogador.Name then
					textoContagem.Text = "🏆 VITÓRIA! Você venceu o duelo!"
				else
					textoContagem.Text = "💀 DERROTA! " .. tostring(vencedor) .. " venceu o duelo."
				end
			end
			-- Esconde o placar depois de 5 segundos.
			fimDueloEm = tick() + 5
			task.spawn(function()
				task.wait(5)
				if tick() >= fimDueloEm then
					placar.Visible = false
				end
			end)
		end
	end)
end

-- Atualiza as barras de vida do placar enquanto o duelo está ativo.
task.spawn(function()
	while true do
		task.wait(0.5)
		if dueloAtivo and placar.Visible then
			AtualizarPlacar()
		end
	end
end)
