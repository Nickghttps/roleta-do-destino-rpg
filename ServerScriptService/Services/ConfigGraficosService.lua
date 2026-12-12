-- Local no Studio: ServerScriptService/Services/ConfigGraficosService.lua
-- O que faz: guarda a configuração de gráficos de cada jogador (nível de
-- qualidade) no DataStore próprio "ConfigGraficos_v1" (chave
-- "jogador_" .. UserId → "Baixo" | "Medio" | "Alto" | "Ultra").
-- O nível padrão é "Alto". Se o DataStore falhar (ou no Studio), o valor
-- fica só em memória e continua funcionando na sessão.
--
-- RF_ObterConfigGraficos devolve o nível salvo (ou "Alto" quando não há
-- nada salvo); RF_SalvarConfigGraficos recebe o nível, valida e salva,
-- devolvendo {Sucesso, Nivel, Mensagem}.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigGraficosService = {}

local NOME_DATASTORE = "ConfigGraficos_v1"
local NIVEL_PADRAO = "Alto"

-- Níveis aceitos. "Medio" é escrito sem acento no valor salvo, para o
-- DataStore guardar sempre a mesma grafia (a UI mostra "Médio").
local NIVEIS_VALIDOS = {
	Baixo = true,
	Medio = true,
	Alto = true,
	Ultra = true,
}

local iniciado = false
local remotes = nil
local datastore = nil

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
local Memoria = {}

-- Verifica se o nível é um dos quatro válidos.
local function NivelValido(nivel)
	return type(nivel) == "string" and NIVEIS_VALIDOS[nivel] == true
end

-- Lê o nível salvo de um jogador (DataStore ou memória). Devolve o nível
-- ou "Alto" quando não há nada salvo ou a leitura falha.
local function LerNivel(player)
	local chave = "jogador_" .. player.UserId
	if datastore then
		local ok, valor = pcall(function()
			return datastore:GetAsync(chave)
		end)
		if ok and NivelValido(valor) then
			return valor
		end
	end
	if NivelValido(Memoria[player.UserId]) then
		return Memoria[player.UserId]
	end
	return NIVEL_PADRAO
end

-- Salva o nível de um jogador (memória sempre, DataStore quando houver).
local function SalvarNivel(player, nivel)
	local chave = "jogador_" .. player.UserId
	Memoria[player.UserId] = nivel
	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync(chave, nivel)
		end)
		if not ok then
			warn("[ConfigGraficosService] Falha ao salvar gráficos de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Devolve o nível de gráficos salvo do jogador (ou "Alto", o padrão).
function ConfigGraficosService.ObterNivel(player)
	return LerNivel(player)
end

-- Valida e salva o nível de gráficos do jogador. Devolve
-- {Sucesso, Nivel, Mensagem}. Nível inválido não é salvo.
function ConfigGraficosService.DefinirNivel(player, nivel)
	if not NivelValido(nivel) then
		return { Sucesso = false, Nivel = LerNivel(player), Mensagem = "Nível de gráficos inválido." }
	end
	local salvo = SalvarNivel(player, nivel)
	if salvo then
		return { Sucesso = true, Nivel = nivel, Mensagem = "Gráficos definidos como " .. nivel .. "." }
	else
		return { Sucesso = true, Nivel = nivel, Mensagem = "Gráficos definidos como " .. nivel .. " só nesta sessão (não foi possível salvar)." }
	end
end

-- Inicializa o serviço: abre o DataStore (com fallback em memória) e
-- cria as RF_ObterConfigGraficos e RF_SalvarConfigGraficos (se ainda
-- não existirem). "remotes" é a pasta ReplicatedStorage/Remotes; se ela
-- não for passada, cria uma pasta de reserva no próprio Init.
function ConfigGraficosService.Init(pastaRemotes)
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
		warn("[ConfigGraficosService] DataStore indisponível, usando memória: " .. tostring(store))
	end

	if not remotes then
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
	end

	local rfObter = remotes:FindFirstChild("RF_ObterConfigGraficos")
	if not rfObter then
		rfObter = Instance.new("RemoteFunction")
		rfObter.Name = "RF_ObterConfigGraficos"
		rfObter.Parent = remotes
	end
	rfObter.OnServerInvoke = function(player)
		local ok, resultado = pcall(ConfigGraficosService.ObterNivel, player)
		if ok and type(resultado) == "string" then
			return resultado
		end
		return NIVEL_PADRAO
	end

	local rfSalvar = remotes:FindFirstChild("RF_SalvarConfigGraficos")
	if not rfSalvar then
		rfSalvar = Instance.new("RemoteFunction")
		rfSalvar.Name = "RF_SalvarConfigGraficos"
		rfSalvar.Parent = remotes
	end
	rfSalvar.OnServerInvoke = function(player, nivel)
		local ok, resultado = pcall(ConfigGraficosService.DefinirNivel, player, nivel)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Nivel = NIVEL_PADRAO, Mensagem = "Não foi possível salvar a configuração de gráficos." }
	end

	print("[ConfigGraficosService] Configuração de gráficos iniciada.")
end

return ConfigGraficosService
