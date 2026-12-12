-- Local no Studio: ServerScriptService/Services/AntiCheatService.lua
-- O que faz: sistema ANTI-HACK (anti auto-farm) do jogo. Detecta padrões
-- de comportamento impossíveis para um humano e aplica SHADOWBAN: o
-- jogador marcado continua jogando e matando monstros, mas NÃO ganha
-- XP, ouro nem itens. Ninguém é banido nem expulso automaticamente.
--
-- PRINCÍPIO: este serviço só OBSERVA e MARCA. Ele não toca na lógica de
-- combate nem nas recompensas. A aplicação do shadowban é feita pelos
-- sistemas de recompensa (CombatService, QuestService e DungeonService),
-- que consultam AntiCheatService.EstaMarcado(player) antes de dar XP,
-- ouro ou loot (ver hidden_files/notas-anticheat.md, guia de integração).
--
-- Detecções (todas no servidor, sem confiar no cliente):
-- 1. Inputs regulares demais: o cliente só envia o número da habilidade
--    pelo RE_UsarHabilidade; o servidor registra o horário de cada uso
--    e mede a variação entre os intervalos. Intervalos quase idênticos
--    (variação menor que 50 ms) por mais de 20 usos seguidos indicam
--    macro/script de auto-farm.
-- 2. Velocidade de kill: abates por minuto contados pelo BindableEvent
--    EventoAbate (disparado pelo servidor quando um inimigo morre).
--    Acima de 40 abates/minuto é impossível para um humano.
-- 3. Movimento impossível: a posição do HumanoidRootPart é comparada a
--    cada 0.5 segundo pelo RunService.Heartbeat. Velocidade horizontal
--    acima de ~60 studs/s é impossível (acima da velocidade máxima
--    legítima, mesmo com buffs). Só a velocidade horizontal é medida,
--    para uma queda livre (vertical) não gerar falso positivo.
--
-- Quando um jogador acumula 2 ou mais sinalizações (de detectores
-- diferentes ou do mesmo detector após o intervalo de espera), ele é
-- marcado: o estado fica em memória e no DataStore "AntiCheat_v1", e
-- cada detecção é registrada no DataStore "AntiCheatLog_v1" e em warn()
-- no servidor, para revisão manual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")

local AntiCheatService = {}

--------------------------------------------------------------------------------
-- Constantes configuráveis (limites de detecção)
--------------------------------------------------------------------------------

-- (1) Inputs regulares demais.
local VARIACAO_MAXIMA_INTERVALO_MS = 50 -- variação máxima entre dois intervalos seguidos, em ms
local USOS_SEGUIDOS_REGULARES = 20 -- quantos usos seguidos quase idênticos disparam a detecção

-- (2) Velocidade de kill.
local LIMITE_ABATES_POR_MINUTO = 40 -- abates em 60 segundos; acima disso é impossível para um humano
local JANELA_ABATES_SEGUNDOS = 60 -- janela de contagem dos abates

-- (3) Movimento impossível.
local VELOCIDADE_MAXIMA_STUDS_SEGUNDO = 60 -- velocidade horizontal máxima legítima (com buffs); acima disso é impossível
local INTERVALO_VERIFICACAO_MOVIMENTO = 0.5 -- segundos entre cada comparação de posição

-- Shadowban: quantas sinalizações são necessárias para marcar o jogador.
local LIMITE_SINALIZACOES_PARA_MARCAR = 2

-- Para o mesmo detector não sinalizar o mesmo jogador sem parar, ele só
-- pode sinalizar de novo depois deste intervalo (em segundos).
local ESPERA_ENTRE_SINALIZACOES_MESMO_DETECTOR = 60

-- Limites do log (para o DataStore não crescer sem fim).
local MAXIMO_ENTRADAS_LOG_MEMORIA = 50
local MAXIMO_ENTRADAS_LOG_DATASTORE = 100

--------------------------------------------------------------------------------
-- DataStores
--------------------------------------------------------------------------------

local NOME_DATASTORE_MARCADOS = "AntiCheat_v1"
local NOME_DATASTORE_LOG = "AntiCheatLog_v1"

local storeMarcados = nil
local storeLog = nil
local okStore, erroStore = pcall(function()
	storeMarcados = DataStoreService:GetDataStore(NOME_DATASTORE_MARCADOS)
	storeLog = DataStoreService:GetDataStore(NOME_DATASTORE_LOG)
end)
if not okStore then
	warn("[AntiCheat] Não foi possível abrir os DataStores: " .. tostring(erroStore))
end

--------------------------------------------------------------------------------
-- Estado em memória (por UserId)
--------------------------------------------------------------------------------

-- Jogadores marcados (shadowban): userId -> true.
local marcados = {}

-- Quantidade de sinalizações acumuladas: userId -> número.
local sinalizacoes = {}

-- Última vez que cada detector sinalizou cada jogador (para a espera de
-- 60 segundos): userId -> { [detector] = os.clock() }.
local ultimaSinalizacaoPorDetector = {}

-- Uso de habilidades: userId -> { UltimoUso, UltimoIntervaloMs, SeguidosRegulares }.
local usoHabilidade = {}

-- Abates: userId -> lista de timestamps (os.clock) dos últimos abates.
local abates = {}

-- Movimento: userId -> { Posicao = Vector3, Tempo = os.clock() }.
local posicaoAnterior = {}

-- Log em memória: userId -> lista de { Tempo, Motivo, Evidencia }.
local logMemoria = {}

-- Momento em que o personagem de cada jogador nasceu pela última vez
-- (para não medir a velocidade logo após o respawn, quando a posição
-- muda de repente). userId -> os.clock().
local ultimoRespawn = {}

local remotes = nil
local iniciado = false

--------------------------------------------------------------------------------
-- Utilidades internas
--------------------------------------------------------------------------------

-- Devolve a chave do DataStore de um jogador.
local function ChaveJogador(userId)
	return "jogador_" .. tostring(userId)
end

-- Registra uma detecção no log em memória, no DataStore e no console.
local function RegistrarLog(player, motivo, evidencia)
	local userId = player.UserId
	local agora = os.time()
	local entrada = {
		Tempo = agora,
		Motivo = motivo,
		Evidencia = evidencia,
	}

	logMemoria[userId] = logMemoria[userId] or {}
	table.insert(logMemoria[userId], entrada)
	while #logMemoria[userId] > MAXIMO_ENTRADAS_LOG_MEMORIA do
		table.remove(logMemoria[userId], 1)
	end

	if storeLog then
		local ok, erro = pcall(function()
			storeLog:UpdateAsync(ChaveJogador(userId), function(listaAntiga)
				local lista = listaAntiga or {}
				table.insert(lista, entrada)
				while #lista > MAXIMO_ENTRADAS_LOG_DATASTORE do
					table.remove(lista, 1)
				end
				return lista
			end)
		end)
		if not ok then
			warn("[AntiCheat] Falha ao salvar o log de " .. player.Name .. ": " .. tostring(erro))
		end
	end

	warn("[AntiCheat] Detecção: " .. player.Name .. " (UserId " .. tostring(userId) .. ") - " .. motivo .. " | Evidência: " .. tostring(evidencia))
end

-- Conta uma sinalização de um detector para um jogador. Se o mesmo
-- detector já sinalizou esse jogador há menos de 60 segundos, ignora
-- (para uma única sessão de auto-farm não virar dezenas de sinalizações).
-- Com 2 ou mais sinalizações acumuladas, marca o jogador (shadowban).
local function Sinalizar(player, detector, motivo, evidencia)
	local userId = player.UserId
	local agora = os.clock()

	ultimaSinalizacaoPorDetector[userId] = ultimaSinalizacaoPorDetector[userId] or {}
	local ultima = ultimaSinalizacaoPorDetector[userId][detector]
	if ultima and agora - ultima < ESPERA_ENTRE_SINALIZACOES_MESMO_DETECTOR then
		return
	end
	ultimaSinalizacaoPorDetector[userId][detector] = agora

	RegistrarLog(player, motivo, evidencia)

	sinalizacoes[userId] = (sinalizacoes[userId] or 0) + 1
	if sinalizacoes[userId] >= LIMITE_SINALIZACOES_PARA_MARCAR and not marcados[userId] then
		AntiCheatService.MarcarJogador(player, motivo)
	end
end

--------------------------------------------------------------------------------
-- Funções públicas
--------------------------------------------------------------------------------

-- Devolve true quando o jogador está marcado (shadowban): não ganha XP,
-- ouro nem itens. Consulta a memória primeiro; se não estiver na memória,
-- consulta o DataStore (para a marca sobreviver a uma reinicialização
-- do servidor) e guarda o resultado em memória.
function AntiCheatService.EstaMarcado(player)
	if not player then
		return false
	end
	local userId = player.UserId
	if marcados[userId] then
		return true
	end
	if storeMarcados then
		local ok, valor = pcall(storeMarcados.GetAsync, storeMarcados, ChaveJogador(userId))
		if ok and valor == true then
			marcados[userId] = true
			return true
		end
	end
	return false
end

-- Marca um jogador (shadowban): ele continua podendo matar monstros, mas
-- não ganha XP, ouro nem itens. O estado fica em memória e no DataStore.
function AntiCheatService.MarcarJogador(player, motivo)
	if not player then
		return
	end
	local userId = player.UserId
	marcados[userId] = true
	if storeMarcados then
		local ok, erro = pcall(storeMarcados.SetAsync, storeMarcados, ChaveJogador(userId), true)
		if not ok then
			warn("[AntiCheat] Falha ao persistir a marca de " .. player.Name .. ": " .. tostring(erro))
		end
	end
	warn("[AntiCheat] SHADOWBAN: " .. player.Name .. " (UserId " .. tostring(userId) .. ") marcado. Motivo: " .. tostring(motivo or "não informado") .. ". Ele não ganha mais XP, ouro nem itens.")
end

-- Remove a marca de um jogador (revisão manual): ele volta a ganhar XP,
-- ouro e itens normalmente. Limpa a memória, o DataStore e as sinalizações.
function AntiCheatService.DesmarcarJogador(player)
	if not player then
		return
	end
	local userId = player.UserId
	marcados[userId] = nil
	sinalizacoes[userId] = 0
	ultimaSinalizacaoPorDetector[userId] = nil
	if storeMarcados then
		local ok, erro = pcall(storeMarcados.RemoveAsync, storeMarcados, ChaveJogador(userId))
		if not ok then
			warn("[AntiCheat] Falha ao remover a marca de " .. player.Name .. " do DataStore: " .. tostring(erro))
		end
	end
	warn("[AntiCheat] " .. player.Name .. " (UserId " .. tostring(userId) .. ") foi desmarcado e volta a ganhar recompensas.")
end

-- Devolve a lista de detecções registradas de um jogador (cada entrada
-- tem Tempo, Motivo e Evidencia). Tenta o DataStore primeiro; se falhar,
-- devolve o log em memória.
function AntiCheatService.ObterLog(player)
	if not player then
		return {}
	end
	local userId = player.UserId
	if storeLog then
		local ok, lista = pcall(storeLog.GetAsync, storeLog, ChaveJogador(userId))
		if ok and type(lista) == "table" then
			return lista
		end
	end
	return logMemoria[userId] or {}
end

--------------------------------------------------------------------------------
-- Detector 1: inputs regulares demais (RE_UsarHabilidade)
--------------------------------------------------------------------------------

-- Registra o horário de cada uso de habilidade e mede a variação entre
-- os intervalos. Um humano varia o ritmo a cada uso; um macro repete o
-- mesmo intervalo quase exatamente. Quando a variação entre dois
-- intervalos seguidos fica abaixo de 50 ms por 20 usos seguidos, é
-- sinal de auto-farm.
local function RegistrarUsoHabilidade(player)
	local userId = player.UserId
	local agora = os.clock()
	local estado = usoHabilidade[userId]
	if not estado then
		estado = { UltimoUso = agora, UltimoIntervaloMs = nil, SeguidosRegulares = 0 }
		usoHabilidade[userId] = estado
		return
	end

	local intervaloMs = (agora - estado.UltimoUso) * 1000
	estado.UltimoUso = agora

	if estado.UltimoIntervaloMs then
		local variacao = math.abs(intervaloMs - estado.UltimoIntervaloMs)
		if variacao < VARIACAO_MAXIMA_INTERVALO_MS then
			estado.SeguidosRegulares = estado.SeguidosRegulares + 1
		else
			estado.SeguidosRegulares = 0
		end
		if estado.SeguidosRegulares >= USOS_SEGUIDOS_REGULARES then
			estado.SeguidosRegulares = 0
			local evidencia = "Intervalos quase idênticos por " .. tostring(USOS_SEGUIDOS_REGULARES)
				.. " usos seguidos (variação < " .. tostring(VARIACAO_MAXIMA_INTERVALO_MS)
				.. " ms; último intervalo ~" .. tostring(math.floor(intervaloMs + 0.5)) .. " ms)"
			Sinalizar(player, "inputs_regulares", "Inputs regulares demais (possível macro/auto-farm)", evidencia)
		end
	end
	estado.UltimoIntervaloMs = intervaloMs
end

--------------------------------------------------------------------------------
-- Detector 2: velocidade de kill (EventoAbate)
--------------------------------------------------------------------------------

-- Conta os abates dos últimos 60 segundos. Acima de 40 abates/minuto é
-- impossível para um humano (o respawn dos inimigos é de 10 segundos e
-- o combate exige deslocamento entre os monstros).
local function RegistrarAbate(player)
	local userId = player.UserId
	local agora = os.clock()
	local lista = abates[userId]
	if not lista then
		lista = {}
		abates[userId] = lista
	end
	table.insert(lista, agora)

	-- Descarta abates mais antigos que a janela de 60 segundos.
	local i = 1
	while i <= #lista do
		if agora - lista[i] > JANELA_ABATES_SEGUNDOS then
			table.remove(lista, i)
		else
			i = i + 1
		end
	end

	if #lista > LIMITE_ABATES_POR_MINUTO then
		local evidencia = tostring(#lista) .. " abates nos últimos " .. tostring(JANELA_ABATES_SEGUNDOS)
			.. " segundos (limite: " .. tostring(LIMITE_ABATES_POR_MINUTO) .. "/min)"
		Sinalizar(player, "velocidade_kill", "Velocidade de kill impossível", evidencia)
	end
end

-- Conecta o BindableEvent EventoAbate (criado pelo Main no ServerStorage).
-- Se ele ainda não existir, espera ele aparecer (ChildAdded).
local function ConectarEventoAbate()
	local evento = ServerStorage:FindFirstChild("EventoAbate")
	if evento and evento:IsA("BindableEvent") then
		evento.Event:Connect(function(player)
			if player and player.Parent then
				RegistrarAbate(player)
			end
		end)
		return
	end
	local conexao = nil
	conexao = ServerStorage.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" and filho:IsA("BindableEvent") then
			if conexao then
				conexao:Disconnect()
			end
			filho.Event:Connect(function(player)
				if player and player.Parent then
					RegistrarAbate(player)
				end
			end)
		end
	end)
end

--------------------------------------------------------------------------------
-- Detector 3: movimento impossível (RunService.Heartbeat)
--------------------------------------------------------------------------------

-- Compara a posição do HumanoidRootPart a cada 0.5 segundo. Só a
-- velocidade horizontal (X e Z) é medida, para quedas não contarem.
-- Teleportes legítimos de habilidade (Teleporte/Evasão) deslocam no
-- máximo 15 studs de uma vez, o que dá ~30 studs/s numa janela de
-- 0.5 segundo — bem abaixo do limite de 60 studs/s.
local function VerificarMovimento()
	local agora = os.clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local raiz = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if raiz and humanoid and humanoid.Health > 0 then
			local userId = player.UserId
			local anterior = posicaoAnterior[userId]
			-- Logo após o respawn (1 segundo) a posição muda de repente;
			-- ignora essa primeira amostra.
			local nasceuAgora = ultimoRespawn[userId] and agora - ultimoRespawn[userId] < 1
			if anterior and not nasceuAgora then
				local decorrido = agora - anterior.Tempo
				if decorrido > 0 then
					local deslocamento = raiz.Position - anterior.Posicao
					local distanciaHorizontal = math.sqrt(deslocamento.X * deslocamento.X + deslocamento.Z * deslocamento.Z)
					local velocidade = distanciaHorizontal / decorrido
					if velocidade > VELOCIDADE_MAXIMA_STUDS_SEGUNDO then
						local evidencia = "Velocidade horizontal de " .. tostring(math.floor(velocidade + 0.5))
							.. " studs/s (limite: " .. tostring(VELOCIDADE_MAXIMA_STUDS_SEGUNDO) .. " studs/s)"
						Sinalizar(player, "movimento_impossivel", "Movimento impossível (velocidade acima do máximo legítimo)", evidencia)
					end
				end
			end
			posicaoAnterior[userId] = { Posicao = raiz.Position, Tempo = agora }
		end
	end
end

--------------------------------------------------------------------------------
-- Limpeza ao sair do jogo
--------------------------------------------------------------------------------

local function LimparJogador(player)
	local userId = player.UserId
	usoHabilidade[userId] = nil
	abates[userId] = nil
	posicaoAnterior[userId] = nil
	ultimoRespawn[userId] = nil
	ultimaSinalizacaoPorDetector[userId] = nil
	logMemoria[userId] = nil
	-- "marcados" e "sinalizacoes" são mantidos de propósito: se o jogador
	-- voltar na mesma sessão do servidor, a marca e as sinalizações
	-- continuam valendo (a marca também está no DataStore).
end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------

-- Inicializa o serviço: conecta o RE_UsarHabilidade (segunda conexão
-- OnServerEvent, permitida — o CombatService mantém a dele), o
-- EventoAbate e o monitoramento de movimento, e cria a RemoteFunction
-- RF_ObterStatusAntiCheat, se ainda não existir.
-- O Main passa a pasta de remotes; se não passar, usa ReplicatedStorage/Remotes.
function AntiCheatService.Init(pastaRemotes)
	if iniciado then
		return
	end
	iniciado = true

	remotes = pastaRemotes
	if not remotes then
		remotes = ReplicatedStorage:WaitForChild("Remotes")
	end

	-- Detector 1: registra o horário de cada uso de habilidade.
	-- Esta é uma conexão própria, separada da do CombatService: várias
	-- conexões OnServerEvent no mesmo RemoteEvent são permitidas e não
	-- interferem umas nas outras.
	local reUsarHabilidade = remotes:WaitForChild("RE_UsarHabilidade")
	reUsarHabilidade.OnServerEvent:Connect(function(player)
		if player and player.Parent then
			RegistrarUsoHabilidade(player)
		end
	end)

	-- Detector 2: conta os abates por minuto.
	ConectarEventoAbate()

	-- Detector 3: verifica a velocidade de movimento a cada 0.5 segundo.
	local acumulado = 0
	RunService.Heartbeat:Connect(function(deltaTempo)
		acumulado = acumulado + deltaTempo
		if acumulado >= INTERVALO_VERIFICACAO_MOVIMENTO then
			acumulado = 0
			VerificarMovimento()
		end
	end)

	-- RemoteFunction de status: o cliente só pode saber se ELE MESMO
	-- está marcado (para a interface avisar discretamente). Não devolve
	-- o estado de outros jogadores nem o log.
	if not remotes:FindFirstChild("RF_ObterStatusAntiCheat") then
		local rfStatus = Instance.new("RemoteFunction")
		rfStatus.Name = "RF_ObterStatusAntiCheat"
		rfStatus.Parent = remotes
	end
	remotes.RF_ObterStatusAntiCheat.OnServerInvoke = function(player)
		return { Marcado = AntiCheatService.EstaMarcado(player) }
	end

	-- Marca o horário de cada respawn e limpa o estado de quem sai.
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			ultimoRespawn[player.UserId] = os.clock()
			posicaoAnterior[player.UserId] = nil
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		player.CharacterAdded:Connect(function()
			ultimoRespawn[player.UserId] = os.clock()
			posicaoAnterior[player.UserId] = nil
		end)
	end
	Players.PlayerRemoving:Connect(LimparJogador)

	print("[AntiCheat] AntiCheatService iniciado (limites: " .. tostring(LIMITE_ABATES_POR_MINUTO)
		.. " abates/min, " .. tostring(VELOCIDADE_MAXIMA_STUDS_SEGUNDO)
		.. " studs/s, " .. tostring(USOS_SEGUIDOS_REGULARES)
		.. " usos regulares seguidos; " .. tostring(LIMITE_SINALIZACOES_PARA_MARCAR)
		.. " sinalizações = shadowban).")
end

return AntiCheatService
