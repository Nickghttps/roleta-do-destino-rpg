-- Local no Studio: ServerScriptService/Services/ConfigMobileService.lua
-- O que faz: guarda a configuração de celular de cada jogador no DataStore
-- próprio "ConfigMobile_v1" (chave "jogador_" .. UserId → tabela com
-- TamanhoBotoes, SensibilidadeCamera, EscalaInterface e QualidadeGrafica).
-- Se o DataStore falhar (ou no Studio), os valores ficam só em memória e
-- continuam funcionando na sessão.
--
-- IMPORTANTE: a configuração de celular é SEPARADA da configuração de PC
-- (a de gráficos do ConfigGraficosService, por exemplo). Mudar o tamanho
-- dos botões ou a escala da interface no celular não afeta o PC, e
-- vice-versa. A qualidade gráfica do celular também é própria: ela usa
-- os mesmos níveis (Baixo/Médio/Alto/Ultra), mas é salva à parte e só é
-- aplicada em dispositivos touch.
--
-- RF_ObterConfigMobile devolve a tabela salva (ou os padrões quando não
-- há nada salvo); RF_SalvarConfigMobile recebe uma tabela, valida cada
-- campo (valores fora do limite são ajustados para o limite), salva e
-- devolve {Sucesso, Config, Mensagem}.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigMobileService = {}

local NOME_DATASTORE = "ConfigMobile_v1"

-- Valores padrão da configuração de celular.
local PADRAO = {
	TamanhoBotoes = 1.0,
	SensibilidadeCamera = 1.0,
	EscalaInterface = 1.0,
	QualidadeGrafica = "Medio",
}

-- Limites aceitos para cada número (mínimo e máximo).
local LIMITES = {
	TamanhoBotoes = { Minimo = 0.8, Maximo = 1.5 },
	SensibilidadeCamera = { Minimo = 0.5, Maximo = 2.0 },
	EscalaInterface = { Minimo = 0.8, Maximo = 1.3 },
}

-- Níveis de qualidade gráfica aceitos. "Medio" é escrito sem acento no
-- valor salvo, para o DataStore guardar sempre a mesma grafia (a UI
-- mostra "Médio").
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

-- Limita um número entre o mínimo e o máximo. Se não for número, devolve
-- o valor padrão informado.
local function Limitar(valor, minimo, maximo, padrao)
	if type(valor) ~= "number" then
		return padrao
	end
	if valor < minimo then
		return minimo
	end
	if valor > maximo then
		return maximo
	end
	return valor
end

-- Arredonda um número para uma casa decimal, para o valor salvo ficar
-- limpo (ex.: 1.234 vira 1.2).
local function ArredondarUmaCasa(valor)
	return math.floor(valor * 10 + 0.5) / 10
end

-- Valida uma tabela de configuração e devolve uma cópia limpa: cada
-- campo ausente ou inválido volta para o padrão, e números fora do
-- limite são ajustados para o limite. Aceita tabela parcial (só os
-- campos enviados são sobrescritos; o resto fica no padrão).
local function ValidarConfig(config)
	local limpa = {}
	for campo, padrao in pairs(PADRAO) do
		limpa[campo] = padrao
	end
	if type(config) ~= "table" then
		return limpa
	end
	for campo, limite in pairs(LIMITES) do
		local valor = Limitar(config[campo], limite.Minimo, limite.Maximo, PADRAO[campo])
		limpa[campo] = ArredondarUmaCasa(valor)
	end
	if type(config.QualidadeGrafica) == "string" and NIVEIS_VALIDOS[config.QualidadeGrafica] then
		limpa.QualidadeGrafica = config.QualidadeGrafica
	end
	return limpa
end

-- Lê a configuração salva de um jogador (DataStore ou memória). Devolve
-- a configuração ou os padrões quando não há nada salvo ou a leitura
-- falha. Se o que está salvo for só um nível de qualidade antigo (string)
-- ou uma tabela parcial, os campos que faltam são completados.
local function LerConfig(player)
	local chave = "jogador_" .. player.UserId
	local salvo = nil
	if datastore then
		local ok, valor = pcall(function()
			return datastore:GetAsync(chave)
		end)
		if ok and type(valor) == "table" then
			salvo = valor
		end
	end
	if salvo == nil and type(Memoria[player.UserId]) == "table" then
		salvo = Memoria[player.UserId]
	end
	return ValidarConfig(salvo)
end

-- Salva a configuração de um jogador (memória sempre, DataStore quando
-- houver). Devolve true quando o DataStore aceitou (ou quando não há
-- DataStore e ficou só em memória).
local function SalvarConfig(player, config)
	local chave = "jogador_" .. player.UserId
	Memoria[player.UserId] = config
	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync(chave, config)
		end)
		if not ok then
			warn("[ConfigMobileService] Falha ao salvar config de celular de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Devolve a configuração de celular salva do jogador (ou os padrões).
function ConfigMobileService.ObterConfig(player)
	return LerConfig(player)
end

-- Valida e salva a configuração de celular do jogador. Devolve
-- {Sucesso, Config, Mensagem}. Configuração inválida não é salva.
function ConfigMobileService.DefinirConfig(player, config)
	if type(config) ~= "table" then
		return { Sucesso = false, Config = LerConfig(player), Mensagem = "Configuração de celular inválida." }
	end
	local limpa = ValidarConfig(config)
	local salvo = SalvarConfig(player, limpa)
	if salvo then
		return { Sucesso = true, Config = limpa, Mensagem = "Configurações de celular salvas." }
	else
		return { Sucesso = true, Config = limpa, Mensagem = "Configurações de celular aplicadas só nesta sessão (não foi possível salvar)." }
	end
end

-- Inicializa o serviço: abre o DataStore (com fallback em memória) e
-- cria as RF_ObterConfigMobile e RF_SalvarConfigMobile (se ainda não
-- existirem). "remotes" é a pasta ReplicatedStorage/Remotes; se ela não
-- for passada, cria uma pasta de reserva no próprio Init.
function ConfigMobileService.Init(pastaRemotes)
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
		warn("[ConfigMobileService] DataStore indisponível, usando memória: " .. tostring(store))
	end

	if not remotes then
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
	end

	local rfObter = remotes:FindFirstChild("RF_ObterConfigMobile")
	if not rfObter then
		rfObter = Instance.new("RemoteFunction")
		rfObter.Name = "RF_ObterConfigMobile"
		rfObter.Parent = remotes
	end
	rfObter.OnServerInvoke = function(player)
		local ok, resultado = pcall(ConfigMobileService.ObterConfig, player)
		if ok and type(resultado) == "table" then
			return resultado
		end
		local copia = {}
		for campo, valor in pairs(PADRAO) do
			copia[campo] = valor
		end
		return copia
	end

	local rfSalvar = remotes:FindFirstChild("RF_SalvarConfigMobile")
	if not rfSalvar then
		rfSalvar = Instance.new("RemoteFunction")
		rfSalvar.Name = "RF_SalvarConfigMobile"
		rfSalvar.Parent = remotes
	end
	rfSalvar.OnServerInvoke = function(player, config)
		local ok, resultado = pcall(ConfigMobileService.DefinirConfig, player, config)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Config = LerConfig(player), Mensagem = "Não foi possível salvar a configuração de celular." }
	end

	print("[ConfigMobileService] Configuração de celular iniciada.")
end

return ConfigMobileService
