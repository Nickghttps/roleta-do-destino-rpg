-- QuestUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela de quests do jogo. Lista as quests disponiveis (com
-- botao Aceitar, RF_AceitarQuest), as quests ativas (com progresso e botao
-- Concluir quando completa, RF_ConcluirQuest) e as concluidas. Tambem mostra
-- um rastreador pequeno no canto da tela com a quest principal ativa.
-- Abre pelo ClientMain quando o prompt de um NPC de quest e acionado, pela
-- funcao global _G.AbrirQuests().

local Players = game:GetService("Players")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Catalogo de quests (exibicao no cliente). O servidor e a autoridade sobre
-- aceite, progresso e conclusao; os Ids abaixo sao os que o servidor usa.
-- "Meta" e a quantidade total para concluir; "Progresso" vem dos dados.
-- ---------------------------------------------------------------------------
local QUESTS = {
	{Id = "Q1_PrimeirosPassos", Nome = "Primeiros Passos", Descricao = "Fale com 3 NPCs da vila e aprenda como o mundo funciona.", Meta = 3, RecompensaOuro = 50, RecompensaXP = 50, Tipo = "Falar"},
	{Id = "Q2_CacaSlimes", Nome = "Caça aos Slimes", Descricao = "Derrote 5 slimes nos arredores da vila.", Meta = 5, RecompensaOuro = 80, RecompensaXP = 80, Tipo = "Matar"},
	{Id = "Q3_ColetaErvas", Nome = "Coleta de Ervas", Descricao = "Colete 8 ervas medicinais no campo.", Meta = 8, RecompensaOuro = 60, RecompensaXP = 70, Tipo = "Coletar"},
	{Id = "Q4_MasmorraIniciante", Nome = "A Masmorra Iniciante", Descricao = "Complete a Masmorra Iniciante uma vez.", Meta = 1, RecompensaOuro = 150, RecompensaXP = 150, Tipo = "Dungeon"},
	{Id = "Q5_CacaLobos", Nome = "Caça aos Lobos", Descricao = "Derrote 10 lobos da floresta.", Meta = 10, RecompensaOuro = 200, RecompensaXP = 200, Tipo = "Matar"},
	{Id = "Q6_TesouroPerdido", Nome = "O Tesouro Perdido", Descricao = "Encontre o baú do tesouro escondido na caverna.", Meta = 1, RecompensaOuro = 300, RecompensaXP = 250, Tipo = "Coletar"},
	{Id = "Q7_GuardiaoFloresta", Nome = "O Guardião da Floresta", Descricao = "Derrote o Guardião da Floresta, o chefe da dungeon da floresta.", Meta = 1, RecompensaOuro = 500, RecompensaXP = 400, Tipo = "Dungeon"},
}

local function buscarQuest(questId)
	for _, quest in ipairs(QUESTS) do
		if quest.Id == questId then
			return quest
		end
	end
	return nil
end

-- Devolve o progresso de uma quest nos dados do jogador (0 se nao ativa).
local function progressoDaQuest(dados, questId)
	if dados == nil or type(dados.QuestsAtivas) ~= "table" then
		return 0, false
	end
	for _, ativa in ipairs(dados.QuestsAtivas) do
		if ativa.Id == questId then
			return ativa.Progresso or 0, true
		end
	end
	return 0, false
end

local function questConcluida(dados, questId)
	if dados == nil or type(dados.QuestsConcluidas) ~= "table" then
		return false
	end
	for _, id in ipairs(dados.QuestsConcluidas) do
		if id == questId then
			return true
		end
	end
	return false
end

local function chamarRemote(nome, ...)
	local remote = nil
	if _G.Remotes ~= nil then
		remote = _G.Remotes[nome]
	end
	if remote == nil then
		return false, nil
	end
	local ok, resultado = pcall(function(...)
		return remote:InvokeServer(...)
	end, ...)
	if not ok then
		return false, nil
	end
	return true, resultado
end

local function avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		_G.MostrarNotificacao(texto)
	end
end

-- ---------------------------------------------------------------------------
-- Rastreador pequeno no canto da tela (quest principal ativa).
-- ---------------------------------------------------------------------------
local guiRastreador = Instance.new("ScreenGui")
guiRastreador.Name = "QuestTrackerGui"
guiRastreador.ResetOnSpawn = false
guiRastreador.IgnoreGuiInset = true
guiRastreador.DisplayOrder = 15
guiRastreador.Parent = playerGui

local rastreador = Instance.new("Frame")
rastreador.Name = "Rastreador"
rastreador.AnchorPoint = Vector2.new(1, 0)
rastreador.Position = UDim2.new(1, -12, 0, 108)
rastreador.Size = UDim2.new(0, 230, 0, 66)
rastreador.BackgroundColor3 = Color3.fromRGB(15, 15, 24)
rastreador.BackgroundTransparency = 0.25
rastreador.BorderSizePixel = 0
rastreador.Visible = false
rastreador.Parent = guiRastreador

local cantoRastreador = Instance.new("UICorner")
cantoRastreador.CornerRadius = UDim.new(0, 10)
cantoRastreador.Parent = rastreador

local tituloRastreador = Instance.new("TextLabel")
tituloRastreador.Name = "TituloRastreador"
tituloRastreador.Size = UDim2.new(1, -16, 0, 20)
tituloRastreador.Position = UDim2.new(0, 8, 0, 6)
tituloRastreador.BackgroundTransparency = 1
tituloRastreador.Font = Enum.Font.GothamBold
tituloRastreador.TextSize = 14
tituloRastreador.TextColor3 = Color3.fromRGB(255, 214, 90)
tituloRastreador.TextXAlignment = Enum.TextXAlignment.Left
tituloRastreador.Text = "QUEST ATUAL"
tituloRastreador.Parent = rastreador

local textoRastreador = Instance.new("TextLabel")
textoRastreador.Name = "TextoRastreador"
textoRastreador.Size = UDim2.new(1, -16, 0, 34)
textoRastreador.Position = UDim2.new(0, 8, 0, 26)
textoRastreador.BackgroundTransparency = 1
textoRastreador.Font = Enum.Font.Gotham
textoRastreador.TextSize = 14
textoRastreador.TextColor3 = Color3.fromRGB(255, 255, 255)
textoRastreador.TextWrapped = true
textoRastreador.TextXAlignment = Enum.TextXAlignment.Left
textoRastreador.TextYAlignment = Enum.TextYAlignment.Top
textoRastreador.Text = ""
textoRastreador.Parent = rastreador

-- A quest principal e a primeira quest ativa da lista do jogador.
function _G.AtualizarRastreador(dados)
	if dados == nil or type(dados.QuestsAtivas) ~= "table" or #dados.QuestsAtivas == 0 then
		rastreador.Visible = false
		return
	end
	local primeira = dados.QuestsAtivas[1]
	local quest = buscarQuest(primeira.Id)
	if quest == nil then
		rastreador.Visible = false
		return
	end
	local progresso = primeira.Progresso or 0
	textoRastreador.Text = quest.Nome .. "  (" .. tostring(progresso) .. "/" .. tostring(quest.Meta) .. ")"
	rastreador.Visible = true
end

-- ---------------------------------------------------------------------------
-- Janela de quests.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "QuestGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 70
gui.Enabled = false
gui.Parent = playerGui

local janela = Instance.new("Frame")
janela.Name = "Janela"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 560, 0, 460)
janela.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
janela.BorderSizePixel = 0
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 14)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, -60, 0, 36)
titulo.Position = UDim2.new(0, 16, 0, 10)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = Color3.fromRGB(255, 255, 255)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Text = "Quests"
titulo.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -10, 0, 10)
botaoFechar.Size = UDim2.new(0, 36, 0, 36)
botaoFechar.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
botaoFechar.Font = Enum.Font.GothamBold
botaoFechar.TextSize = 18
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "X"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 8)
cantoFechar.Parent = botaoFechar

botaoFechar.MouseButton1Click:Connect(function()
	gui.Enabled = false
end)

local lista = Instance.new("ScrollingFrame")
lista.Name = "Lista"
lista.Size = UDim2.new(1, -32, 1, -62)
lista.Position = UDim2.new(0, 16, 0, 52)
lista.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
lista.BorderSizePixel = 0
lista.ScrollBarThickness = 6
lista.CanvasSize = UDim2.new(0, 0, 0, 0)
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.Parent = janela

local cantoLista = Instance.new("UICorner")
cantoLista.CornerRadius = UDim.new(0, 10)
cantoLista.Parent = lista

local layoutLista = Instance.new("UIListLayout")
layoutLista.Padding = UDim.new(0, 8)
layoutLista.SortOrder = Enum.SortOrder.LayoutOrder
layoutLista.Parent = lista

local paddingLista = Instance.new("UIPadding")
paddingLista.PaddingTop = UDim.new(0, 8)
paddingLista.PaddingLeft = UDim.new(0, 8)
paddingLista.PaddingRight = UDim.new(0, 8)
paddingLista.PaddingBottom = UDim.new(0, 8)
paddingLista.Parent = lista

local function limparLista()
	for _, filho in ipairs(lista:GetChildren()) do
		if filho:IsA("Frame") or filho:IsA("TextLabel") then
			filho:Destroy()
		end
	end
end

local function criarSecao(texto)
	local secao = Instance.new("TextLabel")
	secao.Size = UDim2.new(1, -8, 0, 26)
	secao.BackgroundTransparency = 1
	secao.Font = Enum.Font.GothamBold
	secao.TextSize = 16
	secao.TextColor3 = Color3.fromRGB(255, 214, 90)
	secao.TextXAlignment = Enum.TextXAlignment.Left
	secao.Text = texto
	secao.Parent = lista
	return secao
end

local function criarLinhaQuest(quest, estado, progresso, aoClicar, textoBotao, corBotao)
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, -8, 0, 84)
	linha.BackgroundColor3 = Color3.fromRGB(30, 30, 48)
	linha.BorderSizePixel = 0
	linha.Parent = lista
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = linha

	local textoNome = Instance.new("TextLabel")
	textoNome.Size = UDim2.new(1, -130, 0, 24)
	textoNome.Position = UDim2.new(0, 12, 0, 6)
	textoNome.BackgroundTransparency = 1
	textoNome.Font = Enum.Font.GothamBold
	textoNome.TextSize = 16
	textoNome.TextColor3 = Color3.fromRGB(255, 255, 255)
	textoNome.TextXAlignment = Enum.TextXAlignment.Left
	textoNome.Text = quest.Nome
	textoNome.Parent = linha

	local textoDescricao = Instance.new("TextLabel")
	textoDescricao.Size = UDim2.new(1, -130, 0, 28)
	textoDescricao.Position = UDim2.new(0, 12, 0, 30)
	textoDescricao.BackgroundTransparency = 1
	textoDescricao.Font = Enum.Font.Gotham
	textoDescricao.TextSize = 13
	textoDescricao.TextColor3 = Color3.fromRGB(210, 210, 210)
	textoDescricao.TextWrapped = true
	textoDescricao.TextXAlignment = Enum.TextXAlignment.Left
	textoDescricao.TextYAlignment = Enum.TextYAlignment.Top
	textoDescricao.Text = quest.Descricao
	textoDescricao.Parent = linha

	local textoExtra = Instance.new("TextLabel")
	textoExtra.Size = UDim2.new(1, -130, 0, 20)
	textoExtra.Position = UDim2.new(0, 12, 0, 60)
	textoExtra.BackgroundTransparency = 1
	textoExtra.Font = Enum.Font.Gotham
	textoExtra.TextSize = 13
	textoExtra.TextColor3 = Color3.fromRGB(255, 214, 90)
	textoExtra.TextXAlignment = Enum.TextXAlignment.Left
	if estado == "Ativa" then
		textoExtra.Text = "Progresso: " .. tostring(progresso) .. "/" .. tostring(quest.Meta) .. "  •  Recompensa: 🪙 " .. tostring(quest.RecompensaOuro) .. " + " .. tostring(quest.RecompensaXP) .. " XP"
	else
		textoExtra.Text = "Recompensa: 🪙 " .. tostring(quest.RecompensaOuro) .. " + " .. tostring(quest.RecompensaXP) .. " XP"
	end
	textoExtra.Parent = linha

	if textoBotao ~= nil and aoClicar ~= nil then
		local botao = Instance.new("TextButton")
		botao.AnchorPoint = Vector2.new(1, 0)
		botao.Position = UDim2.new(1, -10, 0, 20)
		botao.Size = UDim2.new(0, 104, 0, 44)
		botao.BackgroundColor3 = corBotao or Color3.fromRGB(70, 130, 220)
		botao.Font = Enum.Font.GothamBold
		botao.TextSize = 15
		botao.TextColor3 = Color3.fromRGB(255, 255, 255)
		botao.Text = textoBotao
		botao.Parent = linha
		local cantoBotao = Instance.new("UICorner")
		cantoBotao.CornerRadius = UDim.new(0, 8)
		cantoBotao.Parent = botao
		botao.MouseButton1Click:Connect(aoClicar)
	end
	return linha
end

function _G.AtualizarQuests(dados)
	limparLista()
	local dadosUsados = dados or _G.DadosJogador
	if dadosUsados == nil then
		return
	end
	-- 1) Quests ativas.
	local temAtiva = false
	for _, quest in ipairs(QUESTS) do
		local progresso, ativa = progressoDaQuest(dadosUsados, quest.Id)
		if ativa then
			if not temAtiva then
				criarSecao("EM ANDAMENTO")
				temAtiva = true
			end
			local completa = progresso >= quest.Meta
			if completa then
				criarLinhaQuest(quest, "Ativa", progresso, function()
					local ok, resultado = chamarRemote("RF_ConcluirQuest", quest.Id)
					if not ok then
						avisar("Nao foi possivel concluir a quest agora.")
						return
					end
					if type(resultado) == "table" and resultado.Sucesso == true then
						avisar("Quest concluída: " .. quest.Nome .. "! 🪙 +" .. tostring(quest.RecompensaOuro))
						_G.AtualizarQuests(_G.DadosJogador)
					elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
						avisar(resultado.Mensagem)
					else
						avisar("Nao foi possivel concluir esta quest.")
					end
				end, "Concluir", Color3.fromRGB(60, 180, 90))
			else
				criarLinhaQuest(quest, "Ativa", progresso, nil, nil, nil)
			end
		end
	end
	if not temAtiva then
		criarSecao("EM ANDAMENTO")
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, -8, 0, 28)
		vazio.BackgroundTransparency = 1
		vazio.Font = Enum.Font.Gotham
		vazio.TextSize = 14
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.TextXAlignment = Enum.TextXAlignment.Left
		vazio.Text = "Nenhuma quest em andamento. Aceite uma abaixo!"
		vazio.Parent = lista
	end
	-- 2) Quests disponiveis para aceitar.
	criarSecao("DISPONÍVEIS")
	local temDisponivel = false
	for _, quest in ipairs(QUESTS) do
		local _, ativa = progressoDaQuest(dadosUsados, quest.Id)
		if not ativa and not questConcluida(dadosUsados, quest.Id) then
			temDisponivel = true
			criarLinhaQuest(quest, "Disponivel", 0, function()
				local ok, resultado = chamarRemote("RF_AceitarQuest", quest.Id)
				if not ok then
					avisar("Nao foi possivel aceitar a quest agora.")
					return
				end
				if type(resultado) == "table" and resultado.Sucesso == true then
					avisar("Quest aceita: " .. quest.Nome .. "!")
					_G.AtualizarQuests(_G.DadosJogador)
				elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
					avisar(resultado.Mensagem)
				else
					avisar("Nao foi possivel aceitar esta quest.")
				end
			end, "Aceitar", Color3.fromRGB(70, 130, 220))
		end
	end
	if not temDisponivel then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, -8, 0, 28)
		vazio.BackgroundTransparency = 1
		vazio.Font = Enum.Font.Gotham
		vazio.TextSize = 14
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.TextXAlignment = Enum.TextXAlignment.Left
		vazio.Text = "Nenhuma quest nova por enquanto."
		vazio.Parent = lista
	end
	-- 3) Quests concluidas.
	local temConcluida = false
	for _, quest in ipairs(QUESTS) do
		if questConcluida(dadosUsados, quest.Id) then
			if not temConcluida then
				criarSecao("CONCLUÍDAS")
				temConcluida = true
			end
			criarLinhaQuest(quest, "Concluida", quest.Meta, nil, nil, nil)
		end
	end
	_G.AtualizarRastreador(dadosUsados)
end

function _G.AbrirQuests()
	_G.AtualizarQuests(_G.DadosJogador)
	gui.Enabled = true
end

-- Primeira pintura do rastreador com os dados que ja existirem.
if _G.DadosJogador ~= nil then
	_G.AtualizarRastreador(_G.DadosJogador)
end
