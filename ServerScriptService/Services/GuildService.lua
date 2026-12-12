-- Local no Studio: ServerScriptService/Services/GuildService.lua
-- O que faz: o sistema de guildas de Aethelgard. Heróis se juntam em
-- guildas para caçar juntos, subir de nível como grupo, completar
-- quests compartilhadas, invocar o Chefe da Guilda e disputar o ranking
-- de guildas — tudo para ficarem fortes o bastante para enfrentar o
-- Rei Sombrio Malachar no topo da Torre do Poder.
--
-- Persistência PRÓPRIA (não usa os dados do jogador):
-- - DataStore "Guildas_v1": cada guilda por id ("guilda_<id>") e o
--   índice de todas as guildas ("indice").
-- - DataStore "JogadorGuilda_v1": UserId -> guildaId ("jogador_<id>").
-- - OrderedDataStore "RankingGuildas_v1": guildaId -> Nivel*1000 + XP.
-- Tudo com pcall e fallback em memória: se o DataStore falhar (por
-- exemplo, no Studio sem acesso à API), o sistema continua na sessão.
--
-- Cargos: Líder (quem criou), Oficial (promovido pelo líder) e Membro.
-- Nível da guilda (1 a 5) por XP: limites 0/100/300/600/1000.
-- O XP vem de abates dos membros (1 XP por abate, via EventoAbate) e
-- das quests da guilda. Benefícios por nível: +5% de ouro nas
-- recompensas das quests da guilda por nível acima do 1º (nível 5 =
-- +20%) e +5 vagas de membros por nível acima do 1º (base 10 vagas).
--
-- Custo de criação: 1000 ouro, descontado dos dados do jogador via
-- DataService (ObterDados/SalvarDados). O DataService do jogo tem
-- esses dois métodos, então o custo funciona de verdade; se um dia
-- eles não existirem mais, CriarGuilda passa a criar de graça e avisa
-- no console (ver CobrarOuro).
--
-- Quests da guilda (5, compartilhadas, progresso somado de todos os
-- membros; só contam depois de aceitas):
-- - "Abater 50 monstros juntos" e "Abater 200 monstros juntos".
-- - "Coletar 30 ervas juntos": APROXIMAÇÃO — conta abates de slime
--   verde (EventoAbate com id "slime_verde"), porque não existe
--   evento de coleta de erva no jogo; o slime é o monstro da Floresta
--   associado às ervas de cura. Não é uma contagem exata de ervas.
-- - "Derrotar 1 chefe de dungeon": qualquer chefe de Inimigos.Chefes.
-- - "Derrotar o Chefe da Guilda": o chefe invocado pela guilda.
-- A conclusão é MANUAL: quando o progresso chega na meta, a quest
-- fica "Pronta" e qualquer membro resgata a recompensa pela
-- RF_ConcluirQuestGuilda (o ouro é dividido entre os membros online).
--
-- Chefe da guilda: só o líder invoca (RF_InvocarChefeGuilda), 1 vez
-- por hora por guilda. Spawna o Rei Sombrio (chefe de
-- Inimigos.Chefes) com a vida dobrada, numa arena construída em tempo
-- de execução (plataforma em y=700), e teleporta os membros online
-- para a arena. Ao derrotá-lo, cada membro online ganha ouro e o
-- matador ganha um item do loot do chefe, além de XP para a guilda.
-- A morte é detectada pelo EventoAbate com o id do chefe
-- ("rei_sombrio") — o modelo já foi destruído pelo CombatService
-- nessa hora, então o ChefeAtivo da guilda aparece sem modelo — e,
-- como reforço, pelo evento Died do Humanoid do chefe.
--
-- Chat da guilda: RE_ChatGuilda (cliente -> servidor -> só os membros
-- da guilda) com histórico curto em memória (últimas 30 mensagens),
-- lido pela RF_ObterChatGuilda.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

local DataService = require(script.Parent:WaitForChild("DataService"))
local Inimigos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))

local GuildService = {}

--------------------------------------------------------------------------------
-- Constantes
--------------------------------------------------------------------------------

local NOME_DATASTORE_GUILDAS = "Guildas_v1"
local NOME_DATASTORE_JOGADOR = "JogadorGuilda_v1"
local NOME_ORDERED_RANKING = "RankingGuildas_v1"

local CUSTO_CRIACAO_OURO = 1000
local VAGAS_BASE = 10
local VAGAS_POR_NIVEL = 5
local NIVEL_MAXIMO = 5
-- Limites de XP acumulado para cada nível (índice = nível).
local LIMITES_XP_NIVEL = { 0, 100, 300, 600, 1000 }
-- Bônus de ouro nas quests da guilda: +5% por nível acima do 1º.
local BONUS_OURO_POR_NIVEL = 0.05

local TAMANHO_RANKING = 10
local TAMANHO_LISTA_GUILDAS = 50
local MAX_HISTORICO_CHAT = 30
local DURACAO_CONVITE_SEGUNDOS = 60

-- Chefe da guilda: 1 invocação por hora, por guilda.
local COOLDOWN_CHEFE_SEGUNDOS = 3600
-- Tempo máximo do chefe vivo na arena antes de sumir sozinho.
local TEMPO_MAXIMO_CHEFE_SEGUNDOS = 900 -- 15 minutos
-- Id do chefe invocado (chefe do Castelo Sombrio, em Inimigos.Chefes).
local ID_CHEFE_GUILDA = "rei_sombrio"
-- Recompensa do chefe: ouro para cada membro online + XP da guilda.
local OURO_CHEFE_POR_MEMBRO = 200
local XP_GUILDA_CHEFE = 100

-- Altura da arena do chefe da guilda, em studs.
local ALTURA_ARENA = 700
local TAMANHO_ARENA = 80

-- Quests da guilda: Id, Nome, Descrição, Meta, Tipo de progresso,
-- Ouro (base, antes do bônus de nível) e XP de guilda.
local QUESTS_GUILDA = {
	{
		Id = "abater_50", Nome = "Abater 50 monstros juntos",
		Descricao = "A guilda precisa abater 50 monstros, somando os abates de todos os membros.",
		Meta = 50, Tipo = "abates", Ouro = 300, XPGilda = 50,
	},
	{
		Id = "abater_200", Nome = "Abater 200 monstros juntos",
		Descricao = "A guilda precisa abater 200 monstros, somando os abates de todos os membros.",
		Meta = 200, Tipo = "abates", Ouro = 800, XPGilda = 100,
	},
	{
		Id = "ervas_30", Nome = "Coletar 30 ervas juntos",
		Descricao = "A guilda precisa coletar 30 ervas, somando as coletas de todos os membros.",
		Meta = 30, Tipo = "ervas", Ouro = 400, XPGilda = 60,
	},
	{
		Id = "chefe_dungeon", Nome = "Derrotar 1 chefe de dungeon",
		Descricao = "A guilda precisa derrotar 1 chefe de qualquer dungeon de Aethelgard.",
		Meta = 1, Tipo = "chefe_dungeon", Ouro = 1000, XPGilda = 150,
	},
	{
		Id = "chefe_guilda", Nome = "Derrotar o Chefe da Guilda",
		Descricao = "O líder invoca o Chefe da Guilda na arena e a guilda precisa derrotá-lo.",
		Meta = 1, Tipo = "chefe_guilda", Ouro = 1500, XPGilda = 200,
	},
}

-- Nomes dos remotes criados/conectados no Init.
local NOMES_REMOTE_FUNCTIONS = {
	"RF_CriarGuilda",
	"RF_ConvidarGuilda",
	"RF_ResponderConviteGuilda",
	"RF_SairGuilda",
	"RF_ExpulsarMembro",
	"RF_PromoverMembro",
	"RF_ListarGuildas",
	"RF_EntrarGuilda",
	"RF_ObterDadosGuilda",
	"RF_ObterRankingGuildas",
	"RF_InvocarChefeGuilda",
	"RF_AceitarQuestGuilda",
	"RF_ConcluirQuestGuilda",
	"RF_ObterChatGuilda",
}
local NOMES_REMOTE_EVENTS = {
	"RE_ChatGuilda",
	"RE_ConviteGuilda",
}

local iniciado = false
local remotes = nil
local storeGuildas = nil
local storeJogadorGuilda = nil
local storeRanking = nil

-- Estado em memória (é também o fallback quando o DataStore falha).
-- Guildas: guildaId -> tabela da guilda.
local Guildas = {}
-- IndiceGuildas: array com os ids de todas as guildas.
local IndiceGuildas = {}
-- JogadorGuilda: UserId -> guildaId.
local JogadorGuilda = {}
-- Convites pendentes: UserId do convidado -> {GuildaId, De, ExpiraEm}.
local Convites = {}
-- ChefeAtivo: guildaId -> {Modelo, Morto, JaRecompensado}.
local ChefeAtivo = {}
-- HistoricoChat: guildaId -> array de {De, Texto, Hora} (máx. 30).
local HistoricoChat = {}
-- Cache de nomes de jogadores (UserId -> nome), para não chamar a API
-- do Roblox toda hora ao montar a lista de membros.
local CacheNomes = {}

-- CombatService, carregado com preguiça (só é usado no chefe da guilda).
local combatServiceCache = nil

--------------------------------------------------------------------------------
-- Utilidades internas
--------------------------------------------------------------------------------

local function ObterCombatService()
	if combatServiceCache then
		return combatServiceCache
	end
	local modulo = script.Parent:FindFirstChild("CombatService")
	if not modulo then
		return nil
	end
	local ok, servico = pcall(require, modulo)
	if ok then
		combatServiceCache = servico
	end
	return combatServiceCache
end

-- Avisa um jogador por texto (usa o RE_Notificar do Main, se existir).
local function Notificar(player, texto)
	if remotes and remotes:FindFirstChild("RE_Notificar") then
		remotes.RE_Notificar:FireClient(player, texto)
	end
end

-- Avisa todos os membros online de uma guilda.
local function NotificarGuilda(guilda, texto)
	for _, userId in ipairs(guilda.Membros) do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			Notificar(player, texto)
		end
	end
end

-- Devolve o nome de um jogador pelo UserId (com cache e fallback).
local function NomeDoJogador(userId)
	if CacheNomes[userId] then
		return CacheNomes[userId]
	end
	local nome = nil
	local ok, resultado = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(resultado) == "string" and resultado ~= "" then
		nome = resultado
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nome = player.Name
	end
	if not nome then
		nome = "Herói"
	end
	CacheNomes[userId] = nome
	return nome
end

-- Devolve o nível da guilda pelo XP acumulado (1 a 5).
local function NivelPorXP(xp)
	local nivel = 1
	for i = 1, NIVEL_MAXIMO do
		if xp >= LIMITES_XP_NIVEL[i] then
			nivel = i
		end
	end
	return nivel
end

-- Devolve o XP necessário para o próximo nível (ou nil no nível máximo).
local function XPProximoNivel(guilda)
	if guilda.Nivel >= NIVEL_MAXIMO then
		return nil
	end
	return LIMITES_XP_NIVEL[guilda.Nivel + 1]
end

-- Devolve o máximo de membros da guilda (base 10, +5 por nível acima do 1º).
local function MaxMembros(guilda)
	return VAGAS_BASE + (guilda.Nivel - 1) * VAGAS_POR_NIVEL
end

-- Devolve o bônus de ouro das quests da guilda (fração: 0 no nível 1,
-- 0.05 no nível 2, ... 0.20 no nível 5).
local function BonusOuro(guilda)
	return (guilda.Nivel - 1) * BONUS_OURO_POR_NIVEL
end

-- Devolve a pontuação da guilda no ranking: Nivel*1000 + XP.
local function PontuacaoRanking(guilda)
	return guilda.Nivel * 1000 + guilda.XP
end

local function EhMembro(guilda, userId)
	for _, id in ipairs(guilda.Membros) do
		if id == userId then
			return true
		end
	end
	return false
end

local function EhOficial(guilda, userId)
	for _, id in ipairs(guilda.Oficiais) do
		if id == userId then
			return true
		end
	end
	return false
end

local function EhLider(guilda, userId)
	return guilda.Lider == userId
end

local function CargoDe(guilda, userId)
	if EhLider(guilda, userId) then
		return "Líder"
	elseif EhOficial(guilda, userId) then
		return "Oficial"
	else
		return "Membro"
	end
end

local function BuscarDefinicaoQuest(questId)
	for _, quest in ipairs(QUESTS_GUILDA) do
		if quest.Id == questId then
			return quest
		end
	end
	return nil
end

-- Garante a tabela de progresso de uma quest dentro da guilda.
local function EstadoQuest(guilda, questId)
	guilda.Quests = guilda.Quests or {}
	local estado = guilda.Quests[questId]
	if not estado then
		estado = { Aceita = false, Progresso = 0, Pronta = false, Recompensada = false }
		guilda.Quests[questId] = estado
	end
	return estado
end

--------------------------------------------------------------------------------
-- Persistência (DataStore com fallback em memória)
--------------------------------------------------------------------------------

-- Salva uma guilda no DataStore (e na memória, sempre).
local function SalvarGuilda(guilda)
	Guildas[guilda.Id] = guilda
	if storeGuildas then
		local ok, erro = pcall(function()
			storeGuildas:SetAsync("guilda_" .. guilda.Id, guilda)
		end)
		if not ok then
			warn("[GuildService] Falha ao salvar guilda " .. guilda.Nome .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Carrega uma guilda do DataStore (ou da memória). Devolve nil se não existir.
local function CarregarGuilda(guildaId)
	if Guildas[guildaId] then
		return Guildas[guildaId]
	end
	if storeGuildas then
		local ok, dados = pcall(function()
			return storeGuildas:GetAsync("guilda_" .. guildaId)
		end)
		if ok and type(dados) == "table" then
			Guildas[guildaId] = dados
			return dados
		end
	end
	return nil
end

-- Salva o índice de guildas (array de ids) no DataStore e na memória.
local function SalvarIndice()
	if storeGuildas then
		local ok, erro = pcall(function()
			storeGuildas:SetAsync("indice", IndiceGuildas)
		end)
		if not ok then
			warn("[GuildService] Falha ao salvar índice de guildas: " .. tostring(erro))
		end
	end
end

-- Salva a guilda de um jogador (guildaId ou nil para "sem guilda").
local function SalvarJogadorGuilda(userId, guildaId)
	if guildaId then
		JogadorGuilda[userId] = guildaId
	else
		JogadorGuilda[userId] = nil
	end
	if storeJogadorGuilda then
		local ok, erro = pcall(function()
			if guildaId then
				storeJogadorGuilda:SetAsync("jogador_" .. userId, guildaId)
			else
				storeJogadorGuilda:RemoveAsync("jogador_" .. userId)
			end
		end)
		if not ok then
			warn("[GuildService] Falha ao salvar guilda do jogador " .. tostring(userId) .. ": " .. tostring(erro))
		end
	end
end

-- Carrega a guilda de um jogador (guildaId ou nil).
local function CarregarJogadorGuilda(userId)
	if JogadorGuilda[userId] ~= nil then
		return JogadorGuilda[userId]
	end
	if storeJogadorGuilda then
		local ok, guildaId = pcall(function()
			return storeJogadorGuilda:GetAsync("jogador_" .. userId)
		end)
		if ok and type(guildaId) == "string" and guildaId ~= "" then
			JogadorGuilda[userId] = guildaId
			return guildaId
		end
	end
	return nil
end

-- Remove uma guilda de todo lugar: índice, ranking, memória e DataStore.
local function RemoverGuilda(guilda)
	for i, id in ipairs(IndiceGuildas) do
		if id == guilda.Id then
			table.remove(IndiceGuildas, i)
			break
		end
	end
	SalvarIndice()
	Guildas[guilda.Id] = nil
	HistoricoChat[guilda.Id] = nil
	ChefeAtivo[guilda.Id] = nil
	if storeGuildas then
		pcall(function()
			storeGuildas:RemoveAsync("guilda_" .. guilda.Id)
		end)
	end
	if storeRanking then
		pcall(function()
			storeRanking:RemoveAsync(guilda.Id)
		end)
	end
end

-- Atualiza a pontuação da guilda no OrderedDataStore (ou só na memória).
local function AtualizarRankingGuilda(guilda)
	if storeRanking then
		local ok, erro = pcall(function()
			storeRanking:SetAsync(guilda.Id, PontuacaoRanking(guilda))
		end)
		if not ok then
			warn("[GuildService] Falha ao atualizar ranking da guilda " .. guilda.Nome .. ": " .. tostring(erro))
		end
	end
end

--------------------------------------------------------------------------------
-- Ouro e itens do jogador (via DataService)
--------------------------------------------------------------------------------

-- Cobra ouro do jogador. Usa DataService.ObterDados/SalvarDados (os
-- métodos que o DataService do jogo tem). Se o DataService não tiver
-- esses métodos, não cobra nada e devolve true — nesse caso a criação
-- de guilda sai de graça (ver CriarGuilda).
-- Devolve true quando cobrou (ou quando não precisou cobrar) e false
-- quando o jogador não tem ouro suficiente.
local function CobrarOuro(player, quantidade)
	if type(DataService.ObterDados) ~= "function" or type(DataService.SalvarDados) ~= "function" then
		warn("[GuildService] DataService sem ObterDados/SalvarDados: criando sem cobrar ouro.")
		return true
	end
	local ok, dados = pcall(DataService.ObterDados, player)
	if not ok or type(dados) ~= "table" then
		warn("[GuildService] Não foi possível ler os dados de " .. player.Name .. " para cobrar ouro.")
		return true
	end
	if (dados.Ouro or 0) < quantidade then
		return false
	end
	dados.Ouro = dados.Ouro - quantidade
	pcall(DataService.SalvarDados, player, dados)
	if type(DataService.EnviarDados) == "function" then
		pcall(DataService.EnviarDados, player)
	end
	return true
end

-- Dá ouro ao jogador (via DataService, com pcall).
local function DarOuro(player, quantidade)
	if type(DataService.ObterDados) ~= "function" then
		return
	end
	local ok, dados = pcall(DataService.ObterDados, player)
	if not ok or type(dados) ~= "table" then
		return
	end
	dados.Ouro = (dados.Ouro or 0) + quantidade
	pcall(DataService.SalvarDados, player, dados)
	if type(DataService.EnviarDados) == "function" then
		pcall(DataService.EnviarDados, player)
	end
end

-- Adiciona um item ao inventário do jogador (empilha se já tiver).
local function AdicionarItem(player, itemId, quantidade)
	quantidade = quantidade or 1
	if type(DataService.ObterDados) ~= "function" then
		return false
	end
	local ok, dados = pcall(DataService.ObterDados, player)
	if not ok or type(dados) ~= "table" then
		return false
	end
	dados.Inventario = dados.Inventario or {}
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + quantidade
			pcall(DataService.SalvarDados, player, dados)
			if type(DataService.EnviarDados) == "function" then
				pcall(DataService.EnviarDados, player)
			end
			return true
		end
	end
	table.insert(dados.Inventario, { Id = itemId, Qtd = quantidade })
	pcall(DataService.SalvarDados, player, dados)
	if type(DataService.EnviarDados) == "function" then
		pcall(DataService.EnviarDados, player)
	end
	return true
end

--------------------------------------------------------------------------------
-- XP e nível da guilda
--------------------------------------------------------------------------------

-- Soma XP à guilda, atualiza o nível, salva e atualiza o ranking.
-- Avisa a guilda quando ela sobe de nível.
local function AdicionarXPGilda(guilda, quantidade)
	local nivelAntigo = guilda.Nivel
	guilda.XP = (guilda.XP or 0) + quantidade
	guilda.Nivel = NivelPorXP(guilda.XP)
	SalvarGuilda(guilda)
	AtualizarRankingGuilda(guilda)
	if guilda.Nivel > nivelAntigo then
		NotificarGuilda(guilda, "🎉 Sua guilda subiu para o nível " .. guilda.Nivel .. "! +" .. VAGAS_POR_NIVEL .. " vagas e +5% de ouro nas quests da guilda!")
	end
end

-- Soma progresso a uma quest aceita da guilda. Quando chega na meta,
-- marca como Pronta e avisa os membros para resgatarem a recompensa.
local function AdicionarProgressoQuest(guilda, tipo, quantidade)
	quantidade = quantidade or 1
	for _, definicao in ipairs(QUESTS_GUILDA) do
		if definicao.Tipo == tipo then
			local estado = EstadoQuest(guilda, definicao.Id)
			if estado.Aceita and not estado.Pronta and not estado.Recompensada then
				estado.Progresso = math.min(definicao.Meta, estado.Progresso + quantidade)
				if estado.Progresso >= definicao.Meta then
					estado.Pronta = true
					NotificarGuilda(guilda, "✅ Quest da guilda pronta: " .. definicao.Nome .. "! Resgatem a recompensa na aba Quests da Guilda.")
				end
			end
		end
	end
	SalvarGuilda(guilda)
end

--------------------------------------------------------------------------------
-- Criação, entrada e saída
--------------------------------------------------------------------------------

-- Cria uma guilda. Custo: 1000 ouro (ver CobrarOuro). O nome precisa
-- ter de 3 a 24 caracteres e a tag de 2 a 4 letras/números; nome e tag
-- precisam ser únicos entre as guildas. Quem cria vira o Líder.
-- Devolve {Sucesso, Mensagem, GuildaId}.
function GuildService.CriarGuilda(player, nome, tag)
	if type(nome) ~= "string" or type(tag) ~= "string" then
		return { Sucesso = false, Mensagem = "Nome e tag da guilda são obrigatórios." }
	end
	nome = string.gsub(nome, "^%s+", "")
	nome = string.gsub(nome, "%s+$", "")
	tag = string.upper(tag)
	if #nome < 3 or #nome > 24 then
		return { Sucesso = false, Mensagem = "O nome da guilda precisa ter de 3 a 24 caracteres." }
	end
	if #tag < 2 or #tag > 4 or not string.match(tag, "^%w+$") then
		return { Sucesso = false, Mensagem = "A tag precisa ter de 2 a 4 letras ou números." }
	end
	if CarregarJogadorGuilda(player.UserId) then
		return { Sucesso = false, Mensagem = "Você já está numa guilda. Saia dela antes de criar outra." }
	end
	for _, id in ipairs(IndiceGuildas) do
		local outra = CarregarGuilda(id)
		if outra then
			if string.lower(outra.Nome) == string.lower(nome) then
				return { Sucesso = false, Mensagem = "Já existe uma guilda com esse nome." }
			end
			if string.upper(outra.Tag) == tag then
				return { Sucesso = false, Mensagem = "Já existe uma guilda com essa tag." }
			end
		end
	end

	if not CobrarOuro(player, CUSTO_CRIACAO_OURO) then
		return { Sucesso = false, Mensagem = "Você precisa de " .. CUSTO_CRIACAO_OURO .. " ouro para criar uma guilda." }
	end

	local guildaId = game:GetService("HttpService"):GenerateGUID(false)
	local guilda = {
		Id = guildaId,
		Nome = nome,
		Tag = tag,
		Lider = player.UserId,
		Oficiais = {},
		Membros = { player.UserId },
		Nivel = 1,
		XP = 0,
		CriadaEm = os.time(),
		Quests = {},
		UltimoChefeEm = 0,
	}
	Guildas[guildaId] = guilda
	table.insert(IndiceGuildas, guildaId)
	SalvarGuilda(guilda)
	SalvarIndice()
	SalvarJogadorGuilda(player.UserId, guildaId)
	AtualizarRankingGuilda(guilda)
	Notificar(player, "🛡️ Guilda '" .. nome .. " [" .. tag .. "]' criada! Você é o Líder. Convide heróis para ficarem mais fortes juntos!")
	print("[GuildService] Guilda criada: " .. nome .. " [" .. tag .. "] por " .. player.Name .. ".")
	return { Sucesso = true, Mensagem = "Guilda '" .. nome .. "' criada! Você é o Líder.", GuildaId = guildaId }
end

-- Coloca um jogador numa guilda (usado pela entrada direta e pelo
-- aceite de convite). Devolve {Sucesso, Mensagem}.
local function AdicionarMembro(guilda, player)
	if EhMembro(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Você já está nessa guilda." }
	end
	if CarregarJogadorGuilda(player.UserId) then
		return { Sucesso = false, Mensagem = "Você já está numa guilda." }
	end
	if #guilda.Membros >= MaxMembros(guilda) then
		return { Sucesso = false, Mensagem = "A guilda está cheia (" .. #guilda.Membros .. "/" .. MaxMembros(guilda) .. " membros)." }
	end
	table.insert(guilda.Membros, player.UserId)
	SalvarGuilda(guilda)
	SalvarJogadorGuilda(player.UserId, guilda.Id)
	NotificarGuilda(guilda, "👋 " .. player.Name .. " entrou para a guilda " .. guilda.Nome .. "!")
	return { Sucesso = true, Mensagem = "Bem-vindo(a) à guilda " .. guilda.Nome .. "!" }
end

-- Entra numa guilda pelo id (entrada direta, sem convite, se houver vaga).
function GuildService.EntrarGuilda(player, guildaId)
	if type(guildaId) ~= "string" then
		return { Sucesso = false, Mensagem = "Guilda inválida." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Guilda não encontrada." }
	end
	return AdicionarMembro(guilda, player)
end

-- Sai da guilda. Se for o líder e houver outros membros, a liderança
-- passa para o primeiro oficial (ou o primeiro membro). Se for o
-- último membro, a guilda é desfeita.
function GuildService.SairGuilda(player)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		SalvarJogadorGuilda(player.UserId, nil)
		return { Sucesso = false, Mensagem = "Sua guilda não existe mais." }
	end

	for i, id in ipairs(guilda.Membros) do
		if id == player.UserId then
			table.remove(guilda.Membros, i)
			break
		end
	end
	for i, id in ipairs(guilda.Oficiais) do
		if id == player.UserId then
			table.remove(guilda.Oficiais, i)
			break
		end
	end

	if #guilda.Membros == 0 then
		RemoverGuilda(guilda)
		SalvarJogadorGuilda(player.UserId, nil)
		Notificar(player, "Você saiu da guilda " .. guilda.Nome .. ". Como era o último membro, a guilda foi desfeita.")
		return { Sucesso = true, Mensagem = "Você saiu da guilda. A guilda foi desfeita." }
	end

	if guilda.Lider == player.UserId then
		local novoLider = guilda.Oficiais[1] or guilda.Membros[1]
		guilda.Lider = novoLider
		for i, id in ipairs(guilda.Oficiais) do
			if id == novoLider then
				table.remove(guilda.Oficiais, i)
				break
			end
		end
		NotificarGuilda(guilda, "👑 " .. NomeDoJogador(novoLider) .. " agora é o Líder da guilda " .. guilda.Nome .. "!")
	end

	SalvarGuilda(guilda)
	SalvarJogadorGuilda(player.UserId, nil)
	NotificarGuilda(guilda, "👋 " .. player.Name .. " saiu da guilda " .. guilda.Nome .. ".")
	Notificar(player, "Você saiu da guilda " .. guilda.Nome .. ".")
	return { Sucesso = true, Mensagem = "Você saiu da guilda " .. guilda.Nome .. "." }
end

--------------------------------------------------------------------------------
-- Convites
--------------------------------------------------------------------------------

-- Procura um jogador online pelo nome (exato primeiro, depois sem
-- diferenciar maiúsculas de minúsculas).
local function EncontrarJogadorPorNome(nome)
	if type(nome) ~= "string" or nome == "" then
		return nil
	end
	local direto = Players:FindFirstChild(nome)
	if direto then
		return direto
	end
	local minusculo = string.lower(nome)
	for _, player in ipairs(Players:GetPlayers()) do
		if string.lower(player.Name) == minusculo then
			return player
		end
	end
	return nil
end

-- Convida um jogador para a guilda do convidador. Só líder e oficiais
-- convidam. O convite chega ao alvo pelo RE_ConviteGuilda e expira em
-- 60 segundos. Devolve {Sucesso, Mensagem}.
function GuildService.ConvidarJogador(player, nomeAlvo)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	if not EhLider(guilda, player.UserId) and not EhOficial(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Só o líder e os oficiais podem convidar." }
	end
	if #guilda.Membros >= MaxMembros(guilda) then
		return { Sucesso = false, Mensagem = "A guilda está cheia (" .. #guilda.Membros .. "/" .. MaxMembros(guilda) .. " membros)." }
	end
	local alvo = EncontrarJogadorPorNome(nomeAlvo)
	if not alvo then
		return { Sucesso = false, Mensagem = "Jogador '" .. tostring(nomeAlvo) .. "' não está online." }
	end
	if alvo == player then
		return { Sucesso = false, Mensagem = "Você não pode convidar a si mesmo." }
	end
	if CarregarJogadorGuilda(alvo.UserId) then
		return { Sucesso = false, Mensagem = alvo.Name .. " já está numa guilda." }
	end
	local conviteAntigo = Convites[alvo.UserId]
	if conviteAntigo and conviteAntigo.ExpiraEm > os.time() then
		return { Sucesso = false, Mensagem = alvo.Name .. " já tem um convite pendente." }
	end
	Convites[alvo.UserId] = { GuildaId = guilda.Id, De = player.UserId, ExpiraEm = os.time() + DURACAO_CONVITE_SEGUNDOS }
	if remotes and remotes:FindFirstChild("RE_ConviteGuilda") then
		remotes.RE_ConviteGuilda:FireClient(alvo, {
			GuildaId = guilda.Id,
			Nome = guilda.Nome,
			Tag = guilda.Tag,
			De = player.Name,
		})
	end
	return { Sucesso = true, Mensagem = "Convite enviado para " .. alvo.Name .. "!" }
end

-- Responde a um convite pendente. Se aceitar, entra na guilda (se
-- ainda houver vaga). Devolve {Sucesso, Mensagem}.
function GuildService.ResponderConvite(player, aceitou, guildaId)
	local convite = Convites[player.UserId]
	Convites[player.UserId] = nil
	if not convite then
		return { Sucesso = false, Mensagem = "Você não tem convites pendentes." }
	end
	if convite.ExpiraEm <= os.time() then
		return { Sucesso = false, Mensagem = "O convite expirou." }
	end
	if type(guildaId) == "string" and guildaId ~= "" and convite.GuildaId ~= guildaId then
		return { Sucesso = false, Mensagem = "Convite inválido." }
	end
	if not aceitou then
		local convidador = Players:GetPlayerByUserId(convite.De)
		if convidador then
			Notificar(convidador, player.Name .. " recusou o convite para a sua guilda.")
		end
		return { Sucesso = true, Mensagem = "Convite recusado." }
	end
	local guilda = CarregarGuilda(convite.GuildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "A guilda do convite não existe mais." }
	end
	return AdicionarMembro(guilda, player)
end

--------------------------------------------------------------------------------
-- Expulsar e promover
--------------------------------------------------------------------------------

-- Expulsa um membro. O líder pode expulsar qualquer um (menos ele
-- mesmo); o oficial só pode expulsar membros comuns. Devolve
-- {Sucesso, Mensagem}.
function GuildService.ExpulsarMembro(player, userIdAlvo)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	if not EhLider(guilda, player.UserId) and not EhOficial(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Só o líder e os oficiais podem expulsar." }
	end
	if userIdAlvo == player.UserId then
		return { Sucesso = false, Mensagem = "Você não pode expulsar a si mesmo. Use o botão Sair." }
	end
	if not EhMembro(guilda, userIdAlvo) then
		return { Sucesso = false, Mensagem = "Esse jogador não é membro da guilda." }
	end
	if EhLider(guilda, userIdAlvo) then
		return { Sucesso = false, Mensagem = "O líder não pode ser expulso." }
	end
	if EhOficial(guilda, userIdAlvo) and not EhLider(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Só o líder pode expulsar um oficial." }
	end
	for i, id in ipairs(guilda.Membros) do
		if id == userIdAlvo then
			table.remove(guilda.Membros, i)
			break
		end
	end
	for i, id in ipairs(guilda.Oficiais) do
		if id == userIdAlvo then
			table.remove(guilda.Oficiais, i)
			break
		end
	end
	SalvarGuilda(guilda)
	SalvarJogadorGuilda(userIdAlvo, nil)
	local alvo = Players:GetPlayerByUserId(userIdAlvo)
	if alvo then
		Notificar(alvo, "Você foi expulso da guilda " .. guilda.Nome .. ".")
	end
	NotificarGuilda(guilda, "🚫 " .. NomeDoJogador(userIdAlvo) .. " foi expulso da guilda " .. guilda.Nome .. ".")
	return { Sucesso = true, Mensagem = NomeDoJogador(userIdAlvo) .. " foi expulso da guilda." }
end

-- Promove um membro comum a oficial. Só o líder promove.
-- Devolve {Sucesso, Mensagem}.
function GuildService.PromoverMembro(player, userIdAlvo)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	if not EhLider(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Só o líder pode promover membros." }
	end
	if not EhMembro(guilda, userIdAlvo) then
		return { Sucesso = false, Mensagem = "Esse jogador não é membro da guilda." }
	end
	if EhLider(guilda, userIdAlvo) then
		return { Sucesso = false, Mensagem = "O líder já tem o cargo mais alto." }
	end
	if EhOficial(guilda, userIdAlvo) then
		return { Sucesso = false, Mensagem = NomeDoJogador(userIdAlvo) .. " já é oficial." }
	end
	table.insert(guilda.Oficiais, userIdAlvo)
	SalvarGuilda(guilda)
	local alvo = Players:GetPlayerByUserId(userIdAlvo)
	if alvo then
		Notificar(alvo, "🎖️ Você foi promovido a OFICIAL da guilda " .. guilda.Nome .. "! Agora você pode convidar e expulsar membros.")
	end
	NotificarGuilda(guilda, "🎖️ " .. NomeDoJogador(userIdAlvo) .. " foi promovido a oficial da guilda " .. guilda.Nome .. "!")
	return { Sucesso = true, Mensagem = NomeDoJogador(userIdAlvo) .. " agora é oficial da guilda." }
end

--------------------------------------------------------------------------------
-- Consultas (listas, dados da guilda e ranking)
--------------------------------------------------------------------------------

-- Lista as guildas (até 50), ordenadas por pontuação (nível e XP).
-- Devolve um array de {Id, Nome, Tag, Nivel, XP, Membros, MaxMembros, LiderNome}.
function GuildService.ListarGuildas()
	local lista = {}
	for _, id in ipairs(IndiceGuildas) do
		local guilda = CarregarGuilda(id)
		if guilda then
			table.insert(lista, {
				Id = guilda.Id,
				Nome = guilda.Nome,
				Tag = guilda.Tag,
				Nivel = guilda.Nivel,
				XP = guilda.XP,
				Membros = #guilda.Membros,
				MaxMembros = MaxMembros(guilda),
				LiderNome = NomeDoJogador(guilda.Lider),
				Pontuacao = PontuacaoRanking(guilda),
			})
		end
	end
	table.sort(lista, function(a, b)
		return a.Pontuacao > b.Pontuacao
	end)
	while #lista > TAMANHO_LISTA_GUILDAS do
		table.remove(lista)
	end
	for _, entrada in ipairs(lista) do
		entrada.Pontuacao = nil
	end
	return lista
end

-- Monta os dados completos da guilda de um jogador, para a aba
-- "Minha Guilda" do cliente. Devolve nil quando ele não tem guilda.
function GuildService.ObterDadosGuilda(player)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return nil
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return nil
	end
	local membros = {}
	for _, userId in ipairs(guilda.Membros) do
		table.insert(membros, {
			UserId = userId,
			Nome = NomeDoJogador(userId),
			Cargo = CargoDe(guilda, userId),
			Online = Players:GetPlayerByUserId(userId) ~= nil,
		})
	end
	table.sort(membros, function(a, b)
		local ordem = { ["Líder"] = 1, Oficial = 2, Membro = 3 }
		if ordem[a.Cargo] ~= ordem[b.Cargo] then
			return ordem[a.Cargo] < ordem[b.Cargo]
		end
		return a.Nome < b.Nome
	end)
	local quests = {}
	for _, definicao in ipairs(QUESTS_GUILDA) do
		local estado = EstadoQuest(guilda, definicao.Id)
		table.insert(quests, {
			Id = definicao.Id,
			Nome = definicao.Nome,
			Descricao = definicao.Descricao,
			Meta = definicao.Meta,
			Ouro = definicao.Ouro,
			XPGilda = definicao.XPGilda,
			Aceita = estado.Aceita,
			Progresso = estado.Progresso,
			Pronta = estado.Pronta,
			Recompensada = estado.Recompensada,
		})
	end
	local chefeAtivo = ChefeAtivo[guilda.Id] ~= nil
	local cooldownRestante = 0
	if guilda.UltimoChefeEm and guilda.UltimoChefeEm > 0 then
		cooldownRestante = math.max(0, (guilda.UltimoChefeEm + COOLDOWN_CHEFE_SEGUNDOS) - os.time())
	end
	return {
		Id = guilda.Id,
		Nome = guilda.Nome,
		Tag = guilda.Tag,
		Nivel = guilda.Nivel,
		XP = guilda.XP,
		XPProximoNivel = XPProximoNivel(guilda),
		MaxMembros = MaxMembros(guilda),
		BonusOuro = BonusOuro(guilda),
		Lider = guilda.Lider,
		SouLider = EhLider(guilda, player.UserId),
		SouOficial = EhOficial(guilda, player.UserId),
		Membros = membros,
		Quests = quests,
		ChefeAtivo = chefeAtivo,
		CooldownChefe = cooldownRestante,
	}
end

-- Devolve o top 10 do ranking de guildas: array de
-- {Posicao, Nome, Tag, Nivel, XP, Pontuacao, Membros}. Usa o
-- OrderedDataStore quando ele existe e a memória quando não existe
-- (ou quando a leitura falha).
function GuildService.ObterRankingGuildas()
	local topo = {}
	if storeRanking then
		local ok, paginas = pcall(function()
			return storeRanking:GetSortedAsync(false, TAMANHO_RANKING)
		end)
		if ok and paginas then
			local paginaOk, pagina = pcall(function()
				return paginas:GetCurrentPage()
			end)
			if paginaOk and type(pagina) == "table" then
				for posicao, entrada in ipairs(pagina) do
					local guilda = CarregarGuilda(entrada.key)
					if guilda then
						table.insert(topo, {
							Posicao = posicao,
							Nome = guilda.Nome,
							Tag = guilda.Tag,
							Nivel = guilda.Nivel,
							XP = guilda.XP,
							Pontuacao = entrada.value,
							Membros = #guilda.Membros,
						})
					end
				end
				return topo
			end
		end
		warn("[GuildService] Falha ao ler o ranking de guildas, usando memória.")
	end
	-- Fallback em memória: ordena as guildas carregadas por pontuação.
	local lista = {}
	for _, guilda in pairs(Guildas) do
		table.insert(lista, guilda)
	end
	table.sort(lista, function(a, b)
		return PontuacaoRanking(a) > PontuacaoRanking(b)
	end)
	for posicao = 1, math.min(TAMANHO_RANKING, #lista) do
		local guilda = lista[posicao]
		table.insert(topo, {
			Posicao = posicao,
			Nome = guilda.Nome,
			Tag = guilda.Tag,
			Nivel = guilda.Nivel,
			XP = guilda.XP,
			Pontuacao = PontuacaoRanking(guilda),
			Membros = #guilda.Membros,
		})
	end
	return topo
end

--------------------------------------------------------------------------------
-- Quests da guilda
--------------------------------------------------------------------------------

-- Aceita uma quest da guilda (o progresso só conta depois de aceita).
-- Devolve {Sucesso, Mensagem}.
function GuildService.AceitarQuestGuilda(player, questId)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	local definicao = BuscarDefinicaoQuest(questId)
	if not definicao then
		return { Sucesso = false, Mensagem = "Quest da guilda não encontrada." }
	end
	local estado = EstadoQuest(guilda, questId)
	if estado.Recompensada then
		return { Sucesso = false, Mensagem = "Essa quest já foi concluída pela guilda." }
	end
	if estado.Aceita then
		return { Sucesso = false, Mensagem = "Essa quest já foi aceita pela guilda." }
	end
	estado.Aceita = true
	SalvarGuilda(guilda)
	NotificarGuilda(guilda, "📜 A guilda aceitou a quest: " .. definicao.Nome .. "!")
	return { Sucesso = true, Mensagem = "Quest aceita: " .. definicao.Nome .. ". O progresso é somado de todos os membros!" }
end

-- Resgata a recompensa de uma quest pronta. O ouro (com o bônus de
-- nível da guilda) é dividido igualmente entre os membros online — o
-- resto da divisão fica com quem resgatou — e o XP vai para a guilda.
-- Cada quest só pode ser resgatada uma vez por guilda.
-- Devolve {Sucesso, Mensagem}.
function GuildService.ConcluirQuestGuilda(player, questId)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	local definicao = BuscarDefinicaoQuest(questId)
	if not definicao then
		return { Sucesso = false, Mensagem = "Quest da guilda não encontrada." }
	end
	local estado = EstadoQuest(guilda, questId)
	if estado.Recompensada then
		return { Sucesso = false, Mensagem = "Essa quest já foi resgatada." }
	end
	if not estado.Aceita or not estado.Pronta or estado.Progresso < definicao.Meta then
		return { Sucesso = false, Mensagem = "Essa quest ainda não está pronta. Progresso: " .. estado.Progresso .. "/" .. definicao.Meta .. "." }
	end
	estado.Recompensada = true
	SalvarGuilda(guilda)

	local ouroTotal = math.floor(definicao.Ouro * (1 + BonusOuro(guilda)) + 0.5)
	local online = {}
	for _, userId in ipairs(guilda.Membros) do
		local membro = Players:GetPlayerByUserId(userId)
		if membro then
			table.insert(online, membro)
		end
	end
	if #online == 0 then
		table.insert(online, player)
	end
	local porMembro = math.floor(ouroTotal / #online)
	local resto = ouroTotal - porMembro * #online
	for _, membro in ipairs(online) do
		local quantia = porMembro
		if membro == player then
			quantia = quantia + resto
		end
		if quantia > 0 then
			DarOuro(membro, quantia)
		end
	end
	AdicionarXPGilda(guilda, definicao.XPGilda)
	NotificarGuilda(guilda, "🏆 Quest da guilda concluída: " .. definicao.Nome .. "! +" .. ouroTotal .. " ouro divididos entre os membros online e +" .. definicao.XPGilda .. " XP para a guilda!")
	return { Sucesso = true, Mensagem = "Quest concluída: " .. definicao.Nome .. "! +" .. ouroTotal .. " ouro para a guilda e +" .. definicao.XPGilda .. " XP de guilda." }
end

--------------------------------------------------------------------------------
-- Chefe da guilda
--------------------------------------------------------------------------------

-- Cria (ou reutiliza) a arena do chefe da guilda: uma plataforma em
-- y=700, no céu de Aethelgard, longe do mundo normal.
local function CriarArena()
	local arena = workspace:FindFirstChild("ArenaGuilda")
	if arena then
		return arena
	end
	arena = Instance.new("Model")
	arena.Name = "ArenaGuilda"

	local chao = Instance.new("Part")
	chao.Name = "Chao"
	chao.Size = Vector3.new(TAMANHO_ARENA, 2, TAMANHO_ARENA)
	chao.Position = Vector3.new(0, ALTURA_ARENA, 0)
	chao.Anchored = true
	chao.Material = Enum.Material.Slate
	chao.Color = Color3.fromRGB(40, 30, 60)
	chao.Parent = arena

	local borda = Instance.new("Part")
	borda.Name = "Borda"
	borda.Size = Vector3.new(TAMANHO_ARENA + 2, 1, TAMANHO_ARENA + 2)
	borda.Position = Vector3.new(0, ALTURA_ARENA + 1.5, 0)
	borda.Anchored = true
	borda.CanCollide = false
	borda.Material = Enum.Material.Neon
	borda.Color = Color3.fromRGB(150, 60, 220)
	borda.Transparency = 0.6
	borda.Parent = arena

	arena.Parent = workspace
	return arena
end

-- Cria um pad temporário invisível numa posição, para spawnar o chefe
-- onde não há pad do WorldBuilder. O pad é destruído depois do spawn.
local function CriarPadTemporario(posicao, nome)
	local pad = Instance.new("Part")
	pad.Name = nome
	pad.Size = Vector3.new(2, 1, 2)
	pad.Position = posicao
	pad.Anchored = true
	pad.Transparency = 1
	pad.CanCollide = false
	pad.Parent = workspace
	return pad
end

-- Teleporta os membros online da guilda para a arena do chefe.
local function TeleportarMembrosParaArena(guilda)
	for _, userId in ipairs(guilda.Membros) do
		local player = Players:GetPlayerByUserId(userId)
		local character = player and player.Character
		local raiz = character and character:FindFirstChild("HumanoidRootPart")
		if raiz then
			raiz.CFrame = CFrame.new(Vector3.new(math.random(-20, 20), ALTURA_ARENA + 5, math.random(-20, 20)))
		end
	end
end

-- Recompensa da morte do Chefe da Guilda: completa a quest do chefe,
-- dá XP para a guilda, ouro para cada membro online e um item do loot
-- do chefe para quem deu o golpe final. Tem trava (JaRecompensado)
-- para não pagar duas vezes quando o Died e o EventoAbate dispararem.
local function RecompensarChefeGuilda(guildaId, jogadorMatador)
	local entrada = ChefeAtivo[guildaId]
	if not entrada or entrada.JaRecompensado then
		return
	end
	entrada.JaRecompensado = true
	local guilda = CarregarGuilda(guildaId)
	ChefeAtivo[guildaId] = nil
	if not guilda then
		return
	end
	AdicionarProgressoQuest(guilda, "chefe_guilda", 1)
	AdicionarXPGilda(guilda, XP_GUILDA_CHEFE)
	for _, userId in ipairs(guilda.Membros) do
		local membro = Players:GetPlayerByUserId(userId)
		if membro then
			DarOuro(membro, OURO_CHEFE_POR_MEMBRO)
		end
	end
	if jogadorMatador and jogadorMatador.Parent then
		local chefe = Inimigos.BuscarChefe(ID_CHEFE_GUILDA)
		if chefe and chefe.Loot and #chefe.Loot > 0 then
			local itemId = chefe.Loot[math.random(1, #chefe.Loot)]
			AdicionarItem(jogadorMatador, itemId, 1)
			local itemNome = itemId
			local okItens, Itens = pcall(function()
				return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
			end)
			if okItens and Itens and Itens.BuscarPorId then
				local item = Itens.BuscarPorId(itemId)
				if item then
					itemNome = item.Nome
				end
			end
			Notificar(jogadorMatador, "Você deu o golpe final no Chefe da Guilda e ganhou: " .. itemNome .. "!")
		end
	end
	NotificarGuilda(guilda, "🏆 O CHEFE DA GUILDA foi derrotado! Cada membro online ganhou +" .. OURO_CHEFE_POR_MEMBRO .. " ouro e a guilda ganhou +" .. XP_GUILDA_CHEFE .. " XP!")
	print("[GuildService] Chefe da guilda derrotado: " .. guilda.Nome .. ".")
end

-- Invoca o Chefe da Guilda. Só o líder, 1 vez por hora por guilda.
-- Spawna o Rei Sombrio com a vida dobrada na arena (y=700) e
-- teleporta os membros online para lá. Devolve {Sucesso, Mensagem}.
function GuildService.InvocarChefeGuilda(player)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return { Sucesso = false, Mensagem = "Você não está numa guilda." }
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return { Sucesso = false, Mensagem = "Sua guilda não foi encontrada." }
	end
	if not EhLider(guilda, player.UserId) then
		return { Sucesso = false, Mensagem = "Só o líder pode invocar o Chefe da Guilda." }
	end
	if ChefeAtivo[guilda.Id] then
		return { Sucesso = false, Mensagem = "O Chefe da Guilda já está na arena!" }
	end
	local agora = os.time()
	local ultimo = guilda.UltimoChefeEm or 0
	if agora - ultimo < COOLDOWN_CHEFE_SEGUNDOS then
		local falta = COOLDOWN_CHEFE_SEGUNDOS - (agora - ultimo)
		local minutos = math.ceil(falta / 60)
		return { Sucesso = false, Mensagem = "O Chefe da Guilda só pode ser invocado de novo em " .. minutos .. " minuto(s)." }
	end
	local combat = ObterCombatService()
	if not combat or not combat.SpawnInimigo then
		return { Sucesso = false, Mensagem = "O sistema de combate não está disponível agora." }
	end
	local chefe = Inimigos.BuscarChefe(ID_CHEFE_GUILDA)
	if not chefe then
		return { Sucesso = false, Mensagem = "O Chefe da Guilda não foi encontrado." }
	end

	CriarArena()
	local pad = CriarPadTemporario(Vector3.new(0, ALTURA_ARENA + 3, 0), "PadChefeGuilda_" .. guilda.Id)
	local modelo = combat.SpawnInimigo(pad, ID_CHEFE_GUILDA, "MiniChefe")
	task.delay(1, function()
		if pad.Parent then
			pad:Destroy()
		end
	end)
	if not modelo then
		return { Sucesso = false, Mensagem = "Não foi possível invocar o Chefe da Guilda." }
	end
	-- Vida dobrada: o Rei Sombrio da guilda é mais forte que o da dungeon.
	local humanoid = modelo:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = chefe.Vida * 2
		humanoid.Health = chefe.Vida * 2
	end
	modelo:SetAttribute("ChefeGuilda", guilda.Id)
	modelo:SetAttribute("SemRespawn", true)

	guilda.UltimoChefeEm = agora
	SalvarGuilda(guilda)
	ChefeAtivo[guilda.Id] = { Modelo = modelo, Morto = false, JaRecompensado = false }

	-- Reforço de detecção: o Died do chefe marca a morte e, como
	-- reserva, recompensa depois de 1 segundo se o EventoAbate não
	-- chegar (ex.: o matador saiu do jogo antes do abate ser
	-- registrado). O EventoAbate chega antes e traz o matador de
	-- verdade, que ganha o loot; a trava JaRecompensado impede pagar
	-- duas vezes.
	humanoid.Died:Connect(function()
		local entrada = ChefeAtivo[guilda.Id]
		if entrada then
			entrada.Morto = true
		end
		task.delay(1, function()
			RecompensarChefeGuilda(guilda.Id, nil)
		end)
	end)

	-- Se ninguém derrotar o chefe em 15 minutos, ele some sozinho.
	task.delay(TEMPO_MAXIMO_CHEFE_SEGUNDOS, function()
		local entrada = ChefeAtivo[guilda.Id]
		if entrada and not entrada.JaRecompensado then
			ChefeAtivo[guilda.Id] = nil
			if entrada.Modelo and entrada.Modelo.Parent then
				entrada.Modelo:Destroy()
			end
			NotificarGuilda(guilda, "O Chefe da Guilda desapareceu da arena... O líder pode invocá-lo de novo quando o tempo de espera acabar.")
		end
	end)

	TeleportarMembrosParaArena(guilda)
	NotificarGuilda(guilda, "👑 O CHEFE DA GUILDA (" .. chefe.Nome .. ") foi invocado na arena! Derrotem-no juntos! Vocês foram teleportados para a arena.")
	print("[GuildService] Chefe da guilda invocado: " .. guilda.Nome .. " (" .. chefe.Nome .. ", vida dobrada).")
	return { Sucesso = true, Mensagem = "O Chefe da Guilda foi invocado na arena! Boa luta!" }
end

--------------------------------------------------------------------------------
-- Chat da guilda
--------------------------------------------------------------------------------

-- Envia uma mensagem no chat da guilda (cliente -> servidor -> só os
-- membros online da guilda). Guarda as últimas 30 no histórico.
function GuildService.EnviarChatGuilda(player, texto)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return
	end
	if type(texto) ~= "string" then
		return
	end
	if #texto < 1 or #texto > 200 then
		return
	end
	-- Filtra o texto para o chat do Roblox; se o filtro falhar, usa o
	-- texto como está (o servidor do jogo não pode travar por causa disso).
	local textoFiltrado = texto
	local ok, resultado = pcall(function()
		return TextService:FilterStringAsync(texto, player.UserId)
	end)
	if ok and resultado then
		local okChat, filtrado = pcall(function()
			return resultado:GetChatForUserAsync(player.UserId)
		end)
		if okChat and type(filtrado) == "string" then
			textoFiltrado = filtrado
		end
	end
	local mensagem = { De = player.Name, Texto = textoFiltrado, Hora = os.time() }
	local historico = HistoricoChat[guildaId]
	if not historico then
		historico = {}
		HistoricoChat[guildaId] = historico
	end
	table.insert(historico, mensagem)
	while #historico > MAX_HISTORICO_CHAT do
		table.remove(historico, 1)
	end
	if remotes and remotes:FindFirstChild("RE_ChatGuilda") then
		for _, userId in ipairs(guilda.Membros) do
			local membro = Players:GetPlayerByUserId(userId)
			if membro then
				remotes.RE_ChatGuilda:FireClient(membro, mensagem)
			end
		end
	end
end

-- Devolve o histórico curto do chat da guilda do jogador (até 30).
function GuildService.ObterChatGuilda(player)
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return {}
	end
	local historico = HistoricoChat[guildaId]
	if not historico then
		return {}
	end
	local copia = {}
	for _, mensagem in ipairs(historico) do
		table.insert(copia, { De = mensagem.De, Texto = mensagem.Texto, Hora = mensagem.Hora })
	end
	return copia
end

--------------------------------------------------------------------------------
-- Abates (EventoAbate): XP da guilda e progresso das quests
--------------------------------------------------------------------------------

-- Chamado quando um membro da guilda abate um inimigo (via EventoAbate
-- do CombatService, que dispara Fire(player, inimigoId)).
-- Cada abate dá 1 XP para a guilda e soma progresso nas quests aceitas.
function GuildService.RegistrarAbate(player, inimigoId)
	if not player or not player.Parent then
		return
	end
	if type(inimigoId) ~= "string" then
		return
	end
	local guildaId = CarregarJogadorGuilda(player.UserId)
	if not guildaId then
		return
	end
	local guilda = CarregarGuilda(guildaId)
	if not guilda then
		return
	end

	AdicionarXPGilda(guilda, 1)
	AdicionarProgressoQuest(guilda, "abates", 1)

	-- "Coletar 30 ervas juntos": APROXIMAÇÃO — conta abates de slime
	-- verde, o monstro da Floresta associado às ervas de cura, porque
	-- não existe evento de coleta de erva no jogo.
	if inimigoId == "slime_verde" then
		AdicionarProgressoQuest(guilda, "ervas", 1)
	end

	-- "Derrotar 1 chefe de dungeon": qualquer chefe de Inimigos.Chefes.
	if Inimigos.Chefes[inimigoId] then
		AdicionarProgressoQuest(guilda, "chefe_dungeon", 1)
	end

	-- "Derrotar o Chefe da Guilda": EventoAbate com o id do chefe. O
	-- CombatService já destruiu o modelo do chefe nessa hora, então o
	-- ChefeAtivo da guilda aparece sem modelo (ou com Morto = true,
	-- marcado pelo Died). Isso separa o chefe da guilda do Rei Sombrio
	-- normal da dungeon, que não tem entrada em ChefeAtivo.
	if inimigoId == ID_CHEFE_GUILDA then
		local entrada = ChefeAtivo[guilda.Id]
		if entrada and (entrada.Morto or not entrada.Modelo or not entrada.Modelo.Parent) then
			RecompensarChefeGuilda(guilda.Id, player)
		end
	end
end

--------------------------------------------------------------------------------
-- Inicialização
--------------------------------------------------------------------------------

-- Conecta o EventoAbate (ServerStorage ou ServerScriptService, criado
-- pelo Main; escuta também se ele for criado depois).
local function ConectarEventoAbate()
	local function Conectar(evento)
		if evento ~= nil and evento:IsA("BindableEvent") then
			evento.Event:Connect(function(player, inimigoId)
				pcall(GuildService.RegistrarAbate, player, inimigoId)
			end)
		end
	end
	Conectar(ServerStorage:FindFirstChild("EventoAbate"))
	Conectar(ServerScriptService:FindFirstChild("EventoAbate"))
	ServerStorage.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			Conectar(filho)
		end
	end)
	ServerScriptService.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			Conectar(filho)
		end
	end)
end

-- Carrega o índice de guildas e todas as guildas para a memória.
local function CarregarTodasGuildas()
	if not storeGuildas then
		return
	end
	local ok, indice = pcall(function()
		return storeGuildas:GetAsync("indice")
	end)
	if ok and type(indice) == "table" then
		IndiceGuildas = indice
	else
		IndiceGuildas = {}
	end
	for _, id in ipairs(IndiceGuildas) do
		CarregarGuilda(id)
	end
	-- Limpa o índice de ids cujas guildas não existem mais.
	local indiceLimpo = {}
	for _, id in ipairs(IndiceGuildas) do
		if Guildas[id] then
			table.insert(indiceLimpo, id)
		end
	end
	if #indiceLimpo ~= #IndiceGuildas then
		IndiceGuildas = indiceLimpo
		SalvarIndice()
	end
end

-- Inicializa o serviço: abre os DataStores (com fallback em memória),
-- carrega as guildas, cria e conecta todos os remotes, liga o
-- EventoAbate e começa o autosave das guildas a cada 60 segundos.
-- "remotes" é a pasta ReplicatedStorage/Remotes; se não for passada, o
-- serviço procura (ou cria, em último caso) a pasta sozinho.
function GuildService.Init(remotesPassado)
	if iniciado then
		return
	end
	iniciado = true

	if remotesPassado then
		remotes = remotesPassado
	else
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
	end

	-- Abre os DataStores. Se falhar (Studio sem API), segue em memória.
	local okGuildas, store1 = pcall(function()
		return DataStoreService:GetDataStore(NOME_DATASTORE_GUILDAS)
	end)
	if okGuildas then
		storeGuildas = store1
	else
		warn("[GuildService] DataStore de guildas indisponível, usando memória: " .. tostring(store1))
	end
	local okJogador, store2 = pcall(function()
		return DataStoreService:GetDataStore(NOME_DATASTORE_JOGADOR)
	end)
	if okJogador then
		storeJogadorGuilda = store2
	else
		warn("[GuildService] DataStore jogador-guilda indisponível, usando memória: " .. tostring(store2))
	end
	local okRanking, store3 = pcall(function()
		return DataStoreService:GetOrderedDataStore(NOME_ORDERED_RANKING)
	end)
	if okRanking then
		storeRanking = store3
	else
		warn("[GuildService] OrderedDataStore de ranking indisponível, usando memória: " .. tostring(store3))
	end

	CarregarTodasGuildas()

	-- Cria os remotes que ainda não existem.
	for _, nome in ipairs(NOMES_REMOTE_FUNCTIONS) do
		if not remotes:FindFirstChild(nome) then
			local remote = Instance.new("RemoteFunction")
			remote.Name = nome
			remote.Parent = remotes
		end
	end
	for _, nome in ipairs(NOMES_REMOTE_EVENTS) do
		if not remotes:FindFirstChild(nome) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = nome
			remote.Parent = remotes
		end
	end

	-- Conecta as RemoteFunctions. Cada uma devolve {Sucesso, Mensagem}
	-- (ou a tabela pedida) e nunca quebra o servidor: erro vira uma
	-- resposta de falha.
	local function ConectarRF(nome, funcao)
		local remote = remotes:FindFirstChild(nome)
		if not remote then
			return
		end
		remote.OnServerInvoke = function(player, ...)
			local ok, resultado = pcall(funcao, player, ...)
			if ok then
				return resultado
			end
			warn("[GuildService] Erro em " .. nome .. " para " .. player.Name .. ": " .. tostring(resultado))
			return { Sucesso = false, Mensagem = "Ocorreu um erro. Tente de novo." }
		end
	end

	ConectarRF("RF_CriarGuilda", function(player, nome, tag)
		return GuildService.CriarGuilda(player, nome, tag)
	end)
	ConectarRF("RF_ConvidarGuilda", function(player, nomeAlvo)
		return GuildService.ConvidarJogador(player, nomeAlvo)
	end)
	ConectarRF("RF_ResponderConviteGuilda", function(player, aceitou, guildaId)
		return GuildService.ResponderConvite(player, aceitou, guildaId)
	end)
	ConectarRF("RF_SairGuilda", function(player)
		return GuildService.SairGuilda(player)
	end)
	ConectarRF("RF_ExpulsarMembro", function(player, userIdAlvo)
		return GuildService.ExpulsarMembro(player, userIdAlvo)
	end)
	ConectarRF("RF_PromoverMembro", function(player, userIdAlvo)
		return GuildService.PromoverMembro(player, userIdAlvo)
	end)
	ConectarRF("RF_ListarGuildas", function(_player)
		return GuildService.ListarGuildas()
	end)
	ConectarRF("RF_EntrarGuilda", function(player, guildaId)
		return GuildService.EntrarGuilda(player, guildaId)
	end)
	ConectarRF("RF_ObterDadosGuilda", function(player)
		return GuildService.ObterDadosGuilda(player)
	end)
	ConectarRF("RF_ObterRankingGuildas", function(_player)
		return GuildService.ObterRankingGuildas()
	end)
	ConectarRF("RF_InvocarChefeGuilda", function(player)
		return GuildService.InvocarChefeGuilda(player)
	end)
	ConectarRF("RF_AceitarQuestGuilda", function(player, questId)
		return GuildService.AceitarQuestGuilda(player, questId)
	end)
	ConectarRF("RF_ConcluirQuestGuilda", function(player, questId)
		return GuildService.ConcluirQuestGuilda(player, questId)
	end)
	ConectarRF("RF_ObterChatGuilda", function(player)
		return GuildService.ObterChatGuilda(player)
	end)

	-- Chat da guilda (cliente -> servidor).
	local reChat = remotes:FindFirstChild("RE_ChatGuilda")
	if reChat then
		reChat.OnServerEvent:Connect(function(player, texto)
			pcall(GuildService.EnviarChatGuilda, player, texto)
		end)
	end

	-- Abates dos membros (XP da guilda + quests).
	ConectarEventoAbate()

	-- Autosave: salva todas as guildas a cada 60 segundos e limpa
	-- convites expirados.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, guilda in pairs(Guildas) do
				pcall(SalvarGuilda, guilda)
			end
			local agora = os.time()
			for userId, convite in pairs(Convites) do
				if convite.ExpiraEm <= agora then
					Convites[userId] = nil
				end
			end
		end
	end)

	-- Salva tudo quando o servidor fechar.
	pcall(function()
		game:BindToClose(function()
			for _, guilda in pairs(Guildas) do
				pcall(SalvarGuilda, guilda)
			end
			pcall(SalvarIndice)
		end)
	end)

	print("[GuildService] Sistema de guildas de Aethelgard iniciado (" .. tostring(#IndiceGuildas) .. " guildas carregadas).")
end

return GuildService
