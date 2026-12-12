-- Local no Studio: ServerScriptService/Services/FrutaService.lua
-- O que faz: gerencia as Frutas do Poder — guarda quais frutas cada
-- jogador possui e qual poder está ativo (só 1 por vez), dispara a
-- habilidade ativa do poder, dá frutas como drop de monstros do mar
-- (2% de chance) e vende frutas no Mercador de Frutas.
--
-- Persistência PRÓPRIA: DataStore "Frutas_v1", chave
-- "jogador_<UserId>" -> {FrutasPossuidas = {ids}, PoderAtual = id ou nil}.
-- Se o DataStore falhar, usa uma tabela em memória (o jogo continua).
--
-- Remotes (criados no Init se não existirem em ReplicatedStorage/Remotes):
-- RF_ObterFrutas (frutas possuídas + poder atual), RF_UsarFruta (usa uma
-- fruta possuída e define o poder atual; usar outra substitui o poder),
-- RF_ObterPoderFruta (o poder atual), RF_ComprarFruta (compra uma fruta
-- do estoque do Mercador por ouro), RF_ObterMercador (o estoque do
-- Mercador, com preços) e RE_UsarPoderFruta (dispara a habilidade ativa
-- do poder atual, com cooldown em memória).
--
-- DESVIOS DOCUMENTADOS (ver hidden_files/notas-frutas.md):
-- - Não existe zona "Mar" nem monstros marinhos em Inimigos.lua, e não
--   existe cidade "pirata" em Cidades.lua. O drop usa a lista padrão de
--   monstros do mar e o mercador usa a posição de reserva (-380, 0, 280).
-- - O dano da habilidade usa TratarMorteInimigo do CombatService (com
--   pcall) para a morte dar XP, ouro, drop e respawn como no combate
--   normal; sem o CombatService, o dano é só TakeDamage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Frutas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Frutas"))

local FrutaService = {}

-- Nome do DataStore das frutas (separado do DataStore principal).
local NOME_DATASTORE = "Frutas_v1"

-- Chance de um monstro do mar dropar uma fruta ao ser abatido: 2%.
local CHANCE_DROP_MAR = 0.02

-- Quantas frutas o Mercador vende por vez e de quanto em quanto tempo
-- o estoque dele muda (em segundos).
local TAMANHO_ESTOQUE_MERCADOR = 3
local TEMPO_TROCA_ESTOQUE = 300

-- Posição de reserva do Mercador de Frutas, usada quando não há cidade
-- pirata em Cidades.lua (hoje não há: ver notas-frutas.md).
local POSICAO_MERCADOR_RESERVA = Vector3.new(-380, 0, 280)

-- Monstros do mar que podem dropar frutas. Inimigos.lua não tem zona
-- "Mar" nem esses monstros ainda: é a lista padrão, documentada em
-- notas-frutas.md. Quando os monstros existirem de verdade, o drop
-- passa a valer para eles sem mudar nada aqui.
local MONSTROS_DO_MAR = {
	tubarao_dentado = true,
	serpente_marinha = true,
	caranguejo_gigante = true,
	pirata_fantasma = true,
}

-- Tenta abrir o DataStore. Se falhar, datastore fica nil e usamos a memória.
local datastore = nil
local datastoreOk, datastoreErro = pcall(function()
	datastore = DataStoreService:GetDataStore(NOME_DATASTORE)
end)
if not datastoreOk then
	warn("[FrutaService] Não foi possível abrir o DataStore, usando memória: " .. tostring(datastoreErro))
end

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
local Memoria = {}

-- Cache dos dados de frutas já carregados, por UserId.
local Cache = {}

-- Cooldown da habilidade da fruta, por UserId (só em memória).
local cooldownPoder = {}

-- Estoque atual do Mercador: array de {Id, Nome, Raridade, Preco}.
local estoqueMercador = {}

-- Remotes e DataService guardados no Init.
local remotes = nil
local DataService = nil
local combatServiceCache = nil

-- ============================================================================
-- Dados do jogador (frutas possuídas + poder atual)
-- ============================================================================

-- Devolve os dados de frutas padrão de um jogador novo.
local function DadosPadrao()
	return {
		FrutasPossuidas = {},
		PoderAtual = nil,
	}
end

-- Carrega os dados de frutas de um jogador: cache, DataStore ou memória.
-- Jogador novo (ou save inválido) recebe os dados padrão. Sempre devolve
-- uma tabela válida, com os dois campos garantidos.
function FrutaService.CarregarDados(player)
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
			warn("[FrutaService] Falha ao carregar frutas de " .. player.Name .. ": " .. tostring(resultado))
		end
	else
		dados = Memoria[userId]
	end

	if type(dados) ~= "table" then
		dados = DadosPadrao()
	end
	if type(dados.FrutasPossuidas) ~= "table" then
		dados.FrutasPossuidas = {}
	end
	if dados.PoderAtual ~= nil and type(dados.PoderAtual) ~= "string" then
		dados.PoderAtual = nil
	end

	Cache[userId] = dados
	return dados
end

-- Salva os dados de frutas de um jogador no DataStore (ou na memória).
function FrutaService.SalvarDados(player, dados)
	local userId = player.UserId
	dados = dados or Cache[userId]
	if not dados then
		return false
	end

	Cache[userId] = dados
	Memoria[userId] = {
		FrutasPossuidas = dados.FrutasPossuidas,
		PoderAtual = dados.PoderAtual,
	}

	if datastore then
		local ok, erro = pcall(function()
			datastore:SetAsync("jogador_" .. userId, dados)
		end)
		if not ok then
			warn("[FrutaService] Falha ao salvar frutas de " .. player.Name .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Devolve os dados de frutas em cache do jogador (carrega se preciso).
function FrutaService.ObterDados(player)
	if Cache[player.UserId] then
		return Cache[player.UserId]
	end
	return FrutaService.CarregarDados(player)
end

-- Conta quantas cópias de uma fruta o jogador possui.
local function ContarFruta(dados, frutaId)
	local total = 0
	for _, id in ipairs(dados.FrutasPossuidas) do
		if id == frutaId then
			total = total + 1
		end
	end
	return total
end

-- Tira 1 cópia de uma fruta das possuídas. Devolve false se não tiver.
local function RemoverFruta(dados, frutaId)
	for indice, id in ipairs(dados.FrutasPossuidas) do
		if id == frutaId then
			table.remove(dados.FrutasPossuidas, indice)
			return true
		end
	end
	return false
end

-- ============================================================================
-- Utilidades (notificação, dados principais, combate)
-- ============================================================================

local function Notificar(player, texto)
	if remotes then
		local evento = remotes:FindFirstChild("RE_Notificar")
		if evento then
			evento:FireClient(player, texto)
		end
	end
end

-- Devolve o DataService, se ele existir (para o ouro do jogador).
local function ObterDataService()
	if DataService then
		return DataService
	end
	local modulo = script.Parent:FindFirstChild("DataService")
	if modulo then
		local ok, servico = pcall(require, modulo)
		if ok then
			DataService = servico
			return DataService
		end
	end
	return nil
end

-- Devolve o CombatService, se ele existir (para a morte do inimigo dar
-- XP, ouro, drop e respawn como no combate normal).
local function ObterCombatService()
	if combatServiceCache then
		return combatServiceCache
	end
	local modulo = script.Parent:FindFirstChild("CombatService")
	if modulo then
		local ok, servico = pcall(require, modulo)
		if ok then
			combatServiceCache = servico
			return servico
		end
	end
	return nil
end

-- Efeito visual simples: uma esfera colorida que cresce e some.
local function CriarEfeito(posicao, cor, tamanho)
	local parte = Instance.new("Part")
	parte.Name = "EfeitoFruta"
	parte.Shape = Enum.PartType.Ball
	parte.Size = Vector3.new(tamanho, tamanho, tamanho)
	parte.Color = cor
	parte.Material = Enum.Material.Neon
	parte.Anchored = true
	parte.CanCollide = false
	parte.CFrame = CFrame.new(posicao)
	parte.Parent = workspace
	local tween = TweenService:Create(parte, TweenInfo.new(0.5), { Transparency = 1, Size = Vector3.new(tamanho * 2, tamanho * 2, tamanho * 2) })
	tween:Play()
	Debris:AddItem(parte, 0.6)
end

-- Procura inimigos (modelos com o atributo InimigoId e Humanoid vivo)
-- perto de uma posição. Devolve um array de {Modelo, Humanoid, Raiz}.
local function InimigosPerto(posicao, raio)
	local lista = {}
	for _, objeto in ipairs(workspace:GetDescendants()) do
		if objeto:IsA("Model") and objeto:GetAttribute("InimigoId") then
			local humanoid = objeto:FindFirstChildOfClass("Humanoid")
			local raiz = objeto.PrimaryPart
			if humanoid and humanoid.Health > 0 and raiz then
				local dx = raiz.Position.X - posicao.X
				local dy = raiz.Position.Y - posicao.Y
				local dz = raiz.Position.Z - posicao.Z
				local distancia = math.sqrt(dx * dx + dy * dy + dz * dz)
				if distancia <= raio then
					table.insert(lista, { Modelo = objeto, Humanoid = humanoid, Raiz = raiz, Distancia = distancia })
				end
			end
		end
	end
	return lista
end

-- Causa dano a um inimigo. Se a vida acabar e o CombatService existir,
-- chama TratarMorteInimigo para a morte dar XP, ouro, drop e respawn
-- como no combate normal. Sem o CombatService, o dano é só TakeDamage.
local function DanificarInimigo(entrada, dano, jogador)
	local humanoid = entrada.Humanoid
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid:TakeDamage(dano)
	if humanoid.Health <= 0 then
		local combat = ObterCombatService()
		if combat and combat.TratarMorteInimigo then
			pcall(combat.TratarMorteInimigo, entrada.Modelo, jogador)
		end
	end
end

-- Mostra o número de dano flutuante, se o RE_DanoFlutuante existir.
local function MostrarDanoFlutuante(jogador, posicao, valor)
	if not remotes then
		return
	end
	local evento = remotes:FindFirstChild("RE_DanoFlutuante")
	if evento then
		evento:FireAllClients(jogador, posicao, valor, false)
	end
end

-- ============================================================================
-- Operações de frutas (usadas pelos remotes)
-- ============================================================================

-- Devolve as frutas possuídas (com quantidade) e o poder atual.
function FrutaService.ObterFrutas(player)
	local dados = FrutaService.ObterDados(player)
	local possuidas = {}
	for _, frutaId in ipairs(dados.FrutasPossuidas) do
		local fruta = Frutas.Buscar(frutaId)
		if fruta then
			local achada = nil
			for _, entrada in ipairs(possuidas) do
				if entrada.Id == frutaId then
					achada = entrada
					break
				end
			end
			if achada then
				achada.Qtd = achada.Qtd + 1
			else
				table.insert(possuidas, {
					Id = fruta.Id,
					Nome = fruta.Nome,
					Conceito = fruta.Conceito,
					Descricao = fruta.Descricao,
					Raridade = fruta.Raridade,
					HabilidadeAtiva = fruta.HabilidadeAtiva,
					Passivo = fruta.Passivo,
					Qtd = 1,
				})
			end
		end
	end
	local poder = nil
	if dados.PoderAtual then
		local frutaPoder = Frutas.Buscar(dados.PoderAtual)
		if frutaPoder then
			poder = {
				Id = frutaPoder.Id,
				Nome = frutaPoder.Nome,
				Conceito = frutaPoder.Conceito,
				Descricao = frutaPoder.Descricao,
				Raridade = frutaPoder.Raridade,
				HabilidadeAtiva = frutaPoder.HabilidadeAtiva,
				Passivo = frutaPoder.Passivo,
			}
		end
	end
	return { FrutasPossuidas = possuidas, PoderAtual = poder }
end

-- Usa uma fruta possuída: consome 1 cópia e define o poder atual.
-- Só existe 1 poder por vez: usar outra fruta substitui o poder antigo.
-- Devolve {Sucesso, Mensagem}.
function FrutaService.UsarFruta(player, frutaId)
	if type(frutaId) ~= "string" then
		return { Sucesso = false, Mensagem = "Fruta inválida." }
	end
	local fruta = Frutas.Buscar(frutaId)
	if not fruta then
		return { Sucesso = false, Mensagem = "Essa fruta não existe." }
	end
	local dados = FrutaService.ObterDados(player)
	if ContarFruta(dados, frutaId) <= 0 then
		return { Sucesso = false, Mensagem = "Você não tem a " .. fruta.Nome .. "." }
	end
	if dados.PoderAtual == frutaId then
		return { Sucesso = false, Mensagem = "A " .. fruta.Nome .. " já é o seu poder atual." }
	end
	RemoverFruta(dados, frutaId)
	local poderAntigo = nil
	if dados.PoderAtual then
		local frutaAntiga = Frutas.Buscar(dados.PoderAtual)
		if frutaAntiga then
			poderAntigo = frutaAntiga.Nome
		end
	end
	dados.PoderAtual = frutaId
	FrutaService.SalvarDados(player, dados)
	if poderAntigo then
		Notificar(player, "Você comeu a " .. fruta.Nome .. "! Seu poder agora é o poder de " .. fruta.Conceito .. " (antes: " .. poderAntigo .. ").")
	else
		Notificar(player, "Você comeu a " .. fruta.Nome .. "! Seu poder agora é o poder de " .. fruta.Conceito .. ".")
	end
	return { Sucesso = true, Mensagem = "Você comeu a " .. fruta.Nome .. "!" }
end

-- Devolve o poder atual do jogador (a tabela da fruta, ou nil).
function FrutaService.ObterPoderFruta(player)
	local dados = FrutaService.ObterDados(player)
	if not dados.PoderAtual then
		return nil
	end
	return Frutas.Buscar(dados.PoderAtual)
end

-- Dá uma fruta ao jogador (drop do mar ou recompensa): adiciona às
-- possuídas, salva e avisa. Devolve a tabela da fruta dada.
function FrutaService.DarFruta(player, frutaId)
	local fruta = Frutas.Buscar(frutaId)
	if not fruta then
		return nil
	end
	local dados = FrutaService.ObterDados(player)
	table.insert(dados.FrutasPossuidas, frutaId)
	FrutaService.SalvarDados(player, dados)
	return fruta
end

-- Dispara a habilidade ativa do poder atual do jogador.
-- Checa o cooldown em memória e aplica o efeito pelo Tipo da habilidade.
-- Devolve {Sucesso, Mensagem}.
function FrutaService.UsarPoderFruta(player)
	local dados = FrutaService.ObterDados(player)
	if not dados.PoderAtual then
		return { Sucesso = false, Mensagem = "Você não tem nenhum poder de fruta. Coma uma fruta primeiro!" }
	end
	local fruta = Frutas.Buscar(dados.PoderAtual)
	if not fruta then
		return { Sucesso = false, Mensagem = "Seu poder de fruta não foi encontrado." }
	end
	local habilidade = fruta.HabilidadeAtiva

	local agora = os.clock()
	local ultimoUso = cooldownPoder[player.UserId] or 0
	if agora - ultimoUso < habilidade.Cooldown then
		local falta = math.ceil(habilidade.Cooldown - (agora - ultimoUso))
		return { Sucesso = false, Mensagem = habilidade.Nome .. " ainda está recarregando (" .. tostring(falta) .. "s)." }
	end
	cooldownPoder[player.UserId] = agora

	local character = player.Character
	if not character then
		return { Sucesso = false, Mensagem = "Seu personagem não foi encontrado." }
	end
	local raiz = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not raiz or not humanoid or humanoid.Health <= 0 then
		return { Sucesso = false, Mensagem = "Você precisa estar vivo para usar o poder." }
	end

	if habilidade.Tipo == "Dano" then
		-- Atinge o inimigo mais próximo dentro do alcance.
		local alvos = InimigosPerto(raiz.Position, habilidade.Alcance)
		if #alvos == 0 then
			CriarEfeito(raiz.Position + raiz.CFrame.LookVector * 3, fruta.Cor, 2)
			return { Sucesso = true, Mensagem = habilidade.Nome .. "! Nenhum inimigo ao alcance." }
		end
		local maisProximo = alvos[1]
		for _, entrada in ipairs(alvos) do
			if entrada.Distancia < maisProximo.Distancia then
				maisProximo = entrada
			end
		end
		CriarEfeito(maisProximo.Raiz.Position, fruta.Cor, 3)
		MostrarDanoFlutuante(player, maisProximo.Raiz.Position, habilidade.Dano)
		DanificarInimigo(maisProximo, habilidade.Dano, player)
		-- Maré Vermelha rouba vida: recupera 30% do dano causado.
		if fruta.Id == "mare_vermelha" then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + math.floor(habilidade.Dano * 0.3 + 0.5))
		end
	elseif habilidade.Tipo == "Area" then
		CriarEfeito(raiz.Position, fruta.Cor, 3)
		local alvos = InimigosPerto(raiz.Position, habilidade.Alcance)
		for _, entrada in ipairs(alvos) do
			MostrarDanoFlutuante(player, entrada.Raiz.Position, habilidade.Dano)
			DanificarInimigo(entrada, habilidade.Dano, player)
		end
	elseif habilidade.Tipo == "Cura" then
		-- O campo Dano guarda a quantidade curada.
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + habilidade.Dano)
		CriarEfeito(raiz.Position + Vector3.new(0, 2, 0), Color3.fromRGB(80, 220, 100), 2)
	elseif habilidade.Tipo == "Escudo" then
		local campo = Instance.new("ForceField")
		campo.Parent = character
		Debris:AddItem(campo, 6)
		CriarEfeito(raiz.Position, fruta.Cor, 2)
	elseif habilidade.Tipo == "Movimento" then
		-- Desloca o jogador para frente, até o alcance da habilidade.
		character:SetPrimaryPartCFrame(raiz.CFrame + raiz.CFrame.LookVector * habilidade.Alcance)
		CriarEfeito(raiz.Position, fruta.Cor, 2)
	end

	return { Sucesso = true, Mensagem = habilidade.Nome .. "!" }
end

-- ============================================================================
-- Mercador de Frutas
-- ============================================================================

-- Sorteia um novo estoque para o Mercador: 3 frutas diferentes.
local function SortearEstoque()
	local sorteadas = Frutas.SortearFrutasDiferentes(TAMANHO_ESTOQUE_MERCADOR)
	estoqueMercador = {}
	for _, fruta in ipairs(sorteadas) do
		table.insert(estoqueMercador, {
			Id = fruta.Id,
			Nome = fruta.Nome,
			Conceito = fruta.Conceito,
			Descricao = fruta.Descricao,
			Raridade = fruta.Raridade,
			Preco = Frutas.Preco(fruta.Id),
		})
	end
end

-- Devolve o estoque atual do Mercador (uma cópia, para o cliente).
function FrutaService.ObterMercador()
	local copia = {}
	for _, entrada in ipairs(estoqueMercador) do
		table.insert(copia, {
			Id = entrada.Id,
			Nome = entrada.Nome,
			Conceito = entrada.Conceito,
			Descricao = entrada.Descricao,
			Raridade = entrada.Raridade,
			Preco = entrada.Preco,
		})
	end
	return copia
end

-- Compra uma fruta do estoque do Mercador por ouro.
-- Devolve {Sucesso, Mensagem}.
function FrutaService.ComprarFruta(player, frutaId)
	if type(frutaId) ~= "string" then
		return { Sucesso = false, Mensagem = "Fruta inválida." }
	end
	local fruta = Frutas.Buscar(frutaId)
	if not fruta then
		return { Sucesso = false, Mensagem = "Essa fruta não existe." }
	end
	-- A fruta precisa estar no estoque atual do Mercador.
	local noEstoque = false
	for _, entrada in ipairs(estoqueMercador) do
		if entrada.Id == frutaId then
			noEstoque = true
			break
		end
	end
	if not noEstoque then
		return { Sucesso = false, Mensagem = "O Mercador não está vendendo a " .. fruta.Nome .. " agora." }
	end
	local preco = Frutas.Preco(frutaId)
	local servicoDados = ObterDataService()
	if not servicoDados then
		return { Sucesso = false, Mensagem = "A loja está indisponível no momento. Tente de novo mais tarde." }
	end
	local dados = servicoDados.ObterDados(player)
	if (dados.Ouro or 0) < preco then
		return { Sucesso = false, Mensagem = "Você não tem ouro suficiente. Faltam " .. tostring(preco - (dados.Ouro or 0)) .. " de ouro." }
	end
	dados.Ouro = dados.Ouro - preco
	servicoDados.SalvarDados(player, dados)
	if servicoDados.EnviarDados then
		servicoDados.EnviarDados(player)
	end
	FrutaService.DarFruta(player, frutaId)
	Notificar(player, "Você comprou a " .. fruta.Nome .. " por " .. tostring(preco) .. " de ouro!")
	return { Sucesso = true, Mensagem = "Você comprou a " .. fruta.Nome .. " por " .. tostring(preco) .. " de ouro!" }
end

-- Descobre onde fica a cidade pirata, para colocar o Mercador perto dela.
-- Cidades.lua hoje não tem cidade "pirata": usa a posição de reserva.
local function PosicaoMercador()
	local moduloCidades = ReplicatedStorage:FindFirstChild("Shared")
	if moduloCidades then
		local modulo = moduloCidades:FindFirstChild("Cidades")
		if modulo then
			local ok, Cidades = pcall(require, modulo)
			if ok and Cidades and Cidades.Buscar then
				local cidadeOk, cidade = pcall(Cidades.Buscar, "pirata")
				if cidadeOk and cidade and cidade.PosicaoSpawn then
					return Vector3.new(cidade.PosicaoSpawn.X + 10, 0, cidade.PosicaoSpawn.Z + 5)
				end
			end
		end
	end
	return POSICAO_MERCADOR_RESERVA
end

-- Cria uma parte simples do corpo do NPC (estilo R6, todo ancorado).
local function CriarParte(nome, tamanho, cor, cframeBase, deslocamento)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.Color = cor
	parte.Anchored = true
	parte.CanCollide = false
	parte.CFrame = cframeBase + deslocamento
	return parte
end

-- Cria o Mercador de Frutas com uma pequena banca, perto da cidade pirata
-- (ou na posição de reserva). O prompt tem Tipo="Frutas", que a FrutaUI
-- conecta para abrir a janela de frutas.
local function CriarMercador()
	local posicao = PosicaoMercador()
	local cframeBase = CFrame.new(posicao + Vector3.new(0, 3, 0))

	local modelo = Instance.new("Model")
	modelo.Name = "Mercador de Frutas"

	local raiz = CriarParte("HumanoidRootPart", Vector3.new(2, 2, 1), Color3.fromRGB(120, 60, 160), cframeBase, Vector3.new(0, 3, 0))
	raiz.Parent = modelo
	modelo.PrimaryPart = raiz

	local torso = CriarParte("Torso", Vector3.new(2, 2, 1), Color3.fromRGB(120, 60, 160), cframeBase, Vector3.new(0, 4, 0))
	torso.Parent = modelo
	local cabeca = CriarParte("Head", Vector3.new(1.4, 1.2, 1.2), Color3.fromRGB(220, 180, 140), cframeBase, Vector3.new(0, 5.6, 0))
	cabeca.Parent = modelo
	local bracoEsq = CriarParte("Left Arm", Vector3.new(1, 2, 1), Color3.fromRGB(120, 60, 160), cframeBase, Vector3.new(-1.5, 4, 0))
	bracoEsq.Parent = modelo
	local bracoDir = CriarParte("Right Arm", Vector3.new(1, 2, 1), Color3.fromRGB(120, 60, 160), cframeBase, Vector3.new(1.5, 4, 0))
	bracoDir.Parent = modelo
	local pernaEsq = CriarParte("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(60, 40, 80), cframeBase, Vector3.new(-0.5, 2, 0))
	pernaEsq.Parent = modelo
	local pernaDir = CriarParte("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(60, 40, 80), cframeBase, Vector3.new(0.5, 2, 0))
	pernaDir.Parent = modelo

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = "Mercador de Frutas"
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = modelo

	-- Placa com o nome do mercador.
	local placa = Instance.new("BillboardGui")
	placa.Size = UDim2.new(0, 180, 0, 40)
	placa.StudsOffset = Vector3.new(0, 3, 0)
	placa.AlwaysOnTop = true
	placa.Parent = cabeca
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundTransparency = 1
	texto.Text = "Mercador de Frutas"
	texto.TextColor3 = Color3.fromRGB(255, 220, 120)
	texto.TextStrokeTransparency = 0
	texto.TextScaled = true
	texto.Font = Enum.Font.SourceSansBold
	texto.Parent = placa

	-- A banca: um balcão de madeira com frutas coloridas em cima.
	local balcao = Instance.new("Part")
	balcao.Name = "Banca"
	balcao.Size = Vector3.new(4, 1, 2)
	balcao.Color = Color3.fromRGB(140, 95, 50)
	balcao.Material = Enum.Material.Wood
	balcao.Anchored = true
	balcao.CFrame = CFrame.new(posicao + Vector3.new(0, 1.5, 3))
	balcao.Parent = modelo
	for i = 1, 3 do
		local frutaMostra = Instance.new("Part")
		frutaMostra.Name = "FrutaMostra"
		frutaMostra.Shape = Enum.PartType.Ball
		frutaMostra.Size = Vector3.new(0.8, 0.8, 0.8)
		frutaMostra.Color = Color3.fromRGB(200, 60, 200)
		frutaMostra.Material = Enum.Material.Neon
		frutaMostra.Anchored = true
		frutaMostra.CFrame = CFrame.new(posicao + Vector3.new(-1.2 + (i - 1) * 1.2, 2.5, 3))
		frutaMostra.Parent = modelo
	end

	-- ProximityPrompt: o cliente lê o atributo Tipo para abrir a janela.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptFrutas"
	prompt.ActionText = "Ver frutas"
	prompt.ObjectText = "Mercador de Frutas"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Tipo", "Frutas")
	prompt:SetAttribute("NPCId", "mercador_frutas")
	prompt.Parent = raiz

	prompt.Triggered:Connect(function(player)
		Notificar(player, "Mercador de Frutas: frutas fresquinhas do mar! Olhe o meu estoque.")
	end)

	modelo.Parent = workspace
	return modelo
end

-- ============================================================================
-- Remotes
-- ============================================================================

-- Cria um remote na pasta, se ainda não existir. Devolve o remote.
local function GarantirRemote(nome, classe)
	local remote = remotes:FindFirstChild(nome)
	if not remote then
		remote = Instance.new(classe)
		remote.Name = nome
		remote.Parent = remotes
	end
	return remote
end

-- Trata o abate de um inimigo: se for um monstro do mar, 2% de chance
-- de dar uma fruta aleatória (por raridade) ao jogador que abateu.
local function AoAbater(player, inimigoId)
	if not player or not player.Parent then
		return
	end
	if not MONSTROS_DO_MAR[inimigoId] then
		return
	end
	if math.random() > CHANCE_DROP_MAR then
		return
	end
	local fruta = Frutas.SortearFruta()
	FrutaService.DarFruta(player, fruta.Id)
	Notificar(player, "Você encontrou uma " .. fruta.Nome .. " no mar! (" .. fruta.Raridade .. ")")
end

-- ============================================================================
-- Inicialização
-- ============================================================================

function FrutaService.Init(pastaRemotes)
	remotes = pastaRemotes
	if not remotes then
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
	end
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

	-- Remotes das frutas (cria os que ainda não existirem).
	local rfObterFrutas = GarantirRemote("RF_ObterFrutas", "RemoteFunction")
	rfObterFrutas.OnServerInvoke = function(player)
		return FrutaService.ObterFrutas(player)
	end

	local rfUsarFruta = GarantirRemote("RF_UsarFruta", "RemoteFunction")
	rfUsarFruta.OnServerInvoke = function(player, frutaId)
		return FrutaService.UsarFruta(player, frutaId)
	end

	local rfObterPoder = GarantirRemote("RF_ObterPoderFruta", "RemoteFunction")
	rfObterPoder.OnServerInvoke = function(player)
		return FrutaService.ObterPoderFruta(player)
	end

	local rfComprarFruta = GarantirRemote("RF_ComprarFruta", "RemoteFunction")
	rfComprarFruta.OnServerInvoke = function(player, frutaId)
		return FrutaService.ComprarFruta(player, frutaId)
	end

	local rfObterMercador = GarantirRemote("RF_ObterMercador", "RemoteFunction")
	rfObterMercador.OnServerInvoke = function(player)
		return FrutaService.ObterMercador()
	end

	local reUsarPoder = GarantirRemote("RE_UsarPoderFruta", "RemoteEvent")
	reUsarPoder.OnServerEvent:Connect(function(player)
		FrutaService.UsarPoderFruta(player)
	end)

	-- Carrega os dados de quem já está no jogo e salva ao sair.
	for _, player in ipairs(Players:GetPlayers()) do
		FrutaService.CarregarDados(player)
	end
	Players.PlayerAdded:Connect(function(player)
		FrutaService.CarregarDados(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		FrutaService.SalvarDados(player)
		Cache[player.UserId] = nil
		Memoria[player.UserId] = nil
		cooldownPoder[player.UserId] = nil
	end)

	-- Drop do mar: escuta o BindableEvent EventoAbate do ServerStorage
	-- (criado pelo Main; o CombatService dispara ele a cada abate).
	-- Se não existir, cria um de reserva (com pcall, para não quebrar).
	local eventoAbate = nil
	local abateOk, abateResultado = pcall(function()
		eventoAbate = ServerStorage:FindFirstChild("EventoAbate")
		if not eventoAbate then
			eventoAbate = Instance.new("BindableEvent")
			eventoAbate.Name = "EventoAbate"
			eventoAbate.Parent = ServerStorage
		end
		return eventoAbate
	end)
	if abateOk and abateResultado then
		abateResultado.Event:Connect(AoAbater)
	else
		warn("[FrutaService] Não foi possível conectar o EventoAbate: " .. tostring(abateResultado))
	end

	-- Mercador de Frutas: sorteia o estoque inicial e cria o NPC com a banca.
	SortearEstoque()
	CriarMercador()

	-- O estoque do Mercador muda a cada 5 minutos.
	task.spawn(function()
		while true do
			task.wait(TEMPO_TROCA_ESTOQUE)
			SortearEstoque()
		end
	end)

	print("[FrutaService] Frutas do Poder ativas.")
end

return FrutaService
