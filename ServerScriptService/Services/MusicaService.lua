-- Local no Studio: ServerScriptService/Services/MusicaService.lua
-- O que faz: guarda a preferencia de musica de cada jogador (volume e
-- mudo) num DataStore proprio, separado dos dados do personagem, e
-- responde ao cliente pelos RemoteFunctions RF_ObterConfigMusica e
-- RF_SalvarConfigMusica. Se o DataStore falhar (por exemplo, no Studio
-- sem acesso a API), usa uma tabela em memoria como reserva para o
-- jogo nao parar. A musica em si toca no cliente (ver
-- MusicService.client.lua); este servico so guarda a preferencia.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MusicaService = {}

-- Nome do DataStore (mudar a versao so quando quiser apagar as
-- preferencias de musica de todo mundo).
local NOME_DATASTORE = "Musica_v1"

-- Tenta abrir o DataStore. Se falhar, datastore fica nil e usamos a
-- memoria.
local datastore = nil
local datastoreOk, datastoreErro = pcall(function()
	datastore = DataStoreService:GetDataStore(NOME_DATASTORE)
end)
if not datastoreOk then
	warn("[MusicaService] Não foi possível abrir o DataStore, usando memória: " .. tostring(datastoreErro))
end

-- Reserva em memoria (usada quando o DataStore falha ou no Studio).
local Memoria = {}

-- Cache das configs ja carregadas, por UserId.
local Cache = {}

-- Config padrao de um jogador novo.
local function ConfigPadrao()
	return { Volume = 0.5, Mudo = false }
end

-- Completa uma config carregada com os campos padrao que faltarem.
local function CompletarConfig(config)
	if type(config) ~= "table" then
		return ConfigPadrao()
	end
	local padrao = ConfigPadrao()
	for chave, valor in pairs(padrao) do
		if config[chave] == nil then
			config[chave] = valor
		end
	end
	if type(config.Volume) ~= "number" then
		config.Volume = 0.5
	end
	config.Volume = math.clamp(config.Volume, 0, 1)
	if type(config.Mudo) ~= "boolean" then
		config.Mudo = false
	end
	return config
end

-- Carrega a config de musica de um jogador: primeiro olha o cache,
-- depois o DataStore (ou a memoria, se o DataStore falhou). Jogador
-- novo recebe a config padrao. Devolve sempre uma tabela valida.
function MusicaService.ObterConfig(player)
	local userId = player.UserId
	if Cache[userId] then
		return Cache[userId]
	end

	local config = nil
	if datastore then
		local ok, resultado = pcall(function()
			return datastore:GetAsync("jogador_" .. userId)
		end)
		if ok then
			config = resultado
		else
			warn("[MusicaService] Falha ao carregar config de " .. player.Name .. ": " .. tostring(resultado))
		end
	else
		config = Memoria[userId]
	end

	config = CompletarConfig(config)
	Cache[userId] = config
	return config
end

-- Salva a config de musica de um jogador no DataStore (ou na memoria,
-- se o DataStore falhou). Devolve true se salvou, false se falhou.
function MusicaService.SalvarConfig(player, config)
	local userId = player.UserId
	config = CompletarConfig(config)
	Cache[userId] = config
	Memoria[userId] = { Volume = config.Volume, Mudo = config.Mudo }

	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync("jogador_" .. userId, { Volume = config.Volume, Mudo = config.Mudo })
		end)
		if not ok then
			warn("[MusicaService] Falha ao salvar config de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Inicializa o servico: cria os RemoteFunctions RF_ObterConfigMusica
-- e RF_SalvarConfigMusica em ReplicatedStorage/Remotes (se ainda nao
-- existirem) e conecta os callbacks. "remotes" e opcional: quando nao
-- e passado, espera a pasta Remotes que o Main.server.lua cria e, em
-- ultimo caso, cria a pasta aqui mesmo.
function MusicaService.Init(remotes)
	if not remotes then
		local tentativas = 0
		while not remotes and tentativas < 300 do
			remotes = ReplicatedStorage:FindFirstChild("Remotes")
			if not remotes then
				task.wait(0.1)
				tentativas = tentativas + 1
			end
		end
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
			warn("[MusicaService] Pasta Remotes não encontrada; criada uma pasta de reserva.")
		end
	end

	local rfObter = remotes:FindFirstChild("RF_ObterConfigMusica")
	if not rfObter then
		rfObter = Instance.new("RemoteFunction")
		rfObter.Name = "RF_ObterConfigMusica"
		rfObter.Parent = remotes
	end

	local rfSalvar = remotes:FindFirstChild("RF_SalvarConfigMusica")
	if not rfSalvar then
		rfSalvar = Instance.new("RemoteFunction")
		rfSalvar.Name = "RF_SalvarConfigMusica"
		rfSalvar.Parent = remotes
	end

	-- O cliente pede a config dele (volume e mudo salvos).
	rfObter.OnServerInvoke = function(player)
		local config = MusicaService.ObterConfig(player)
		return { Volume = config.Volume, Mudo = config.Mudo }
	end

	-- O cliente salva a config dele. Valida tudo antes de guardar:
	-- Volume tem que ser numero entre 0 e 1, Mudo tem que ser booleano.
	rfSalvar.OnServerInvoke = function(player, config)
		if type(config) ~= "table" then
			return false
		end
		local novaConfig = {
			Volume = config.Volume,
			Mudo = config.Mudo,
		}
		return MusicaService.SalvarConfig(player, novaConfig)
	end

	-- Limpa o cache quando o jogador sai, para nao acumular memoria.
	Players.PlayerRemoving:Connect(function(player)
		Cache[player.UserId] = nil
	end)
end

return MusicaService
