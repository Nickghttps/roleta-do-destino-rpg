-- Local no Studio: ServerScriptService/Services/DailyRewardService.lua
-- O que faz: a recompensa diária de Aethelgard. Um resgate por dia por
-- jogador, guardado no DataStore próprio "RecompensasDiarias_v1" (chave
-- "jogador_" .. UserId → {UltimoResgate = "AAAA-MM-DD", Sequencia = n}).
-- A recompensa cresce com a sequência de dias seguidos; errar um dia
-- reinicia a sequência no dia 1. Depois do dia 7, o ciclo recomeça.
--
-- Ciclo de 7 dias:
--   Dia 1: 100 ouro
--   Dia 2: 200 ouro + 50 XP
--   Dia 3: 1 Poção de Vida
--   Dia 4: 400 ouro + 100 XP
--   Dia 5: 1 item raro sorteado
--   Dia 6: 800 ouro
--   Dia 7: 1 item épico sorteado + 1000 ouro
--
-- RF_ObterRecompensaDiaria devolve o estado (se pode resgatar hoje e
-- qual é a recompensa do dia); RF_ResgatarRecompensaDiaria faz o resgate.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local DailyRewardService = {}

local NOME_DATASTORE = "RecompensasDiarias_v1"
local DIAS_DO_CICLO = 7

local iniciado = false
local remotes = nil
local datastore = nil

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
local Memoria = {}

-- Recompensas do ciclo, por dia da sequência (1 a 7).
-- "Ouro" e "XP" somam direto; "Item" é o Id do item, ou "Raro"/"Epico"
-- para sortear um item dessa raridade.
local RECOMPENSAS = {
	{ Ouro = 100, XP = 0, Item = nil, Descricao = "100 ouro" },
	{ Ouro = 200, XP = 50, Item = nil, Descricao = "200 ouro + 50 XP" },
	{ Ouro = 0, XP = 0, Item = "pocao_vida", Descricao = "1 Poção de Vida" },
	{ Ouro = 400, XP = 100, Item = nil, Descricao = "400 ouro + 100 XP" },
	{ Ouro = 0, XP = 0, Item = "Raro", Descricao = "1 item raro" },
	{ Ouro = 800, XP = 0, Item = nil, Descricao = "800 ouro" },
	{ Ouro = 1000, XP = 0, Item = "Epico", Descricao = "1 item épico + 1000 ouro" },
}

-- CombatService, carregado com preguiça (só para dar o XP com level-up).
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

-- Dá XP ao jogador, usando o CombatService quando ele existir.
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

-- Adiciona um item ao inventário do jogador (empilha se já tiver).
local function AdicionarItem(player, dados, itemId, quantidade)
	quantidade = quantidade or 1
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + quantidade
			return
		end
	end
	table.insert(dados.Inventario, { Id = itemId, Qtd = quantidade })
end

-- Sorteia um item de uma raridade ("Raro" ou "Epico") e devolve o item.
local function SortearItemPorRaridade(raridade)
	local itens = Itens.ListarPorRaridade(raridade)
	if #itens == 0 then
		return nil
	end
	return itens[math.random(1, #itens)]
end

-- Data de hoje no formato "AAAA-MM-DD".
local function DataHoje()
	return os.date("%Y-%m-%d")
end

-- Data de ontem no formato "AAAA-MM-DD".
local function DataOntem()
	return os.date("%Y-%m-%d", os.time() - 86400)
end

-- Lê o registro de recompensa diária de um jogador (DataStore ou
-- memória). Devolve {UltimoResgate, Sequencia} ou um registro vazio.
local function LerRegistro(player)
	local chave = "jogador_" .. player.UserId
	if datastore then
		local ok, registro = pcall(function()
			return datastore:GetAsync(chave)
		end)
		if ok and type(registro) == "table" then
			return registro
		end
	end
	if Memoria[player.UserId] then
		return Memoria[player.UserId]
	end
	return { UltimoResgate = nil, Sequencia = 0 }
end

-- Salva o registro de recompensa diária de um jogador.
local function SalvarRegistro(player, registro)
	local chave = "jogador_" .. player.UserId
	Memoria[player.UserId] = registro
	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync(chave, registro)
		end)
		if not ok then
			warn("[DailyRewardService] Falha ao salvar recompensa diária de " .. player.Name .. ": " .. tostring(erro))
		end
	end
end

-- Monta a resposta da RF_ObterRecompensaDiaria: se pode resgatar hoje,
-- qual é o dia da sequência e a descrição da recompensa de hoje.
function DailyRewardService.ObterEstado(player)
	local registro = LerRegistro(player)
	local hoje = DataHoje()
	local podeResgatar = registro.UltimoResgate ~= hoje
	-- Dia da sequência que será resgatado: continua se resgatou ontem,
	-- recomeça no dia 1 se errou um dia (ou nunca resgatou).
	local dia = 1
	if registro.UltimoResgate == DataOntem() then
		dia = (registro.Sequencia or 0) + 1
	end
	if dia > DIAS_DO_CICLO then
		dia = 1
	end
	local recompensa = RECOMPENSAS[dia]
	return {
		PodeResgatar = podeResgatar,
		Dia = dia,
		Sequencia = registro.Sequencia or 0,
		UltimoResgate = registro.UltimoResgate,
		DescricaoHoje = recompensa.Descricao,
	}
end

-- Faz o resgate da recompensa diária. Devolve {Sucesso, Mensagem,
-- Dia, Descricao}. Só permite 1 resgate por dia.
function DailyRewardService.Resgatar(player)
	local registro = LerRegistro(player)
	local hoje = DataHoje()
	if registro.UltimoResgate == hoje then
		return { Sucesso = false, Mensagem = "Você já resgatou a recompensa de hoje. Volte amanhã!", Dia = 0, Descricao = "" }
	end

	-- Sequência: continua se resgatou ontem, senão recomeça no dia 1.
	local dia = 1
	if registro.UltimoResgate == DataOntem() then
		dia = (registro.Sequencia or 0) + 1
	end
	if dia > DIAS_DO_CICLO then
		dia = 1
	end
	local recompensa = RECOMPENSAS[dia]

	-- Aplica a recompensa do dia.
	local dados = DataService.ObterDados(player)
	if recompensa.Ouro > 0 then
		dados.Ouro = (dados.Ouro or 0) + recompensa.Ouro
	end
	local nomeItemGanho = nil
	if recompensa.Item then
		if recompensa.Item == "Raro" or recompensa.Item == "Epico" then
			local item = SortearItemPorRaridade(recompensa.Item)
			if item then
				AdicionarItem(player, dados, item.Id, 1)
				nomeItemGanho = item.Nome
			end
		else
			AdicionarItem(player, dados, recompensa.Item, 1)
			local item = Itens.BuscarPorId(recompensa.Item)
			if item then
				nomeItemGanho = item.Nome
			end
		end
	end
	DataService.SalvarDados(player, dados)
	if recompensa.XP > 0 then
		DarXP(player, recompensa.XP)
	end
	DataService.EnviarDados(player)

	SalvarRegistro(player, { UltimoResgate = hoje, Sequencia = dia })

	local texto = "🎁 Recompensa do dia " .. dia .. " resgatada: " .. recompensa.Descricao
	if nomeItemGanho then
		texto = texto .. " (" .. nomeItemGanho .. ")"
	end
	texto = texto .. "!"
	return { Sucesso = true, Mensagem = texto, Dia = dia, Descricao = recompensa.Descricao }
end

-- Inicializa o serviço: abre o DataStore (com fallback em memória) e
-- cria as RF_ObterRecompensaDiaria e RF_ResgatarRecompensaDiaria
-- (se ainda não existirem). "remotes" é a pasta ReplicatedStorage/Remotes.
function DailyRewardService.Init(pastaRemotes)
	if iniciado then
		return
	end
	iniciado = true
	remotes = pastaRemotes

	local okStore, store = pcall(function()
		return DataStoreService:GetDataStore(NOME_DATASTORE)
	end)
	if okStore then
		datastore = store
	else
		warn("[DailyRewardService] DataStore indisponível, usando memória: " .. tostring(store))
	end

	if remotes then
		local rfObter = remotes:FindFirstChild("RF_ObterRecompensaDiaria")
		if not rfObter then
			rfObter = Instance.new("RemoteFunction")
			rfObter.Name = "RF_ObterRecompensaDiaria"
			rfObter.Parent = remotes
		end
		rfObter.OnServerInvoke = function(player)
			local ok, resultado = pcall(DailyRewardService.ObterEstado, player)
			if ok and type(resultado) == "table" then
				return resultado
			end
			return { PodeResgatar = false, Dia = 1, Sequencia = 0, UltimoResgate = nil, DescricaoHoje = "" }
		end

		local rfResgatar = remotes:FindFirstChild("RF_ResgatarRecompensaDiaria")
		if not rfResgatar then
			rfResgatar = Instance.new("RemoteFunction")
			rfResgatar.Name = "RF_ResgatarRecompensaDiaria"
			rfResgatar.Parent = remotes
		end
		rfResgatar.OnServerInvoke = function(player)
			local ok, resultado = pcall(DailyRewardService.Resgatar, player)
			if ok and type(resultado) == "table" then
				return resultado
			end
			return { Sucesso = false, Mensagem = "Não foi possível resgatar a recompensa.", Dia = 0, Descricao = "" }
		end
	end

	print("[DailyRewardService] Recompensa diária iniciada.")
end

return DailyRewardService
