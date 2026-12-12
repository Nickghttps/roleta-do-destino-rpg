-- NPCService.lua
-- Onde vai no Studio: ServerScriptService/Services/NPCService.lua (ModuleScript)
-- O que faz: cria os 5 NPCs do jogo nas âncoras deixadas pelo WorldBuilder,
-- com modelo humanoide simples, nome acima da cabeça, ProximityPrompt e
-- diálogos em pt-BR. Expõe FalarComNPC e a RemoteFunction RF_FalarNPC.
-- O cliente abre loja/quest pelo atributo Tipo do prompt; o diálogo em si
-- é servido por RF_FalarNPC (o prompt do cliente chama essa função e mostra
-- as falas). O servidor também dispara RE_Notificar com a fala ao interagir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local NPCService = {}

local Remotes = nil
local DataService = nil
local DadosLocais = {}

-- Posição da praça central, usada quando uma âncora não existe no mapa.
local POSICAO_PRACA = Vector3.new(0, 10, 0)

-- ============================================================================
-- Acesso aos dados do jogador (com cópia local de segurança)
-- ============================================================================

local function CriarDadosPadrao()
	return {
		JaRolou = false,
		Raridade = "Comum",
		Classe = "Nenhuma",
		Atributos = {Vida = 100, VidaMax = 100, Mana = 50, ManaMax = 50, Dano = 10, Defesa = 0, Velocidade = 16, Sorte = 0},
		Poder = 0,
		Nivel = 1,
		XP = 0,
		Ouro = 100,
		Inventario = {},
		Equipado = {Arma = nil, Armadura = nil, Acessorio = nil},
		QuestsAtivas = {},
		QuestsConcluidas = {},
		DungeonsConcluidas = {},
	}
end

local function ObterDados(player)
	if DataService ~= nil then
		local metodos = {"ObterDados", "GetData", "Obter", "GetPlayerData"}
		for _, nome in ipairs(metodos) do
			local fn = DataService[nome]
			if type(fn) == "function" then
				-- Primeiro tenta a chamada simples (método definido com ".");
				-- depois a chamada com self (método definido com ":").
				local ok, dados = pcall(fn, player)
				if ok and type(dados) == "table" then
					return dados
				end
				local ok2, dados2 = pcall(fn, DataService, player)
				if ok2 and type(dados2) == "table" then
					return dados2
				end
			end
		end
	end
	local dados = DadosLocais[player]
	if dados == nil then
		dados = CriarDadosPadrao()
		DadosLocais[player] = dados
	end
	return dados
end

local function SalvarDados(player, dados)
	if DataService ~= nil then
		local metodos = {"SalvarDados", "SaveData", "Salvar", "SetData"}
		for _, nome in ipairs(metodos) do
			local fn = DataService[nome]
			if type(fn) == "function" then
				local ok, resultado = pcall(fn, player, dados)
				if ok and resultado then
					return true
				end
				local ok2, resultado2 = pcall(fn, DataService, player, dados)
				if ok2 and resultado2 then
					return true
				end
			end
		end
	end
	DadosLocais[player] = dados
	return true
end

local function EnviarDados(player)
	local dados = ObterDados(player)
	SalvarDados(player, dados)
	if Remotes ~= nil then
		local evento = Remotes:FindFirstChild("RE_AtualizarDados")
		if evento ~= nil then
			pcall(function()
				evento:FireClient(player, dados)
			end)
		end
	end
end

local function Notificar(player, texto)
	if Remotes ~= nil then
		local evento = Remotes:FindFirstChild("RE_Notificar")
		if evento ~= nil then
			pcall(function()
				evento:FireClient(player, texto)
			end)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	DadosLocais[player] = nil
end)

-- ============================================================================
-- Definições dos NPCs e diálogos
-- ============================================================================

-- Tipo do prompt: "Loja" abre a loja, "Quest" abre o quadro de quests,
-- "Troca" abre a janela de escambo do Zé. LojaId é o id usado pelo ShopService.
local DEFINICOES_NPC = {
	{
		Id = "grom",
		Nome = "Grom",
		Titulo = "Ferreiro",
		Ancora = "NPC_Ferreiro",
		Tipo = "Loja",
		LojaId = "ferreiro",
		CorPele = Color3.fromRGB(224, 178, 132),
		CorRoupa = Color3.fromRGB(90, 90, 95),
		CorCalca = Color3.fromRGB(60, 45, 30),
		PosicaoReserva = Vector3.new(47, 10, -26),
	},
	{
		Id = "lia",
		Nome = "Lia",
		Titulo = "Alquimista",
		Ancora = "NPC_Lia",
		Tipo = "Loja",
		LojaId = "pocoes",
		CorPele = Color3.fromRGB(235, 200, 170),
		CorRoupa = Color3.fromRGB(40, 130, 70),
		CorCalca = Color3.fromRGB(50, 70, 40),
		PosicaoReserva = Vector3.new(-47, 10, -26),
	},
	{
		Id = "barto",
		Nome = "Barto",
		Titulo = "Mercador",
		Ancora = "NPC_Barto",
		Tipo = "Loja",
		LojaId = "geral",
		CorPele = Color3.fromRGB(200, 160, 120),
		CorRoupa = Color3.fromRGB(50, 90, 160),
		CorCalca = Color3.fromRGB(40, 40, 60),
		PosicaoReserva = Vector3.new(47, 10, 27),
	},
	{
		Id = "maro",
		Nome = "Elder Maro",
		Titulo = "Ancião da Vila",
		Ancora = "NPC_Maro",
		Tipo = "Quest",
		LojaId = "",
		CorPele = Color3.fromRGB(230, 200, 170),
		CorRoupa = Color3.fromRGB(120, 80, 160),
		CorCalca = Color3.fromRGB(230, 230, 230),
		PosicaoReserva = Vector3.new(-47, 10, 27),
	},
	{
		Id = "ze",
		Nome = "Zé do Escambo",
		Titulo = "Trocador",
		Ancora = "NPC_Ze",
		Tipo = "Troca",
		LojaId = "",
		CorPele = Color3.fromRGB(210, 170, 120),
		CorRoupa = Color3.fromRGB(200, 150, 40),
		CorCalca = Color3.fromRGB(90, 70, 30),
		PosicaoReserva = Vector3.new(0, 10, 53),
	},
}

local DIALOGOS = {
	grom = {
		"Olá, viajante! Sou Grom, o ferreiro dos campeões. Minha bigorna já forjou armas para heróis que subiram no Ranking — e vai forjar a sua também.",
		"Quer subir no Quadro do Ranking? Então precisa de aço de verdade. Malachar não cai com espada de madeira, acredite em mim.",
		"As escamas do Dragão Ancião viram a melhor armadura de Aethelgard. Traga algumas e eu forjo uma digna de uma Lenda Viva.",
		"Os monstros de Malachar infestam as cinco regiões, mas cada um que você derrota é um passo a mais no Ranking. Venha ver meu estoque.",
		"Dica de ferreiro: o Rei Goblin da Caverna guarda uma espada de aço. Derrote-o e nem vai precisar comprar a minha... quase.",
	},
	lia = {
		"Olá! Sou Lia, a alquimista. Minhas poções já salvaram heróis no Deserto, na Montanha de Gelo e até no Covil do Dragão.",
		"Nunca enfrente os servos de Malachar sem poções. O Dragão Ancião não perdoa quem chega despreparado.",
		"O selo do Templo Perdido está rachando e a magia sombria vaza por ele. Se você for até lá, leve poção de mana — vai precisar.",
		"As ervas de cura da Floresta viram poção de vida nas minhas mãos, e os cristais da Montanha de Gelo podem descongelar até um guardião. Colete bastante!",
		"A bruxa do Pântano amaldiçoou a região inteira. Só uma poção bem forte — ou uma lâmina bem afiada — quebra uma maldição dessas.",
	},
	barto = {
		"Seja bem-vindo à minha loja! Aqui você encontra de tudo um pouco para a luta contra Malachar: materiais, poções e bugigangas.",
		"Também compro seus itens! Pago metade do preço de loja, mas é ouro na hora, sem enrolação — e ouro é o que paga a forja do Grom.",
		"Minério de ferro e cristal de gelo vendem bem por aqui. Se achar sobrando nas suas andanças pelas cinco regiões, traga para mim.",
		"Ouvi dizer que o Zé troca relíquias antigas por equipamentos raros. Se achar alguma coisa do tempo antes de Malachar, fale com ele antes de vender tudo.",
		"Todo herói que sobe no Ranking passa por aqui mais cedo ou mais tarde. Quando derrotar o Rei Sombrio, venha me contar — faço questão de ouvir.",
	},
	maro = {
		"Ah, um novo herói... Há cem anos o Rei Sombrio Malachar tomou o topo da Torre do Poder e espalhou monstros pelas cinco regiões. A deusa Fortuna te deu uma só chance na Roleta do Destino — raridade, classe e força, uma única vez. Use bem.",
		"Aquele monumento na praça é o Quadro do Ranking: ele mostra o Poder de todos os heróis de Aethelgard. Treine, suba no ranking e um dia seu nome brilhará no topo.",
		"Tenho tarefas para quem tem coragem. Fale comigo quando quiser uma quest — e volte quando terminar, que há recompensa. Libertar as cinco regiões começa com um primeiro passo.",
		"O Dragão Ancião guarda a chave da Torre do Poder. Sem ela, ninguém chega perto de Malachar. Quando estiver pronto, a chave será sua — e a torre, seu destino.",
		"Suba de nível, derrote os chefes das dungeons e liberte cada região. Quando o Rei Sombrio cair, você não será só um herói: será a Lenda Viva.",
	},
	ze = {
		"Opa! Zé do Escambo, ao seu dispor. Aqui não se compra com ouro: aqui se troca! E relíquia do tempo antes de Malachar vale mais que ouro.",
		"Traga 3 ervas de cura e eu te dou uma poção de vida. Traga 5 minérios e sai uma espada de aço novinha.",
		"Cristal de gelo vira anel de força, e escama de dragão vira armadura de dragão. Mas escama não é fácil de conseguir... só quem encara o Dragão Ancião.",
		"Guarde seus materiais raros. Ouro vai e vem, mas uma boa troca fica para sempre — e uma relíquia pode ser a chave para derrotar Malachar.",
		"A bruxa do Pântano guarda segredos antigos, e o selo do Templo Perdido esconde coisas que nem o Elder Maro lembra mais. Se achar algo estranho por aí, traga para o Zé.",
	},
}

-- Índice da próxima fala de cada jogador, para o diálogo ir avançando.
local IndiceFala = {}

-- ============================================================================
-- Criação dos NPCs
-- ============================================================================

local function CriarPlacaNome(modelo, cabeca, nome, titulo)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlacaNome"
	gui.Size = UDim2.new(0, 220, 0, 60)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = false
	gui.Parent = cabeca

	local rotuloNome = Instance.new("TextLabel")
	rotuloNome.Name = "Nome"
	rotuloNome.Size = UDim2.new(1, 0, 0.55, 0)
	rotuloNome.Position = UDim2.new(0, 0, 0, 0)
	rotuloNome.BackgroundTransparency = 1
	rotuloNome.Font = Enum.Font.GothamBold
	rotuloNome.TextSize = 22
	rotuloNome.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotuloNome.TextStrokeTransparency = 0
	rotuloNome.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	rotuloNome.Text = nome
	rotuloNome.Parent = gui

	local rotuloTitulo = Instance.new("TextLabel")
	rotuloTitulo.Name = "Titulo"
	rotuloTitulo.Size = UDim2.new(1, 0, 0.45, 0)
	rotuloTitulo.Position = UDim2.new(0, 0, 0.55, 0)
	rotuloTitulo.BackgroundTransparency = 1
	rotuloTitulo.Font = Enum.Font.Gotham
	rotuloTitulo.TextSize = 16
	rotuloTitulo.TextColor3 = Color3.fromRGB(255, 220, 120)
	rotuloTitulo.TextStrokeTransparency = 0
	rotuloTitulo.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	rotuloTitulo.Text = titulo
	rotuloTitulo.Parent = gui
end

local function CriarParte(nome, tamanho, cor, cframeBase, deslocamento)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.Color = cor
	parte.Material = Enum.Material.SmoothPlastic
	parte.Anchored = true
	parte.CanCollide = false
	parte.CFrame = cframeBase * CFrame.new(deslocamento)
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	return parte
end

local function CriarNPC(def)
	local ancora = Workspace:FindFirstChild(def.Ancora)
	local cframeBase
	if ancora ~= nil and ancora:IsA("BasePart") then
		cframeBase = ancora.CFrame
	else
		-- Âncora não encontrada: cria uma âncora simples na posição reserva.
		local parteAncora = Instance.new("Part")
		parteAncora.Name = def.Ancora
		parteAncora.Size = Vector3.new(4, 1, 4)
		parteAncora.Position = def.PosicaoReserva
		parteAncora.Anchored = true
		parteAncora.CanCollide = true
		parteAncora.Color = Color3.fromRGB(150, 150, 150)
		parteAncora.Material = Enum.Material.Slate
		parteAncora.Parent = Workspace
		cframeBase = CFrame.new(def.PosicaoReserva)
	end

	local modelo = Instance.new("Model")
	modelo.Name = def.Nome

	-- Corpo estilo R6, todo ancorado: os NPCs ficam parados no lugar.
	local raiz = CriarParte("HumanoidRootPart", Vector3.new(2, 2, 1), def.CorRoupa, cframeBase, Vector3.new(0, 3, 0))
	raiz.Parent = modelo
	modelo.PrimaryPart = raiz

	local torso = CriarParte("Torso", Vector3.new(2, 2, 1), def.CorRoupa, cframeBase, Vector3.new(0, 4, 0))
	torso.Parent = modelo

	local cabeca = CriarParte("Head", Vector3.new(1.4, 1.2, 1.2), def.CorPele, cframeBase, Vector3.new(0, 5.6, 0))
	cabeca.Parent = modelo

	local bracoEsq = CriarParte("Left Arm", Vector3.new(1, 2, 1), def.CorRoupa, cframeBase, Vector3.new(-1.5, 4, 0))
	bracoEsq.Parent = modelo
	local bracoDir = CriarParte("Right Arm", Vector3.new(1, 2, 1), def.CorRoupa, cframeBase, Vector3.new(1.5, 4, 0))
	bracoDir.Parent = modelo

	local pernaEsq = CriarParte("Left Leg", Vector3.new(1, 2, 1), def.CorCalca, cframeBase, Vector3.new(-0.5, 2, 0))
	pernaEsq.Parent = modelo
	local pernaDir = CriarParte("Right Leg", Vector3.new(1, 2, 1), def.CorCalca, cframeBase, Vector3.new(0.5, 2, 0))
	pernaDir.Parent = modelo

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = def.Nome
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = modelo

	CriarPlacaNome(modelo, cabeca, def.Nome, def.Titulo)

	-- ProximityPrompt: o cliente lê os atributos para saber o que abrir.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptNPC"
	prompt.ActionText = "Falar"
	prompt.ObjectText = def.Nome .. " - " .. def.Titulo
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Tipo", def.Tipo)
	prompt:SetAttribute("NPCId", def.Id)
	prompt:SetAttribute("LojaId", def.LojaId)
	prompt.Parent = raiz

	prompt.Triggered:Connect(function(player)
		local fala = NPCService.FalarComNPC(player, def.Id)
		Notificar(player, def.Nome .. ": " .. fala)
	end)

	modelo.Parent = Workspace
	return modelo
end

-- ============================================================================
-- Diálogo
-- ============================================================================

-- Devolve a próxima fala do NPC para o jogador (vai girando a lista) e avisa
-- o QuestService, via BindableEvent, que o jogador falou com o NPC.
function NPCService.FalarComNPC(player, npcId)
	local falas = DIALOGOS[npcId]
	if falas == nil or #falas == 0 then
		return "..."
	end
	local chave = player.UserId .. "_" .. npcId
	local indice = IndiceFala[chave] or 1
	local fala = falas[indice]
	indice = indice + 1
	if indice > #falas then
		indice = 1
	end
	IndiceFala[chave] = indice

	-- Avisa outros serviços (ex.: QuestService, quest "O Despertar").
	local eventoFala = ServerScriptService:FindFirstChild("EventoFalaNPC")
	if eventoFala ~= nil and eventoFala:IsA("BindableEvent") then
		pcall(function()
			eventoFala:Fire(player, npcId)
		end)
	end

	return fala
end

-- Devolve os dados de um NPC (nome, título, tipo, loja e falas) para o cliente.
function NPCService.ObterNPC(npcId)
	for _, def in ipairs(DEFINICOES_NPC) do
		if def.Id == npcId then
			return {
				Id = def.Id,
				Nome = def.Nome,
				Titulo = def.Titulo,
				Tipo = def.Tipo,
				LojaId = def.LojaId,
				Falas = DIALOGOS[npcId],
			}
		end
	end
	return nil
end

function NPCService.ObterTodosNPCs()
	local lista = {}
	for _, def in ipairs(DEFINICOES_NPC) do
		table.insert(lista, NPCService.ObterNPC(def.Id))
	end
	return lista
end

-- ============================================================================
-- Inicialização
-- ============================================================================

function NPCService.Init(remotes, dataService)
	Remotes = remotes
	DataService = dataService
	-- Se o Main chamar Init só com os remotes, busca o DataService vizinho.
	if DataService == nil then
		pcall(function()
			local modulo = script.Parent:FindFirstChild("DataService")
			if modulo ~= nil then
				DataService = require(modulo)
			end
		end)
	end

	-- BindableEvent para avisar outros serviços quando alguém fala com um NPC.
	if ServerScriptService:FindFirstChild("EventoFalaNPC") == nil then
		local eventoFala = Instance.new("BindableEvent")
		eventoFala.Name = "EventoFalaNPC"
		eventoFala.Parent = ServerScriptService
	end

	-- Cria os 5 NPCs nas âncoras do WorldBuilder.
	for _, def in ipairs(DEFINICOES_NPC) do
		local ok, erro = pcall(CriarNPC, def)
		if not ok then
			warn("[NPCService] Falha ao criar NPC " .. def.Id .. ": " .. tostring(erro))
		end
	end

	-- RF_FalarNPC: o cliente pede as falas de um NPC (npcId) e recebe a tabela
	-- com nome, título, tipo, loja e falas. O prompt do cliente usa o atributo
	-- Tipo para abrir loja/quest/troca; o diálogo usa esta função.
	local rfFalar = Remotes:FindFirstChild("RF_FalarNPC")
	if rfFalar ~= nil and rfFalar:IsA("RemoteFunction") then
		rfFalar.OnServerInvoke = function(player, npcId)
			if type(npcId) ~= "string" then
				return nil
			end
			return NPCService.ObterNPC(npcId)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		for chave, _ in pairs(IndiceFala) do
			if string.sub(chave, 1, string.len(tostring(player.UserId)) + 1) == tostring(player.UserId) .. "_" then
				IndiceFala[chave] = nil
			end
		end
	end)
end

return NPCService
