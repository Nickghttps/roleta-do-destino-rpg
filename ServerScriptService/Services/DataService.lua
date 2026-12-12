-- Local no Studio: ServerScriptService/Services/DataService.lua
-- O que faz: salva e carrega os dados dos jogadores usando o DataStore
-- do Roblox. Se o DataStore falhar (por exemplo, no Studio sem acesso à
-- API), usa uma tabela em memória como reserva para o jogo não parar.
-- Também guarda os dados em cache, faz autosave e envia os dados ao cliente.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Classes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))

local DataService = {}

-- Nome do DataStore (mudar a versão só quando quiser apagar todos os saves).
local NOME_DATASTORE = "RoletaDoDestinoRPG_v1"

-- Tenta abrir o DataStore. Se falhar, datastore fica nil e usamos a memória.
local datastore = nil
local datastoreOk, datastoreErro = pcall(function()
	datastore = DataStoreService:GetDataStore(NOME_DATASTORE)
end)
if not datastoreOk then
	warn("[DataService] Não foi possível abrir o DataStore, usando memória: " .. tostring(datastoreErro))
end

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
local Memoria = {}

-- Cache dos dados já carregados, por UserId. Evita ler o DataStore toda hora.
local Cache = {}

-- Bônus temporário da Poção de Força, por UserId: {Ate = os.clock, Bonus = 10}.
-- Fica só na memória (não vai para o DataStore); ao expirar, o próximo
-- recálculo dos atributos tira o bônus.
local buffsForca = {}

-- Remotes guardados no Init (para enviar dados ao cliente).
local Remotes = nil

-- Devolve uma tabela nova com os dados padrão de um jogador novo,
-- exatamente no formato do contrato do jogo.
function DataService.DadosPadrao()
	return {
		JaRolou = false,
		-- Rerolls da Roleta do Destino guardados para o futuro. Hoje vale
		-- sempre 0: o destino só pode ser rolado uma vez (ver
		-- RouletteService.PodeRolarNovamente). Quando o reroll for
		-- habilitado, itens, quests ou prestígio vão somar aqui através
		-- de ConcederReroll. O CarregarDados completa este campo em saves
		-- antigos, junto com os demais campos padrão.
		RerollsDisponiveis = 0,
		Raridade = nil,
		Classe = nil,
		Atributos = {
			Vida = 0,
			VidaMax = 0,
			Mana = 0,
			ManaMax = 0,
			Dano = 0,
			Defesa = 0,
			Velocidade = 0,
			Sorte = 0,
		},
		-- Atributos base (sem bônus de equipamento nem de poção). Os
		-- atributos de "Atributos" são recalculados a partir daqui, para
		-- os bônus não acumularem ao trocar de equipamento.
		AtributosBase = {
			Vida = 0,
			VidaMax = 0,
			Mana = 0,
			ManaMax = 0,
			Dano = 0,
			Defesa = 0,
			Velocidade = 0,
			Sorte = 0,
		},
		Poder = 0,
		Nivel = 1,
		XP = 0,
		Ouro = 0,
		Inventario = {},
		Equipado = { Arma = nil, Armadura = nil, Acessorio = nil },
		QuestsAtivas = {},
		QuestsConcluidas = {},
		DungeonsConcluidas = {},
	}
end

-- Garante que os dados tenham AtributosBase válidos. Se o jogador rolou
-- antes deste campo existir, deduz a base a partir dos atributos atuais,
-- tirando os bônus do que já está equipado. Devolve a tabela base.
function DataService.GarantirAtributosBase(dados)
	if dados.AtributosBase and (dados.AtributosBase.VidaMax or 0) > 0 then
		return dados.AtributosBase
	end
	local base = Util.CopiarTabela(dados.Atributos)
	base.Vida = dados.Atributos.VidaMax
	base.VidaMax = dados.Atributos.VidaMax
	base.Mana = dados.Atributos.ManaMax
	base.ManaMax = dados.Atributos.ManaMax
	for _, slot in ipairs({ "Arma", "Armadura", "Acessorio" }) do
		local item = Itens.BuscarPorId(dados.Equipado[slot])
		if item then
			base.Dano = math.max(0, base.Dano - (item.Dano or 0))
			base.Defesa = math.max(0, base.Defesa - (item.Defesa or 0))
			base.VidaMax = math.max(1, base.VidaMax - (item.Vida or 0))
		end
	end
	base.Vida = base.VidaMax
	base.Mana = base.ManaMax
	dados.AtributosBase = base
	return base
end

-- Recalcula os atributos derivados a partir de AtributosBase, somando os
-- bônus do equipamento atual e o bônus da Poção de Força, se estiver
-- ativo. Também recalcula o Poder. A vida atual acompanha a variação do
-- máximo (equipar armadura com +Vida aumenta a vida atual também).
-- "userId" é opcional; sem ele, o bônus da poção não é aplicado.
function DataService.RecalcularAtributos(dados, userId)
	local base = DataService.GarantirAtributosBase(dados)
	local bonusDano = 0
	local bonusDefesa = 0
	local bonusVida = 0
	for _, slot in ipairs({ "Arma", "Armadura", "Acessorio" }) do
		local item = Itens.BuscarPorId(dados.Equipado[slot])
		if item then
			bonusDano = bonusDano + (item.Dano or 0)
			bonusDefesa = bonusDefesa + (item.Defesa or 0)
			bonusVida = bonusVida + (item.Vida or 0)
		end
	end
	if userId then
		local buff = buffsForca[userId]
		if buff then
			if os.clock() < buff.Ate then
				bonusDano = bonusDano + buff.Bonus
			else
				buffsForca[userId] = nil
			end
		end
	end

	local atributos = dados.Atributos
	local vidaMaxAntiga = atributos.VidaMax or 0
	local vidaMaxNova = math.max(1, base.VidaMax + bonusVida)
	atributos.VidaMax = vidaMaxNova
	atributos.ManaMax = base.ManaMax
	atributos.Dano = base.Dano + bonusDano
	atributos.Defesa = base.Defesa + bonusDefesa
	atributos.Velocidade = base.Velocidade
	atributos.Sorte = base.Sorte
	if atributos.Vida > 0 then
		atributos.Vida = Util.Clamp(atributos.Vida + (vidaMaxNova - vidaMaxAntiga), 0, vidaMaxNova)
	else
		atributos.Vida = 0
	end
	atributos.Mana = Util.Clamp(atributos.Mana, 0, atributos.ManaMax)
	dados.Poder = Classes.CalcularPoder(atributos)
end

-- Ativa o bônus temporário da Poção de Força para o jogador.
-- O bônus só vale nos recálculos feitos enquanto estiver ativo.
function DataService.AplicarBuffForca(userId, bonus, duracaoSegundos)
	buffsForca[userId] = { Ate = os.clock() + duracaoSegundos, Bonus = bonus }
end

-- Concede rerolls da Roleta do Destino ao jogador (só o servidor chama).
-- Hoje NINGUÉM chama esta função: ela existe para o futuro sistema de
-- reroll (ver hidden_files/notas-reroll-futuro.md). Não há remote para
-- ela e nenhum item, quest ou botão a usa — o reroll ainda não está ativo.
-- "quantidade" padrão é 1; valores inválidos devolvem nil sem mudar nada.
-- Devolve o total de rerolls do jogador depois de somar.
function DataService.ConcederReroll(player, quantidade)
	quantidade = quantidade or 1
	if type(quantidade) ~= "number" or quantidade <= 0 then
		return nil
	end
	local dados = DataService.ObterDados(player)
	dados.RerollsDisponiveis = (dados.RerollsDisponiveis or 0) + math.floor(quantidade)
	DataService.SalvarDados(player, dados)
	return dados.RerollsDisponiveis
end

-- Carrega os dados de um jogador: primeiro olha o cache, depois o
-- DataStore (ou a memória, se o DataStore falhou). Jogador novo recebe
-- os dados padrão. Devolve a tabela de dados (sempre válida).
function DataService.CarregarDados(player)
	local userId = player.UserId
	if Cache[userId] then
		return Cache[userId]
	end

	local dados = nil
	if datastore then
		local ok, resultado = pcall(function()
			return datastore:GetAsync("jogador_" .. userId)
		end)
		if ok then
			dados = resultado
		else
			warn("[DataService] Falha ao carregar dados de " .. player.Name .. ": " .. tostring(resultado))
		end
	else
		dados = Memoria[userId]
	end

	if type(dados) ~= "table" then
		dados = DataService.DadosPadrao()
	end

	-- Completa campos que possam faltar (jogador de versão antiga do save).
	local padrao = DataService.DadosPadrao()
	for chave, valor in pairs(padrao) do
		if dados[chave] == nil then
			dados[chave] = Util.CopiarTabela(valor)
		end
	end

	Cache[userId] = dados

	-- Recalcula os atributos ao carregar: tira bônus de poção expirado
	-- que tenha ficado salvo e corrige qualquer desvio entre base e total.
	if dados.JaRolou then
		DataService.RecalcularAtributos(dados, userId)
	end

	return dados
end

-- Salva os dados de um jogador no DataStore (ou na memória, se falhar).
-- Se "dados" não for passado, salva o que está no cache.
function DataService.SalvarDados(player, dados)
	local userId = player.UserId
	dados = dados or Cache[userId]
	if not dados then
		return false
	end

	Cache[userId] = dados
	Memoria[userId] = Util.CopiarTabela(dados)

	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync("jogador_" .. userId, dados)
		end)
		if not ok then
			warn("[DataService] Falha ao salvar dados de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Devolve os dados em cache do jogador (carrega se ainda não carregou).
function DataService.ObterDados(player)
	if Cache[player.UserId] then
		return Cache[player.UserId]
	end
	return DataService.CarregarDados(player)
end

-- Envia a tabela de dados do jogador para o cliente dele, pelo
-- RE_AtualizarDados. Chamar sempre que os dados mudarem de forma visível.
function DataService.EnviarDados(player)
	local dados = Cache[player.UserId]
	if not dados then
		return
	end
	if Remotes and Remotes:FindFirstChild("RE_AtualizarDados") then
		Remotes.RE_AtualizarDados:FireClient(player, Util.CopiarTabela(dados))
	end
end

-- Salva os dados de todos os jogadores online (usado pelo autosave).
function DataService.SalvarTodos()
	for _, player in ipairs(Players:GetPlayers()) do
		DataService.SalvarDados(player)
	end
end

-- Inicializa o serviço: guarda os remotes, conecta o RF_PedirDados
-- (o cliente pede os dados atuais com ele) e começa o autosave.
-- O Main chama esta função e passa a pasta de remotes.
function DataService.Init(remotes)
	Remotes = remotes

	local rfPedirDados = Remotes:WaitForChild("RF_PedirDados")
	rfPedirDados.OnServerInvoke = function(player)
		return DataService.ObterDados(player)
	end

	-- Autosave: salva todo mundo a cada 60 segundos.
	task.spawn(function()
		while true do
			task.wait(60)
			DataService.SalvarTodos()
		end
	end)
end

return DataService
