-- Local no Studio: ServerScriptService/Services/PvPService.lua
-- O que faz: PvP em mundo aberto, Zona Hardcore de risco total e
-- módulo de penalidade de morte do Roleta do Destino RPG.
--
-- Zonas seguras: cada cidade de Cidades.lua é uma zona segura (raio de
-- 60 studs ao redor da PosicaoSpawn). Fora das cidades o PvP é livre:
-- qualquer jogador pode atacar outro jogador, com o dano calculado no
-- servidor e todas as validações feitas no servidor.
--
-- ZONA HARDCORE (decisão do usuário, 11/12/2026): o Abismo de
-- Malachar é uma arena endgame no céu (y=800), construída em tempo de
-- execução por este serviço, com os chefes mais fortes do jogo. Para
-- entrar é preciso ter 40 horas de tempo de jogo ATIVO acumulado (o
-- rastreamento está neste arquivo, com DataStore próprio) E nível
-- mínimo 30. QUEM MORRE DENTRO DA ZONA HARDCORE PERDE TUDO DE VERDADE
-- (ver PerderTudo): inventário, ouro, nível, XP, atributos, classe e
-- raridade, com JaRolou=false para criar um personagem novo e roletar
-- de novo. Essa é a ÚNICA morte permanente do jogo: fora da zona
-- hardcore a penalidade continua configurável (ver abaixo) e hoje é
-- "nenhuma". A zona é também o ÚNICO lugar do jogo onde dropa o item
-- Supremo (última raridade): 0,1% de chance por chefe abatido lá
-- dentro, e nenhum monstro fora da zona pode dropar Supremo. O PvP
-- dentro da zona é totalmente aberto (sem facção nem time).
--
-- ATENÇÃO — DECISÃO PENDENTE (penalidade NORMAL, fora da hardcore):
-- O usuário ainda NÃO decidiu o que se perde ao morrer fora da zona
-- hardcore. As opções são: (a) perder tudo e criar personagem novo,
-- roletando de novo; (b) perder itens e ouro, mas manter personagem e
-- sorteio; (c) perder só uma parte dos itens. As três penalidades já
-- estão implementadas e completas neste arquivo (PerderTudo,
-- PerderItensOuro e PerderParteItens), MAS nenhuma delas roda fora da
-- zona hardcore hoje: a constante MODO_PENALIDADE abaixo está em
-- "nenhuma", e a função AplicarPenalidadeMorte só executa uma
-- penalidade quando o modo for diferente de "nenhuma" e diferente de
-- "pendente". Enquanto a escolha do usuário não chegar, o jogador que
-- morre fora da zona hardcore só renasce, sem perder nada. Para
-- ativar a penalidade escolhida, basta trocar o valor de
-- MODO_PENALIDADE para "perder_tudo", "perder_itens_ouro" ou
-- "perder_parte_itens" — nada mais precisa mudar. A morte DENTRO da
-- zona hardcore NÃO depende dessa constante: ela sempre aplica
-- PerderTudo.
--
-- Remotes (criados aqui se o Main ainda não os criou):
-- - RE_AtacarJogador (RemoteEvent, cliente -> servidor, arg: jogadorAlvo)
-- - RF_PodeAtacar (RemoteFunction, arg: jogadorAlvo, devolve permitido, motivo)
-- - RF_PodeEntrarHardcore (RemoteFunction, sem args, devolve horas e se pode entrar)
-- - RF_EntrarZonaHardcore (RemoteFunction, sem args, valida e teleporta)
-- - RE_Notificar (já criado pelo Main; usado para avisar atacante e vítima)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))

local PvPService = {}

--------------------------------------------------------------------------------
-- Configuração da penalidade de morte
--------------------------------------------------------------------------------

-- MODO_PENALIDADE: qual penalidade aplicar quando um jogador morre em PvP.
-- Valores possíveis:
--   "nenhuma"           -> nenhuma penalidade; o jogador só renasce.
--   "perder_tudo"       -> perde tudo: dados apagados, personagem novo,
--                          precisa roletar de novo (opção A).
--   "perder_itens_ouro" -> perde inventário e ouro, mas mantém o
--                          personagem, a classe e o sorteio (opção B).
--   "perder_parte_itens"-> perde 30% dos itens do inventário, sorteados
--                          aleatoriamente (opção C).
--   "pendente"          -> valor de segurança: igual a "nenhuma", nenhuma
--                          penalidade roda.
--
-- >>> DECISÃO PENDENTE: o usuário ainda não escolheu entre as três
-- >>> opções. O modo atual é "nenhuma" de propósito. NÃO mude esta
-- >>> constante sem a confirmação do usuário. Quando ele decidir, basta
-- >>> trocar o valor abaixo e a penalidade escolhida passa a valer.
local MODO_PENALIDADE = "nenhuma"

-- Configuração do PvP em mundo aberto.
local RAIO_ZONA_SEGURA = 60 -- studs ao redor da PosicaoSpawn de cada cidade
local RAIO_PRACA_CENTRAL = 80 -- studs, só quando Cidades.lua não existir
local ALCANCE_ATAQUE_PVP = 12 -- studs: distância máxima para atacar
local COOLDOWN_ATAQUE_PVP = 1 -- segundo entre ataques PvP do mesmo jogador
local DANO_BASE_SEM_DADOS = 10 -- dano usado quando não dá para ler os dados
local OURO_POR_ABATE = 50 -- ouro que o assassino ganha por abate PvP
local XP_POR_ABATE = 20 -- XP que o assassino ganha por abate PvP
local TEMPO_VALIDADE_ATAQUE = 15 -- segundos: o último ataque vale para a morte

-- Fração do inventário removida no modo "perder_parte_itens".
local FRACAO_ITENS_PERDIDOS = 0.3 -- 30% dos itens

--------------------------------------------------------------------------------
-- Configuração da Zona Hardcore (Abismo de Malachar)
--------------------------------------------------------------------------------

-- Requisito de entrada 1: tempo de jogo ATIVO acumulado.
-- ATENÇÃO: "40 horas direto" numa única sessão não é humanamente
-- viável, então a regra conta 40 horas de tempo ATIVO acumulado
-- (sem AFK) ao longo de quantas sessões forem preciso. O tempo só
-- conta enquanto o jogador está ativo (movimento, habilidade ou
-- abate); 5 minutos sem nenhuma ação marcam AFK e pausam a contagem.
-- Para mudar o requisito, basta trocar HORAS_PARA_HARDCORE abaixo.
local HORAS_PARA_HARDCORE = 40
local SEGUNDOS_PARA_HARDCORE = HORAS_PARA_HARDCORE * 3600 -- 144000 segundos

-- Requisito de entrada 2: nível de fim de jogo. Além das 40 horas, o
-- jogador precisa ter pelo menos este nível para entrar na zona.
local NIVEL_MINIMO_HARDCORE = 30

-- Chance de drop do item Supremo quando um chefe da zona hardcore
-- morre: 0,1% por abate (1 em cada 1000). O roll só existe no código
-- de morte dos monstros da zona hardcore (ver RolarDropSupremo):
-- NENHUM monstro fora da zona pode dropar item Supremo.
local CHANCE_ITEM_SUPREMO = 0.001

-- Posição da arena no céu e da entrada na vila.
local CENTRO_HARDCORE = Vector3.new(0, 800, 0)
local RAIO_HARDCORE = 70 -- studs (horizontal) do centro da arena
local ALTURA_MIN_HARDCORE = 780 -- Y mínimo para contar como "dentro" da zona
local ALTURA_MAX_HARDCORE = 830 -- Y máximo para contar como "dentro" da zona
local POSICAO_SPAWN_HARDCORE = Vector3.new(0, 805, 30) -- onde o jogador chega
local POSICAO_PORTAL = Vector3.new(30, 4, -20) -- portal na vila, perto da praça
local POSICAO_SAIDA_VILA = Vector3.new(0, 5, 0) -- volta para a praça central

-- Rastreamento de tempo ativo: 5 minutos sem ação = AFK (não conta).
local TEMPO_AFK = 300 -- segundos sem ação até marcar AFK
local INTERVALO_CONTAGEM_TEMPO = 5 -- segundos entre as checagens de atividade
local INTERVALO_SALVAR_TEMPO = 60 -- segundos entre os salvamentos do tempo

-- Chefes da zona hardcore: os monstros mais fortes de Inimigos.lua
-- (elites e mini-chefes de nível máximo, mais os chefes de dungeon).
-- "Variante" é a escala do CombatService.SpawnInimigo ("MiniChefe" =
-- 2x de tamanho, com barra de vida própria). O CombatService já tem
-- IA de perseguição e ataque, então o spawn dele é reutilizado aqui.
local CHEFES_HARDCORE = {
	{ Id = "senhor_lava", Variante = "MiniChefe" }, -- Mini-chefe Nv 28, o mais forte
	{ Id = "dragao_anciao", Variante = "MiniChefe" }, -- Chefe de dungeon Nv 20
	{ Id = "bruxa_ancia", Variante = "MiniChefe" }, -- Mini-chefe Nv 22
	{ Id = "rei_sombrio", Variante = "MiniChefe" }, -- Chefe de dungeon Nv 15
}

-- Lista de reserva do drop Supremo, usada SÓ quando Itens.lua não
-- tiver nenhum item de raridade "Supremo". Hoje Itens.lua já tem dois
-- Supremos (espada_suprema_guardiao e armadura_suprema_guardiao),
-- então esta reserva não é usada — mas se um dia a tabela mudar, o
-- drop continua funcionando. O item "Espada Suprema de Malachar"
-- ainda NÃO existe em Itens.lua: para ele dropar de verdade, ele
-- precisa ser criado lá (com Raridade "Supremo" e Origem
-- "ZonaHardcore"); enquanto isso, o sorteio usa os Supremos que já
-- existem na tabela.
local ITENS_SUPREMOS_RESERVA = {
	{ Id = "espada_suprema_malachar", Nome = "Espada Suprema de Malachar" },
}

--------------------------------------------------------------------------------
-- Cidades (zonas seguras)
--------------------------------------------------------------------------------

-- Lista de cidades carregada de Cidades.lua. Se o módulo não existir,
-- usa só a praça central (0, 3, 0) como zona segura de reserva.
local cidades = nil
local cidadesOk, cidadesModulo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cidades"))
end)
if cidadesOk and cidadesModulo and cidadesModulo.Lista then
	cidades = cidadesModulo.Lista
else
	warn("[PvPService] Cidades.lua não encontrado; usando só a praça central como zona segura.")
	cidades = {
		{ Nome = "Praça Central", PosicaoSpawn = Vector3.new(0, 3, 0) },
	}
end

-- Raio da zona segura de uma cidade: 60 studs para as cidades de
-- Cidades.lua; 80 studs para a praça central de reserva.
local function RaioDaCidade(cidade)
	if cidade.Nome == "Praça Central" and #cidades == 1 then
		return RAIO_PRACA_CENTRAL
	end
	return RAIO_ZONA_SEGURA
end

-- Distância horizontal (no plano XZ) entre duas posições. A altura (Y)
-- é ignorada para a zona segura não falhar em ladeiras e plataformas.
local function DistanciaHorizontal(posicaoA, posicaoB)
	local dx = posicaoA.X - posicaoB.X
	local dz = posicaoA.Z - posicaoB.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Devolve true quando a posição está dentro de alguma zona segura
-- (dentro do raio de uma cidade). Função pública, usada por outros
-- serviços e pelo cliente (através do RF_PodeAtacar e da PvPUI).
function PvPService.EstaEmZonaSegura(posicao)
	if not posicao then
		return true
	end
	for _, cidade in ipairs(cidades) do
		if cidade.PosicaoSpawn and DistanciaHorizontal(posicao, cidade.PosicaoSpawn) <= RaioDaCidade(cidade) then
			return true
		end
	end
	return false
end

-- Devolve a cidade onde a posição está, ou nil quando está fora de
-- todas as cidades (zona PvP).
function PvPService.CidadeDaPosicao(posicao)
	if not posicao then
		return nil
	end
	for _, cidade in ipairs(cidades) do
		if cidade.PosicaoSpawn and DistanciaHorizontal(posicao, cidade.PosicaoSpawn) <= RaioDaCidade(cidade) then
			return cidade
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- Leitura dos dados (com reserva quando o DataService falha)
--------------------------------------------------------------------------------

-- Lê os dados de um jogador com pcall, tentando os nomes de método
-- conhecidos do DataService. Devolve os dados ou nil.
-- O DataService atual expõe ObterDados; os outros nomes são tentativas
-- de compatibilidade para o caso de o método mudar de nome no futuro.
local function LerDados(player)
	if not player then
		return nil
	end
	local nomesMetodo = { "ObterDados", "GetData", "Obter", "GetPlayerData" }
	for _, nome in ipairs(nomesMetodo) do
		local metodo = DataService[nome]
		if type(metodo) == "function" then
			local ok, dados = pcall(metodo, player)
			if ok and type(dados) == "table" then
				return dados
			end
		end
	end
	return nil
end

-- Salva os dados e envia a versão atualizada ao cliente, com pcall.
-- Não faz nada quando o DataService não expõe o método.
local function SalvarEEnviar(player, dados)
	if DataService.SalvarDados then
		pcall(DataService.SalvarDados, player, dados)
	end
	if DataService.EnviarDados then
		pcall(DataService.EnviarDados, player)
	end
end

-- Notifica um jogador (ou todos, quando player for nil) pelo
-- RE_Notificar. Se o evento não existir, só escreve no console.
local remotes = nil
-- Declaração antecipada: PosicaoDoJogador é definida na seção de
-- validação, mas a seção da Zona Hardcore (acima dela no arquivo)
-- já usa essa função. Sem esta linha, ela viraria uma global nil.
local PosicaoDoJogador
local function Notificar(player, mensagem)
	if remotes then
		local evento = remotes:FindFirstChild("RE_Notificar")
		if evento then
			if player then
				evento:FireClient(player, mensagem)
			else
				evento:FireAllClients(mensagem)
			end
			return
		end
	end
	warn("[PvPService] " .. tostring(mensagem))
end

--------------------------------------------------------------------------------
-- Zona Hardcore: Abismo de Malachar
--------------------------------------------------------------------------------

-- PVP TOTALMENTE ABERTO NA ZONA HARDCORE: a arena NÃO está em
-- Cidades.lua, então ela NUNCA é zona segura — PvPService.
-- EstaEmZonaSegura devolve false para qualquer posição da arena, e o
-- combate PvP lá não tem restrição de facção ou de time: qualquer
-- jogador pode atacar (e matar) qualquer outro jogador dentro da
-- zona, além dos monstros. Quem entra no Abismo aceita esse risco.

-- DataStore próprio do tempo de jogo (segundos ativos acumulados).
-- Chave "jogador_<UserId>" -> número de segundos. Com pcall e
-- reserva em memória, como no DataService.
local datastoreTempo = nil
local datastoreTempoOk, datastoreTempoErro = pcall(function()
	datastoreTempo = DataStoreService:GetDataStore("TempoJogo_v1")
end)
if not datastoreTempoOk then
	warn("[PvPService] Não foi possível abrir o DataStore TempoJogo_v1, usando memória: " .. tostring(datastoreTempoErro))
end

-- Estado do rastreamento de tempo, por UserId.
local tempoJogo = {} -- segundos ativos acumulados (sessão + salvo)
local memoriaTempo = {} -- reserva em memória quando o DataStore falha
local ultimaAtividade = {} -- os.clock da última ação (movimento, habilidade, abate)
local ultimaPosicao = {} -- última posição vista do HumanoidRootPart
local estaAFK = {} -- true quando o jogador está há 5 min sem ação
local jogadoresNaZona = {} -- UserId -> true enquanto estiver na zona hardcore
local renascerNaVila = {} -- UserId -> true quando deve renascer na praça

-- Carrega o tempo ativo acumulado de um jogador (DataStore ou
-- memória). Também marca o momento de entrada como atividade, para a
-- contagem começar na hora.
local function CarregarTempoJogo(player)
	local userId = player.UserId
	local segundos = memoriaTempo[userId] or 0
	if datastoreTempo then
		local ok, resultado = pcall(function()
			return datastoreTempo:GetAsync("jogador_" .. userId)
		end)
		if ok and type(resultado) == "number" then
			segundos = resultado
		elseif not ok then
			warn("[PvPService] Falha ao carregar o tempo de jogo de " .. player.Name .. ": " .. tostring(resultado))
		end
	end
	tempoJogo[userId] = segundos
	memoriaTempo[userId] = segundos
	ultimaAtividade[userId] = os.clock()
	estaAFK[userId] = false
	return segundos
end

-- Salva o tempo ativo acumulado de um jogador (memória sempre; o
-- DataStore, quando disponível). Não falha o jogo se o save falhar.
local function SalvarTempoJogo(player)
	local userId = player.UserId
	local segundos = tempoJogo[userId]
	if segundos == nil then
		return false
	end
	memoriaTempo[userId] = segundos
	if datastoreTempo then
		local ok, erro = pcall(function()
			datastoreTempo:SetAsync("jogador_" .. userId, segundos)
		end)
		if not ok then
			warn("[PvPService] Falha ao salvar o tempo de jogo de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Salva o tempo de todos os jogadores online.
local function SalvarTodosTempos()
	for _, player in ipairs(Players:GetPlayers()) do
		SalvarTempoJogo(player)
	end
end

-- Registra uma ação do jogador (movimento, habilidade ou abate):
-- atualiza o relógio de atividade e tira o AFK.
local function RegistrarAtividade(player)
	if not player then
		return
	end
	ultimaAtividade[player.UserId] = os.clock()
	estaAFK[player.UserId] = false
end

-- Devolve as horas ativas acumuladas de um jogador (número com 1 casa
-- decimal), para mostrar na interface e nas mensagens de recusa.
local function HorasAtivas(player)
	local segundos = tempoJogo[player.UserId] or 0
	return math.floor(segundos / 360 + 0.5) / 10
end

-- Devolve true quando a posição está dentro do Abismo de Malachar:
-- até 70 studs do centro, na horizontal, e entre y=780 e y=830.
function PvPService.EstaNaZonaHardcorePosicao(posicao)
	if not posicao then
		return false
	end
	local dx = posicao.X - CENTRO_HARDCORE.X
	local dz = posicao.Z - CENTRO_HARDCORE.Z
	local distancia = math.sqrt(dx * dx + dz * dz)
	return distancia <= RAIO_HARDCORE and posicao.Y >= ALTURA_MIN_HARDCORE and posicao.Y <= ALTURA_MAX_HARDCORE
end

-- Devolve true quando o jogador está na zona hardcore: pela posição
-- atual OU pela tabela de quem entrou pelo portal. A tabela cobre o
-- caso de o jogador cair da arena e morrer lá embaixo: ele entrou na
-- zona e ainda não saiu por um portal, então a morte ainda conta
-- como morte na zona hardcore.
function PvPService.EstaNaZonaHardcore(player)
	if not player then
		return false
	end
	if jogadoresNaZona[player.UserId] then
		return true
	end
	local posicao = PosicaoDoJogador(player)
	return PvPService.EstaNaZonaHardcorePosicao(posicao)
end

-- Teletransporta o jogador para uma posição (pelo HumanoidRootPart).
local function Teletransportar(player, posicao)
	local character = player and player.Character
	local raiz = character and character:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return false
	end
	raiz.CFrame = CFrame.new(posicao)
	return true
end

-- Tira o jogador da zona hardcore e o leva de volta para a praça
-- central da vila. Usado pelo portal de saída da arena e quando o
-- jogador morre na zona (para renascer na vila, não na arena).
local function SairZonaHardcore(player)
	jogadoresNaZona[player.UserId] = nil
	Teletransportar(player, POSICAO_SAIDA_VILA)
end

-- Valida os dois requisitos de entrada (40h de jogo ativo E nível
-- mínimo 30) e teleporta o jogador para a arena. Devolve
-- (entrou, mensagem): quando recusa, a mensagem diz quantas horas
-- e/ou quantos níveis faltam. O nível é lido via DataService com
-- pcall (LerDados); se não der para ler os dados, valida só as horas
-- e avisa no console — a entrada não é bloqueada por falha de leitura.
function PvPService.EntrarZonaHardcore(player)
	if not player then
		return false, "Jogador inválido."
	end
	local segundos = tempoJogo[player.UserId] or 0
	if segundos < SEGUNDOS_PARA_HARDCORE then
		local faltamHoras = (SEGUNDOS_PARA_HARDCORE - segundos) / 3600
		local mensagem = "Você precisa de " .. HORAS_PARA_HARDCORE .. " horas de jogo ativo para entrar na Zona Hardcore. Faltam " .. string.format("%.1f", faltamHoras) .. " horas."
		Notificar(player, mensagem)
		return false, mensagem
	end

	local dados = LerDados(player)
	if dados then
		local nivel = dados.Nivel or 1
		if nivel < NIVEL_MINIMO_HARDCORE then
			local mensagem = "Você precisa estar no nível " .. NIVEL_MINIMO_HARDCORE .. " para entrar na Zona Hardcore. Você está no nível " .. nivel .. "."
			Notificar(player, mensagem)
			return false, mensagem
		end
	else
		warn("[PvPService] Não foi possível ler os dados de " .. player.Name .. " para validar o nível; validando só as horas.")
	end

	if not Teletransportar(player, POSICAO_SPAWN_HARDCORE) then
		return false, "Não foi possível teleportar você. Tente de novo."
	end
	jogadoresNaZona[player.UserId] = true
	Notificar(player, "⚠️ Você entrou no Abismo de Malachar! Se morrer aqui, você PERDE TUDO.")
	return true, ""
end

-- Devolve o progresso do jogador para a zona hardcore: horas ativas,
-- se já pode entrar e o que falta (horas e nível). Usado pelo
-- RF_PodeEntrarHardcore.
function PvPService.ProgressoHardcore(player)
	local segundos = tempoJogo[player.UserId] or 0
	local horas = HorasAtivas(player)
	local faltamHoras = math.max(0, (SEGUNDOS_PARA_HARDCORE - segundos) / 3600)
	local nivel = nil
	local dados = LerDados(player)
	if dados then
		nivel = dados.Nivel or 1
	end
	local podeEntrar = segundos >= SEGUNDOS_PARA_HARDCORE and (nivel == nil or nivel >= NIVEL_MINIMO_HARDCORE)
	return {
		Horas = horas,
		Segundos = segundos,
		PodeEntrar = podeEntrar,
		FaltamHoras = math.floor(faltamHoras * 10 + 0.5) / 10,
		Nivel = nivel,
		NivelMinimo = NIVEL_MINIMO_HARDCORE,
		HorasNecessarias = HORAS_PARA_HARDCORE,
	}
end

--------------------------------------------------------------------------------
-- Drop Supremo (só na zona hardcore)
--------------------------------------------------------------------------------

-- Lista dos itens Supremos que podem dropar na zona hardcore: os de
-- Itens.lua com Raridade "Supremo" e Origem "ZonaHardcore" (quando o
-- campo Origem existir), ou sem Origem definida. Hoje NENHUM item de
-- Itens.lua tem o campo Origem, então o filtro aceita os dois Supremos
-- que já existem (espada_suprema_guardiao e armadura_suprema_guardiao).
-- Quando Itens.lua ganhar itens com Origem "ZonaHardcore" (ex.: a
-- "Espada Suprema de Malachar"), eles passam a ser os únicos do
-- sorteio. Se não houver nenhum Supremo na tabela, usa a reserva.
local function ObterItensSupremos()
	local lista = {}
	local itensOk, Itens = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
	end)
	if itensOk and Itens then
		local supremos = {}
		if Itens.ListarPorRaridade then
			local ok, resultado = pcall(Itens.ListarPorRaridade, "Supremo")
			if ok and type(resultado) == "table" then
				supremos = resultado
			end
		elseif Itens.Lista then
			supremos = Itens.Lista
		end
		for _, item in ipairs(supremos) do
			if item.Raridade == "Supremo" and (item.Origem == "ZonaHardcore" or item.Origem == nil) then
				table.insert(lista, item)
			end
		end
	end
	if #lista == 0 then
		for _, item in ipairs(ITENS_SUPREMOS_RESERVA) do
			table.insert(lista, item)
		end
	end
	return lista
end

-- Adiciona um item ao inventário do jogador (empilha se já tiver).
local function AdicionarItemInventario(dados, itemId, quantidade)
	quantidade = quantidade or 1
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + quantidade
			return
		end
	end
	table.insert(dados.Inventario, { Id = itemId, Qtd = quantidade })
end

-- Rola o drop Supremo para o jogador que matou um chefe da zona
-- hardcore: 0,1% de chance (CHANCE_ITEM_SUPREMO). Se cair, sorteia
-- um item Supremo da lista, dá ao jogador, notifica ele e anuncia
-- para o servidor, e registra no log. Devolve o item sorteado ou nil.
-- Este é o ÚNICO lugar do jogo onde o roll de Supremo existe: nenhum
-- monstro fora da zona hardcore chama esta função.
function PvPService.RolarDropSupremo(jogador)
	if not jogador then
		return nil
	end
	if math.random() >= CHANCE_ITEM_SUPREMO then
		return nil
	end
	local supremos = ObterItensSupremos()
	if #supremos == 0 then
		return nil
	end
	local sorteado = supremos[math.random(1, #supremos)]
	local dados = LerDados(jogador)
	if not dados then
		warn("[PvPService] DROP SUPREMO rolado para " .. jogador.Name .. ", mas não foi possível ler os dados para entregar " .. sorteado.Id .. ".")
		return nil
	end
	AdicionarItemInventario(dados, sorteado.Id, 1)
	SalvarEEnviar(jogador, dados)
	local nomeItem = sorteado.Nome or sorteado.Id
	Notificar(jogador, "✨ ITEM SUPREMO! Você encontrou: " .. nomeItem .. "!")
	Notificar(nil, "✨ " .. jogador.Name .. " encontrou um item Supremo no Abismo de Malachar: " .. nomeItem .. "!")
	warn("[PvPService] DROP SUPREMO: " .. jogador.Name .. " recebeu " .. sorteado.Id .. " (" .. nomeItem .. ").")
	return sorteado
end

-- Chamado quando um jogador abate um inimigo (EventoAbate): se o
-- inimigo for um chefe da zona hardcore E o abate aconteceu dentro
-- da zona, rola o drop Supremo. Abates fora da zona, ou de inimigos
-- que não são chefes da zona, nunca rolam Supremo.
local function AoAbateHardcore(jogador, inimigoId)
	if not jogador or not inimigoId then
		return
	end
	local ehChefeHardcore = false
	for _, chefe in ipairs(CHEFES_HARDCORE) do
		if chefe.Id == inimigoId then
			ehChefeHardcore = true
			break
		end
	end
	if not ehChefeHardcore then
		return
	end
	if not PvPService.EstaNaZonaHardcore(jogador) then
		return
	end
	PvPService.RolarDropSupremo(jogador)
end

--------------------------------------------------------------------------------
-- Construção da Zona Hardcore (em tempo de execução)
--------------------------------------------------------------------------------

-- Cria uma parte simples na arena (âncora, sem colisão quando pedido).
local function CriarParteArena(pai, nome, tamanho, posicao, cor, material, transparencia)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.Position = posicao
	parte.Color = cor
	parte.Material = material or Enum.Material.Slate
	parte.Transparency = transparencia or 0
	parte.Anchored = true
	parte.CanCollide = true
	parte.Parent = pai
	return parte
end

-- Monta uma caveira decorativa com partes (crânio, mandíbula e olhos):
-- sem copiar nenhum asset, só partes brancas e pretas.
local function CriarCaveira(pai, posicao)
	local cranio = Instance.new("Part")
	cranio.Name = "Caveira"
	cranio.Shape = Enum.PartType.Ball
	cranio.Size = Vector3.new(2, 2, 2)
	cranio.Position = posicao
	cranio.Color = Color3.fromRGB(235, 230, 210)
	cranio.Material = Enum.Material.SmoothPlastic
	cranio.Anchored = true
	cranio.CanCollide = false
	cranio.Parent = pai
	local mandibula = Instance.new("Part")
	mandibula.Name = "Mandibula"
	mandibula.Size = Vector3.new(1.4, 0.8, 1)
	mandibula.Position = posicao + Vector3.new(0, -1, 0.6)
	mandibula.Color = Color3.fromRGB(220, 215, 195)
	mandibula.Material = Enum.Material.SmoothPlastic
	mandibula.Anchored = true
	mandibula.CanCollide = false
	mandibula.Parent = pai
	for _, lado in ipairs({ -0.5, 0.5 }) do
		local olho = Instance.new("Part")
		olho.Name = "Olho"
		olho.Shape = Enum.PartType.Ball
		olho.Size = Vector3.new(0.5, 0.5, 0.5)
		olho.Position = posicao + Vector3.new(lado, 0.3, 0.9)
		olho.Color = Color3.fromRGB(10, 0, 0)
		olho.Material = Enum.Material.Neon
		olho.Anchored = true
		olho.CanCollide = false
		olho.Parent = pai
	end
	return cranio
end

-- Constrói o Abismo de Malachar no céu (y=800): chão escuro, rachaduras
-- de lava, ossos e caveiras, luzes vermelhas, um trono sombrio e os
-- pads "SpawnHardcore_1" a "SpawnHardcore_4" dos chefes. Também cria
-- o portal de saída da arena (de volta para a vila).
local function ConstruirZonaHardcore()
	local pasta = workspace:FindFirstChild("AbismoDeMalachar")
	if pasta then
		return pasta
	end
	pasta = Instance.new("Folder")
	pasta.Name = "AbismoDeMalachar"
	pasta.Parent = workspace

	-- Chão escuro da arena: 140x140 studs, topo em y=802.
	CriarParteArena(pasta, "ChaoAbismo", Vector3.new(140, 4, 140), Vector3.new(0, 800, 0), Color3.fromRGB(15, 15, 20), Enum.Material.Slate, 0)

	-- Muretas baixas nas bordas, para ninguém cair da arena sem querer.
	CriarParteArena(pasta, "MuroNorte", Vector3.new(140, 6, 2), Vector3.new(0, 805, -70), Color3.fromRGB(40, 10, 10), Enum.Material.Slate, 0)
	CriarParteArena(pasta, "MuroSul", Vector3.new(140, 6, 2), Vector3.new(0, 805, 70), Color3.fromRGB(40, 10, 10), Enum.Material.Slate, 0)
	CriarParteArena(pasta, "MuroLeste", Vector3.new(2, 6, 140), Vector3.new(70, 805, 0), Color3.fromRGB(40, 10, 10), Enum.Material.Slate, 0)
	CriarParteArena(pasta, "MuroOeste", Vector3.new(2, 6, 140), Vector3.new(-70, 805, 0), Color3.fromRGB(40, 10, 10), Enum.Material.Slate, 0)

	-- Rachaduras de lava no chão: faixas finas de neon laranja/vermelho.
	local rachaduras = {
		{ Vector3.new(24, 0.5, 2), Vector3.new(-20, 802.2, 0), 0.4 },
		{ Vector3.new(2, 0.5, 28), Vector3.new(15, 802.2, -25), 0 },
		{ Vector3.new(18, 0.5, 2), Vector3.new(30, 802.2, 35), -0.7 },
		{ Vector3.new(2, 0.5, 20), Vector3.new(-35, 802.2, 20), 0 },
		{ Vector3.new(14, 0.5, 2), Vector3.new(0, 802.2, -45), 0.9 },
		{ Vector3.new(2, 0.5, 16), Vector3.new(45, 802.2, -10), 0 },
	}
	for i, rachadura in ipairs(rachaduras) do
		local parte = CriarParteArena(pasta, "RachaduraLava_" .. i, rachadura[1], rachadura[2], Color3.fromRGB(255, 80, 0), Enum.Material.Neon, 0)
		parte.CanCollide = false
		parte.CFrame = CFrame.new(rachadura[2]) * CFrame.Angles(0, rachadura[3], 0)
	end

	-- Ossos espalhados pelo chão (partes brancas, sem colisão).
	local ossos = {
		Vector3.new(-10, 803, 10), Vector3.new(22, 803, -15), Vector3.new(-28, 803, -30),
		Vector3.new(38, 803, 18), Vector3.new(5, 803, 45), Vector3.new(-45, 803, 5),
	}
	for i, posicao in ipairs(ossos) do
		local osso = CriarParteArena(pasta, "Osso_" .. i, Vector3.new(3, 0.6, 0.8), posicao, Color3.fromRGB(235, 230, 210), Enum.Material.SmoothPlastic, 0)
		osso.CanCollide = false
		osso.CFrame = CFrame.new(posicao) * CFrame.Angles(0, math.random() * math.pi, 0)
	end

	-- Caveiras decorativas nas bordas da arena.
	CriarCaveira(pasta, Vector3.new(-60, 803.5, -60))
	CriarCaveira(pasta, Vector3.new(60, 803.5, -60))
	CriarCaveira(pasta, Vector3.new(-60, 803.5, 60))
	CriarCaveira(pasta, Vector3.new(55, 803.5, 55))

	-- Trono sombrio de Malachar, ao fundo da arena.
	CriarParteArena(pasta, "TronoMalachar", Vector3.new(10, 24, 6), Vector3.new(0, 814, -58), Color3.fromRGB(20, 5, 25), Enum.Material.Slate, 0)
	CriarParteArena(pasta, "AssentoTrono", Vector3.new(6, 2, 4), Vector3.new(0, 803, -54), Color3.fromRGB(60, 0, 0), Enum.Material.Slate, 0)

	-- Luzes vermelhas nos cantos da arena (o clima assustador).
	local cantosLuz = {
		Vector3.new(-55, 810, -55), Vector3.new(55, 810, -55),
		Vector3.new(-55, 810, 55), Vector3.new(55, 810, 55),
	}
	for i, posicao in ipairs(cantosLuz) do
		local suporte = CriarParteArena(pasta, "SuporteLuz_" .. i, Vector3.new(1, 1, 1), posicao, Color3.fromRGB(0, 0, 0), Enum.Material.SmoothPlastic, 1)
		suporte.CanCollide = false
		local luz = Instance.new("PointLight")
		luz.Color = Color3.fromRGB(255, 0, 0)
		luz.Range = 45
		luz.Brightness = 2
		luz.Parent = suporte
	end

	-- Placa com o nome da zona, no centro da arena.
	local placaZona = Instance.new("BillboardGui")
	placaZona.Name = "PlacaAbismo"
	placaZona.Size = UDim2.new(0, 400, 0, 60)
	placaZona.StudsOffset = Vector3.new(0, 14, 0)
	placaZona.AlwaysOnTop = true
	placaZona.Parent = pasta:FindFirstChild("TronoMalachar")
	local textoZona = Instance.new("TextLabel")
	textoZona.Size = UDim2.new(1, 0, 1, 0)
	textoZona.BackgroundTransparency = 1
	textoZona.Text = "ABISMO DE MALACHAR\nDomínio do Rei Sombrio"
	textoZona.TextColor3 = Color3.fromRGB(255, 60, 60)
	textoZona.TextStrokeTransparency = 0
	textoZona.TextScaled = true
	textoZona.Font = Enum.Font.SourceSansBold
	textoZona.Parent = placaZona

	-- Pads dos chefes: "SpawnHardcore_1" a "SpawnHardcore_4".
	local posicoesPads = {
		Vector3.new(-40, 803, -40), Vector3.new(40, 803, -40),
		Vector3.new(-40, 803, 40), Vector3.new(40, 803, 40),
	}
	for i, posicao in ipairs(posicoesPads) do
		local pad = Instance.new("Part")
		pad.Name = "SpawnHardcore_" .. i
		pad.Size = Vector3.new(4, 1, 4)
		pad.Position = posicao
		pad.Anchored = true
		pad.Transparency = 1
		pad.CanCollide = false
		pad.Parent = pasta
	end

	-- Portal de saída da arena, de volta para a vila.
	local portalSaida = CriarParteArena(pasta, "PortalSaida", Vector3.new(6, 8, 2), Vector3.new(0, 806, 62), Color3.fromRGB(80, 200, 255), Enum.Material.Neon, 0.4)
	portalSaida.CanCollide = false
	local promptSaida = Instance.new("ProximityPrompt")
	promptSaida.ActionText = "Voltar para a vila"
	promptSaida.ObjectText = "Portal de Saída"
	promptSaida.HoldDuration = 0.5
	promptSaida.MaxActivationDistance = 8
	promptSaida.RequiresLineOfSight = false
	promptSaida.Parent = portalSaida
	promptSaida.Triggered:Connect(function(player)
		SairZonaHardcore(player)
		Notificar(player, "Você voltou para a vila, são e salvo... por enquanto.")
	end)

	return pasta
end

-- Cria o portal de entrada na vila, perto da praça: parte brilhante
-- com ProximityPrompt "Entrar na Zona Hardcore" e uma placa
-- (BillboardGui) com o aviso em destaque e os dois requisitos.
local function CriarPortalEntrada()
	if workspace:FindFirstChild("PortalHardcore") then
		return workspace:FindFirstChild("PortalHardcore")
	end
	local portal = Instance.new("Part")
	portal.Name = "PortalHardcore"
	portal.Size = Vector3.new(6, 8, 2)
	portal.Position = POSICAO_PORTAL
	portal.Color = Color3.fromRGB(150, 0, 200)
	portal.Material = Enum.Material.Neon
	portal.Transparency = 0.3
	portal.Anchored = true
	portal.CanCollide = false
	portal.Parent = workspace

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Entrar na Zona Hardcore"
	prompt.ObjectText = "Abismo de Malachar"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = portal
	prompt.Triggered:Connect(function(player)
		PvPService.EntrarZonaHardcore(player)
	end)

	-- Placa com o aviso e os requisitos, sempre visível.
	local placa = Instance.new("BillboardGui")
	placa.Name = "PlacaPortalHardcore"
	placa.Size = UDim2.new(0, 420, 0, 130)
	placa.StudsOffset = Vector3.new(0, 7, 0)
	placa.AlwaysOnTop = true
	placa.Parent = portal
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundColor3 = Color3.fromRGB(20, 0, 0)
	texto.BackgroundTransparency = 0.2
	texto.BorderSizePixel = 2
	texto.BorderColor3 = Color3.fromRGB(255, 0, 0)
	texto.Text = "⚠️ ZONA HARDCORE — AQUI VOCÊ PERDE TUDO SE MORRER\n✨ ÚNICO lugar do jogo onde dropa o item Supremo (0,1% dos chefes)\nRequisitos: 40h de jogo ativo + nível 30"
	texto.TextColor3 = Color3.fromRGB(255, 255, 255)
	texto.TextStrokeTransparency = 0
	texto.TextScaled = true
	texto.Font = Enum.Font.SourceSansBold
	texto.Parent = placa

	return portal
end

-- Gera os chefes da zona hardcore nos pads, reutilizando o spawn
-- público do CombatService (que já traz a IA de perseguir e atacar,
-- recompensas de XP/ouro e renascimento no pad). Se o CombatService
-- não existir, usa o spawn local simples (CriarChefeLocal).
local function SpawnChefesHardcore()
	local pasta = workspace:FindFirstChild("AbismoDeMalachar")
	if not pasta then
		return
	end
	local combatOk, CombatService = pcall(function()
		return require(script.Parent:WaitForChild("CombatService"))
	end)
	local usarCombatService = combatOk and CombatService and CombatService.SpawnInimigo
	for i, chefe in ipairs(CHEFES_HARDCORE) do
		local pad = pasta:FindFirstChild("SpawnHardcore_" .. i)
		if pad then
			if usarCombatService then
				local ok, erro = pcall(CombatService.SpawnInimigo, pad, chefe.Id, chefe.Variante)
				if not ok then
					warn("[PvPService] Falha ao gerar chefe " .. chefe.Id .. ": " .. tostring(erro))
				end
			else
				PvPService.CriarChefeLocal(pad, chefe.Id)
			end
		end
	end
end

-- Spawn local simples de um chefe (reserva, só quando o CombatService
-- não existe): modelo com Humanoid, partes do corpo com a cor do
-- inimigo e placa de nome, e uma IA simples que persegue o jogador
-- mais próximo dentro da zona e ataca de perto. O chefe renasce no
-- pad depois de 60 segundos. Sem recompensas de XP/ouro: elas vivem
-- no CombatService, que aqui não existe.
function PvPService.CriarChefeLocal(pad, inimigoId)
	local inimigosOk, Inimigos = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))
	end)
	if not inimigosOk or not Inimigos then
		return nil
	end
	local dadosInimigo = nil
	if Inimigos.BuscarInimigo then
		dadosInimigo = Inimigos.BuscarInimigo(inimigoId)
	end
	if not dadosInimigo and Inimigos.BuscarChefe then
		dadosInimigo = Inimigos.BuscarChefe(inimigoId)
	end
	if not dadosInimigo then
		return nil
	end
	CriarChefeLocal(pad, dadosInimigo)
	return true
end

-- Monta o modelo do chefe local e liga a IA simples dele.
function CriarChefeLocal(pad, dadosInimigo)
	local modelo = Instance.new("Model")
	modelo.Name = dadosInimigo.Nome
	modelo:SetAttribute("InimigoId", dadosInimigo.Id)
	modelo:SetAttribute("PadOrigem", pad.Name)
	modelo:SetAttribute("SemRespawn", true)

	local humanoid = Instance.new("Humanoid")
	humanoid.Health = dadosInimigo.Vida
	humanoid.MaxHealth = dadosInimigo.Vida
	humanoid.WalkSpeed = 12
	humanoid.Parent = modelo

	local raiz = Instance.new("Part")
	raiz.Name = "HumanoidRootPart"
	raiz.Size = Vector3.new(2, 2, 1)
	raiz.Transparency = 1
	raiz.CanCollide = false
	raiz.CFrame = CFrame.new(pad.Position + Vector3.new(0, 3, 0))
	raiz.Parent = modelo
	modelo.PrimaryPart = raiz

	local corpo = Instance.new("Part")
	corpo.Name = "Corpo"
	corpo.Size = dadosInimigo.Tamanho * 2
	corpo.Color = dadosInimigo.Cor
	corpo.CFrame = CFrame.new(pad.Position + Vector3.new(0, dadosInimigo.Tamanho.Y + 0.5, 0))
	corpo.Parent = modelo

	local solda = Instance.new("Weld")
	solda.Part0 = raiz
	solda.Part1 = corpo
	solda.Parent = raiz

	local placa = Instance.new("BillboardGui")
	placa.Size = UDim2.new(0, 180, 0, 40)
	placa.StudsOffset = Vector3.new(0, 4.5, 0)
	placa.AlwaysOnTop = true
	placa.Parent = corpo
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundTransparency = 1
	texto.Text = dadosInimigo.Nome .. "  Nv " .. dadosInimigo.Nivel
	texto.TextColor3 = Color3.fromRGB(255, 60, 60)
	texto.TextStrokeTransparency = 0
	texto.TextScaled = true
	texto.Font = Enum.Font.SourceSansBold
	texto.Parent = placa

	modelo.Parent = workspace

	-- Morte do chefe local: rola o drop Supremo para o jogador mais
	-- próximo dentro da zona e renasce o chefe no pad depois de 60s.
	humanoid.Died:Connect(function()
		local maisProximo = nil
		local menorDistancia = 60
		for _, player in ipairs(Players:GetPlayers()) do
			local posicao = PosicaoDoJogador(player)
			if posicao and PvPService.EstaNaZonaHardcore(player) then
				local distancia = (posicao - pad.Position).Magnitude
				if distancia < menorDistancia then
					menorDistancia = distancia
					maisProximo = player
				end
			end
		end
		if maisProximo then
			PvPService.RolarDropSupremo(maisProximo)
		end
		task.delay(60, function()
			if pad.Parent then
				CriarChefeLocal(pad, dadosInimigo)
			end
		end)
	end)

	-- IA simples: persegue o jogador mais próximo dentro da zona (até
	-- 60 studs) e ataca quando chega perto, com 1.5 segundo entre
	-- ataques. A Defesa do jogador reduz o dano (mínimo 1).
	task.spawn(function()
		local ultimoAtaque = 0
		while modelo.Parent and humanoid.Health > 0 do
			local alvo = nil
			local menorDistancia = 60
			for _, player in ipairs(Players:GetPlayers()) do
				local posicao = PosicaoDoJogador(player)
				local character = player.Character
				local humanoidAlvo = character and character:FindFirstChildOfClass("Humanoid")
				if posicao and humanoidAlvo and humanoidAlvo.Health > 0 and PvPService.EstaNaZonaHardcore(player) then
					local distancia = (raiz.Position - posicao).Magnitude
					if distancia < menorDistancia then
						menorDistancia = distancia
						alvo = player
					end
				end
			end
			if alvo and alvo.Character then
				local raizAlvo = alvo.Character:FindFirstChild("HumanoidRootPart")
				local humanoidAlvo = alvo.Character:FindFirstChildOfClass("Humanoid")
				if raizAlvo and humanoidAlvo then
					humanoid:MoveTo(raizAlvo.Position)
					if menorDistancia <= 4 and os.clock() - ultimoAtaque >= 1.5 then
						ultimoAtaque = os.clock()
						local dados = LerDados(alvo)
						local defesa = 0
						if dados and dados.Atributos then
							defesa = dados.Atributos.Defesa or 0
						end
						local dano = math.max(1, dadosInimigo.Dano - math.floor(defesa * 0.5))
						humanoidAlvo:TakeDamage(dano)
					end
				end
			else
				if (raiz.Position - pad.Position).Magnitude > 3 then
					humanoid:MoveTo(pad.Position)
				end
			end
			task.wait(0.5)
		end
	end)

	return modelo
end

-- Liga o rastreamento de tempo ativo: a cada 5 segundos verifica se
-- cada jogador se moveu (posição do HumanoidRootPart) e soma 5
-- segundos quando ele esteve ativo nos últimos 5 minutos; parado há
-- mais de 5 minutos, marca AFK e não soma. Também escuta o uso de
-- habilidade (RE_UsarHabilidade) e os abates (EventoAbate) como
-- atividade, e salva o tempo de todo mundo a cada 60 segundos.
local function IniciarRastreamentoTempo()
	task.spawn(function()
		while true do
			task.wait(INTERVALO_CONTAGEM_TEMPO)
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local raiz = character and character:FindFirstChild("HumanoidRootPart")
				if raiz then
					local ultimo = ultimaPosicao[player.UserId]
					if ultimo and (raiz.Position - ultimo).Magnitude > 1 then
						RegistrarAtividade(player)
					end
					ultimaPosicao[player.UserId] = raiz.Position
				end
				local ultima = ultimaAtividade[player.UserId]
				if ultima then
					if os.clock() - ultima <= TEMPO_AFK then
						tempoJogo[player.UserId] = (tempoJogo[player.UserId] or 0) + INTERVALO_CONTAGEM_TEMPO
					else
						estaAFK[player.UserId] = true
					end
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(INTERVALO_SALVAR_TEMPO)
			SalvarTodosTempos()
		end
	end)

	-- Uso de habilidade conta como atividade.
	if remotes then
		local reUsarHabilidade = remotes:FindFirstChild("RE_UsarHabilidade")
		if reUsarHabilidade then
			reUsarHabilidade.OnServerEvent:Connect(function(player)
				RegistrarAtividade(player)
			end)
		end
	end

	-- Abate conta como atividade (e, se for chefe hardcore, rola Supremo).
	local eventoAbate = ServerStorage:FindFirstChild("EventoAbate")
	if eventoAbate then
		eventoAbate.Event:Connect(function(player, inimigoId)
			RegistrarAtividade(player)
			AoAbateHardcore(player, inimigoId)
		end)
	end
end

--------------------------------------------------------------------------------
-- Dano PvP (calculado no servidor)
--------------------------------------------------------------------------------

-- Dano do ataque PvP: atributo Dano do atacante + bônus da arma
-- equipada, menos metade da Defesa do alvo (mínimo 1 de dano).
-- Quando não dá para ler os dados do atacante, usa o dano base 10.
local function CalcularDanoPvP(atacante, alvo)
	local dadosAtacante = LerDados(atacante)
	local dano = DANO_BASE_SEM_DADOS
	if dadosAtacante and dadosAtacante.Atributos then
		dano = dadosAtacante.Atributos.Dano or DANO_BASE_SEM_DADOS
		-- Bônus da arma equipada, igual ao cálculo do CombatService.
		local armaId = dadosAtacante.Equipado and dadosAtacante.Equipado.Arma
		if armaId then
			local itensOk, Itens = pcall(function()
				return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
			end)
			if itensOk and Itens and Itens.BuscarPorId then
				local arma = Itens.BuscarPorId(armaId)
				if arma then
					dano = dano + (arma.Dano or 0)
				end
			end
		end
	else
		warn("[PvPService] Não foi possível ler os dados de " .. atacante.Name .. "; usando dano base " .. DANO_BASE_SEM_DADOS .. ".")
	end

	local dadosAlvo = LerDados(alvo)
	if dadosAlvo and dadosAlvo.Atributos then
		dano = dano - math.floor((dadosAlvo.Atributos.Defesa or 0) * 0.5)
	end
	return math.max(1, dano)
end

--------------------------------------------------------------------------------
-- Validação do ataque (servidor)
--------------------------------------------------------------------------------

-- Cooldown de ataque PvP por UserId (os.clock do último ataque aceito).
local ultimoAtaquePvP = {}

-- Devolve a posição do HumanoidRootPart do jogador, ou nil.
-- (A variável foi declarada antes da seção da Zona Hardcore.)
function PosicaoDoJogador(player)
	local character = player and player.Character
	if not character then
		return nil
	end
	local raiz = character:FindFirstChild("HumanoidRootPart")
	if raiz then
		return raiz.Position
	end
	return nil
end

-- Devolve true quando o jogador está vivo (Humanoid com vida acima de 0).
local function EstaVivo(player)
	local character = player and player.Character
	if not character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Valida se o atacante pode atacar o alvo agora. Devolve
-- (permitido, motivo): motivo é um texto em pt-BR explicando o bloqueio.
-- Regras: atacante e alvo existem e são jogadores diferentes, ambos
-- vivos, ambos fora de zonas seguras, a no máximo 12 studs de
-- distância, e o cooldown de 1 segundo do atacante foi respeitado.
-- Esta função só CHECA o cooldown; quem marca o cooldown é o ataque
-- aceito (em AtacarJogador), para o RF_PodeAtacar não gastar o ataque.
function PvPService.PodeAtacar(atacante, alvo)
	if not atacante or not alvo then
		return false, "Jogador inválido."
	end
	if atacante == alvo then
		return false, "Você não pode atacar a si mesmo."
	end
	if not EstaVivo(atacante) then
		return false, "Você está morto."
	end
	if not EstaVivo(alvo) then
		return false, "O alvo já está morto."
	end

	local posicaoAtacante = PosicaoDoJogador(atacante)
	local posicaoAlvo = PosicaoDoJogador(alvo)
	if not posicaoAtacante or not posicaoAlvo then
		return false, "Não foi possível encontrar os jogadores."
	end
	if PvPService.EstaEmZonaSegura(posicaoAtacante) then
		return false, "Você está em uma zona segura."
	end
	if PvPService.EstaEmZonaSegura(posicaoAlvo) then
		return false, "O alvo está em uma zona segura."
	end

	local distancia = (posicaoAtacante - posicaoAlvo).Magnitude
	if distancia > ALCANCE_ATAQUE_PVP then
		return false, "O alvo está longe demais."
	end

	local ultimo = ultimoAtaquePvP[atacante.UserId]
	if ultimo and os.clock() - ultimo < COOLDOWN_ATAQUE_PVP then
		return false, "Aguarde antes de atacar de novo."
	end

	return true, ""
end

-- Executa o ataque PvP depois de validar. Marca o cooldown, calcula o
-- dano no servidor, aplica o dano ao Humanoid do alvo e registra o
-- atacante como último atacante do alvo (atributos "UltimoAtacante" e
-- "UltimoAtacanteEm" no jogador alvo). Devolve true quando o dano foi
-- aplicado.
function PvPService.AtacarJogador(atacante, alvo)
	local permitido, motivo = PvPService.PodeAtacar(atacante, alvo)
	if not permitido then
		Notificar(atacante, motivo)
		return false
	end

	ultimoAtaquePvP[atacante.UserId] = os.clock()

	local personagemAlvo = alvo.Character
	local humanoidAlvo = personagemAlvo and personagemAlvo:FindFirstChildOfClass("Humanoid")
	if not humanoidAlvo or humanoidAlvo.Health <= 0 then
		return false
	end

	local dano = CalcularDanoPvP(atacante, alvo)
	humanoidAlvo:TakeDamage(dano)

	-- Marca quem atacou por último, com o momento do ataque: é isso que
	-- a morte em PvP usa para saber quem foi o assassino.
	alvo:SetAttribute("UltimoAtacante", atacante.UserId)
	alvo:SetAttribute("UltimoAtacanteEm", os.time())

	return true
end

--------------------------------------------------------------------------------
-- Penalidade de morte (MÓDULO CONFIGURÁVEL — ver o aviso no topo)
--------------------------------------------------------------------------------

-- Opção (a): perder tudo. Apaga os dados do jogador e devolve os dados
-- padrão (JaRolou = false): na próxima entrada ele cria um personagem
-- novo e precisa roletar de novo. Zera inventário e ouro, reseta
-- nível, XP, atributos, classe e raridade, e marca JaRolou=false.
-- O save usa o DataService com pcall (SalvarEEnviar). Esta função
-- RODA DE VERDADE quando a morte acontece dentro da zona hardcore
-- (ver AplicarPenalidadeMorte): fora dela, só roda se MODO_PENALIDADE
-- for "perder_tudo". Também tira o jogador da tabela da zona hardcore
-- e marca para ele renascer na praça da vila, não na arena.
function PvPService.PerderTudo(vitima)
	local dadosNovos = DataService.DadosPadrao()
	SalvarEEnviar(vitima, dadosNovos)
	jogadoresNaZona[vitima.UserId] = nil
	renascerNaVila[vitima.UserId] = true
	Notificar(vitima, "Você morreu e perdeu tudo! Crie um novo personagem e role a Roleta do Destino novamente.")
	warn("[PvPService] PERDEU TUDO: " .. vitima.Name .. " teve os dados resetados (morte com perda total).")
	return dadosNovos
end

-- Opção (b): perder itens e ouro. Zera o inventário e o ouro, tira os
-- itens equipados (para não ficar equipado algo que não existe mais) e
-- recalcula os atributos. O personagem, a classe, o nível, o XP e o
-- sorteio da roleta são mantidos.
function PvPService.PerderItensOuro(vitima)
	local dados = LerDados(vitima)
	if not dados then
		warn("[PvPService] PerderItensOuro: não foi possível ler os dados de " .. vitima.Name .. ".")
		return nil
	end
	dados.Inventario = {}
	dados.Ouro = 0
	dados.Equipado = { Arma = nil, Armadura = nil, Acessorio = nil }
	if DataService.RecalcularAtributos then
		pcall(DataService.RecalcularAtributos, dados, vitima.UserId)
	end
	SalvarEEnviar(vitima, dados)
	Notificar(vitima, "Você morreu em PvP e perdeu seus itens e seu ouro!")
	return dados
end

-- Opção (c): perder só uma parte dos itens. Remove 30% da quantidade
-- total de itens do inventário, escolhendo as pilhas aleatoriamente.
-- O ouro, o nível, a classe e o sorteio são mantidos. Itens equipados
-- que zerarem no inventário são desequipados.
function PvPService.PerderParteItens(vitima)
	local dados = LerDados(vitima)
	if not dados then
		warn("[PvPService] PerderParteItens: não foi possível ler os dados de " .. vitima.Name .. ".")
		return nil
	end
	local inventario = dados.Inventario or {}
	local totalItens = 0
	for _, entrada in ipairs(inventario) do
		totalItens = totalItens + (entrada.Qtd or 0)
	end
	local aRemover = math.floor(totalItens * FRACAO_ITENS_PERDIDOS)
	while aRemover > 0 and #inventario > 0 do
		local indice = math.random(1, #inventario)
		local entrada = inventario[indice]
		local quantidade = math.min(entrada.Qtd or 0, aRemover)
		entrada.Qtd = (entrada.Qtd or 0) - quantidade
		aRemover = aRemover - quantidade
		if entrada.Qtd <= 0 then
			table.remove(inventario, indice)
		end
	end
	dados.Inventario = inventario
	-- Desequipa o que não existe mais no inventário.
	if dados.Equipado then
		for slot, itemId in pairs(dados.Equipado) do
			if itemId then
				local aindaTem = false
				for _, entrada in ipairs(inventario) do
					if entrada.Id == itemId then
						aindaTem = true
						break
					end
				end
				if not aindaTem then
					dados.Equipado[slot] = nil
				end
			end
		end
	end
	if DataService.RecalcularAtributos then
		pcall(DataService.RecalcularAtributos, dados, vitima.UserId)
	end
	SalvarEEnviar(vitima, dados)
	Notificar(vitima, "Você morreu em PvP e perdeu parte dos seus itens!")
	return dados
end

-- Aplica a penalidade de morte à vítima.
-- "naZonaHardcore" é true quando a morte aconteceu dentro do Abismo
-- de Malachar (posição ou tabela de quem está na zona): nesse caso a
-- penalidade é SEMPRE PerderTudo, independente de MODO_PENALIDADE —
-- essa é a regra da zona hardcore, já decidida pelo usuário.
-- Fora da zona hardcore, vale a penalidade configurada:
-- >>> TRAVA DE SEGURANÇA: só executa uma penalidade quando
-- >>> MODO_PENALIDADE for diferente de "nenhuma" E diferente de
-- >>> "pendente". Como o modo padrão é "nenhuma" (a escolha do usuário
-- >>> para a penalidade normal ainda não chegou), fora da zona
-- >>> hardcore esta função hoje NÃO apaga dados, NÃO reseta sorteio e
-- >>> NÃO remove itens de ninguém: só avisa que não houve penalidade.
-- >>> Para ativar, basta trocar MODO_PENALIDADE no topo deste arquivo
-- >>> para "perder_tudo", "perder_itens_ouro" ou "perder_parte_itens".
function PvPService.AplicarPenalidadeMorte(vitima, assassino, naZonaHardcore)
	if naZonaHardcore then
		return PvPService.PerderTudo(vitima)
	end
	if MODO_PENALIDADE == "nenhuma" or MODO_PENALIDADE == "pendente" then
		Notificar(vitima, "Você morreu em PvP, mas nenhuma penalidade está ativa no momento.")
		return nil
	end
	if MODO_PENALIDADE == "perder_tudo" then
		return PvPService.PerderTudo(vitima)
	elseif MODO_PENALIDADE == "perder_itens_ouro" then
		return PvPService.PerderItensOuro(vitima)
	elseif MODO_PENALIDADE == "perder_parte_itens" then
		return PvPService.PerderParteItens(vitima)
	else
		warn("[PvPService] MODO_PENALIDADE desconhecido: " .. tostring(MODO_PENALIDADE) .. ". Nenhuma penalidade aplicada.")
		return nil
	end
end

-- Devolve o modo de penalidade atual ("nenhuma", "perder_tudo",
-- "perder_itens_ouro", "perder_parte_itens" ou "pendente").
function PvPService.ObterModoPenalidade()
	return MODO_PENALIDADE
end

--------------------------------------------------------------------------------
-- Recompensa do vencedor
--------------------------------------------------------------------------------

-- O assassino ganha 50 de ouro + 20 XP por abate PvP. O XP usa o
-- GanharXP do CombatService quando ele existir (para subir de nível
-- corretamente); se não existir, soma o XP direto nos dados.
-- Se nem os dados puderem ser lidos, só notifica o assassino.
function PvPService.RecompensarAssassino(assassino, vitima)
	local dados = LerDados(assassino)
	if dados then
		dados.Ouro = (dados.Ouro or 0) + OURO_POR_ABATE
		SalvarEEnviar(assassino, dados)
	else
		warn("[PvPService] Não foi possível ler os dados de " .. assassino.Name .. " para dar a recompensa de ouro.")
	end

	local combatOk, CombatService = pcall(function()
		return require(script.Parent:WaitForChild("CombatService"))
	end)
	if combatOk and CombatService and CombatService.GanharXP then
		pcall(CombatService.GanharXP, assassino, XP_POR_ABATE)
	elseif dados then
		dados.XP = (dados.XP or 0) + XP_POR_ABATE
		SalvarEEnviar(assassino, dados)
	end

	Notificar(assassino, "Você derrotou " .. vitima.Name .. " em PvP! +" .. OURO_POR_ABATE .. " de ouro e +" .. XP_POR_ABATE .. " de XP.")
end

--------------------------------------------------------------------------------
-- Morte em PvP
--------------------------------------------------------------------------------

-- Quando um jogador morre, decide o que acontece:
-- 1) MORTE NA ZONA HARDCORE: se o jogador morreu dentro do Abismo de
--    Malachar (pela posição ou pela tabela de quem está na zona), ele
--    PERDE TUDO de verdade (PerderTudo), não importa a causa da morte
--    (monstro, outro jogador ou queda) e não importa MODO_PENALIDADE.
--    O assassino, quando houver, ainda ganha a recompensa de abate PvP.
-- 2) MORTE FORA DA ZONA: verifica se foi um abate PvP (o último
--    atacante registrado tem que ser outro jogador, o ataque tem que
--    ser recente — até 15 segundos — e a morte tem que ter acontecido
--    fora de uma zona segura). Se for PvP, recompensa o assassino e
--    aplica a penalidade configurada (hoje: nenhuma, ver o aviso no topo).
local function AoMorrer(vitima, humanoid)
	-- Caminho 1: morte na zona hardcore (qualquer causa = perde tudo).
	if PvPService.EstaNaZonaHardcore(vitima) then
		local idAtacante = vitima:GetAttribute("UltimoAtacante")
		local momentoAtaque = vitima:GetAttribute("UltimoAtacanteEm")
		if idAtacante and idAtacante ~= 0 and idAtacante ~= vitima.UserId
			and momentoAtaque and os.time() - momentoAtaque <= TEMPO_VALIDADE_ATAQUE then
			local assassino = Players:GetPlayerByUserId(idAtacante)
			if assassino then
				PvPService.RecompensarAssassino(assassino, vitima)
			end
		end
		vitima:SetAttribute("UltimoAtacante", 0)
		vitima:SetAttribute("UltimoAtacanteEm", 0)
		PvPService.AplicarPenalidadeMorte(vitima, nil, true)
		return
	end

	-- Caminho 2: morte fora da zona hardcore — só vale se foi abate PvP.
	local idAtacante = vitima:GetAttribute("UltimoAtacante")
	local momentoAtaque = vitima:GetAttribute("UltimoAtacanteEm")
	if not idAtacante or idAtacante == 0 then
		return
	end
	if not momentoAtaque or os.time() - momentoAtaque > TEMPO_VALIDADE_ATAQUE then
		return
	end
	if idAtacante == vitima.UserId then
		return
	end
	local assassino = Players:GetPlayerByUserId(idAtacante)
	if not assassino then
		return
	end

	-- A morte só conta como PvP quando acontece fora de zona segura.
	local posicaoMorte = PosicaoDoJogador(vitima)
	if posicaoMorte and PvPService.EstaEmZonaSegura(posicaoMorte) then
		return
	end

	-- Limpa o registro para o mesmo ataque não contar duas vezes.
	vitima:SetAttribute("UltimoAtacante", 0)
	vitima:SetAttribute("UltimoAtacanteEm", 0)

	PvPService.RecompensarAssassino(assassino, vitima)
	PvPService.AplicarPenalidadeMorte(vitima, assassino, false)
end

-- Conecta o Humanoid.Died do personagem de um jogador.
local function ConectarPersonagem(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		AoMorrer(player, humanoid)
	end)
end

--------------------------------------------------------------------------------
-- Inicialização
--------------------------------------------------------------------------------

-- Cria um remote na pasta de remotes quando ele ainda não existe.
local function GarantirRemote(pasta, nome, tipo)
	local existente = pasta:FindFirstChild(nome)
	if existente then
		return existente
	end
	local novo = Instance.new(tipo)
	novo.Name = nome
	novo.Parent = pasta
	return novo
end

-- Inicializa o serviço. "pastaRemotes" é opcional: quando não passada,
-- espera a pasta ReplicatedStorage/Remotes que o Main cria.
-- Conecta o RE_AtacarJogador e o RF_PodeAtacar, liga o Humanoid.Died
-- de todos os jogadores (atuais e futuros) e limpa os cooldowns de
-- quem sai do jogo. Também constrói a Zona Hardcore (Abismo de
-- Malachar), cria o portal de entrada na vila, gera os chefes da zona
-- e liga o rastreamento de tempo ativo.
function PvPService.Init(pastaRemotes)
	if pastaRemotes then
		remotes = pastaRemotes
	else
		remotes = ReplicatedStorage:WaitForChild("Remotes")
	end

	GarantirRemote(remotes, "RE_AtacarJogador", "RemoteEvent")
	GarantirRemote(remotes, "RF_PodeAtacar", "RemoteFunction")
	GarantirRemote(remotes, "RF_PodeEntrarHardcore", "RemoteFunction")
	GarantirRemote(remotes, "RF_EntrarZonaHardcore", "RemoteFunction")
	GarantirRemote(remotes, "RE_Notificar", "RemoteEvent")

	remotes.RE_AtacarJogador.OnServerEvent:Connect(function(atacante, jogadorAlvo)
		if typeof(jogadorAlvo) ~= "Instance" or not jogadorAlvo:IsA("Player") then
			return
		end
		PvPService.AtacarJogador(atacante, jogadorAlvo)
	end)

	remotes.RF_PodeAtacar.OnServerInvoke = function(atacante, jogadorAlvo)
		if typeof(jogadorAlvo) ~= "Instance" or not jogadorAlvo:IsA("Player") then
			return false, "Jogador inválido."
		end
		return PvPService.PodeAtacar(atacante, jogadorAlvo)
	end

	-- RF_PodeEntrarHardcore: devolve o progresso do jogador para a
	-- zona hardcore (horas ativas, se pode entrar, o que falta).
	remotes.RF_PodeEntrarHardcore.OnServerInvoke = function(player)
		return PvPService.ProgressoHardcore(player)
	end

	-- RF_EntrarZonaHardcore: valida horas e nível e teleporta o
	-- jogador para a zona; se não cumprir, recusa com a mensagem do
	-- que falta.
	remotes.RF_EntrarZonaHardcore.OnServerInvoke = function(player)
		return PvPService.EntrarZonaHardcore(player)
	end

	local function AoEntrar(player)
		-- Carrega o tempo ativo acumulado do jogador.
		CarregarTempoJogo(player)
		player.CharacterAdded:Connect(function(character)
			ConectarPersonagem(player, character)
			-- Quem perdeu tudo na zona hardcore renasce na praça da
			-- vila, não na arena.
			if renascerNaVila[player.UserId] then
				renascerNaVila[player.UserId] = nil
				local raiz = character:WaitForChild("HumanoidRootPart", 10)
				if raiz then
					raiz.CFrame = CFrame.new(POSICAO_SAIDA_VILA)
				end
			end
		end)
		-- Jogador que já tem personagem (ex.: teste solo no Studio).
		if player.Character then
			ConectarPersonagem(player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(AoEntrar)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(AoEntrar, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		ultimoAtaquePvP[player.UserId] = nil
		jogadoresNaZona[player.UserId] = nil
		-- Salva o tempo ativo acumulado ao sair do jogo.
		SalvarTempoJogo(player)
		tempoJogo[player.UserId] = nil
		ultimaAtividade[player.UserId] = nil
		ultimaPosicao[player.UserId] = nil
		estaAFK[player.UserId] = nil
	end)

	-- Zona Hardcore: constrói a arena, cria o portal de entrada na
	-- vila, gera os chefes e liga o rastreamento de tempo ativo.
	ConstruirZonaHardcore()
	CriarPortalEntrada()
	SpawnChefesHardcore()
	IniciarRastreamentoTempo()

	print("[PvPService] PvP em mundo aberto ativo. Modo de penalidade de morte: " .. MODO_PENALIDADE .. ". Zona Hardcore: Abismo de Malachar (" .. HORAS_PARA_HARDCORE .. "h + nível " .. NIVEL_MINIMO_HARDCORE .. ").")
end

return PvPService
