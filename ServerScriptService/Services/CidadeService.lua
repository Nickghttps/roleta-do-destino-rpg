-- Local no Studio: ServerScriptService/Services/CidadeService.lua
-- O que faz: guarda a cidade inicial de cada jogador e teleporta o
-- jogador para a praça da cidade dele quando ele entra no jogo.
-- A escolha da cidade inicial acontece uma vez, antes da Roleta do
-- Destino, e só define onde o herói começa: ela não muda o sorteio
-- da roleta, que continua único por conta (ver RouletteService).
--
-- Como funciona: DataStore próprio "CidadesIniciais_v1", com a chave
-- "jogador_<UserId>" guardando o Id da cidade (ex.: "VilaVerdejante").
-- Se o DataStore falhar (por exemplo, no Studio sem acesso à internet),
-- os dados ficam só na memória, como no DataService.
-- O CidadeInit.server.lua (na mesma pasta) chama CidadeService.Init().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Cidades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cidades"))

local CidadeService = {}

-- Nome do DataStore (mudar a versão só quando quiser apagar as escolhas).
local NOME_DATASTORE = "CidadesIniciais_v1"

-- Tenta abrir o DataStore. Se falhar, datastore fica nil e usamos a memória.
local datastore = nil
local datastoreOk, datastoreErro = pcall(function()
	datastore = DataStoreService:GetDataStore(NOME_DATASTORE)
end)
if not datastoreOk then
	warn("[CidadeService] Não foi possível abrir o DataStore, usando memória: " .. tostring(datastoreErro))
	datastore = nil
end

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
-- Também serve de cache: depois de carregada uma vez, a cidade do
-- jogador não precisa ser lida do DataStore de novo.
local cidadesEmMemoria = {}

-- Lê a cidade salva de um jogador (Id da cidade ou nil).
-- Devolve nil quando o jogador ainda não escolheu nenhuma cidade.
function CidadeService.ObterCidade(player)
	local emMemoria = cidadesEmMemoria[player.UserId]
	if emMemoria ~= nil then
		return emMemoria
	end
	if datastore then
		local ok, cidadeId = pcall(function()
			return datastore:GetAsync("jogador_" .. player.UserId)
		end)
		if ok and type(cidadeId) == "string" and Cidades.Existe(cidadeId) then
			cidadesEmMemoria[player.UserId] = cidadeId
			return cidadeId
		end
	end
	return nil
end

-- Salva a cidade de um jogador (no DataStore e na memória).
-- Devolve true quando salvou, false quando o DataStore falhou (nesse
-- caso a escolha vale só nesta sessão, pela memória).
function CidadeService.SalvarCidade(player, cidadeId)
	cidadesEmMemoria[player.UserId] = cidadeId
	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync("jogador_" .. player.UserId, cidadeId)
		end)
		if not ok then
			warn("[CidadeService] Falha ao salvar a cidade de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Teleporta o jogador para a praça da cidade dele (PosicaoSpawn).
-- Espera o personagem nascer, se ele ainda não nasceu. Devolve true
-- quando teleportou e false quando não conseguiu (sem personagem ou
-- sem cidade salva).
function CidadeService.TeleportarParaCidade(player)
	local cidadeId = CidadeService.ObterCidade(player)
	if not cidadeId then
		return false
	end
	local cidade = Cidades.Buscar(cidadeId)
	if not cidade then
		return false
	end
	local personagem = player.Character
	if not personagem then
		personagem = player.CharacterAdded:Wait()
	end
	if not personagem then
		return false
	end
	-- Espera a raiz do personagem existir antes de teleportar.
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not raiz then
		raiz = personagem:WaitForChild("HumanoidRootPart", 10)
	end
	if not raiz then
		return false
	end
	personagem:PivotTo(CFrame.new(cidade.PosicaoSpawn))
	return true
end

-- Inicializa o serviço: cria as RemoteFunctions (se ainda não existirem
-- em ReplicatedStorage/Remotes), conecta os handlers e liga a entrada
-- dos jogadores. Pode ser chamado sem argumentos: nesse caso espera a
-- pasta de remotes que o Main.server.lua cria.
function CidadeService.Init(pastaRemotes)
	local remotes = pastaRemotes
	if not remotes then
		remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	end
	if not remotes then
		-- Último recurso: cria a pasta, para o jogo não quebrar se o
		-- Main ainda não tiver rodado (mesmo padrão do RankingService).
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

	-- RF_ObterCidades: devolve { Cidades = lista de Cidades.lua,
	-- CidadeAtual = id da cidade do jogador, ou nil }.
	local rfObterCidades = remotes:FindFirstChild("RF_ObterCidades")
	if not rfObterCidades then
		rfObterCidades = Instance.new("RemoteFunction")
		rfObterCidades.Name = "RF_ObterCidades"
		rfObterCidades.Parent = remotes
	end
	rfObterCidades.OnServerInvoke = function(player)
		return {
			Cidades = Cidades.Lista,
			CidadeAtual = CidadeService.ObterCidade(player),
		}
	end

	-- RF_EscolherCidade: argumento cidadeId. Valida o id, salva a
	-- escolha, teleporta o jogador para a praça da cidade e devolve
	-- { Sucesso, Mensagem }.
	local rfEscolherCidade = remotes:FindFirstChild("RF_EscolherCidade")
	if not rfEscolherCidade then
		rfEscolherCidade = Instance.new("RemoteFunction")
		rfEscolherCidade.Name = "RF_EscolherCidade"
		rfEscolherCidade.Parent = remotes
	end
	rfEscolherCidade.OnServerInvoke = function(player, cidadeId)
		if type(cidadeId) ~= "string" or not Cidades.Existe(cidadeId) then
			return { Sucesso = false, Mensagem = "Cidade inválida." }
		end
		local cidade = Cidades.Buscar(cidadeId)
		CidadeService.SalvarCidade(player, cidadeId)
		CidadeService.TeleportarParaCidade(player)
		return { Sucesso = true, Mensagem = "Bem-vindo a " .. cidade.Nome .. "! Sua jornada começa aqui." }
	end

	-- Quando o jogador entra, se ele já tem cidade salva, teleporta
	-- ele para a praça da cidade. Quem ainda não escolheu nasce na
	-- praça central e escolhe a cidade pela tela inicial (CidadeUI).
	local function AoEntrar(player)
		local cidadeId = CidadeService.ObterCidade(player)
		if cidadeId then
			task.spawn(function()
				CidadeService.TeleportarParaCidade(player)
			end)
		end
		-- Ao renascer (depois de morrer), o jogador volta para a praça
		-- da cidade dele, e não para a praça central. O teleporte por
		-- PivotTo não interfere nas dungeons: entrar e sair de dungeon
		-- teleporta sem renascer o personagem.
		player.CharacterAdded:Connect(function()
			if CidadeService.ObterCidade(player) then
				task.wait(0.5)
				CidadeService.TeleportarParaCidade(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(AoEntrar)
	-- Jogadores que já estavam no jogo antes do Init rodar (ex.: teste
	-- solo no Studio): trata a entrada deles também.
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			AoEntrar(player)
		end)
	end
end

return CidadeService
