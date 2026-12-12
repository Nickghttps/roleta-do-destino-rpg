-- ClientMain.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: script principal do cliente. Espera os remotes existirem, pede os
-- dados do jogador ao servidor, guarda os dados em _G.DadosJogador, ouve as
-- atualizacoes do servidor (RE_AtualizarDados) e os avisos (RE_Notificar),
-- conecta os ProximityPrompts dos NPCs, conecta as teclas 1-4 (habilidades)
-- e a tecla I (inventario), abre a Roleta do Destino para quem ainda nao rolou
-- e mostra a caixa de dialogo simples dos NPCs do tipo "Dialogo".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Tabela de dados do jogador, compartilhada com os outros scripts do cliente.
-- Comeca com valores seguros para a HUD nao quebrar antes da primeira resposta.
_G.DadosJogador = {
	JaRolou = false,
	Raridade = "Comum",
	Classe = "Guerreiro",
	Atributos = {Vida = 100, VidaMax = 100, Mana = 50, ManaMax = 50, Dano = 10, Defesa = 5, Velocidade = 16, Sorte = 1},
	Poder = 0,
	Nivel = 1,
	XP = 0,
	Ouro = 0,
	Inventario = {},
	Equipado = {Arma = "", Armadura = "", Acessorio = ""},
	QuestsAtivas = {},
	QuestsConcluidas = {},
	DungeonsConcluidas = {},
}
_G.Remotes = {}

-- Espera um filho existir por ate "tempoLimite" segundos. Devolve o filho ou nil.
-- Usa WaitForChild com timeout para nao travar para sempre se o remote nao existir.
local function esperarFilho(pai, nome, tempoLimite)
	return pai:WaitForChild(nome, tempoLimite)
end

-- Espera uma funcao global existir (outro script do cliente ainda carregando).
-- Devolve true se ela apareceu dentro do tempo limite.
function _G.EsperarFuncaoGlobal(nome, tempoLimite)
	local inicio = tick()
	while _G[nome] == nil and (tick() - inicio) < (tempoLimite or 10) do
		wait(0.2)
	end
	return _G[nome] ~= nil
end

-- ---------------------------------------------------------------------------
-- Remotes: espera a pasta Remotes e cada remote do contrato.
-- ---------------------------------------------------------------------------
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	warn("[ClientMain] A pasta ReplicatedStorage/Remotes nao foi encontrada.")
	pastaRemotes = ReplicatedStorage
end

local nomesRemotes = {
	"RF_RolarRoleta", "RF_PedirDados", "RF_ComprarItem", "RF_VenderItem",
	"RF_TrocarItem", "RF_AceitarQuest", "RF_ConcluirQuest", "RF_EntrarDungeon",
	"RF_SairDungeon", "RF_UsarItem", "RF_EquiparItem",
	"RE_AtualizarDados", "RE_UsarHabilidade", "RE_Notificar",
}
for _, nome in ipairs(nomesRemotes) do
	local remote = esperarFilho(pastaRemotes, nome, 15)
	if remote ~= nil then
		_G.Remotes[nome] = remote
	else
		-- RF_UsarItem e RF_EquiparItem sao remotes novos criados pela interface
		-- (ver notas-interface.md). Se o servidor ainda nao os criou, os
		-- scripts de inventario avisam o jogador em vez de quebrar.
		warn("[ClientMain] Remote nao encontrado: " .. nome)
	end
end

-- ---------------------------------------------------------------------------
-- Avisos na tela (RE_Notificar): uma faixa temporaria no topo da tela.
-- ---------------------------------------------------------------------------
local guiAvisos = Instance.new("ScreenGui")
guiAvisos.Name = "AvisosGui"
guiAvisos.ResetOnSpawn = false
guiAvisos.IgnoreGuiInset = true
guiAvisos.DisplayOrder = 90
guiAvisos.Parent = playerGui

local faixaAviso = Instance.new("Frame")
faixaAviso.Name = "FaixaAviso"
faixaAviso.AnchorPoint = Vector2.new(0.5, 0)
faixaAviso.Position = UDim2.new(0.5, 0, 0, 70)
faixaAviso.Size = UDim2.new(0, 420, 0, 44)
faixaAviso.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
faixaAviso.BackgroundTransparency = 0.15
faixaAviso.BorderSizePixel = 0
faixaAviso.Visible = false
faixaAviso.Parent = guiAvisos

local cantoAviso = Instance.new("UICorner")
cantoAviso.CornerRadius = UDim.new(0, 10)
cantoAviso.Parent = faixaAviso

local textoAviso = Instance.new("TextLabel")
textoAviso.Name = "TextoAviso"
textoAviso.Size = UDim2.new(1, -20, 1, 0)
textoAviso.Position = UDim2.new(0, 10, 0, 0)
textoAviso.BackgroundTransparency = 1
textoAviso.Font = Enum.Font.GothamBold
textoAviso.TextSize = 16
textoAviso.TextColor3 = Color3.fromRGB(255, 255, 255)
textoAviso.TextWrapped = true
textoAviso.Parent = faixaAviso

local avisoVisivel = false

function _G.MostrarNotificacao(texto)
	if texto == nil or texto == "" then
		return
	end
	textoAviso.Text = texto
	faixaAviso.Visible = true
	faixaAviso.BackgroundTransparency = 0.15
	textoAviso.TextTransparency = 0
	avisoVisivel = true
	-- Some suavemente depois de 3 segundos.
	delay(3, function()
		if avisoVisivel then
			local fade = TweenService:Create(faixaAviso, TweenInfo.new(0.5), {BackgroundTransparency = 1})
			local fadeTexto = TweenService:Create(textoAviso, TweenInfo.new(0.5), {TextTransparency = 1})
			fade:Play()
			fadeTexto:Play()
			fade.Completed:Wait()
			faixaAviso.Visible = false
			avisoVisivel = false
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Caixa de dialogo simples para NPCs do tipo "Dialogo".
-- ---------------------------------------------------------------------------
local guiDialogo = Instance.new("ScreenGui")
guiDialogo.Name = "DialogoGui"
guiDialogo.ResetOnSpawn = false
guiDialogo.IgnoreGuiInset = true
guiDialogo.DisplayOrder = 80
guiDialogo.Parent = playerGui

local caixaDialogo = Instance.new("Frame")
caixaDialogo.Name = "CaixaDialogo"
caixaDialogo.AnchorPoint = Vector2.new(0.5, 1)
caixaDialogo.Position = UDim2.new(0.5, 0, 1, -24)
caixaDialogo.Size = UDim2.new(0, 560, 0, 130)
caixaDialogo.BackgroundColor3 = Color3.fromRGB(24, 24, 34)
caixaDialogo.BorderSizePixel = 0
caixaDialogo.Visible = false
caixaDialogo.Parent = guiDialogo

local cantoDialogo = Instance.new("UICorner")
cantoDialogo.CornerRadius = UDim.new(0, 12)
cantoDialogo.Parent = caixaDialogo

local nomeNPC = Instance.new("TextLabel")
nomeNPC.Name = "NomeNPC"
nomeNPC.Size = UDim2.new(1, -24, 0, 26)
nomeNPC.Position = UDim2.new(0, 12, 0, 8)
nomeNPC.BackgroundTransparency = 1
nomeNPC.Font = Enum.Font.GothamBold
nomeNPC.TextSize = 18
nomeNPC.TextColor3 = Color3.fromRGB(255, 214, 90)
nomeNPC.TextXAlignment = Enum.TextXAlignment.Left
nomeNPC.Text = "NPC"
nomeNPC.Parent = caixaDialogo

local falaNPC = Instance.new("TextLabel")
falaNPC.Name = "FalaNPC"
falaNPC.Size = UDim2.new(1, -24, 0, 56)
falaNPC.Position = UDim2.new(0, 12, 0, 36)
falaNPC.BackgroundTransparency = 1
falaNPC.Font = Enum.Font.Gotham
falaNPC.TextSize = 16
falaNPC.TextColor3 = Color3.fromRGB(240, 240, 240)
falaNPC.TextWrapped = true
falaNPC.TextXAlignment = Enum.TextXAlignment.Left
falaNPC.TextYAlignment = Enum.TextYAlignment.Top
falaNPC.Text = ""
falaNPC.Parent = caixaDialogo

local botaoFecharDialogo = Instance.new("TextButton")
botaoFecharDialogo.Name = "BotaoFecharDialogo"
botaoFecharDialogo.Size = UDim2.new(0, 120, 0, 32)
botaoFecharDialogo.Position = UDim2.new(1, -132, 1, -40)
botaoFecharDialogo.BackgroundColor3 = Color3.fromRGB(70, 130, 220)
botaoFecharDialogo.Font = Enum.Font.GothamBold
botaoFecharDialogo.TextSize = 15
botaoFecharDialogo.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFecharDialogo.Text = "Entendi"
botaoFecharDialogo.Parent = caixaDialogo

local cantoBotaoDialogo = Instance.new("UICorner")
cantoBotaoDialogo.CornerRadius = UDim.new(0, 8)
cantoBotaoDialogo.Parent = botaoFecharDialogo

botaoFecharDialogo.MouseButton1Click:Connect(function()
	caixaDialogo.Visible = false
end)

-- Saudacoes genericas em pt-BR para NPCs de dialogo. As falas detalhadas de
-- cada NPC ficam no NPCService do servidor; o cliente mostra uma saudacao
-- adequada ao tipo de NPC quando o servidor nao envia fala propria.
local SAUDACOES = {
	"Ola, viajante! O destino te trouxe ate aqui. A roleta ja decidiu quem voce e... agora cabe a voce decidir o que fazer com isso.",
	"Bem-vindo, aventureiro! Por aqui voce encontra lojas, quests e masmorras. Fale com todo mundo: cada NPC tem algo a oferecer.",
	"Ei, voce ai! Se precisa de ouro, aceite quests. Se precisa de forca, entre nas dungeons. E nunca subestime uma pocao.",
	"Ola! O mundo la fora e perigoso, mas tambem e cheio de tesouros. Boa sorte na sua jornada, heroi!",
}

function _G.MostrarDialogo(nome, texto)
	nomeNPC.Text = nome or "NPC"
	if texto ~= nil and texto ~= "" then
		falaNPC.Text = texto
	else
		falaNPC.Text = SAUDACOES[math.random(1, #SAUDACOES)]
	end
	caixaDialogo.Visible = true
end

-- ---------------------------------------------------------------------------
-- Habilidades: teclas 1-4 e funcao global usada pelos botoes da HUD.
-- ---------------------------------------------------------------------------
function _G.UsarHabilidade(numero)
	local evento = _G.Remotes["RE_UsarHabilidade"]
	if evento == nil then
		return
	end
	if numero ~= nil and numero >= 1 and numero <= 4 then
		evento:FireServer(numero)
	end
end

UserInputService.InputBegan:Connect(function(entrada, jogoProcessou)
	if jogoProcessou then
		return
	end
	if entrada.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if entrada.KeyCode == Enum.KeyCode.One then
		_G.UsarHabilidade(1)
	elseif entrada.KeyCode == Enum.KeyCode.Two then
		_G.UsarHabilidade(2)
	elseif entrada.KeyCode == Enum.KeyCode.Three then
		_G.UsarHabilidade(3)
	elseif entrada.KeyCode == Enum.KeyCode.Four then
		_G.UsarHabilidade(4)
	elseif entrada.KeyCode == Enum.KeyCode.I then
		if _G.EsperarFuncaoGlobal("AbrirInventario", 2) then
			_G.AbrirInventario()
		end
	end
end)

-- ---------------------------------------------------------------------------
-- NPCs: conecta os ProximityPrompts do workspace pelo atributo Tipo.
-- ---------------------------------------------------------------------------
local function conectarPrompt(prompt)
	if prompt == nil or not prompt:IsA("ProximityPrompt") then
		return
	end
	-- Evita conectar o mesmo prompt duas vezes.
	if prompt:GetAttribute("ClientMainConectado") then
		return
	end
	prompt:SetAttribute("ClientMainConectado", true)

	prompt.Triggered:Connect(function(jogadorQueAcionou)
		if jogadorQueAcionou ~= jogador then
			return
		end
		local tipo = prompt:GetAttribute("Tipo")
		local lojaId = prompt:GetAttribute("LojaId")
		local npcId = prompt:GetAttribute("NPCId")
		-- Nome do NPC: usa o nome do modelo/pasta pai do prompt, se houver.
		local nome = "NPC"
		local pai = prompt.Parent
		if pai ~= nil then
			if pai:IsA("Model") or pai:IsA("Folder") then
				nome = pai.Name
			elseif pai.Parent ~= nil then
				nome = pai.Parent.Name
			end
		end
		if npcId ~= nil and npcId ~= "" then
			nome = npcId
		end

		-- Portal de dungeon: o atributo DungeonId está no painel do portal
		-- (pai do prompt). Chama RF_EntrarDungeon no servidor.
		local dungeonId = nil
		if pai ~= nil and pai:GetAttribute("DungeonId") ~= nil then
			dungeonId = pai:GetAttribute("DungeonId")
		end
		if dungeonId ~= nil then
			local rfEntrar = _G.Remotes["RF_EntrarDungeon"]
			if rfEntrar ~= nil then
				local ok, resultado = pcall(function()
					return rfEntrar:InvokeServer(dungeonId)
				end)
				if ok and resultado ~= nil and resultado.Mensagem ~= nil then
					_G.MostrarNotificacao(resultado.Mensagem)
				end
			end
		elseif tipo == "Loja" then
			if _G.EsperarFuncaoGlobal("AbrirLoja", 5) then
				_G.AbrirLoja(lojaId or "Geral")
			end
		elseif tipo == "Troca" then
			if _G.EsperarFuncaoGlobal("AbrirLoja", 5) then
				_G.AbrirLoja("Escambo")
			end
		elseif tipo == "Quest" then
			if _G.EsperarFuncaoGlobal("AbrirQuests", 5) then
				_G.AbrirQuests()
			end
		elseif tipo == "Frutas" then
			if _G.EsperarFuncaoGlobal("AbrirFrutas", 5) then
				_G.AbrirFrutas()
			end
		elseif tipo == "Cosmeticos" then
			if _G.EsperarFuncaoGlobal("AbrirLojaCosmeticos", 5) then
				_G.AbrirLojaCosmeticos()
			end
		elseif tipo == "Dialogo" then
			_G.MostrarDialogo(nome, nil)
		else
			-- Tipo ausente ou desconhecido: trata como dialogo generico.
			_G.MostrarDialogo(nome, nil)
		end
	end)
end

local function varrerPrompts(pai)
	for _, objeto in ipairs(pai:GetDescendants()) do
		if objeto:IsA("ProximityPrompt") then
			conectarPrompt(objeto)
		end
	end
end

varrerPrompts(workspace)
workspace.DescendantAdded:Connect(function(objeto)
	if objeto:IsA("ProximityPrompt") then
		conectarPrompt(objeto)
	end
end)

-- ---------------------------------------------------------------------------
-- Botão "Sair da dungeon": aparece quando o jogador está dentro de uma
-- dungeon (atributo NaDungeon, setado pelo DungeonService) e chama
-- RF_SairDungeon no servidor.
-- ---------------------------------------------------------------------------
local guiSairDungeon = Instance.new("ScreenGui")
guiSairDungeon.Name = "SairDungeonGui"
guiSairDungeon.ResetOnSpawn = false
guiSairDungeon.IgnoreGuiInset = true
guiSairDungeon.DisplayOrder = 95
guiSairDungeon.Parent = playerGui

local botaoSairDungeon = Instance.new("TextButton")
botaoSairDungeon.Name = "BotaoSairDungeon"
botaoSairDungeon.AnchorPoint = Vector2.new(1, 0)
botaoSairDungeon.Position = UDim2.new(1, -16, 0, 180)
botaoSairDungeon.Size = UDim2.new(0, 180, 0, 44)
botaoSairDungeon.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
botaoSairDungeon.Font = Enum.Font.GothamBold
botaoSairDungeon.TextSize = 16
botaoSairDungeon.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoSairDungeon.Text = "🚪 Sair da dungeon"
botaoSairDungeon.Visible = false
botaoSairDungeon.Parent = guiSairDungeon

local cantoSair = Instance.new("UICorner")
cantoSair.CornerRadius = UDim.new(0, 10)
cantoSair.Parent = botaoSairDungeon

local function atualizarBotaoSairDungeon()
	botaoSairDungeon.Visible = jogador:GetAttribute("NaDungeon") ~= nil
end

botaoSairDungeon.MouseButton1Click:Connect(function()
	local rfSair = _G.Remotes["RF_SairDungeon"]
	if rfSair ~= nil then
		local ok, resultado = pcall(function()
			return rfSair:InvokeServer()
		end)
		if ok and resultado ~= nil and resultado.Mensagem ~= nil then
			_G.MostrarNotificacao(resultado.Mensagem)
		end
	end
end)

jogador:GetAttributeChangedSignal("NaDungeon"):Connect(atualizarBotaoSairDungeon)
atualizarBotaoSairDungeon()

-- ---------------------------------------------------------------------------
-- Dados do jogador: pede ao servidor e ouve atualizacoes.
-- ---------------------------------------------------------------------------
local function repassarDadosParaInterfaces(dados)
	if _G.AtualizarHUD ~= nil then
		pcall(_G.AtualizarHUD, dados)
	end
	if _G.AtualizarInventario ~= nil then
		pcall(_G.AtualizarInventario, dados)
	end
	if _G.AtualizarQuests ~= nil then
		pcall(_G.AtualizarQuests, dados)
	end
	if _G.AtualizarRastreador ~= nil then
		pcall(_G.AtualizarRastreador, dados)
	end
end

local function pedirDados()
	local funcao = _G.Remotes["RF_PedirDados"]
	if funcao == nil then
		return false
	end
	local ok, resultado = pcall(function()
		return funcao:InvokeServer()
	end)
	if ok and type(resultado) == "table" then
		_G.DadosJogador = resultado
		repassarDadosParaInterfaces(resultado)
		return true
	end
	return false
end

local eventoAtualizar = _G.Remotes["RE_AtualizarDados"]
if eventoAtualizar ~= nil then
	eventoAtualizar.OnClientEvent:Connect(function(dados)
		if type(dados) == "table" then
			_G.DadosJogador = dados
			repassarDadosParaInterfaces(dados)
		end
	end)
end

local eventoNotificar = _G.Remotes["RE_Notificar"]
if eventoNotificar ~= nil then
	eventoNotificar.OnClientEvent:Connect(function(texto)
		_G.MostrarNotificacao(texto)
	end)
end

-- Pede os dados com algumas tentativas; depois abre a roleta se necessario.
spawn(function()
	local conseguiu = false
	for tentativa = 1, 5 do
		conseguiu = pedirDados()
		if conseguiu then
			break
		end
		wait(1)
	end
	if not conseguiu then
		_G.MostrarNotificacao("Nao foi possivel carregar seus dados. Tente entrar de novo.")
		return
	end
	-- Quem ainda nao rolou vai direto para a Roleta do Destino, MAS so
	-- depois de escolher a cidade inicial (ver CidadeUI): se o jogador
	-- ainda nao tem cidade, a CidadeUI abre a tela de escolha e so
	-- depois abre a roleta. Abrir a roleta aqui antes da escolha
	-- deixaria o jogador girar antes de saber onde vai nascer.
	-- (Edicao da expansao das cidades.)
	if _G.DadosJogador.JaRolou == false then
		local podeAbrirRoleta = true
		local rfObterCidades = _G.Remotes["RF_ObterCidades"]
		if rfObterCidades == nil and pastaRemotes ~= nil then
			rfObterCidades = pastaRemotes:WaitForChild("RF_ObterCidades", 10)
		end
		if rfObterCidades ~= nil then
			local ok, resposta = pcall(function()
				return rfObterCidades:InvokeServer()
			end)
			-- CidadeAtual nil = ainda nao escolheu a cidade: nao abre
			-- a roleta; a CidadeUI vai abrir depois da escolha. Se a
			-- pergunta ao servidor falhar, abre a roleta como antes,
			-- para o jogador nao ficar travado sem roleta.
			if ok and type(resposta) == "table" and resposta.CidadeAtual == nil then
				podeAbrirRoleta = false
			end
		end
		if podeAbrirRoleta and _G.EsperarFuncaoGlobal("AbrirRoleta", 10) then
			_G.AbrirRoleta(_G.DadosJogador)
		end
	else
		-- Quem ja rolou: garante que HUD, inventario e quests mostrem os dados.
		repassarDadosParaInterfaces(_G.DadosJogador)
	end
end)
