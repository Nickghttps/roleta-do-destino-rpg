-- Local no Studio: ServerScriptService/Main.server.lua
-- O que faz: ponto de entrada do servidor. Cria a pasta de remotes e o
-- BindableEvent de abates, constrói o mundo (WorldBuilder), inicializa
-- os Services e liga a entrada e a saída dos jogadores.
--
-- Como os remotes são conectados (contrato do jogo):
-- - DataService.Init conecta o RF_PedirDados.
-- - RouletteService.Init conecta o RF_RolarRoleta.
-- - CombatService.Init conecta o RE_UsarHabilidade.
-- - O Main conecta o RF_UsarItem e o RF_EquiparItem (seção 5 abaixo):
--   são remotes que a interface do inventário criou depois do contrato
--   original, e o servidor os implementa aqui.
-- - Os remotes de loja (RF_ComprarItem, RF_VenderItem, RF_TrocarItem),
--   de quest (RF_AceitarQuest, RF_ConcluirQuest) e de dungeon
--   (RF_EntrarDungeon, RF_SairDungeon) NÃO são conectados aqui: cada
--   Service (ShopService, QuestService, DungeonService) conecta os seus
--   no seu próprio Init, que o Main chama quando o módulo existir.
--   Os remotes de leitura RF_FalarNPC, RF_ObterLoja, RF_ObterTrocas,
--   RF_ObterQuests e RF_ObterDungeons são criados aqui (seção 1) e
--   conectados pelos mesmos Services no Init.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))

--------------------------------------------------------------------------------
-- 1. Pasta de remotes em ReplicatedStorage/Remotes
--------------------------------------------------------------------------------

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- RemoteFunctions (cliente pede, servidor responde).
local nomesRemoteFunctions = {
	"RF_RolarRoleta",
	"RF_PedirDados",
	"RF_ComprarItem",
	"RF_VenderItem",
	"RF_TrocarItem",
	"RF_AceitarQuest",
	"RF_ConcluirQuest",
	"RF_EntrarDungeon",
	"RF_SairDungeon",
	"RF_UsarItem",
	"RF_EquiparItem",
	-- Remotes de leitura criados para os Services de NPCs/loja/quest/dungeon
	-- (o NPCs agent os conecta no Init de cada Service).
	"RF_FalarNPC",
	"RF_ObterLoja",
	"RF_ObterTrocas",
	"RF_ObterQuests",
	"RF_ObterDungeons",
}
for _, nome in ipairs(nomesRemoteFunctions) do
	local remote = Instance.new("RemoteFunction")
	remote.Name = nome
	remote.Parent = remotes
end

-- RemoteEvents.
local nomesRemoteEvents = {
	"RE_AtualizarDados", -- servidor -> cliente, envia a tabela de dados do jogador
	"RE_UsarHabilidade", -- cliente -> servidor, argumento: número da habilidade (1-4)
	"RE_Notificar", -- servidor -> cliente, argumento: texto da notificação
}
for _, nome in ipairs(nomesRemoteEvents) do
	local remote = Instance.new("RemoteEvent")
	remote.Name = nome
	remote.Parent = remotes
end

--------------------------------------------------------------------------------
-- 2. BindableEvent de abates (quests e dungeons escutam este evento)
--------------------------------------------------------------------------------

local eventoAbate = Instance.new("BindableEvent")
eventoAbate.Name = "EventoAbate"
eventoAbate.Parent = ServerStorage

--------------------------------------------------------------------------------
-- 3. Construção do mundo (WorldBuilder), se o módulo existir
--------------------------------------------------------------------------------

local worldBuilderOk, WorldBuilder = pcall(function()
	local pasta = ReplicatedStorage:WaitForChild("WorldBuilder")
	return require(pasta:WaitForChild("WorldBuilder"))
end)
if worldBuilderOk and WorldBuilder and WorldBuilder.Build then
	local buildOk, buildErro = pcall(function()
		WorldBuilder.Build()
	end)
	if not buildOk then
		warn("[Main] WorldBuilder.Build falhou: " .. tostring(buildErro))
	end
else
	warn("[Main] WorldBuilder não encontrado, o mundo não foi construído.")
end

--------------------------------------------------------------------------------
-- 4. Services: require e Init (cada um conecta os seus remotes)
--------------------------------------------------------------------------------

local Services = ServerScriptService:WaitForChild("Services")

local DataService = require(Services:WaitForChild("DataService"))
local RouletteService = require(Services:WaitForChild("RouletteService"))
local CombatService = require(Services:WaitForChild("CombatService"))

DataService.Init(remotes)
RouletteService.Init(remotes)
CombatService.Init(remotes)

-- Services de NPCs, loja, quest e dungeon (cada um conecta os seus
-- remotes no próprio Init; o segundo argumento é o DataService).
-- Cada Init roda dentro de pcall para um Service não derrubar o Main.
local function IniciarService(nome, modulo)
	local ok, erro = pcall(function()
		modulo.Init(remotes, DataService)
	end)
	if not ok then
		warn("[Main] " .. nome .. ".Init falhou: " .. tostring(erro))
	end
end

local NPCService = require(Services:WaitForChild("NPCService"))
IniciarService("NPCService", NPCService)
local ShopService = require(Services:WaitForChild("ShopService"))
IniciarService("ShopService", ShopService)
local QuestService = require(Services:WaitForChild("QuestService"))
IniciarService("QuestService", QuestService)
local DungeonService = require(Services:WaitForChild("DungeonService"))
IniciarService("DungeonService", DungeonService)

--------------------------------------------------------------------------------
-- 5. Itens: usar e equipar (RF_UsarItem e RF_EquiparItem)
-- A interface do inventário chama estes dois remotes. Os atributos
-- derivados são recalculados pelo DataService a partir de AtributosBase,
-- para os bônus de equipamento não acumularem ao trocar de item.
--------------------------------------------------------------------------------

-- Duração do efeito da Poção de Força, em segundos.
local DURACAO_POCAO_FORCA = 60

-- Procura um item no inventário do jogador. Devolve o índice e a entrada
-- ({Id, Qtd}), ou nil quando o jogador não tem o item.
local function EncontrarNoInventario(dados, itemId)
	for indice, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			return indice, entrada
		end
	end
	return nil, nil
end

-- Tira uma quantidade de um item do inventário (apaga a entrada se zerar).
local function RemoverDoInventario(dados, itemId, quantidade)
	local indice, entrada = EncontrarNoInventario(dados, itemId)
	if not entrada or entrada.Qtd < quantidade then
		return false
	end
	entrada.Qtd = entrada.Qtd - quantidade
	if entrada.Qtd <= 0 then
		table.remove(dados.Inventario, indice)
	end
	return true
end

-- RF_UsarItem: usa uma poção do inventário. Devolve {Sucesso, Mensagem}.
-- Poção de vida: Cura soma na Vida atual, até VidaMax. Poção de mana:
-- o campo Cura guarda a mana restaurada (ver Itens.lua). Poção de força:
-- Dano + valor do item por 60 segundos. Não consome se já estiver cheio.
local function UsarItem(player, itemId)
	if type(itemId) ~= "string" then
		return { Sucesso = false, Mensagem = "Item inválido." }
	end
	local item = Itens.BuscarPorId(itemId)
	if not item then
		return { Sucesso = false, Mensagem = "Item não encontrado." }
	end
	local dados = DataService.ObterDados(player)
	local _, entrada = EncontrarNoInventario(dados, itemId)
	if not entrada then
		return { Sucesso = false, Mensagem = "Você não tem esse item." }
	end
	if item.Tipo ~= "Pocao" then
		return { Sucesso = false, Mensagem = "Este item não pode ser usado." }
	end

	local atributos = dados.Atributos
	if itemId == "pocao_forca" then
		-- Força: bônus temporário de dano, conforme o campo Dano do item.
		DataService.AplicarBuffForca(player.UserId, item.Dano, DURACAO_POCAO_FORCA)
		DataService.RecalcularAtributos(dados, player.UserId)
		RemoverDoInventario(dados, itemId, 1)
		DataService.SalvarDados(player, dados)
		DataService.EnviarDados(player)
		-- Quando o efeito acabar, recalcula para tirar o bônus.
		task.delay(DURACAO_POCAO_FORCA, function()
			if player.Parent then
				local dadosAtuais = DataService.ObterDados(player)
				DataService.RecalcularAtributos(dadosAtuais, player.UserId)
				DataService.SalvarDados(player, dadosAtuais)
				DataService.EnviarDados(player)
			end
		end)
		return { Sucesso = true, Mensagem = "Você se sente mais forte! Dano aumentado por 60 segundos." }
	elseif string.sub(itemId, 1, 10) == "pocao_mana" then
		if atributos.Mana >= atributos.ManaMax then
			return { Sucesso = false, Mensagem = "Sua mana já está cheia." }
		end
		atributos.Mana = math.min(atributos.ManaMax, atributos.Mana + item.Cura)
	else
		if atributos.Vida >= atributos.VidaMax then
			return { Sucesso = false, Mensagem = "Sua vida já está cheia." }
		end
		atributos.Vida = math.min(atributos.VidaMax, atributos.Vida + item.Cura)
	end

	RemoverDoInventario(dados, itemId, 1)
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)
	return { Sucesso = true, Mensagem = "Você usou " .. item.Nome .. "." }
end

-- RF_EquiparItem: equipa arma, armadura ou acessório do inventário.
-- Devolve {Sucesso, Mensagem}. O slot é o Tipo do item (Arma, Armadura
-- ou Acessorio); se já houver item no slot, apenas troca. Valida a
-- ClasseReq do item, quando ela existir. Recalcula os atributos a partir
-- da base, para os bônus não acumularem.
local function EquiparItem(player, itemId)
	if type(itemId) ~= "string" then
		return { Sucesso = false, Mensagem = "Item inválido." }
	end
	local item = Itens.BuscarPorId(itemId)
	if not item then
		return { Sucesso = false, Mensagem = "Item não encontrado." }
	end
	if item.Tipo ~= "Arma" and item.Tipo ~= "Armadura" and item.Tipo ~= "Acessorio" then
		return { Sucesso = false, Mensagem = "Este item não pode ser equipado." }
	end
	local dados = DataService.ObterDados(player)
	local _, entrada = EncontrarNoInventario(dados, itemId)
	if not entrada then
		return { Sucesso = false, Mensagem = "Você não tem esse item." }
	end
	if item.ClasseReq and item.ClasseReq ~= dados.Classe then
		return { Sucesso = false, Mensagem = "Sua classe não pode equipar este item." }
	end
	if dados.Equipado[item.Tipo] == itemId then
		return { Sucesso = false, Mensagem = "Este item já está equipado." }
	end

	dados.Equipado[item.Tipo] = itemId
	DataService.RecalcularAtributos(dados, player.UserId)
	CombatService.SincronizarVida(player, dados)
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)
	return { Sucesso = true, Mensagem = "Você equipou " .. item.Nome .. "." }
end

remotes.RF_UsarItem.OnServerInvoke = function(player, itemId)
	return UsarItem(player, itemId)
end
remotes.RF_EquiparItem.OnServerInvoke = function(player, itemId)
	return EquiparItem(player, itemId)
end

--------------------------------------------------------------------------------
-- 6. Entrada e saída dos jogadores
--------------------------------------------------------------------------------

local function AoEntrar(player)
	local dados = DataService.CarregarDados(player)

	if dados.JaRolou then
		-- Jogador que já tem destino: aplica o visual da classe de novo.
		RouletteService.AplicarVisualClasse(player, dados)
	else
		-- Jogador novo: avisa para ir até a Roleta do Destino. O cliente
		-- abre a UI da roleta e o giro é feito pelo RF_RolarRoleta.
		remotes.RE_Notificar:FireClient(player, "Vá até a Roleta do Destino!")
	end

	DataService.EnviarDados(player)
end

local function AoSair(player)
	DataService.SalvarDados(player)
end

Players.PlayerAdded:Connect(AoEntrar)
Players.PlayerRemoving:Connect(AoSair)

-- Jogadores que já estavam no jogo antes do Main rodar (ex.: teste solo
-- no Studio): trata a entrada deles também.
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		AoEntrar(player)
	end)
end

print("[Main] Roleta do Destino RPG iniciado.")
