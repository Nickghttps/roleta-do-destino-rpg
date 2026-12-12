-- Local no Studio: ServerScriptService/Services/DuelService.lua
-- O que faz: duelos PvP de Aethelgard, em dois formatos:
--
-- 1V1 POR CONVITE: um jogador desafia outro pelo nome (RF_ConvidarDuelo);
-- o alvo recebe o convite (RE_ConviteDuelo) e aceita ou recusa
-- (RF_ResponderDuelo). Ao aceitar, os dois vão para a arena 1v1.
--
-- FILA POR MODO (1v1, 2v2, 5v5 e 10v10): RF_EntrarFilaDuelo (arg: modo)
-- e RF_SairFilaDuelo. Quando há jogadores suficientes na fila de um
-- modo, dois times balanceados por Poder são formados (draft serpente:
-- o mais forte vai para um lado, o segundo para o outro, alternando
-- Azul, Vermelho, Vermelho, Azul...) e a luta começa na arena de times.
--
-- ARENAS: a arena 1v1 fica a y=600 (plataforma com paredes); a arena de
-- times fica a y=700, é maior (100x100) e tem dois lados — time azul e
-- time vermelho — com spawns separados e uma faixa colorida na cabeça
-- de cada jogador (azul ou vermelha) para identificar o time.
--
-- LUTA: contagem regressiva de 3 segundos; vence quem derrotar o outro
-- (1v1) ou eliminar todo o time adversário (modos de time). Quem sair
-- do jogo no meio do duelo conta como derrotado. O vencedor (ou cada
-- vencedor do time) ganha ouro, XP e pontos de duelo. O dano entre
-- jogadores passa pelo CombatService.DanoJogador.
--
-- RANKING POR MODO: um OrderedDataStore por modo ("RankingDuelos_1v1",
-- "RankingDuelos_2v2", "RankingDuelos_5v5", "RankingDuelos_10v10") e
-- RF_ObterRankingDuelos (arg: modo) devolvendo top 10 + posição do
-- jogador. Sem argumento, o modo é "1v1".
--
-- O torneio do EventService reutiliza o 1v1: IniciarDuelo aceita as
-- opções {Torneio = true, AoTerminar = função(vencedor, perdedor)}.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))

local DuelService = {}

-- Modos de duelo: tamanho de cada time e total de jogadores na luta.
local MODOS = {
	["1v1"] = { TamanhoTime = 1, Jogadores = 2 },
	["2v2"] = { TamanhoTime = 2, Jogadores = 4 },
	["5v5"] = { TamanhoTime = 5, Jogadores = 10 },
	["10v10"] = { TamanhoTime = 10, Jogadores = 20 },
}
local ORDEM_MODOS = { "1v1", "2v2", "5v5", "10v10" }

-- Recompensas por vencedor de duelo (o pote do time é 100 ouro e 50 XP
-- por jogador do time vencedor, dividido igualmente entre eles; cada
-- vencedor ganha também +1 ponto de duelo no ranking do modo).
local OURO_POR_VENCEDOR = 100
local XP_POR_VENCEDOR = 50
local PONTOS_VITORIA = 1

-- Duração máxima de um duelo em segundos. Se o tempo acabar, vence
-- quem estiver com mais vida (1v1) ou o time com mais vida total
-- (modos de time). Empate: ninguém ganha pontos.
local DURACAO_MAXIMA_DUELO = 180

-- Arena 1v1: posição e tamanho. Fica a y=600, longe de todo o mundo.
local POSICAO_ARENA = Vector3.new(0, 600, 0)
local TAMANHO_ARENA = Vector3.new(60, 1, 60)
local ALTURA_PAREDE = 12

-- Arena de times: maior, a y=700, com dois lados (azul e vermelho).
local POSICAO_ARENA_TIMES = Vector3.new(0, 700, 0)
local TAMANHO_ARENA_TIMES = Vector3.new(100, 1, 100)
local ALTURA_PAREDE_TIMES = 12
local COR_TIME_AZUL = Color3.fromRGB(60, 120, 255)
local COR_TIME_VERMELHO = Color3.fromRGB(255, 60, 60)

local iniciado = false
local remotes = nil

-- DataStores do ranking, um par (ordered + detalhes) por modo.
local orderedStores = {}
local dadosStores = {}

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
-- Chave: modo → UserId → {Nome, Pontos, Vitorias}.
local MemoriaPorModo = {
	["1v1"] = {},
	["2v2"] = {},
	["5v5"] = {},
	["10v10"] = {},
}

-- Duelos ativos. Chave: UserId de um participante.
-- Valor: {Modo, Estado, Inicio, Jogadores, Times = {Azul, Vermelho},
-- TimeDe = {[UserId] = "Azul"/"Vermelho"}, Mortos = {[UserId] = true},
-- Posicoes = {[UserId] = CFrame}, Faixas = {[UserId] = instance},
-- Desafiador, Alvo, Torneio, AoTerminar}.
local duelosAtivos = {}

-- Filas por modo. Chave: modo → array de jogadores esperando.
local filas = {
	["1v1"] = {},
	["2v2"] = {},
	["5v5"] = {},
	["10v10"] = {},
}

-- Convites pendentes de 1v1. Chave: nome do alvo (minúsculo).
-- Valor: {Desafiador = player, Expira = os.clock() + 60}.
local convitesPendentes = {}

-- CombatService, carregado com preguiça (só para dar o XP da vitória
-- com level-up). Se não existir, o XP é somado direto nos dados.
local combatServiceCache = nil
local combatServiceTentado = false

local function ObterCombatService()
	if not combatServiceTentado then
		combatServiceTentado = true
		local modulo = script.Parent:FindFirstChild("CombatService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				combatServiceCache = servico
			end
		end
	end
	return combatServiceCache
end

-- Dá XP ao jogador, usando o CombatService quando ele existir (para
-- subir de nível) ou somando direto nos dados quando não existir.
local function DarXP(player, quantidade)
	local combat = ObterCombatService()
	if combat and combat.GanharXP then
		local ok = pcall(combat.GanharXP, player, quantidade)
		if ok then
			return
		end
	end
	local dados = DataService.ObterDados(player)
	dados.XP = (dados.XP or 0) + quantidade
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)
end

-- Devolve true quando o modo existe ("1v1", "2v2", "5v5" ou "10v10").
local function ModoValido(modo)
	return type(modo) == "string" and MODOS[modo] ~= nil
end

-- Devolve o Poder de um jogador (0 se não der para ler os dados).
local function PoderDoJogador(player)
	local ok, dados = pcall(DataService.ObterDados, player)
	if ok and type(dados) == "table" then
		return dados.Poder or 0
	end
	return 0
end

--------------------------------------------------------------------------------
-- Arenas
--------------------------------------------------------------------------------

-- Cria a arena de duelos 1v1 a y=600 (ou reutiliza a que já existe) e
-- devolve o modelo. Plataforma com paredes e dois pontos de surgimento
-- nas pontas opostas ("SpawnA" e "SpawnB").
function DuelService.ObterArena()
	local arena = workspace:FindFirstChild("ArenaDuelos")
	if arena then
		return arena
	end

	arena = Instance.new("Model")
	arena.Name = "ArenaDuelos"

	local chao = Instance.new("Part")
	chao.Name = "Chao"
	chao.Size = TAMANHO_ARENA
	chao.Position = POSICAO_ARENA
	chao.Anchored = true
	chao.Material = Enum.Material.Slate
	chao.Color = Color3.fromRGB(60, 60, 80)
	chao.Parent = arena

	-- Paredes ao redor, para ninguém cair da arena no meio do duelo.
	local paredes = {
		{ Nome = "ParedeNorte", Tamanho = Vector3.new(TAMANHO_ARENA.X, ALTURA_PAREDE, 1), Deslocamento = Vector3.new(0, ALTURA_PAREDE / 2, -TAMANHO_ARENA.Z / 2) },
		{ Nome = "ParedeSul", Tamanho = Vector3.new(TAMANHO_ARENA.X, ALTURA_PAREDE, 1), Deslocamento = Vector3.new(0, ALTURA_PAREDE / 2, TAMANHO_ARENA.Z / 2) },
		{ Nome = "ParedeLeste", Tamanho = Vector3.new(1, ALTURA_PAREDE, TAMANHO_ARENA.Z), Deslocamento = Vector3.new(TAMANHO_ARENA.X / 2, ALTURA_PAREDE / 2, 0) },
		{ Nome = "ParedeOeste", Tamanho = Vector3.new(1, ALTURA_PAREDE, TAMANHO_ARENA.Z), Deslocamento = Vector3.new(-TAMANHO_ARENA.X / 2, ALTURA_PAREDE / 2, 0) },
	}
	for _, info in ipairs(paredes) do
		local parede = Instance.new("Part")
		parede.Name = info.Nome
		parede.Size = info.Tamanho
		parede.Position = POSICAO_ARENA + info.Deslocamento
		parede.Anchored = true
		parede.Material = Enum.Material.Slate
		parede.Color = Color3.fromRGB(40, 40, 60)
		parede.Parent = arena
	end

	-- Pontos de surgimento dos duelistas, em pontas opostas.
	local spawnA = Instance.new("Part")
	spawnA.Name = "SpawnA"
	spawnA.Size = Vector3.new(4, 1, 4)
	spawnA.Position = POSICAO_ARENA + Vector3.new(-20, 1, 0)
	spawnA.Anchored = true
	spawnA.Transparency = 1
	spawnA.CanCollide = false
	spawnA.Parent = arena

	local spawnB = Instance.new("Part")
	spawnB.Name = "SpawnB"
	spawnB.Size = Vector3.new(4, 1, 4)
	spawnB.Position = POSICAO_ARENA + Vector3.new(20, 1, 0)
	spawnB.Anchored = true
	spawnB.Transparency = 1
	spawnB.CanCollide = false
	spawnB.Parent = arena

	arena.Parent = workspace
	return arena
end

-- Cria a arena de times a y=700 (ou reutiliza a que já existe) e
-- devolve o modelo. É maior que a arena 1v1 (100x100) e tem 10 pontos
-- de surgimento de cada lado: "SpawnAzul_1" a "SpawnAzul_10" no lado
-- oeste (x = -40) e "SpawnVermelho_1" a "SpawnVermelho_10" no lado
-- leste (x = +40).
function DuelService.ObterArenaTimes()
	local arena = workspace:FindFirstChild("ArenaTimes")
	if arena then
		return arena
	end

	arena = Instance.new("Model")
	arena.Name = "ArenaTimes"

	local chao = Instance.new("Part")
	chao.Name = "Chao"
	chao.Size = TAMANHO_ARENA_TIMES
	chao.Position = POSICAO_ARENA_TIMES
	chao.Anchored = true
	chao.Material = Enum.Material.Slate
	chao.Color = Color3.fromRGB(50, 50, 70)
	chao.Parent = arena

	local paredes = {
		{ Nome = "ParedeNorte", Tamanho = Vector3.new(TAMANHO_ARENA_TIMES.X, ALTURA_PAREDE_TIMES, 1), Deslocamento = Vector3.new(0, ALTURA_PAREDE_TIMES / 2, -TAMANHO_ARENA_TIMES.Z / 2) },
		{ Nome = "ParedeSul", Tamanho = Vector3.new(TAMANHO_ARENA_TIMES.X, ALTURA_PAREDE_TIMES, 1), Deslocamento = Vector3.new(0, ALTURA_PAREDE_TIMES / 2, TAMANHO_ARENA_TIMES.Z / 2) },
		{ Nome = "ParedeLeste", Tamanho = Vector3.new(1, ALTURA_PAREDE_TIMES, TAMANHO_ARENA_TIMES.Z), Deslocamento = Vector3.new(TAMANHO_ARENA_TIMES.X / 2, ALTURA_PAREDE_TIMES / 2, 0) },
		{ Nome = "ParedeOeste", Tamanho = Vector3.new(1, ALTURA_PAREDE_TIMES, TAMANHO_ARENA_TIMES.Z), Deslocamento = Vector3.new(-TAMANHO_ARENA_TIMES.X / 2, ALTURA_PAREDE_TIMES / 2, 0) },
	}
	for _, info in ipairs(paredes) do
		local parede = Instance.new("Part")
		parede.Name = info.Nome
		parede.Size = info.Tamanho
		parede.Position = POSICAO_ARENA_TIMES + info.Deslocamento
		parede.Anchored = true
		parede.Material = Enum.Material.Slate
		parede.Color = Color3.fromRGB(35, 35, 55)
		parede.Parent = arena
	end

	-- Linha do meio, marcando a divisão entre os dois lados.
	local meio = Instance.new("Part")
	meio.Name = "LinhaMeio"
	meio.Size = Vector3.new(1, 0.2, TAMANHO_ARENA_TIMES.Z)
	meio.Position = POSICAO_ARENA_TIMES + Vector3.new(0, 0.6, 0)
	meio.Anchored = true
	meio.Material = Enum.Material.Neon
	meio.Color = Color3.fromRGB(255, 255, 255)
	meio.Parent = arena

	-- 10 spawns por lado, espalhados em fileira (z de -36 a +36).
	for i = 1, 10 do
		local z = -36 + (i - 1) * 8
		local spawnAzul = Instance.new("Part")
		spawnAzul.Name = "SpawnAzul_" .. i
		spawnAzul.Size = Vector3.new(4, 1, 4)
		spawnAzul.Position = POSICAO_ARENA_TIMES + Vector3.new(-40, 1, z)
		spawnAzul.Anchored = true
		spawnAzul.Transparency = 1
		spawnAzul.CanCollide = false
		spawnAzul.Parent = arena

		local spawnVermelho = Instance.new("Part")
		spawnVermelho.Name = "SpawnVermelho_" .. i
		spawnVermelho.Size = Vector3.new(4, 1, 4)
		spawnVermelho.Position = POSICAO_ARENA_TIMES + Vector3.new(40, 1, z)
		spawnVermelho.Anchored = true
		spawnVermelho.Transparency = 1
		spawnVermelho.CanCollide = false
		spawnVermelho.Parent = arena
	end

	arena.Parent = workspace
	return arena
end

--------------------------------------------------------------------------------
-- Consulta de duelo (usada pelo CombatService para o dano PvP)
--------------------------------------------------------------------------------

-- Devolve o duelo ativo de um jogador, ou nil se ele não estiver em duelo.
function DuelService.ObterDuelo(player)
	if not player then
		return nil
	end
	return duelosAtivos[player.UserId]
end

-- Devolve true quando o jogador está num duelo em andamento (contagem
-- ou luta). O CombatService só deixa o dano PvP acontecer na luta.
function DuelService.EmDuelo(player)
	return DuelService.ObterDuelo(player) ~= nil
end

-- Devolve o time ("Azul" ou "Vermelho") de um jogador no duelo, ou nil.
function DuelService.ObterTime(player)
	local duelo = DuelService.ObterDuelo(player)
	if not duelo then
		return nil
	end
	return duelo.TimeDe[player.UserId]
end

-- Devolve os oponentes de um jogador no duelo ativo (o time adversário
-- inteiro, vivos ou não — o CombatService filtra os vivos e o alcance).
-- No 1v1 devolve uma lista com o outro duelista.
function DuelService.ObterOponentes(player)
	local duelo = DuelService.ObterDuelo(player)
	if not duelo then
		return {}
	end
	local meuTime = duelo.TimeDe[player.UserId]
	if not meuTime then
		return {}
	end
	local outroTime = meuTime == "Azul" and "Vermelho" or "Azul"
	return duelo.Times[outroTime] or {}
end

-- Devolve um oponente do jogador (o primeiro do time adversário), ou
-- nil. Mantido para compatibilidade; o dano PvP usa ObterOponentes.
function DuelService.ObterOponente(player)
	local oponentes = DuelService.ObterOponentes(player)
	return oponentes[1]
end

--------------------------------------------------------------------------------
-- Ranking de duelos por modo
--------------------------------------------------------------------------------

-- Grava os pontos de duelo de um jogador no ranking do modo.
local function GravarPontos(player, pontos, vitorias, modo)
	local userId = player.UserId
	local detalhes = { Nome = player.Name, Pontos = pontos, Vitorias = vitorias }
	local orderedStore = orderedStores[modo]
	local dadosStore = dadosStores[modo]
	if orderedStore and dadosStore then
		local gravouOrdered = pcall(function()
			orderedStore:SetAsync(tostring(userId), pontos)
		end)
		local gravouDados = pcall(function()
			dadosStore:SetAsync("jogador_" .. userId, detalhes)
		end)
		if not gravouOrdered or not gravouDados then
			MemoriaPorModo[modo][userId] = detalhes
			warn("[DuelService] Falha ao gravar pontos de duelo (" .. modo .. ") de " .. player.Name .. ", usando memória.")
		end
	else
		MemoriaPorModo[modo][userId] = detalhes
	end
end

-- Busca os detalhes de um jogador no DataStore do modo (com fallback
-- na memória). Se não houver detalhes, devolve um genérico.
local function BuscarDetalhes(userId, pontos, modo)
	local dadosStore = dadosStores[modo]
	if dadosStore then
		local ok, detalhes = pcall(function()
			return dadosStore:GetAsync("jogador_" .. userId)
		end)
		if ok and type(detalhes) == "table" then
			return detalhes
		end
	end
	if MemoriaPorModo[modo][userId] then
		return MemoriaPorModo[modo][userId]
	end
	return { Nome = "Herói", Pontos = pontos, Vitorias = 0 }
end

-- Devolve o top N do ranking de duelos de um modo:
-- {Posicao, Nome, Pontos, Vitorias}.
local function BuscarTop(limite, modo)
	local topo = {}
	local orderedStore = orderedStores[modo]
	if orderedStore then
		local ok, paginas = pcall(function()
			return orderedStore:GetSortedAsync(false, limite)
		end)
		if ok and paginas then
			local paginaOk, pagina = pcall(function()
				return paginas:GetCurrentPage()
			end)
			if paginaOk and type(pagina) == "table" then
				for posicao, entrada in ipairs(pagina) do
					local userId = tonumber(entrada.key)
					local detalhes = BuscarDetalhes(userId, entrada.value, modo)
					table.insert(topo, {
						Posicao = posicao,
						Nome = detalhes.Nome or "Herói",
						Pontos = entrada.value,
						Vitorias = detalhes.Vitorias or 0,
					})
				end
				return topo
			end
		end
		warn("[DuelService] Falha ao ler o top do ranking de duelos (" .. modo .. "), usando memória.")
	end

	local lista = {}
	for _, detalhes in pairs(MemoriaPorModo[modo]) do
		table.insert(lista, detalhes)
	end
	table.sort(lista, function(a, b)
		return (a.Pontos or 0) > (b.Pontos or 0)
	end)
	for posicao = 1, math.min(limite, #lista) do
		local detalhes = lista[posicao]
		table.insert(topo, {
			Posicao = posicao,
			Nome = detalhes.Nome or "Herói",
			Pontos = detalhes.Pontos or 0,
			Vitorias = detalhes.Vitorias or 0,
		})
	end
	return topo
end

-- Devolve a posição (1 = topo) de um jogador no ranking do modo, ou nil.
local function BuscarPosicao(userId, modo)
	local orderedStore = orderedStores[modo]
	if orderedStore then
		local ok, posicao = pcall(function()
			local paginas = orderedStore:GetSortedAsync(false, 100)
			local contador = 0
			while true do
				for _, entrada in ipairs(paginas:GetCurrentPage()) do
					contador = contador + 1
					if entrada.key == tostring(userId) then
						return contador
					end
					if contador >= 200 then
						return nil
					end
				end
				if paginas.IsFinished or contador >= 200 then
					return nil
				end
				paginas:AdvanceToNextPageAsync()
			end
		end)
		if ok then
			return posicao
		end
		warn("[DuelService] Falha ao buscar posição no ranking de duelos (" .. modo .. "), usando memória.")
	end

	local lista = {}
	for id, detalhes in pairs(MemoriaPorModo[modo]) do
		table.insert(lista, { UserId = id, Pontos = detalhes.Pontos or 0 })
	end
	table.sort(lista, function(a, b)
		return a.Pontos > b.Pontos
	end)
	for posicao, entrada in ipairs(lista) do
		if entrada.UserId == userId then
			return posicao
		end
	end
	return nil
end

-- Lê os pontos e vitórias atuais de um jogador no ranking do modo.
local function LerPontosAtuais(player, modo)
	local detalhes = MemoriaPorModo[modo][player.UserId]
	if detalhes then
		return detalhes.Pontos or 0, detalhes.Vitorias or 0
	end
	local dadosStore = dadosStores[modo]
	if dadosStore then
		local ok, salvo = pcall(function()
			return dadosStore:GetAsync("jogador_" .. player.UserId)
		end)
		if ok and type(salvo) == "table" then
			return salvo.Pontos or 0, salvo.Vitorias or 0
		end
	end
	return 0, 0
end

-- Monta a resposta da RF_ObterRankingDuelos para um modo:
-- {Top = até 10 entradas, MinhaPosicao, MeusPontos, MinhasVitorias, Modo}.
-- Sem modo (ou modo inválido), usa "1v1".
function DuelService.ObterRankingDuelos(player, modo)
	if not ModoValido(modo) then
		modo = "1v1"
	end
	local meusPontos, minhasVitorias = LerPontosAtuais(player, modo)
	return {
		Top = BuscarTop(10, modo),
		MinhaPosicao = BuscarPosicao(player.UserId, modo),
		MeusPontos = meusPontos,
		MinhasVitorias = minhasVitorias,
		Modo = modo,
	}
end

-- Soma pontos de duelo ao jogador no ranking do modo e grava.
-- Devolve o total de pontos do jogador no modo.
function DuelService.AdicionarPontos(player, pontos, modo)
	if not ModoValido(modo) then
		modo = "1v1"
	end
	local total, vitorias = LerPontosAtuais(player, modo)
	total = total + pontos
	vitorias = vitorias + 1
	GravarPontos(player, total, vitorias, modo)
	return total
end

--------------------------------------------------------------------------------
-- Fluxo do duelo (1v1 e times)
--------------------------------------------------------------------------------

-- Devolve os nomes dos jogadores de uma lista, para o placar do cliente.
local function NomesDosJogadores(lista)
	local nomes = {}
	for _, player in ipairs(lista) do
		table.insert(nomes, player.Name)
	end
	return nomes
end

-- Envia o status do duelo a todos os participantes (contagem, início
-- e fim). O DuelUI usa estes dados para o placar e a contagem.
local function EnviarStatus(duelo, dadosStatus)
	if not remotes then
		return
	end
	local evento = remotes:FindFirstChild("RE_DueloStatus")
	if not evento then
		return
	end
	dadosStatus.Modo = duelo.Modo
	dadosStatus.TimeAzul = NomesDosJogadores(duelo.Times.Azul)
	dadosStatus.TimeVermelho = NomesDosJogadores(duelo.Times.Vermelho)
	if duelo.Desafiador then
		dadosStatus.Desafiador = duelo.Desafiador.Name
	end
	if duelo.Alvo then
		dadosStatus.Alvo = duelo.Alvo.Name
	end
	for _, player in ipairs(duelo.Jogadores) do
		if player and player.Parent then
			evento:FireClient(player, dadosStatus)
		end
	end
end

-- Avisa todo o servidor por texto (usa o RE_Notificar do Main).
local function NotificarTodos(texto)
	if remotes and remotes:FindFirstChild("RE_Notificar") then
		remotes.RE_Notificar:FireAllClients(texto)
	end
end

-- Avisa um jogador por texto.
local function Notificar(player, texto)
	if remotes and remotes:FindFirstChild("RE_Notificar") then
		remotes.RE_Notificar:FireClient(player, texto)
	end
end

-- Devolve true quando o jogador está vivo no duelo: existe, tem
-- personagem com vida e não foi derrotado neste duelo. Jogadores
-- derrotados renascem na cidade, mas continuam marcados como mortos
-- no duelo (tabela Mortos), para o time não "reviver" por engano.
local function JogadorVivoNoDuelo(duelo, player)
	if duelo.Mortos[player.UserId] then
		return false
	end
	if not player.Parent then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Devolve true quando todos os jogadores de um time foram derrotados.
local function TimeEliminado(duelo, nomeTime)
	for _, player in ipairs(duelo.Times[nomeTime]) do
		if JogadorVivoNoDuelo(duelo, player) then
			return false
		end
	end
	return true
end

-- Soma a vida atual de um time (derrotados contam como 0).
local function VidaTotalTime(duelo, nomeTime)
	local total = 0
	for _, player in ipairs(duelo.Times[nomeTime]) do
		if not duelo.Mortos[player.UserId] then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				total = total + humanoid.Health
			end
		end
	end
	return total
end

-- Teleporta um jogador para uma posição e devolve o CFrame antigo.
local function TeleportarJogador(player, posicaoDestino)
	local character = player.Character
	if not character then
		return nil
	end
	local raiz = character:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return nil
	end
	local posicaoAntiga = raiz.CFrame
	raiz.CFrame = CFrame.new(posicaoDestino)
	return posicaoAntiga
end

-- Cura a vida de um jogador por completo.
local function CurarJogador(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
end

-- Coloca uma faixa colorida na cabeça do jogador para identificar o
-- time (azul ou vermelha). Devolve a parte criada.
local function CriarFaixaTime(player, cor)
	local character = player.Character
	if not character then
		return nil
	end
	local cabeca = character:FindFirstChild("Head")
	if not cabeca then
		return nil
	end
	local faixa = Instance.new("Part")
	faixa.Name = "FaixaTime"
	faixa.Size = Vector3.new(1.3, 0.35, 1.3)
	faixa.Color = cor
	faixa.Material = Enum.Material.Neon
	faixa.CanCollide = false
	faixa.CFrame = cabeca.CFrame * CFrame.new(0, 0.55, 0)
	local solda = Instance.new("Weld")
	solda.Part0 = cabeca
	solda.Part1 = faixa
	solda.C0 = CFrame.new(0, 0.55, 0)
	solda.Parent = faixa
	faixa.Parent = character
	return faixa
end

-- Devolve um jogador à posição que ele tinha antes do duelo, com vida
-- cheia, e tira a faixa do time dele.
local function DevolverJogador(duelo, player)
	if not player or not player.Parent then
		return
	end
	local faixa = duelo.Faixas[player.UserId]
	if faixa and faixa.Parent then
		faixa:Destroy()
	end
	duelo.Faixas[player.UserId] = nil
	CurarJogador(player)
	local posicaoAntiga = duelo.Posicoes[player.UserId]
	local character = player.Character
	local raiz = character and character:FindFirstChild("HumanoidRootPart")
	if raiz and posicaoAntiga then
		raiz.CFrame = posicaoAntiga
	end
end

-- Tira um duelo da lista de ativos.
local function RemoverDuelo(duelo)
	for _, player in ipairs(duelo.Jogadores) do
		duelosAtivos[player.UserId] = nil
	end
end

-- Dá as recompensas da vitória aos vencedores: o pote é 100 ouro e
-- 50 XP por vencedor, dividido igualmente entre eles, e cada vencedor
-- ganha +1 ponto de duelo no ranking do modo. Em torneio, não há
-- recompensa aqui (o EventService premia o campeão).
local function DarRecompensas(duelo, vencedores)
	local quantidade = #vencedores
	if quantidade == 0 or duelo.Torneio then
		return
	end
	local poteOuro = OURO_POR_VENCEDOR * quantidade
	local poteXP = XP_POR_VENCEDOR * quantidade
	local ouroCada = math.floor(poteOuro / quantidade)
	local xpCada = math.floor(poteXP / quantidade)
	for i, player in ipairs(vencedores) do
		if player.Parent then
			local ouro = ouroCada
			local xp = xpCada
			-- O resto da divisão vai para o primeiro vencedor.
			if i == 1 then
				ouro = ouro + (poteOuro - ouroCada * quantidade)
				xp = xp + (poteXP - xpCada * quantidade)
			end
			local dados = DataService.ObterDados(player)
			dados.Ouro = (dados.Ouro or 0) + ouro
			DataService.SalvarDados(player, dados)
			DarXP(player, xp)
			DuelService.AdicionarPontos(player, PONTOS_VITORIA, duelo.Modo)
			DataService.EnviarDados(player)
			Notificar(player, "Vitória no duelo (" .. duelo.Modo .. ")! +" .. ouro .. " ouro, +" .. xp .. " XP e +1 ponto de duelo!")
		end
	end
end

-- Encerra o duelo: anuncia o vencedor, dá as recompensas, devolve
-- todo mundo ao mundo e chama o callback de torneio, se houver.
-- "vencedor" pode ser um jogador (1v1), "Azul"/"Vermelho" (o time
-- vencedor) ou nil (empate por tempo).
function DuelService.EncerrarDuelo(duelo, vencedor)
	if not duelo then
		return
	end
	-- Evita encerrar o mesmo duelo duas vezes (morte + saída, por exemplo).
	if duelo.Estado == "Fim" then
		return
	end
	duelo.Estado = "Fim"
	RemoverDuelo(duelo)

	local vencedores = {}
	local perdedores = {}
	local nomeVencedor = nil
	if type(vencedor) == "string" then
		vencedores = duelo.Times[vencedor] or {}
		local outroTime = vencedor == "Azul" and "Vermelho" or "Azul"
		perdedores = duelo.Times[outroTime] or {}
		nomeVencedor = "Time " .. vencedor
	elseif vencedor then
		vencedores = { vencedor }
		for _, player in ipairs(duelo.Jogadores) do
			if player ~= vencedor then
				table.insert(perdedores, player)
			end
		end
		nomeVencedor = vencedor.Name
	end

	if #vencedores > 0 then
		DarRecompensas(duelo, vencedores)
		for _, player in ipairs(perdedores) do
			if player.Parent then
				Notificar(player, "Seu time perdeu o duelo (" .. duelo.Modo .. ").")
			end
		end
		EnviarStatus(duelo, { Tipo = "Fim", Vencedor = nomeVencedor })
		if duelo.Modo == "1v1" then
			NotificarTodos("⚔️ " .. nomeVencedor .. " venceu o duelo contra " .. (perdedores[1] and perdedores[1].Name or "?") .. "!")
		else
			NotificarTodos("⚔️ O " .. nomeVencedor .. " venceu o duelo " .. duelo.Modo .. "!")
		end
	else
		-- Empate (tempo esgotado com a mesma vida): ninguém ganha nada.
		EnviarStatus(duelo, { Tipo = "Fim", Vencedor = nil })
		NotificarTodos("⚔️ O duelo (" .. duelo.Modo .. ") terminou empatado!")
	end

	-- Devolve todo mundo ao mundo (com vida cheia e sem a faixa).
	-- Quem morreu no duelo renasce no spawn normal; a cura e o
	-- teleporte só valem para quem ainda está vivo na arena.
	for _, player in ipairs(duelo.Jogadores) do
		DevolverJogador(duelo, player)
	end

	-- Callback do torneio, se houver (o EventService decide quem avança).
	if duelo.AoTerminar then
		local vencedorJogador = vencedores[1]
		local perdedorJogador = perdedores[1]
		local ok, erro = pcall(duelo.AoTerminar, vencedorJogador, perdedorJogador)
		if not ok then
			warn("[DuelService] Erro no callback de fim de duelo: " .. tostring(erro))
		end
	end
end

-- Liga a detecção de morte de um participante durante o duelo. Quando
-- alguém morre, marca na tabela Mortos e verifica se o time dele foi
-- eliminado (no 1v1, a morte decide na hora).
local function ObservarMorte(duelo, player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		duelo.Mortos[player.UserId] = true
		if duelo.Estado == "Fim" then
			return
		end
		local meuTime = duelo.TimeDe[player.UserId]
		if not meuTime then
			return
		end
		if not TimeEliminado(duelo, meuTime) then
			return
		end
		local outroTime = meuTime == "Azul" and "Vermelho" or "Azul"
		if duelo.Modo == "1v1" then
			-- 1v1: o vencedor é o outro jogador, não o time.
			DuelService.EncerrarDuelo(duelo, duelo.Times[outroTime][1])
		else
			DuelService.EncerrarDuelo(duelo, outroTime)
		end
	end)
end

-- Lógica comum de início de luta (1v1 e times): teleporta cada time
-- para o seu lado da arena, cura todo mundo, coloca a faixa do time
-- (modos de time), liga a detecção de morte, faz a contagem de 3
-- segundos e depois libera a luta, com tempo máximo.
local function IniciarLuta(duelo)
	local arena = nil
	local spawnsAzul = {}
	local spawnsVermelho = {}
	if duelo.Modo == "1v1" then
		arena = DuelService.ObterArena()
		table.insert(spawnsAzul, arena:FindFirstChild("SpawnA"))
		table.insert(spawnsVermelho, arena:FindFirstChild("SpawnB"))
	else
		arena = DuelService.ObterArenaTimes()
		for i = 1, 10 do
			table.insert(spawnsAzul, arena:FindFirstChild("SpawnAzul_" .. i))
			table.insert(spawnsVermelho, arena:FindFirstChild("SpawnVermelho_" .. i))
		end
	end
	if not arena or #spawnsAzul == 0 or #spawnsVermelho == 0 then
		return false, "A arena de duelos não está pronta."
	end

	-- Teleporta cada time para o seu lado e cura todo mundo.
	for _, nomeTime in ipairs({ "Azul", "Vermelho" }) do
		local spawns = nomeTime == "Azul" and spawnsAzul or spawnsVermelho
		local cor = nomeTime == "Azul" and COR_TIME_AZUL or COR_TIME_VERMELHO
		for i, player in ipairs(duelo.Times[nomeTime]) do
			local spawn = spawns[((i - 1) % #spawns) + 1]
			if spawn then
				duelo.Posicoes[player.UserId] = TeleportarJogador(player, spawn.Position + Vector3.new(0, 2, 0))
			end
			CurarJogador(player)
			if duelo.Modo ~= "1v1" then
				duelo.Faixas[player.UserId] = CriarFaixaTime(player, cor)
			end
			ObservarMorte(duelo, player)
		end
	end

	-- Contagem regressiva de 3 segundos, depois a luta começa.
	EnviarStatus(duelo, { Tipo = "Contagem", Segundos = 3 })
	task.spawn(function()
		for segundos = 3, 1, -1 do
			if duelo.Estado == "Fim" then
				return
			end
			EnviarStatus(duelo, { Tipo = "Contagem", Segundos = segundos })
			task.wait(1)
		end
		if duelo.Estado == "Fim" then
			return
		end
		duelo.Estado = "Lutando"
		duelo.Inicio = os.clock()
		EnviarStatus(duelo, { Tipo = "Inicio" })
		-- Tempo máximo: quando acabar, vence quem tem mais vida.
		task.spawn(function()
			task.wait(DURACAO_MAXIMA_DUELO)
			if duelo.Estado ~= "Lutando" then
				return
			end
			if duelo.Modo == "1v1" then
				local vidaAzul = VidaTotalTime(duelo, "Azul")
				local vidaVermelho = VidaTotalTime(duelo, "Vermelho")
				if vidaAzul == vidaVermelho then
					DuelService.EncerrarDuelo(duelo, nil)
				elseif vidaAzul > vidaVermelho then
					DuelService.EncerrarDuelo(duelo, duelo.Times.Azul[1])
				else
					DuelService.EncerrarDuelo(duelo, duelo.Times.Vermelho[1])
				end
			else
				local vidaAzul = VidaTotalTime(duelo, "Azul")
				local vidaVermelho = VidaTotalTime(duelo, "Vermelho")
				if vidaAzul == vidaVermelho then
					DuelService.EncerrarDuelo(duelo, nil)
				elseif vidaAzul > vidaVermelho then
					DuelService.EncerrarDuelo(duelo, "Azul")
				else
					DuelService.EncerrarDuelo(duelo, "Vermelho")
				end
			end
		end)
	end)

	return true
end

-- Monta a tabela do duelo a partir dos dois times e registra todo
-- mundo como participante. "opcoes" é opcional: {Torneio, AoTerminar,
-- Desafiador, Alvo}.
local function CriarDuelo(timeAzul, timeVermelho, modo, opcoes)
	opcoes = opcoes or {}
	local duelo = {
		Modo = modo,
		Estado = "Contagem",
		Inicio = os.clock(),
		Jogadores = {},
		Times = { Azul = timeAzul, Vermelho = timeVermelho },
		TimeDe = {},
		Mortos = {},
		Posicoes = {},
		Faixas = {},
		Desafiador = opcoes.Desafiador,
		Alvo = opcoes.Alvo,
		Torneio = opcoes.Torneio == true,
		AoTerminar = opcoes.AoTerminar,
	}
	for _, player in ipairs(timeAzul) do
		table.insert(duelo.Jogadores, player)
		duelo.TimeDe[player.UserId] = "Azul"
		duelosAtivos[player.UserId] = duelo
	end
	for _, player in ipairs(timeVermelho) do
		table.insert(duelo.Jogadores, player)
		duelo.TimeDe[player.UserId] = "Vermelho"
		duelosAtivos[player.UserId] = duelo
	end
	return duelo
end

-- Começa um duelo 1v1 entre dois jogadores. "opcoes" é opcional:
-- {Torneio = true, AoTerminar = função(vencedor, perdedor)}.
-- Devolve true quando o duelo começou, ou false + mensagem de erro.
function DuelService.IniciarDuelo(desafiador, alvo, opcoes)
	opcoes = opcoes or {}
	if not desafiador or not desafiador.Parent or not alvo or not alvo.Parent then
		return false, "Jogador não encontrado."
	end
	if DuelService.EmDuelo(desafiador) or DuelService.EmDuelo(alvo) then
		return false, "Um dos jogadores já está em duelo."
	end

	-- Quem estava na fila sai dela ao entrar num duelo por convite.
	DuelService.RemoverDaFila(desafiador)
	DuelService.RemoverDaFila(alvo)

	local duelo = CriarDuelo({ desafiador }, { alvo }, "1v1", {
		Torneio = opcoes.Torneio,
		AoTerminar = opcoes.AoTerminar,
		Desafiador = desafiador,
		Alvo = alvo,
	})
	local comecou, erro = IniciarLuta(duelo)
	if not comecou then
		RemoverDuelo(duelo)
		return false, erro or "Não foi possível começar o duelo."
	end
	return true
end

-- Começa um duelo de times entre dois times já formados.
-- Devolve true quando o duelo começou, ou false + mensagem de erro.
function DuelService.IniciarDueloTime(timeAzul, timeVermelho, modo)
	if not ModoValido(modo) or modo == "1v1" then
		return false, "Modo de time inválido."
	end
	if #timeAzul ~= MODOS[modo].TamanhoTime or #timeVermelho ~= MODOS[modo].TamanhoTime then
		return false, "Os times estão incompletos para o modo " .. modo .. "."
	end
	for _, player in ipairs(timeAzul) do
		if not player.Parent or DuelService.EmDuelo(player) then
			return false, "Um jogador do time azul não está disponível."
		end
	end
	for _, player in ipairs(timeVermelho) do
		if not player.Parent or DuelService.EmDuelo(player) then
			return false, "Um jogador do time vermelho não está disponível."
		end
	end

	local duelo = CriarDuelo(timeAzul, timeVermelho, modo, {})
	local comecou, erro = IniciarLuta(duelo)
	if not comecou then
		RemoverDuelo(duelo)
		return false, erro or "Não foi possível começar o duelo de times."
	end
	return true
end

--------------------------------------------------------------------------------
-- Convites 1v1
--------------------------------------------------------------------------------

-- Envia um convite de duelo 1v1. "nomeAlvo" é o nome do jogador desafiado.
-- Devolve {Sucesso, Mensagem}.
function DuelService.ConvidarDuelo(desafiador, nomeAlvo)
	if type(nomeAlvo) ~= "string" or nomeAlvo == "" then
		return { Sucesso = false, Mensagem = "Digite o nome do jogador." }
	end
	if string.lower(nomeAlvo) == string.lower(desafiador.Name) then
		return { Sucesso = false, Mensagem = "Você não pode duelar consigo mesmo." }
	end
	if DuelService.EmDuelo(desafiador) then
		return { Sucesso = false, Mensagem = "Você já está em um duelo." }
	end

	local alvo = Players:FindFirstChild(nomeAlvo)
	if not alvo then
		-- Procura sem diferenciar maiúsculas de minúsculas.
		for _, player in ipairs(Players:GetPlayers()) do
			if string.lower(player.Name) == string.lower(nomeAlvo) then
				alvo = player
				break
			end
		end
	end
	if not alvo then
		return { Sucesso = false, Mensagem = "Jogador '" .. nomeAlvo .. "' não está online." }
	end
	if DuelService.EmDuelo(alvo) then
		return { Sucesso = false, Mensagem = alvo.Name .. " já está em um duelo." }
	end

	local chave = string.lower(alvo.Name)
	if convitesPendentes[chave] and os.clock() < convitesPendentes[chave].Expira then
		return { Sucesso = false, Mensagem = alvo.Name .. " já tem um convite pendente." }
	end
	convitesPendentes[chave] = { Desafiador = desafiador, Expira = os.clock() + 60 }

	local eventoConvite = remotes and remotes:FindFirstChild("RE_ConviteDuelo")
	if eventoConvite then
		eventoConvite:FireClient(alvo, desafiador.Name)
	end
	return { Sucesso = true, Mensagem = "Convite enviado para " .. alvo.Name .. "!" }
end

-- Responde a um convite 1v1. "nomeConvidador" é quem desafiou; "aceitou"
-- diz se o alvo aceitou. Devolve {Sucesso, Mensagem}.
function DuelService.ResponderDuelo(alvo, nomeConvidador, aceitou)
	if type(nomeConvidador) ~= "string" or nomeConvidador == "" then
		return { Sucesso = false, Mensagem = "Convite inválido." }
	end
	local chave = string.lower(alvo.Name)
	local convite = convitesPendentes[chave]
	convitesPendentes[chave] = nil
	if not convite then
		return { Sucesso = false, Mensagem = "Não há convite pendente." }
	end
	if os.clock() >= convite.Expira then
		return { Sucesso = false, Mensagem = "O convite expirou." }
	end

	local desafiador = convite.Desafiador
	if not desafiador or not desafiador.Parent then
		return { Sucesso = false, Mensagem = "Quem desafiou você saiu do jogo." }
	end
	if string.lower(desafiador.Name) ~= string.lower(nomeConvidador) then
		return { Sucesso = false, Mensagem = "Convite inválido." }
	end

	if not aceitou then
		Notificar(desafiador, alvo.Name .. " recusou o seu duelo.")
		return { Sucesso = true, Mensagem = "Você recusou o duelo." }
	end

	local comecou, erro = DuelService.IniciarDuelo(desafiador, alvo)
	if not comecou then
		return { Sucesso = false, Mensagem = erro or "Não foi possível começar o duelo." }
	end
	return { Sucesso = true, Mensagem = "Duelo contra " .. desafiador.Name .. " aceito!" }
end

--------------------------------------------------------------------------------
-- Fila por modo (1v1, 2v2, 5v5, 10v10)
--------------------------------------------------------------------------------

-- Envia o status da fila aos jogadores que estão nela: quantos estão
-- esperando e quantos são necessários para o modo começar.
local function EnviarStatusFila(modo)
	if not remotes then
		return
	end
	local evento = remotes:FindFirstChild("RE_FilaDueloStatus")
	if not evento then
		return
	end
	local fila = filas[modo]
	local dadosStatus = {
		Tipo = "Fila",
		Modo = modo,
		NaFila = #fila,
		Necessarios = MODOS[modo].Jogadores,
	}
	for _, player in ipairs(fila) do
		if player.Parent then
			evento:FireClient(player, dadosStatus)
		end
	end
end

-- Tira um jogador de todas as filas (usado ao sair, ao entrar num
-- duelo por convite e quando o jogador sai do jogo).
function DuelService.RemoverDaFila(player)
	for _, modo in ipairs(ORDEM_MODOS) do
		local fila = filas[modo]
		for i = #fila, 1, -1 do
			if fila[i] == player then
				table.remove(fila, i)
				EnviarStatusFila(modo)
			end
		end
	end
end

-- Forma dois times balanceados por Poder a partir dos jogadores da
-- fila (draft serpente: ordena do maior Poder para o menor e distribui
-- Azul, Vermelho, Vermelho, Azul, Azul, Vermelho...) e inicia a luta.
local function TentarFormarTimes(modo)
	local fila = filas[modo]
	local necessarios = MODOS[modo].Jogadores

	-- Tira da fila quem saiu do jogo.
	for i = #fila, 1, -1 do
		if not fila[i].Parent then
			table.remove(fila, i)
		end
	end
	if #fila < necessarios then
		return
	end

	-- Separa os primeiros "necessarios" jogadores e ordena por Poder.
	local escolhidos = {}
	for i = 1, necessarios do
		table.insert(escolhidos, fila[i])
	end
	for i = necessarios, 1, -1 do
		table.remove(fila, i)
	end
	table.sort(escolhidos, function(a, b)
		return PoderDoJogador(a) > PoderDoJogador(b)
	end)

	-- Draft serpente: 1º Azul, 2º Vermelho, 3º Vermelho, 4º Azul...
	local padrao = { "Azul", "Vermelho", "Vermelho", "Azul" }
	local timeAzul = {}
	local timeVermelho = {}
	for i, player in ipairs(escolhidos) do
		local time = padrao[((i - 1) % 4) + 1]
		if time == "Azul" then
			table.insert(timeAzul, player)
		else
			table.insert(timeVermelho, player)
		end
	end

	EnviarStatusFila(modo)
	if modo == "1v1" then
		local comecou, erro = DuelService.IniciarDuelo(timeAzul[1], timeVermelho[1])
		if not comecou then
			warn("[DuelService] Falha ao iniciar duelo 1v1 da fila: " .. tostring(erro))
			-- Devolve os jogadores para a fila e tenta de novo depois.
			for _, player in ipairs(escolhidos) do
				table.insert(fila, player)
			end
			EnviarStatusFila(modo)
		end
	else
		local comecou, erro = DuelService.IniciarDueloTime(timeAzul, timeVermelho, modo)
		if not comecou then
			warn("[DuelService] Falha ao iniciar duelo " .. modo .. " da fila: " .. tostring(erro))
			for _, player in ipairs(escolhidos) do
				table.insert(fila, player)
			end
			EnviarStatusFila(modo)
		end
	end
end

-- Entra na fila de um modo ("1v1", "2v2", "5v5" ou "10v10").
-- Devolve {Sucesso, Mensagem, Modo, NaFila, Necessarios}.
function DuelService.EntrarFilaDuelo(player, modo)
	if not ModoValido(modo) then
		return { Sucesso = false, Mensagem = "Modo inválido. Escolha 1v1, 2v2, 5v5 ou 10v10." }
	end
	if DuelService.EmDuelo(player) then
		return { Sucesso = false, Mensagem = "Você já está em um duelo." }
	end
	for _, outroModo in ipairs(ORDEM_MODOS) do
		for _, esperando in ipairs(filas[outroModo]) do
			if esperando == player then
				return { Sucesso = false, Mensagem = "Você já está na fila do modo " .. outroModo .. ". Saia dela antes de entrar em outra." }
			end
		end
	end

	table.insert(filas[modo], player)
	EnviarStatusFila(modo)
	TentarFormarTimes(modo)
	return {
		Sucesso = true,
		Mensagem = "Você entrou na fila do modo " .. modo .. "!",
		Modo = modo,
		NaFila = #filas[modo],
		Necessarios = MODOS[modo].Jogadores,
	}
end

-- Sai da fila de duelos (de qualquer modo). Devolve {Sucesso, Mensagem}.
function DuelService.SairFilaDuelo(player)
	local estavaNaFila = false
	for _, modo in ipairs(ORDEM_MODOS) do
		for _, esperando in ipairs(filas[modo]) do
			if esperando == player then
				estavaNaFila = true
			end
		end
	end
	DuelService.RemoverDaFila(player)
	if estavaNaFila then
		return { Sucesso = true, Mensagem = "Você saiu da fila de duelos." }
	end
	return { Sucesso = false, Mensagem = "Você não está em nenhuma fila." }
end

--------------------------------------------------------------------------------
-- Inicialização
--------------------------------------------------------------------------------

-- Inicializa o serviço: abre os DataStores de ranking por modo (com
-- fallback em memória), cria os remotes de duelo que ainda não
-- existirem, conecta as RemoteFunctions e trata a saída de um jogador
-- no meio do duelo (o time dele perde um membro; se o time acabar,
-- o outro time vence) ou da fila. "remotes" é a pasta
-- ReplicatedStorage/Remotes.
function DuelService.Init(pastaRemotes)
	if iniciado then
		return
	end
	iniciado = true

	if pastaRemotes then
		remotes = pastaRemotes
	else
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
	end

	local function CriarRemoteFunction(nome)
		local remote = remotes:FindFirstChild(nome)
		if not remote then
			remote = Instance.new("RemoteFunction")
			remote.Name = nome
			remote.Parent = remotes
		end
		return remote
	end

	local function CriarRemoteEvent(nome)
		local remote = remotes:FindFirstChild(nome)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = nome
			remote.Parent = remotes
		end
		return remote
	end

	CriarRemoteEvent("RE_ConviteDuelo")
	CriarRemoteEvent("RE_DueloStatus")
	CriarRemoteEvent("RE_FilaDueloStatus")

	local rfConvidar = CriarRemoteFunction("RF_ConvidarDuelo")
	rfConvidar.OnServerInvoke = function(player, nomeAlvo)
		local ok, resultado = pcall(DuelService.ConvidarDuelo, player, nomeAlvo)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Mensagem = "Não foi possível enviar o convite." }
	end

	local rfResponder = CriarRemoteFunction("RF_ResponderDuelo")
	rfResponder.OnServerInvoke = function(player, nomeConvidador, aceitou)
		local ok, resultado = pcall(DuelService.ResponderDuelo, player, nomeConvidador, aceitou)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Mensagem = "Não foi possível responder ao convite." }
	end

	local rfRanking = CriarRemoteFunction("RF_ObterRankingDuelos")
	rfRanking.OnServerInvoke = function(player, modo)
		local ok, resultado = pcall(DuelService.ObterRankingDuelos, player, modo)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Top = {}, MinhaPosicao = nil, MeusPontos = 0, MinhasVitorias = 0, Modo = "1v1" }
	end

	local rfEntrarFila = CriarRemoteFunction("RF_EntrarFilaDuelo")
	rfEntrarFila.OnServerInvoke = function(player, modo)
		local ok, resultado = pcall(DuelService.EntrarFilaDuelo, player, modo)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Mensagem = "Não foi possível entrar na fila." }
	end

	local rfSairFila = CriarRemoteFunction("RF_SairFilaDuelo")
	rfSairFila.OnServerInvoke = function(player)
		local ok, resultado = pcall(DuelService.SairFilaDuelo, player)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Mensagem = "Não foi possível sair da fila." }
	end

	-- Abre os DataStores de ranking por modo. Se falhar (Studio sem
	-- API), segue em memória.
	for _, modo in ipairs(ORDEM_MODOS) do
		local okOrdered, storeOrdered = pcall(function()
			return DataStoreService:GetOrderedDataStore("RankingDuelos_" .. modo)
		end)
		if okOrdered then
			orderedStores[modo] = storeOrdered
		else
			warn("[DuelService] OrderedDataStore (" .. modo .. ") indisponível, usando memória: " .. tostring(storeOrdered))
		end
		local okDados, storeDados = pcall(function()
			return DataStoreService:GetDataStore("RankingDuelosDados_" .. modo)
		end)
		if okDados then
			dadosStores[modo] = storeDados
		else
			warn("[DuelService] DataStore de dados (" .. modo .. ") indisponível, usando memória: " .. tostring(storeDados))
		end
	end

	-- Saída de jogador: tira da fila e, se estiver em duelo, conta
	-- como derrotado (se o time dele for eliminado, o outro vence).
	Players.PlayerRemoving:Connect(function(player)
		DuelService.RemoverDaFila(player)
		local duelo = DuelService.ObterDuelo(player)
		if not duelo or duelo.Estado == "Fim" then
			return
		end
		duelo.Mortos[player.UserId] = true
		local meuTime = duelo.TimeDe[player.UserId]
		if not meuTime then
			return
		end
		if not TimeEliminado(duelo, meuTime) then
			return
		end
		local outroTime = meuTime == "Azul" and "Vermelho" or "Azul"
		if duelo.Modo == "1v1" then
			DuelService.EncerrarDuelo(duelo, duelo.Times[outroTime][1])
		else
			DuelService.EncerrarDuelo(duelo, outroTime)
		end
	end)

	print("[DuelService] Duelos de Aethelgard iniciados (1v1, 2v2, 5v5 e 10v10).")
end

return DuelService
