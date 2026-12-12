-- Local no Studio: ServerScriptService/Services/EventService.lua
-- O que faz: os eventos temporários de Aethelgard, num loop agendador:
--
-- (a) CHEFE MUNDIAL, a cada 60 minutos: sorteia um chefe de Inimigos.lua
--     e o coloca numa zona aleatória, com anúncio para todo o servidor.
--     Quem estiver perto quando o chefe cair ganha uma recompensa grande.
-- (b) INVASÃO DE MONSTROS, a cada 30 minutos: 3 ondas de monstros perto
--     de uma cidade aleatória, com anúncio.
-- (c) XP EM DOBRO: janelas de 20 minutos a cada 2 horas, com anúncio no
--     início e no fim. O CombatService lê EstaComXPEmDobro() no ganho de XP.
-- (d) TORNEIO, a cada 6 horas: anúncio + fila (RF_EntrarTorneio) aberta
--     por 2 minutos; mata-mata 1v1 na arena de duelos (DuelService).
--     O campeão ganha 1000 ouro + 1 item raro sorteado + o título
--     "Campeão do Torneio" (campo Titulo nos dados do jogador).
--
-- Os primeiros eventos são escalonados depois do início do servidor
-- (invasão aos 10 min, chefe aos 20 min, XP em dobro aos 30 min,
-- torneio aos 60 min) para não caírem todos juntos na abertura.
-- O estado atual (evento ativo e tempo restante, torneio aberto) é
-- enviado aos clientes pelo RE_EventoStatus, para o EventUI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Inimigos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))
local Cidades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cidades"))
local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local EventService = {}

-- Intervalos do agendador, em segundos.
local INTERVALO_CHEFE = 3600 -- 60 minutos
local INTERVALO_INVASAO = 1800 -- 30 minutos
local INTERVALO_XP_DOBRO = 7200 -- 2 horas
local DURACAO_XP_DOBRO = 1200 -- 20 minutos
local INTERVALO_TORNEIO = 21600 -- 6 horas
local DURACAO_FILA_TORNEIO = 120 -- 2 minutos de fila aberta

-- Primeira ocorrência de cada evento após o servidor subir, em segundos.
local PRIMEIRO_CHEFE = 1200 -- 20 minutos
local PRIMEIRA_INVASAO = 600 -- 10 minutos
local PRIMEIRO_XP_DOBRO = 1800 -- 30 minutos
local PRIMEIRO_TORNEIO = 3600 -- 60 minutos

-- Recompensa de quem participa do abate do chefe mundial.
local OURO_CHEFE_MUNDIAL = 500
local XP_CHEFE_MUNDIAL = 500
local RAIO_RECOMPENSA_CHEFE = 80 -- studs ao redor do chefe caído

-- Invasão: 3 ondas de 5 monstros cada.
local ONDAS_INVASAO = 3
local MONSTROS_POR_ONDA = 5
local TEMPO_MAXIMO_ONDA = 120 -- segundos para limpar uma onda

-- Recompensa do campeão do torneio.
local OURO_CAMPEAO_TORNEIO = 1000
local TITULO_CAMPEAO = "Campeão do Torneio"

local iniciado = false
local remotes = nil

-- Estado do XP em dobro.
local xpEmDobro = false
local xpDobroTerminaEm = 0

-- Estado do torneio.
local torneioAberto = false
local filaTorneio = {}
local torneioEmAndamento = false

-- Chefe mundial ativo (modelo), se houver um vivo no mundo.
local chefeMundialAtivo = nil

-- CombatService e DuelService, carregados com preguiça (o EventInit
-- roda depois do Main, então os dois já estão carregados nessa hora).
local combatServiceCache = nil
local duelServiceCache = nil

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

local function ObterDuelService()
	if duelServiceCache then
		return duelServiceCache
	end
	local modulo = script.Parent:FindFirstChild("DuelService")
	if not modulo then
		return nil
	end
	local ok, servico = pcall(require, modulo)
	if ok then
		duelServiceCache = servico
	end
	return duelServiceCache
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

-- Envia o estado atual dos eventos a todos os clientes (para o EventUI):
-- qual evento está ativo e quanto tempo falta, e se a fila do torneio
-- está aberta. O EventUI conta o tempo sozinho entre os envios.
local function EnviarStatusEventos()
	if not remotes then
		return
	end
	local evento = remotes:FindFirstChild("RE_EventoStatus")
	if not evento then
		return
	end
	local eventoAtivo = nil
	local tempoRestante = 0
	if xpEmDobro then
		eventoAtivo = "XP em Dobro"
		tempoRestante = math.max(0, math.floor(xpDobroTerminaEm - os.clock()))
	elseif torneioAberto then
		eventoAtivo = "Torneio Aberto"
		tempoRestante = 0
	elseif torneioEmAndamento then
		eventoAtivo = "Torneio em Andamento"
		tempoRestante = 0
	end
	evento:FireAllClients({
		Tipo = "Status",
		EventoAtivo = eventoAtivo,
		TempoRestante = tempoRestante,
		TorneioAberto = torneioAberto,
	})
end

-- Devolve true quando o XP em dobro está ativo. O CombatService lê
-- esta função no ganho de XP.
function EventService.EstaComXPEmDobro()
	return xpEmDobro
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

-- Cria um pad temporário invisível numa posição, para spawnar um
-- inimigo onde não há pad do WorldBuilder (invasão e lacaios).
-- O pad é destruído depois, para o inimigo não renascer ali.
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

-- Procura um pad "SpawnInimigo_<IdZona>_<n>" de uma zona no mundo e
-- devolve um deles sorteado, ou nil se não houver nenhum.
local function PadAleatorioDaZona(idZona)
	local pads = {}
	for _, objeto in ipairs(workspace:GetDescendants()) do
		if objeto:IsA("BasePart") then
			local zona, numero = string.match(objeto.Name, "^SpawnInimigo_(.+)_(%d+)$")
			if zona == idZona and numero then
				table.insert(pads, objeto)
			end
		end
	end
	if #pads == 0 then
		return nil
	end
	return pads[math.random(1, #pads)]
end

--------------------------------------------------------------------------------
-- (a) Chefe mundial
--------------------------------------------------------------------------------

-- Spawna o chefe mundial: sorteia um chefe e uma zona, coloca o chefe
-- num pad da zona e anuncia para todo o servidor. Quando o chefe morre,
-- quem estiver perto ganha a recompensa grande.
function EventService.SpawnChefeMundial()
	local combat = ObterCombatService()
	if not combat or not combat.SpawnInimigo then
		warn("[EventService] CombatService indisponível, chefe mundial cancelado.")
		return false
	end

	-- Sorteia um chefe entre os chefes das dungeons.
	local chefes = {}
	for _, chefe in pairs(Inimigos.Chefes) do
		table.insert(chefes, chefe)
	end
	if #chefes == 0 then
		return false
	end
	local chefe = chefes[math.random(1, #chefes)]

	-- Sorteia uma zona e um pad dela.
	local zona = Inimigos.Zonas[math.random(1, #Inimigos.Zonas)]
	local pad = PadAleatorioDaZona(zona.Id)
	if not pad then
		warn("[EventService] Nenhum pad na zona " .. zona.Nome .. " para o chefe mundial.")
		return false
	end

	local modelo = combat.SpawnInimigo(pad, chefe.Id)
	if not modelo then
		return false
	end
	-- O chefe mundial não renasce no pad depois de morrer.
	modelo:SetAttribute("SemRespawn", true)
	chefeMundialAtivo = modelo

	NotificarTodos("⚠️ O CHEFE MUNDIAL " .. chefe.Nome .. " apareceu em " .. zona.Nome .. "! Derrotem-no juntos!")
	print("[EventService] Chefe mundial " .. chefe.Nome .. " em " .. zona.Nome .. ".")

	-- Quando o chefe cair, recompensa quem participou do abate (quem
	-- estiver perto dele na hora da morte).
	local humanoid = modelo:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			chefeMundialAtivo = nil
			local posicaoMorte = pad.Position
			local raiz = modelo.PrimaryPart
			if raiz then
				posicaoMorte = raiz.Position
			end
			local recompensados = 0
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local raizJogador = character and character:FindFirstChild("HumanoidRootPart")
				if raizJogador and Util.Distancia(raizJogador.Position, posicaoMorte) <= RAIO_RECOMPENSA_CHEFE then
					local dados = DataService.ObterDados(player)
					dados.Ouro = (dados.Ouro or 0) + OURO_CHEFE_MUNDIAL
					DataService.SalvarDados(player, dados)
					DarXP(player, XP_CHEFE_MUNDIAL)
					DataService.EnviarDados(player)
					Notificar(player, "Você participou do abate do Chefe Mundial! +" .. OURO_CHEFE_MUNDIAL .. " ouro e +" .. XP_CHEFE_MUNDIAL .. " XP!")
					recompensados = recompensados + 1
				end
			end
			NotificarTodos("🏆 O CHEFE MUNDIAL " .. chefe.Nome .. " foi derrotado! " .. tostring(recompensados) .. " heróis participaram do abate!")
		end)
	end
	return true
end

--------------------------------------------------------------------------------
-- (b) Invasão de monstros
--------------------------------------------------------------------------------

-- Uma onda da invasão: spawna monstros da zona da cidade ao redor da
-- praça dela e espera até todos morrerem (ou o tempo acabar).
local function RodarOnda(cidade, zona, numeroOnda)
	local combat = ObterCombatService()
	if not combat or not combat.SpawnInimigo then
		return
	end
	local inimigosZona = Inimigos.InimigosDaZona(zona.Id)
	if #inimigosZona == 0 then
		return
	end

	local nascidos = {}
	for i = 1, MONSTROS_POR_ONDA do
		local sorteado = inimigosZona[math.random(1, #inimigosZona)]
		local deslocamento = Vector3.new(math.random(-20, 20), 0, math.random(-20, 20))
		local posicao = cidade.PosicaoSpawn + deslocamento
		local pad = CriarPadTemporario(posicao, "PadInvasao_" .. numeroOnda .. "_" .. i)
		local modelo = combat.SpawnInimigo(pad, sorteado.Id)
		if modelo then
			-- Monstros da invasão não renascem no pad.
			modelo:SetAttribute("SemRespawn", true)
			table.insert(nascidos, modelo)
		end
		-- O pad temporário já cumpriu o papel: destrói para não ficar
		-- lixo no mundo (o modelo guarda só a posição de origem).
		task.delay(1, function()
			if pad.Parent then
				pad:Destroy()
			end
		end)
	end

	-- Espera a onda acabar: todos os monstros mortos ou o tempo máximo.
	local inicio = os.clock()
	while os.clock() - inicio < TEMPO_MAXIMO_ONDA do
		local vivos = 0
		for _, modelo in ipairs(nascidos) do
			if modelo.Parent then
				local humanoid = modelo:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					vivos = vivos + 1
				end
			end
		end
		if vivos == 0 then
			break
		end
		task.wait(1)
	end
end

-- Invasão completa: sorteia uma cidade, anuncia e roda as 3 ondas.
function EventService.IniciarInvasao()
	local cidade = Cidades.Lista[math.random(1, #Cidades.Lista)]
	local zona = Inimigos.BuscarZona(cidade.Bioma)
	if not zona then
		-- A capital fica na Praça Central, sem bioma de monstros: usa
		-- a Floresta Verde como zona da invasão.
		zona = Inimigos.BuscarZona("Floresta")
	end
	if not zona then
		return false
	end

	NotificarTodos("⚠️ INVASÃO DE MONSTROS em " .. cidade.Nome .. "! Defendam a cidade!")
	print("[EventService] Invasão em " .. cidade.Nome .. " (" .. tostring(ONDAS_INVASAO) .. " ondas).")
	for onda = 1, ONDAS_INVASAO do
		NotificarTodos("⚠️ Onda " .. onda .. " de " .. ONDAS_INVASAO .. " da invasão em " .. cidade.Nome .. "!")
		RodarOnda(cidade, zona, onda)
	end
	NotificarTodos("🏆 A invasão em " .. cidade.Nome .. " foi repelida! Aethelgard agradece aos heróis!")
	return true
end

--------------------------------------------------------------------------------
-- (c) XP em dobro
--------------------------------------------------------------------------------

-- Começa uma janela de XP em dobro (20 minutos), com anúncio.
function EventService.IniciarXPDobro()
	if xpEmDobro then
		return
	end
	xpEmDobro = true
	xpDobroTerminaEm = os.clock() + DURACAO_XP_DOBRO
	NotificarTodos("✨ XP EM DOBRO por 20 minutos! Aproveitem para evoluir!")
	EnviarStatusEventos()
	print("[EventService] XP em dobro começou (20 minutos).")
	task.delay(DURACAO_XP_DOBRO, function()
		xpEmDobro = false
		NotificarTodos("O XP em dobro terminou. Até a próxima janela!")
		EnviarStatusEventos()
		print("[EventService] XP em dobro terminou.")
	end)
end

--------------------------------------------------------------------------------
-- (d) Torneio
--------------------------------------------------------------------------------

-- Entra na fila do torneio. Devolve {Sucesso, Mensagem}.
function EventService.EntrarTorneio(player)
	if not torneioAberto then
		return { Sucesso = false, Mensagem = "A fila do torneio não está aberta." }
	end
	for _, inscrito in ipairs(filaTorneio) do
		if inscrito == player then
			return { Sucesso = false, Mensagem = "Você já está na fila do torneio." }
		end
	end
	table.insert(filaTorneio, player)
	return { Sucesso = true, Mensagem = "Você entrou na fila do torneio! Aguarde o início das lutas." }
end

-- Recompensa do campeão: 1000 ouro + 1 item raro sorteado + título.
local function RecompensarCampeao(campeonato)
	local dados = DataService.ObterDados(campeonato)
	dados.Ouro = (dados.Ouro or 0) + OURO_CAMPEAO_TORNEIO
	dados.Titulo = TITULO_CAMPEAO
	local itensRaros = Itens.ListarPorRaridade("Raro")
	local itemGanho = nil
	if #itensRaros > 0 then
		itemGanho = itensRaros[math.random(1, #itensRaros)]
		AdicionarItem(campeonato, dados, itemGanho.Id, 1)
	end
	DataService.SalvarDados(campeonato, dados)
	DataService.EnviarDados(campeonato)
	local texto = "🏆 Você é o CAMPEÃO DO TORNEIO! +" .. OURO_CAMPEAO_TORNEIO .. " ouro e o título '" .. TITULO_CAMPEAO .. "'!"
	if itemGanho then
		texto = texto .. " Você ganhou: " .. itemGanho.Nome .. "!"
	end
	Notificar(campeonato, texto)
	NotificarTodos("🏆 " .. campeonato.Name .. " é o CAMPEÃO DO TORNEIO de Aethelgard!")
end

-- Roda uma luta do torneio entre dois jogadores e devolve o vencedor
-- (ou nil, em caso de empate). Usa a arena de duelos do DuelService.
local function LutarTorneio(jogadorA, jogadorB)
	local duel = ObterDuelService()
	if not duel or not duel.IniciarDuelo then
		warn("[EventService] DuelService indisponível, luta do torneio cancelada.")
		return nil
	end
	local vencedor = nil
	local terminou = false
	local comecou, erro = duel.IniciarDuelo(jogadorA, jogadorB, {
		Torneio = true,
		AoTerminar = function(venc, _perd)
			vencedor = venc
			terminou = true
		end,
	})
	if not comecou then
		warn("[EventService] Não foi possível iniciar a luta do torneio: " .. tostring(erro))
		return nil
	end
	-- Espera a luta terminar (o duelo dura no máximo 3 minutos).
	local espera = 0
	while not terminou and espera < 240 do
		task.wait(1)
		espera = espera + 1
		-- Se um dos dois saiu do jogo, o duelo já terminou sozinho.
		if not jogadorA.Parent or not jogadorB.Parent then
			break
		end
	end
	return vencedor
end

-- Roda o torneio inteiro: mata-mata 1v1 até sobrar um campeão.
-- Quem está offline na hora da luta perde por WO.
function EventService.RodarTorneio()
	if torneioEmAndamento then
		return
	end
	torneioEmAndamento = true

	local participantes = {}
	for _, player in ipairs(filaTorneio) do
		if player.Parent then
			table.insert(participantes, player)
		end
	end
	filaTorneio = {}

	if #participantes < 2 then
		NotificarTodos("O torneio foi cancelado: poucos heróis se inscreveram.")
		torneioEmAndamento = false
		EnviarStatusEventos()
		return
	end

	-- Embaralha os participantes e monta o mata-mata.
	for i = #participantes, 2, -1 do
		local j = math.random(1, i)
		participantes[i], participantes[j] = participantes[j], participantes[i]
	end

	NotificarTodos("⚔️ O TORNEIO começou! " .. tostring(#participantes) .. " heróis lutam pelo título de Campeão do Torneio!")
	local rodada = 1
	while #participantes > 1 do
		NotificarTodos("⚔️ Torneio — rodada " .. rodada .. " com " .. tostring(#participantes) .. " heróis!")
		local avancaram = {}
		local i = 1
		while i <= #participantes do
			local jogadorA = participantes[i]
			local jogadorB = participantes[i + 1]
			if not jogadorB then
				-- Número ímpar: o último avança direto (bye).
				table.insert(avancaram, jogadorA)
				break
			end
			if not jogadorA.Parent then
				table.insert(avancaram, jogadorB)
			elseif not jogadorB.Parent then
				table.insert(avancaram, jogadorA)
			else
				NotificarTodos("⚔️ " .. jogadorA.Name .. " vs " .. jogadorB.Name .. " — valendo vaga na próxima rodada!")
				local vencedor = LutarTorneio(jogadorA, jogadorB)
				if vencedor and vencedor.Parent then
					table.insert(avancaram, vencedor)
				elseif jogadorA.Parent and not jogadorB.Parent then
					table.insert(avancaram, jogadorA)
				elseif jogadorB.Parent and not jogadorA.Parent then
					table.insert(avancaram, jogadorB)
				end
				-- Empate (vencedor nil com os dois online): ninguém avança.
			end
			i = i + 2
		end
		participantes = avancaram
		rodada = rodada + 1
		if #participantes > 1 then
			task.wait(5)
		end
	end

	if #participantes == 1 and participantes[1].Parent then
		RecompensarCampeao(participantes[1])
	else
		NotificarTodos("O torneio terminou sem campeão.")
	end
	torneioEmAndamento = false
	EnviarStatusEventos()
end

-- Abre a fila do torneio por 2 minutos e depois roda o mata-mata.
function EventService.IniciarTorneio()
	if torneioAberto or torneioEmAndamento then
		return
	end
	torneioAberto = true
	filaTorneio = {}
	NotificarTodos("🏆 O TORNEIO de Aethelgard começou! A fila está aberta por 2 minutos — aperte o botão do torneio para entrar!")
	EnviarStatusEventos()
	print("[EventService] Fila do torneio aberta (2 minutos).")
	task.delay(DURACAO_FILA_TORNEIO, function()
		torneioAberto = false
		EnviarStatusEventos()
		task.spawn(EventService.RodarTorneio)
	end)
end

--------------------------------------------------------------------------------
-- Agendador
--------------------------------------------------------------------------------

-- Loop agendador: a cada segundo, verifica se chegou a hora de cada
-- evento e dispara. Invasão e chefe rodam em threads separadas para não
-- travarem o loop (a invasão dura vários minutos).
local function LoopAgendador()
	local inicio = os.clock()
	local proximoChefe = inicio + PRIMEIRO_CHEFE
	local proximaInvasao = inicio + PRIMEIRA_INVASAO
	local proximoXPDobro = inicio + PRIMEIRO_XP_DOBRO
	local proximoTorneio = inicio + PRIMEIRO_TORNEIO

	while true do
		task.wait(1)
		local agora = os.clock()

		if agora >= proximaInvasao then
			proximaInvasao = agora + INTERVALO_INVASAO
			task.spawn(function()
				pcall(EventService.IniciarInvasao)
			end)
		end
		if agora >= proximoChefe then
			proximoChefe = agora + INTERVALO_CHEFE
			task.spawn(function()
				pcall(EventService.SpawnChefeMundial)
			end)
		end
		if agora >= proximoXPDobro then
			proximoXPDobro = agora + INTERVALO_XP_DOBRO
			task.spawn(function()
				pcall(EventService.IniciarXPDobro)
			end)
		end
		if agora >= proximoTorneio then
			proximoTorneio = agora + INTERVALO_TORNEIO
			task.spawn(function()
				pcall(EventService.IniciarTorneio)
			end)
		end
	end
end

--------------------------------------------------------------------------------
-- Inicialização
--------------------------------------------------------------------------------

-- Inicializa o serviço: guarda os remotes, cria o RE_EventoStatus e a
-- RF_EntrarTorneio (se ainda não existirem), liga o agendador e começa
-- a enviar o estado dos eventos aos clientes a cada 10 segundos.
-- "remotes" é a pasta ReplicatedStorage/Remotes.
function EventService.Init(pastaRemotes)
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

	local eventoStatus = remotes:FindFirstChild("RE_EventoStatus")
	if not eventoStatus then
		eventoStatus = Instance.new("RemoteEvent")
		eventoStatus.Name = "RE_EventoStatus"
		eventoStatus.Parent = remotes
	end

	local rfEntrarTorneio = remotes:FindFirstChild("RF_EntrarTorneio")
	if not rfEntrarTorneio then
		rfEntrarTorneio = Instance.new("RemoteFunction")
		rfEntrarTorneio.Name = "RF_EntrarTorneio"
		rfEntrarTorneio.Parent = remotes
	end
	rfEntrarTorneio.OnServerInvoke = function(player)
		local ok, resultado = pcall(EventService.EntrarTorneio, player)
		if ok and type(resultado) == "table" then
			return resultado
		end
		return { Sucesso = false, Mensagem = "Não foi possível entrar no torneio." }
	end

	-- Agendador + envio periódico do estado para o EventUI.
	task.spawn(LoopAgendador)
	task.spawn(function()
		while true do
			task.wait(10)
			pcall(EnviarStatusEventos)
		end
	end)

	print("[EventService] Eventos de Aethelgard iniciados.")
end

return EventService
