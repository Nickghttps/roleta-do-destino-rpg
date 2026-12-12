-- QuestService.lua
-- Onde vai no Studio: ServerScriptService/Services/QuestService.lua (ModuleScript)
-- O que faz: gerencia as quests do jogo em pt-BR: cadeia principal q1–q12,
-- cadeias de expansão q13–q40 (A Praga Goblin, O Selo Perdido, O Guardião
-- Congelado, A Maldição da Bruxa, A Chave do Dragão e A Torre do Poder) e as
-- 7 quests do cliente Q1–Q7. Conecta RF_AceitarQuest e RF_ConcluirQuest,
-- atualiza o progresso com abates (EventoAbate do CombatService), coletas
-- (pads de erva e cristal criados aqui e drops de Slime) e exploração
-- (verificação de posição a cada 5s).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local QuestService = {}

local Remotes = nil
local DataService = nil
local DadosLocais = {}

-- NPCs com quem cada jogador já falou (para a quest "Primeiros Passos",
-- que pede 3 NPCs diferentes). FalouCom[player] = { npcId = true, ... }.
local FalouCom = {}

-- AntiCheatService é carregado com preguiça (FindFirstChild + pcall),
-- para o QuestService não depender dele na hora de carregar: se ele
-- não existir, as recompensas são normais e o jogo não quebra.
local antiCheatServiceCache = nil

local function ObterAntiCheatService()
	if not antiCheatServiceCache then
		local modulo = script.Parent:FindFirstChild("AntiCheatService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				antiCheatServiceCache = servico
			end
		end
	end
	return antiCheatServiceCache
end

-- Devolve true quando o jogador está marcado (shadowban): não ganha
-- XP, ouro nem itens.
local function JogadorMarcado(player)
	local servico = ObterAntiCheatService()
	if servico and servico.EstaMarcado then
		local ok, resultado = pcall(servico.EstaMarcado, player)
		return ok and resultado == true
	end
	return false
end

-- Multiplicador da raridade do jogador (para o crescimento por nível):
-- lido de Raridades.PorNome com preguiça; 1.0 se não existir.
local raridadesCache = nil
local function MultiplicadorRaridade(nomeRaridade)
	if not raridadesCache then
		local ok, modulo = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Raridades"))
		end)
		if ok then
			raridadesCache = modulo
		end
	end
	if raridadesCache and raridadesCache.PorNome then
		local entrada = raridadesCache.PorNome[nomeRaridade]
		if entrada and entrada.Multiplicador then
			return entrada.Multiplicador
		end
	end
	return 1
end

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
	FalouCom[player] = nil
end)

-- ============================================================================
-- Inventário e XP
-- ============================================================================

local function AdicionarItem(dados, itemId, qtd)
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + qtd
			return
		end
	end
	table.insert(dados.Inventario, {Id = itemId, Qtd = qtd})
end

-- Soma XP e sobe de nível quando passa do limite (100 XP por nível atual).
-- A cada nível: +20 VidaMax, +10 ManaMax, +3 Dano, +1 Defesa, vida e mana cheias.
-- XP de quest (mesma regra do CombatService.GanharXP): +15 VidaMax,
-- +5 ManaMax, +2 Dano, +1 Defesa por nível, somados na base e
-- multiplicados pela raridade do jogador, com recálculo do Poder pela
-- fórmula do contrato. "player" é opcional: sem ele, usa o caminho
-- direto (sem recálculo pela base).
local function DarXP(dados, quantidade, player)
	dados.XP = dados.XP + quantidade
	local subiu = false
	while dados.XP >= dados.Nivel * 100 do
		dados.XP = dados.XP - dados.Nivel * 100
		dados.Nivel = dados.Nivel + 1
		local mult = MultiplicadorRaridade(dados.Raridade)
		if DataService ~= nil and DataService.GarantirAtributosBase ~= nil and DataService.RecalcularAtributos ~= nil and player ~= nil then
			DataService.GarantirAtributosBase(dados)
			local base = dados.AtributosBase
			base.VidaMax = base.VidaMax + 15 * mult
			base.ManaMax = base.ManaMax + 5 * mult
			base.Dano = base.Dano + 2 * mult
			base.Defesa = base.Defesa + 1 * mult
			DataService.RecalcularAtributos(dados, player.UserId)
		else
			dados.Atributos.VidaMax = dados.Atributos.VidaMax + 15 * mult
			dados.Atributos.ManaMax = dados.Atributos.ManaMax + 5 * mult
			dados.Atributos.Dano = dados.Atributos.Dano + 2 * mult
			dados.Atributos.Defesa = dados.Atributos.Defesa + 1 * mult
			dados.Poder = math.floor(dados.Atributos.VidaMax / 10 + dados.Atributos.Dano * 3 + dados.Atributos.Defesa * 2 + dados.Atributos.Velocidade + dados.Atributos.Sorte * 2 + 0.5)
		end
		dados.Atributos.Vida = dados.Atributos.VidaMax
		dados.Atributos.Mana = dados.Atributos.ManaMax
		subiu = true
	end
	return subiu
end

-- ============================================================================
-- Regiões de exploração (centros reais do WorldBuilder; o chão de cada zona
-- tem 170 studs de diâmetro, então o raio 80 fica dentro da zona).
-- Floresta: (0, 0, -200). Deserto: (250, 0, -100).
-- Montanha de Gelo: (-250, 0, -100). Pântano: (0, 0, 250).
-- Vulcão: (250, 0, 200).
local REGIAO_FLORESTA = {Centro = Vector3.new(0, 10, -200), Raio = 80}
local REGIAO_DESERTO = {Centro = Vector3.new(250, 10, -100), Raio = 80}
local REGIAO_GELO = {Centro = Vector3.new(-250, 10, -100), Raio = 80}
local REGIAO_PANTANO = {Centro = Vector3.new(0, 10, 250), Raio = 80}
local REGIAO_VULCAO = {Centro = Vector3.new(250, 10, 200), Raio = 80}

local function EstaNaRegiao(player, regiao)
	local personagem = player.Character
	if personagem == nil then
		return false
	end
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if raiz == nil then
		return false
	end
	local pos = raiz.Position
	local dx = pos.X - regiao.Centro.X
	local dz = pos.Z - regiao.Centro.Z
	return (dx * dx + dz * dz) <= (regiao.Raio * regiao.Raio)
end

-- ============================================================================
-- Definição das quests
-- ============================================================================
-- Tipo: "falar" (fale com um NPC; Alvo "qualquer" conta NPCs diferentes),
-- "abate" (mate N inimigos), "chefe" (derrote o chefe), "coleta" (junte N do
-- item), "explorar" (chegue à região), "nivel" (alcance o nível; o número
-- vem do Alvo, ex.: "nivel25") e "dungeon" (conclua uma dungeon; Alvo
-- "qualquer" vale qualquer uma).
-- PreRequisito é a quest anterior da cadeia (a história segue em ordem:
-- q1–q12, depois as cadeias de expansão q13–q40).

local QUESTS = {
	{
		Id = "q1",
		Nome = "O Despertar",
		Descricao = "Fale com o Elder Maro na praça para começar sua jornada.",
		Tipo = "falar",
		Alvo = "maro",
		Quantidade = 1,
		Recompensa = {Ouro = 50, XP = 0, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "q2",
		Nome = "Praga Verde",
		Descricao = "Derrote 5 Slimes Verdes que infestam a Floresta.",
		Tipo = "abate",
		Alvo = "slime_verde",
		Quantidade = 5,
		Recompensa = {Ouro = 100, XP = 80, Item = nil, Titulo = nil},
		PreRequisito = "q1",
	},
	{
		Id = "q3",
		Nome = "Ervas Medicinais",
		Descricao = "Colete 5 Ervas de Cura na Floresta. Slimes Verdes também podem deixar ervas cair.",
		Tipo = "coleta",
		Alvo = "erva_cura",
		Quantidade = 5,
		Recompensa = {Ouro = 80, XP = 100, Item = nil, Titulo = nil},
		PreRequisito = "q2",
	},
	{
		Id = "q4",
		Nome = "Rumo ao Deserto",
		Descricao = "Explore o mundo e chegue até o Deserto.",
		Tipo = "explorar",
		Alvo = "deserto",
		Quantidade = 1,
		Recompensa = {Ouro = 150, XP = 150, Item = nil, Titulo = nil},
		PreRequisito = "q3",
	},
	{
		Id = "q5",
		Nome = "Ferrão no Deserto",
		Descricao = "Derrote 8 Escorpiões no Deserto.",
		Tipo = "abate",
		Alvo = "escorpiao",
		Quantidade = 8,
		Recompensa = {Ouro = 200, XP = 200, Item = nil, Titulo = nil},
		PreRequisito = "q4",
	},
	{
		Id = "q6",
		Nome = "O Rei Goblin",
		Descricao = "Entre na Caverna dos Goblins e derrote o Rei Goblin.",
		Tipo = "chefe",
		Alvo = "rei_goblin",
		Quantidade = 1,
		Recompensa = {Ouro = 500, XP = 0, Item = "espada_aco", Titulo = nil},
		PreRequisito = "q5",
	},
	{
		Id = "q7",
		Nome = "Coração de Gelo",
		Descricao = "Colete 10 Cristais de Gelo na Montanha.",
		Tipo = "coleta",
		Alvo = "cristal_gelo",
		Quantidade = 10,
		Recompensa = {Ouro = 300, XP = 250, Item = nil, Titulo = nil},
		PreRequisito = "q6",
	},
	{
		Id = "q8",
		Nome = "Pântano Assombrado",
		Descricao = "Derrote 10 Mortos-vivos no Pântano.",
		Tipo = "abate",
		Alvo = "morto_vivo",
		Quantidade = 10,
		Recompensa = {Ouro = 400, XP = 350, Item = nil, Titulo = nil},
		PreRequisito = "q7",
	},
	{
		Id = "q9",
		Nome = "Caminho de Fogo",
		Descricao = "Explore o mundo e chegue até o Vulcão.",
		Tipo = "explorar",
		Alvo = "vulcao",
		Quantidade = 1,
		Recompensa = {Ouro = 500, XP = 400, Item = nil, Titulo = nil},
		PreRequisito = "q8",
	},
	{
		Id = "q10",
		Nome = "O Dragão Ancião",
		Descricao = "Entre no Covil do Dragão e derrote o Dragão Ancião.",
		Tipo = "chefe",
		Alvo = "dragao_anciao",
		Quantidade = 1,
		Recompensa = {Ouro = 1500, XP = 0, Item = "armadura_dragao", Titulo = nil},
		PreRequisito = "q9",
	},
	{
		Id = "q11",
		Nome = "Escamas Lendárias",
		Descricao = "Colete 5 Escamas de Dragão derrotando dragões no Covil do Dragão.",
		Tipo = "coleta",
		Alvo = "escama_dragao",
		Quantidade = 5,
		Recompensa = {Ouro = 800, XP = 600, Item = nil, Titulo = nil},
		PreRequisito = "q10",
	},
	{
		Id = "q12",
		Nome = "Lenda Viva",
		Descricao = "Alcance o nível 20 e prove que você é uma lenda viva.",
		Tipo = "nivel",
		Alvo = "nivel20",
		Quantidade = 1,
		Recompensa = {Ouro = 2000, XP = 0, Item = nil, Titulo = "Lenda Viva"},
		PreRequisito = "q11",
	},
	-- Cadeia "A Praga Goblin" (Floresta, q13–q17): goblins a serviço de
	-- Malachar ameaçam a vila; termina expulsando o bando goblin.
	{
		Id = "q13",
		Nome = "A Praga Goblin",
		Descricao = "O Elder Maro avisa: goblins a serviço de Malachar rondam a Floresta e ameaçam a vila. Fale com ele e descubra o que fazer.",
		Tipo = "falar",
		Alvo = "maro",
		Quantidade = 1,
		Recompensa = {Ouro = 150, XP = 100, Item = nil, Titulo = nil},
		PreRequisito = "q12",
	},
	{
		Id = "q14",
		Nome = "Lobos da Sombra",
		Descricao = "Derrote 8 Lobos Cinzentos corrompidos pela magia de Malachar na Floresta.",
		Tipo = "abate",
		Alvo = "lobo_cinzento",
		Quantidade = 8,
		Recompensa = {Ouro = 200, XP = 150, Item = nil, Titulo = nil},
		PreRequisito = "q13",
	},
	{
		Id = "q15",
		Nome = "A Praga se Espalha",
		Descricao = "Derrote 10 Slimes Verdes que se multiplicam na Floresta sob a sombra de Malachar.",
		Tipo = "abate",
		Alvo = "slime_verde",
		Quantidade = 10,
		Recompensa = {Ouro = 250, XP = 200, Item = nil, Titulo = nil},
		PreRequisito = "q14",
	},
	{
		Id = "q16",
		Nome = "A Caverna dos Goblins",
		Descricao = "Entre na Caverna dos Goblins e limpe o ninho do bando que ameaça a vila.",
		Tipo = "dungeon",
		Alvo = "caverna",
		Quantidade = 1,
		Recompensa = {Ouro = 400, XP = 300, Item = nil, Titulo = nil},
		PreRequisito = "q15",
	},
	{
		Id = "q17",
		Nome = "Expulsar o Bando",
		Descricao = "Derrote o Rei Goblin e expulse o bando goblin da Floresta de uma vez por todas.",
		Tipo = "chefe",
		Alvo = "rei_goblin",
		Quantidade = 1,
		Recompensa = {Ouro = 600, XP = 400, Item = "espada_ferro", Titulo = nil},
		PreRequisito = "q16",
	},
	-- Cadeia "O Selo Perdido" (Deserto, q18–q22): o selo do Templo Perdido
	-- está quebrando e a magia sombria vaza por ele; termina restaurando o selo.
	{
		Id = "q18",
		Nome = "O Selo Perdido",
		Descricao = "Lia sente o selo do Templo Perdido rachando no Deserto. Fale com ela e descubra como impedir que a magia de Malachar escape.",
		Tipo = "falar",
		Alvo = "lia",
		Quantidade = 1,
		Recompensa = {Ouro = 500, XP = 250, Item = nil, Titulo = nil},
		PreRequisito = "q17",
	},
	{
		Id = "q19",
		Nome = "Ferrões na Areia",
		Descricao = "Derrote 10 Escorpiões que guardam o caminho do Templo Perdido no Deserto.",
		Tipo = "abate",
		Alvo = "escorpiao",
		Quantidade = 10,
		Recompensa = {Ouro = 600, XP = 300, Item = nil, Titulo = nil},
		PreRequisito = "q18",
	},
	{
		Id = "q20",
		Nome = "Os Mortos do Deserto",
		Descricao = "Derrote 10 Múmias despertadas pela magia sombria que vaza do selo quebrado.",
		Tipo = "abate",
		Alvo = "mumia",
		Quantidade = 10,
		Recompensa = {Ouro = 700, XP = 350, Item = nil, Titulo = nil},
		PreRequisito = "q19",
	},
	{
		Id = "q21",
		Nome = "O Guardião Corrompido",
		Descricao = "Derrote o Guardião do Templo, corrompido pela magia de Malachar que vaza do selo.",
		Tipo = "chefe",
		Alvo = "guardiao_templo",
		Quantidade = 1,
		Recompensa = {Ouro = 1000, XP = 500, Item = "cajado_arcano", Titulo = nil},
		PreRequisito = "q20",
	},
	{
		Id = "q22",
		Nome = "Restaurar o Selo",
		Descricao = "Complete o Templo Perdido e restaure o selo que segura a magia de Malachar no Deserto.",
		Tipo = "dungeon",
		Alvo = "templo",
		Quantidade = 1,
		Recompensa = {Ouro = 1200, XP = 600, Item = nil, Titulo = nil},
		PreRequisito = "q21",
	},
	-- Cadeia "O Guardião Congelado" (Montanha de Gelo, q23–q27): o guardião
	-- da montanha foi congelado por magia sombria; termina libertando-o.
	{
		Id = "q23",
		Nome = "O Guardião Congelado",
		Descricao = "Lia descobriu: o guardião da Montanha de Gelo foi congelado por magia sombria. Fale com ela e aprenda como libertá-lo.",
		Tipo = "falar",
		Alvo = "lia",
		Quantidade = 1,
		Recompensa = {Ouro = 800, XP = 400, Item = nil, Titulo = nil},
		PreRequisito = "q22",
	},
	{
		Id = "q24",
		Nome = "Golems de Gelo",
		Descricao = "Derrote 10 Golems de Gelo que bloqueiam o caminho até o guardião congelado.",
		Tipo = "abate",
		Alvo = "golem_gelo",
		Quantidade = 10,
		Recompensa = {Ouro = 900, XP = 450, Item = nil, Titulo = nil},
		PreRequisito = "q23",
	},
	{
		Id = "q25",
		Nome = "Lobos da Nevasca",
		Descricao = "Derrote 10 Lobos Brancos que rondam a Montanha de Gelo sob a magia sombria.",
		Tipo = "abate",
		Alvo = "lobo_branco",
		Quantidade = 10,
		Recompensa = {Ouro = 1000, XP = 500, Item = nil, Titulo = nil},
		PreRequisito = "q24",
	},
	{
		Id = "q26",
		Nome = "Cristais para o Ritual",
		Descricao = "Colete 12 Cristais de Gelo na Montanha para o ritual que vai descongelar o guardião.",
		Tipo = "coleta",
		Alvo = "cristal_gelo",
		Quantidade = 12,
		Recompensa = {Ouro = 1200, XP = 600, Item = nil, Titulo = nil},
		PreRequisito = "q25",
	},
	{
		Id = "q27",
		Nome = "Libertar o Guardião",
		Descricao = "Chegue ao coração da Montanha de Gelo e liberte o guardião congelado pela magia sombria de Malachar.",
		Tipo = "explorar",
		Alvo = "gelo",
		Quantidade = 1,
		Recompensa = {Ouro = 1800, XP = 800, Item = "amuleto_vida", Titulo = nil},
		PreRequisito = "q26",
	},
	-- Cadeia "A Maldição da Bruxa" (Pântano, q28–q32): a bruxa do pântano
	-- amaldiçoou a região; termina quebrando a maldição.
	{
		Id = "q28",
		Nome = "A Maldição da Bruxa",
		Descricao = "Zé do Escambo sabe dos segredos do Pântano: a bruxa amaldiçoou a região inteira. Fale com ele e descubra como quebrar a maldição.",
		Tipo = "falar",
		Alvo = "ze",
		Quantidade = 1,
		Recompensa = {Ouro = 1000, XP = 500, Item = nil, Titulo = nil},
		PreRequisito = "q27",
	},
	{
		Id = "q29",
		Nome = "Mortos do Pântano",
		Descricao = "Derrote 12 Mortos-vivos que vagam pelo Pântano sob a maldição da bruxa.",
		Tipo = "abate",
		Alvo = "morto_vivo",
		Quantidade = 12,
		Recompensa = {Ouro = 1200, XP = 600, Item = nil, Titulo = nil},
		PreRequisito = "q28",
	},
	{
		Id = "q30",
		Nome = "Servas da Bruxa",
		Descricao = "Derrote 8 Bruxas do Pântano, servas daquela que amaldiçoou a região.",
		Tipo = "abate",
		Alvo = "bruxa_pantano",
		Quantidade = 8,
		Recompensa = {Ouro = 1400, XP = 700, Item = nil, Titulo = nil},
		PreRequisito = "q29",
	},
	{
		Id = "q31",
		Nome = "O Coração do Pântano",
		Descricao = "Entre no coração do Pântano Sombrio, onde a maldição é mais forte, e resista à magia da bruxa.",
		Tipo = "explorar",
		Alvo = "pantano",
		Quantidade = 1,
		Recompensa = {Ouro = 1600, XP = 800, Item = nil, Titulo = nil},
		PreRequisito = "q30",
	},
	{
		Id = "q32",
		Nome = "Quebrar a Maldição",
		Descricao = "Derrote a Bruxa do Pântano, a fonte da maldição, e liberte a região da sombra de Malachar.",
		Tipo = "chefe",
		Alvo = "bruxa_pantano",
		Quantidade = 1,
		Recompensa = {Ouro = 2500, XP = 1000, Item = "adagas_veneno", Titulo = nil},
		PreRequisito = "q31",
	},
	-- Cadeia "A Chave do Dragão" (Vulcão, q33–q37): o Dragão Ancião guarda
	-- a chave da Torre do Poder; termina conseguindo a chave.
	{
		Id = "q33",
		Nome = "A Chave do Dragão",
		Descricao = "O Elder Maro revela: o Dragão Ancião guarda a chave da Torre do Poder. Só quem provar seu valor diante dele recebe a chave. Fale com Maro e prepare-se.",
		Tipo = "falar",
		Alvo = "maro",
		Quantidade = 1,
		Recompensa = {Ouro = 1500, XP = 700, Item = nil, Titulo = nil},
		PreRequisito = "q32",
	},
	{
		Id = "q34",
		Nome = "Demônios de Lava",
		Descricao = "Derrote 10 Demônios de Lava que guardam o caminho do Covil do Dragão no Vulcão.",
		Tipo = "abate",
		Alvo = "demonio_lava",
		Quantidade = 10,
		Recompensa = {Ouro = 1800, XP = 800, Item = nil, Titulo = nil},
		PreRequisito = "q33",
	},
	{
		Id = "q35",
		Nome = "Golems de Magma",
		Descricao = "Derrote 8 Golems de Magma que protegem a entrada do Covil do Dragão.",
		Tipo = "abate",
		Alvo = "golem_magma",
		Quantidade = 8,
		Recompensa = {Ouro = 2000, XP = 900, Item = nil, Titulo = nil},
		PreRequisito = "q34",
	},
	{
		Id = "q36",
		Nome = "O Covil do Dragão",
		Descricao = "Entre no Covil do Dragão e sobreviva às chamas para chegar diante do Dragão Ancião.",
		Tipo = "dungeon",
		Alvo = "dragao",
		Quantidade = 1,
		Recompensa = {Ouro = 2500, XP = 1000, Item = nil, Titulo = nil},
		PreRequisito = "q35",
	},
	{
		Id = "q37",
		Nome = "A Chave da Torre",
		Descricao = "Derrote o Dragão Ancião e receba dele a chave da Torre do Poder, guardada há cem anos.",
		Tipo = "chefe",
		Alvo = "dragao_anciao",
		Quantidade = 1,
		Recompensa = {Ouro = 3000, XP = 1200, Item = nil, Titulo = nil},
		PreRequisito = "q36",
	},
	-- Cadeia final "A Torre do Poder" (q38–q40): subir no ranking, entrar
	-- na torre e derrotar o Rei Sombrio Malachar.
	{
		Id = "q38",
		Nome = "Subir no Ranking",
		Descricao = "Alcance o nível 25 e mostre que seu nome pertence ao topo do Quadro do Ranking, entre os mais fortes de Aethelgard.",
		Tipo = "nivel",
		Alvo = "nivel25",
		Quantidade = 1,
		Recompensa = {Ouro = 3000, XP = 1500, Item = nil, Titulo = nil},
		PreRequisito = "q37",
	},
	{
		Id = "q39",
		Nome = "A Porta da Torre",
		Descricao = "Leve a chave ao Elder Maro e abra o portão da Torre do Poder, tomada por Malachar há cem anos.",
		Tipo = "falar",
		Alvo = "maro",
		Quantidade = 1,
		Recompensa = {Ouro = 2500, XP = 1000, Item = nil, Titulo = nil},
		PreRequisito = "q38",
	},
	{
		Id = "q40",
		Nome = "A Lenda Viva",
		Descricao = "Derrote o Rei Sombrio Malachar no topo da Torre do Poder, liberte Aethelgard e torne-se a Lenda Viva no topo do ranking.",
		Tipo = "chefe",
		Alvo = "rei_sombrio",
		Quantidade = 1,
		Recompensa = {Ouro = 5000, XP = 0, Item = "espada_dragao", Titulo = "Lenda Viva"},
		PreRequisito = "q39",
	},
	-- Quests do cliente (QuestUI): mesma cadeia de ideias, com os ids que a
	-- interface já usa. Sem pré-requisito entre elas.
	{
		Id = "Q1_PrimeirosPassos",
		Nome = "Primeiros Passos",
		Descricao = "Fale com 3 NPCs da vila e aprenda como o mundo funciona.",
		Tipo = "falar",
		Alvo = "qualquer",
		Quantidade = 3,
		Recompensa = {Ouro = 50, XP = 50, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q2_CacaSlimes",
		Nome = "Caça aos Slimes",
		Descricao = "Derrote 5 slimes nos arredores da vila.",
		Tipo = "abate",
		Alvo = "slime_verde",
		Quantidade = 5,
		Recompensa = {Ouro = 80, XP = 80, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q3_ColetaErvas",
		Nome = "Coleta de Ervas",
		Descricao = "Colete 8 ervas medicinais no campo.",
		Tipo = "coleta",
		Alvo = "erva_cura",
		Quantidade = 8,
		Recompensa = {Ouro = 60, XP = 70, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q4_MasmorraIniciante",
		Nome = "A Masmorra Iniciante",
		Descricao = "Complete a Masmorra Iniciante uma vez.",
		Tipo = "dungeon",
		Alvo = "qualquer",
		Quantidade = 1,
		Recompensa = {Ouro = 150, XP = 150, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q5_CacaLobos",
		Nome = "Caça aos Lobos",
		Descricao = "Derrote 10 lobos da floresta.",
		Tipo = "abate",
		Alvo = "lobo_cinzento",
		Quantidade = 10,
		Recompensa = {Ouro = 200, XP = 200, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q6_TesouroPerdido",
		Nome = "O Tesouro Perdido",
		Descricao = "Encontre o baú do tesouro escondido na caverna.",
		Tipo = "dungeon",
		Alvo = "caverna",
		Quantidade = 1,
		Recompensa = {Ouro = 300, XP = 250, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
	{
		Id = "Q7_GuardiaoFloresta",
		Nome = "O Guardião da Floresta",
		Descricao = "Derrote o Guardião da Floresta, o chefe da dungeon da floresta.",
		Tipo = "chefe",
		Alvo = "rei_goblin",
		Quantidade = 1,
		Recompensa = {Ouro = 500, XP = 400, Item = nil, Titulo = nil},
		PreRequisito = nil,
	},
}

local function ObterQuest(questId)
	for _, quest in ipairs(QUESTS) do
		if quest.Id == questId then
			return quest
		end
	end
	return nil
end

local function QuestConcluida(dados, questId)
	for _, id in ipairs(dados.QuestsConcluidas) do
		if id == questId then
			return true
		end
	end
	return false
end

local function QuestAtiva(dados, questId)
	for _, ativa in ipairs(dados.QuestsAtivas) do
		if ativa.Id == questId then
			return ativa
		end
	end
	return nil
end

-- Soma progresso numa quest ativa e avisa quando ela fica pronta para concluir.
local function SomarProgresso(player, dados, questId, quantidade)
	local ativa = QuestAtiva(dados, questId)
	if ativa == nil then
		return
	end
	local quest = ObterQuest(questId)
	if quest == nil then
		return
	end
	if ativa.Progresso >= quest.Quantidade then
		return
	end
	ativa.Progresso = ativa.Progresso + quantidade
	if ativa.Progresso > quest.Quantidade then
		ativa.Progresso = quest.Quantidade
	end
	if ativa.Progresso >= quest.Quantidade then
		Notificar(player, "Quest pronta para concluir: " .. quest.Nome .. "! Volte ao Elder Maro.")
	else
		Notificar(player, quest.Nome .. ": " .. tostring(ativa.Progresso) .. "/" .. tostring(quest.Quantidade))
	end
	EnviarDados(player)
end

-- ============================================================================
-- Registro de progresso (funções públicas, usadas por outros serviços)
-- ============================================================================

-- Chamado quando o jogador abate um inimigo (via EventoAbate do CombatService).
function QuestService.RegistrarAbate(player, inimigoId)
	if player == nil or type(inimigoId) ~= "string" then
		return
	end
	local dados = ObterDados(player)

	-- Slimes Verdes deixam erva cair: 50% de chance de ganhar 1 Erva de Cura,
	-- que também conta para a quest "Ervas Medicinais". Jogador marcado
	-- (shadowban) não recebe o item, mas o progresso da quest continua.
	local marcado = JogadorMarcado(player)
	if inimigoId == "slime_verde" then
		if not marcado and math.random() <= 0.5 then
			AdicionarItem(dados, "erva_cura", 1)
			Notificar(player, "O Slime deixou cair 1 Erva de Cura!")
			QuestService.RegistrarColeta(player, "erva_cura")
		end
	end

	-- O Dragão Ancião deixa 2 escamas cair: conta para "Escamas Lendárias".
	if inimigoId == "dragao_anciao" then
		if not marcado then
			AdicionarItem(dados, "escama_dragao", 2)
			Notificar(player, "Você coletou 2 Escamas de Dragão!")
		end
		QuestService.RegistrarColeta(player, "escama_dragao")
		QuestService.RegistrarColeta(player, "escama_dragao")
	end

	-- Progresso de quests de abate e de chefe.
	for _, quest in ipairs(QUESTS) do
		if (quest.Tipo == "abate" or quest.Tipo == "chefe") and quest.Alvo == inimigoId then
			SomarProgresso(player, dados, quest.Id, 1)
		end
	end
	SalvarDados(player, dados)
end

-- Chamado quando o jogador coleta um item (pads de coleta, drops, loot).
-- Só atualiza o progresso; quem chama é responsável por dar o item.
function QuestService.RegistrarColeta(player, itemId)
	if player == nil or type(itemId) ~= "string" then
		return
	end
	local dados = ObterDados(player)
	for _, quest in ipairs(QUESTS) do
		if quest.Tipo == "coleta" and quest.Alvo == itemId then
			SomarProgresso(player, dados, quest.Id, 1)
		end
	end
	SalvarDados(player, dados)
end

-- Chamado quando o jogador fala com um NPC (via EventoFalaNPC do NPCService).
-- Quests com Alvo "qualquer" contam NPCs diferentes (ex.: "Primeiros Passos").
function QuestService.RegistrarFala(player, npcId)
	if player == nil or type(npcId) ~= "string" then
		return
	end
	local dados = ObterDados(player)
	for _, quest in ipairs(QUESTS) do
		if quest.Tipo == "falar" and quest.Alvo == npcId then
			SomarProgresso(player, dados, quest.Id, 1)
		elseif quest.Tipo == "falar" and quest.Alvo == "qualquer" then
			local falados = FalouCom[player]
			if falados == nil then
				falados = {}
				FalouCom[player] = falados
			end
			if falados[npcId] == nil then
				falados[npcId] = true
				SomarProgresso(player, dados, quest.Id, 1)
			end
		end
	end
	SalvarDados(player, dados)
end

-- Chamado quando o jogador conclui uma dungeon (via EventoDungeonConcluida
-- do DungeonService). Alvo "qualquer" vale para qualquer dungeon.
function QuestService.RegistrarDungeonConcluida(player, dungeonId)
	if player == nil or type(dungeonId) ~= "string" then
		return
	end
	local dados = ObterDados(player)
	for _, quest in ipairs(QUESTS) do
		if quest.Tipo == "dungeon" and (quest.Alvo == "qualquer" or quest.Alvo == dungeonId) then
			SomarProgresso(player, dados, quest.Id, 1)
		end
	end
	SalvarDados(player, dados)
end

-- ============================================================================
-- Aceitar e concluir quests
-- ============================================================================

function QuestService.AceitarQuest(player, questId)
	if type(questId) ~= "string" then
		return {Sucesso = false, Mensagem = "Quest inválida."}
	end
	local quest = ObterQuest(questId)
	if quest == nil then
		return {Sucesso = false, Mensagem = "Essa quest não existe."}
	end
	local dados = ObterDados(player)
	if QuestConcluida(dados, questId) then
		return {Sucesso = false, Mensagem = "Você já concluiu essa quest."}
	end
	if QuestAtiva(dados, questId) ~= nil then
		return {Sucesso = false, Mensagem = "Você já está fazendo essa quest."}
	end
	if quest.PreRequisito ~= nil and not QuestConcluida(dados, quest.PreRequisito) then
		local anterior = ObterQuest(quest.PreRequisito)
		local nomeAnterior = "a quest anterior"
		if anterior ~= nil then
			nomeAnterior = '"' .. anterior.Nome .. '"'
		end
		return {Sucesso = false, Mensagem = "Você precisa concluir " .. nomeAnterior .. " primeiro."}
	end
	table.insert(dados.QuestsAtivas, {Id = questId, Progresso = 0})
	EnviarDados(player)
	Notificar(player, "Nova quest: " .. quest.Nome .. " — " .. quest.Descricao)
	return {Sucesso = true, Mensagem = "Quest aceita: " .. quest.Nome}
end

function QuestService.ConcluirQuest(player, questId)
	if type(questId) ~= "string" then
		return {Sucesso = false, Mensagem = "Quest inválida."}
	end
	local quest = ObterQuest(questId)
	if quest == nil then
		return {Sucesso = false, Mensagem = "Essa quest não existe."}
	end
	local dados = ObterDados(player)
	local ativa = QuestAtiva(dados, questId)
	if ativa == nil then
		return {Sucesso = false, Mensagem = "Você não está fazendo essa quest."}
	end
	if ativa.Progresso < quest.Quantidade then
		return {Sucesso = false, Mensagem = "Quest incompleta: " .. tostring(ativa.Progresso) .. "/" .. tostring(quest.Quantidade) .. "."}
	end

	-- Remove das ativas e marca como concluída.
	for indice, entrada in ipairs(dados.QuestsAtivas) do
		if entrada.Id == questId then
			table.remove(dados.QuestsAtivas, indice)
			break
		end
	end
	table.insert(dados.QuestsConcluidas, questId)

	-- Recompensas. Jogador marcado (shadowban) conclui a quest, mas não
	-- recebe ouro, XP nem item. O título continua sendo dado (não é farm).
	local marcado = JogadorMarcado(player)
	local partes = {}
	if quest.Recompensa.Ouro > 0 and not marcado then
		dados.Ouro = dados.Ouro + quest.Recompensa.Ouro
		table.insert(partes, tostring(quest.Recompensa.Ouro) .. " de ouro")
	end
	if quest.Recompensa.XP > 0 and not marcado then
		local subiu = DarXP(dados, quest.Recompensa.XP, player)
		table.insert(partes, tostring(quest.Recompensa.XP) .. " de XP")
		if subiu then
			Notificar(player, "Você subiu para o nível " .. tostring(dados.Nivel) .. "!")
		end
	end
	if quest.Recompensa.Item ~= nil and not marcado then
		AdicionarItem(dados, quest.Recompensa.Item, 1)
		table.insert(partes, "1x " .. quest.Recompensa.Item)
	end
	if quest.Recompensa.Titulo ~= nil then
		dados.Titulo = quest.Recompensa.Titulo
		table.insert(partes, "título '" .. quest.Recompensa.Titulo .. "'")
	end

	EnviarDados(player)
	local textoRecompensa = table.concat(partes, ", ")
	Notificar(player, "Quest concluída: " .. quest.Nome .. "! Recompensa: " .. textoRecompensa .. ".")
	return {Sucesso = true, Mensagem = "Quest concluída: " .. quest.Nome .. "! Recompensa: " .. textoRecompensa .. "."}
end

-- Devolve a lista de quests com o estado do jogador, para o cliente montar o quadro.
function QuestService.ObterQuests(player)
	local dados = ObterDados(player)
	local lista = {}
	for _, quest in ipairs(QUESTS) do
		local estado = "disponivel"
		local progresso = 0
		if QuestConcluida(dados, quest.Id) then
			estado = "concluida"
			progresso = quest.Quantidade
		else
			local ativa = QuestAtiva(dados, quest.Id)
			if ativa ~= nil then
				estado = "ativa"
				progresso = ativa.Progresso
			elseif quest.PreRequisito ~= nil and not QuestConcluida(dados, quest.PreRequisito) then
				estado = "bloqueada"
			end
		end
		table.insert(lista, {
			Id = quest.Id,
			Nome = quest.Nome,
			Descricao = quest.Descricao,
			Tipo = quest.Tipo,
			Quantidade = quest.Quantidade,
			Progresso = progresso,
			Estado = estado,
			Recompensa = quest.Recompensa,
		})
	end
	return lista
end

-- ============================================================================
-- Pads de coleta (ervas na Floresta, cristais na Montanha)
-- ============================================================================

local function EncontrarChao(x, z)
	local origem = Vector3.new(x, 300, z)
	local direcao = Vector3.new(0, -600, 0)
	local resultado = Workspace:Raycast(origem, direcao)
	if resultado ~= nil then
		return resultado.Position.Y
	end
	return 10
end

local function CriarPadColeta(nome, itemId, posicaoXZ, cor)
	local y = EncontrarChao(posicaoXZ.X, posicaoXZ.Z)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = Vector3.new(2, 1, 2)
	parte.Position = Vector3.new(posicaoXZ.X, y + 0.5, posicaoXZ.Z)
	parte.Color = cor
	parte.Material = Enum.Material.Neon
	parte.Anchored = true
	parte.CanCollide = false
	parte.Parent = Workspace

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptColeta"
	if itemId == "erva_cura" then
		prompt.ActionText = "Coletar"
		prompt.ObjectText = "Erva de Cura"
	else
		prompt.ActionText = "Coletar"
		prompt.ObjectText = "Cristal de Gelo"
	end
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = parte

	prompt.Triggered:Connect(function(player)
		if not prompt.Enabled then
			return
		end
		prompt.Enabled = false
		parte.Transparency = 1
		local dados = ObterDados(player)
		AdicionarItem(dados, itemId, 1)
		SalvarDados(player, dados)
		QuestService.RegistrarColeta(player, itemId)
		EnviarDados(player)
		if itemId == "erva_cura" then
			Notificar(player, "Você coletou 1 Erva de Cura!")
		else
			Notificar(player, "Você coletou 1 Cristal de Gelo!")
		end
		-- O pad some por 30 segundos e depois volta.
		task.delay(30, function()
			parte.Transparency = 0
			prompt.Enabled = true
		end)
	end)
end

local function CriarPadsColeta()
	-- Ervas na Floresta Verde (centro 0, 0, -200); cristais na Montanha de
	-- Gelo (centro -250, 0, -100). Posições dentro das zonas do WorldBuilder.
	local ervas = {
		Vector2.new(-35, -185),
		Vector2.new(30, -220),
		Vector2.new(-20, -240),
		Vector2.new(45, -175),
		Vector2.new(-50, -210),
		Vector2.new(15, -160),
	}
	for indice, pos in ipairs(ervas) do
		CriarPadColeta("Coleta_Erva_" .. tostring(indice), "erva_cura", pos, Color3.fromRGB(60, 200, 80))
	end
	local cristais = {
		Vector2.new(-280, -80),
		Vector2.new(-220, -120),
		Vector2.new(-260, -140),
		Vector2.new(-230, -70),
		Vector2.new(-285, -115),
		Vector2.new(-240, -130),
	}
	for indice, pos in ipairs(cristais) do
		CriarPadColeta("Coleta_Cristal_" .. tostring(indice), "cristal_gelo", pos, Color3.fromRGB(120, 220, 255))
	end
end

-- ============================================================================
-- Verificação periódica: exploração e nível
-- ============================================================================

local function VerificarExploracaoENivel()
	for _, player in ipairs(Players:GetPlayers()) do
		local dados = ObterDados(player)
		local mudou = false
		for _, quest in ipairs(QUESTS) do
			local ativa = QuestAtiva(dados, quest.Id)
			if ativa ~= nil and ativa.Progresso < quest.Quantidade then
				if quest.Tipo == "explorar" then
					local regiao = nil
					if quest.Alvo == "floresta" then
						regiao = REGIAO_FLORESTA
					elseif quest.Alvo == "deserto" then
						regiao = REGIAO_DESERTO
					elseif quest.Alvo == "gelo" then
						regiao = REGIAO_GELO
					elseif quest.Alvo == "pantano" then
						regiao = REGIAO_PANTANO
					elseif quest.Alvo == "vulcao" then
						regiao = REGIAO_VULCAO
					end
					if regiao ~= nil and EstaNaRegiao(player, regiao) then
						ativa.Progresso = quest.Quantidade
						mudou = true
						Notificar(player, "Quest pronta para concluir: " .. quest.Nome .. "! Volte ao Elder Maro.")
					end
				elseif quest.Tipo == "nivel" then
					-- O nível alvo vem do Alvo da quest ("nivel20", "nivel25"...).
					local nivelAlvo = tonumber(string.match(quest.Alvo, "%d+")) or 20
					if dados.Nivel >= nivelAlvo then
						ativa.Progresso = quest.Quantidade
						mudou = true
						Notificar(player, "Quest pronta para concluir: " .. quest.Nome .. "! Volte ao Elder Maro.")
					end
				end
			end
		end
		if mudou then
			EnviarDados(player)
		end
	end
end

-- ============================================================================
-- Inicialização
-- ============================================================================

function QuestService.Init(remotes, dataService)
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

	CriarPadsColeta()

	-- Abates: o EventoAbate do CombatService vive no ServerStorage
	-- (criado pelo Main); aceita também o ServerScriptService, caso outro
	-- módulo o crie lá. Conecta se já existir e passa a escutar caso ele
	-- seja criado depois.
	local function ConectarEventoAbate(evento)
		if evento ~= nil and evento:IsA("BindableEvent") then
			evento.Event:Connect(function(player, inimigoId)
				QuestService.RegistrarAbate(player, inimigoId)
			end)
		end
	end
	ConectarEventoAbate(ServerStorage:FindFirstChild("EventoAbate"))
	ConectarEventoAbate(ServerScriptService:FindFirstChild("EventoAbate"))
	ServerStorage.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			ConectarEventoAbate(filho)
		end
	end)
	ServerScriptService.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			ConectarEventoAbate(filho)
		end
	end)

	-- Falas com NPCs: o NPCService dispara EventoFalaNPC.
	local function ConectarEventoFala(evento)
		if evento ~= nil and evento:IsA("BindableEvent") then
			evento.Event:Connect(function(player, npcId)
				QuestService.RegistrarFala(player, npcId)
			end)
		end
	end
	ConectarEventoFala(ServerScriptService:FindFirstChild("EventoFalaNPC"))
	ServerScriptService.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoFalaNPC" then
			ConectarEventoFala(filho)
		end
	end)

	-- Coletas vindas de outros serviços (ex.: loot de dungeon com escama).
	local function ConectarEventoColeta(evento)
		if evento ~= nil and evento:IsA("BindableEvent") then
			evento.Event:Connect(function(player, itemId)
				QuestService.RegistrarColeta(player, itemId)
			end)
		end
	end
	if ServerScriptService:FindFirstChild("EventoColeta") == nil then
		local eventoColeta = Instance.new("BindableEvent")
		eventoColeta.Name = "EventoColeta"
		eventoColeta.Parent = ServerScriptService
	end
	ConectarEventoColeta(ServerScriptService:FindFirstChild("EventoColeta"))

	-- Dungeons concluídas: o DungeonService dispara EventoDungeonConcluida.
	local function ConectarEventoDungeon(evento)
		if evento ~= nil and evento:IsA("BindableEvent") then
			evento.Event:Connect(function(player, dungeonId)
				QuestService.RegistrarDungeonConcluida(player, dungeonId)
			end)
		end
	end
	if ServerScriptService:FindFirstChild("EventoDungeonConcluida") == nil then
		local eventoDungeon = Instance.new("BindableEvent")
		eventoDungeon.Name = "EventoDungeonConcluida"
		eventoDungeon.Parent = ServerScriptService
	end
	ConectarEventoDungeon(ServerScriptService:FindFirstChild("EventoDungeonConcluida"))
	ServerScriptService.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoDungeonConcluida" then
			ConectarEventoDungeon(filho)
		end
	end)

	-- Verificação de exploração e nível a cada 5 segundos.
	task.spawn(function()
		while true do
			task.wait(5)
			local ok, erro = pcall(VerificarExploracaoENivel)
			if not ok then
				warn("[QuestService] Erro na verificação periódica: " .. tostring(erro))
			end
		end
	end)

	local rfAceitar = Remotes:FindFirstChild("RF_AceitarQuest")
	if rfAceitar ~= nil and rfAceitar:IsA("RemoteFunction") then
		rfAceitar.OnServerInvoke = function(player, questId)
			return QuestService.AceitarQuest(player, questId)
		end
	end

	local rfConcluir = Remotes:FindFirstChild("RF_ConcluirQuest")
	if rfConcluir ~= nil and rfConcluir:IsA("RemoteFunction") then
		rfConcluir.OnServerInvoke = function(player, questId)
			return QuestService.ConcluirQuest(player, questId)
		end
	end

	-- RF_ObterQuests (extra, fora do contrato): o cliente precisa listar as
	-- quests e ver o progresso antes de aceitar ou concluir.
	local rfObter = Remotes:FindFirstChild("RF_ObterQuests")
	if rfObter ~= nil and rfObter:IsA("RemoteFunction") then
		rfObter.OnServerInvoke = function(player)
			return QuestService.ObterQuests(player)
		end
	end
end

return QuestService
