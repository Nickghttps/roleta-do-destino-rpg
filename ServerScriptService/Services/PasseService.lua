-- Local no Studio: ServerScriptService/Services/PasseService.lua
-- O que faz: o Passe de Batalha do jogo, com 20 níveis.
-- O jogador ganha XP do passe abatendo inimigos (10 XP por abate, pelo
-- BindableEvent EventoAbate) e com o bônus diário de login (50 XP no
-- primeiro login do dia). Cada nível tem uma recompensa GRÁTIS e uma
-- PREMIUM. A trilha grátis dá ouro, poções e 1 cosmético no nível 20;
-- a trilha premium dá recompensas maiores e 2 cosméticos (níveis 5, 10
-- e 20). O passe premium é um Developer Product, mas está DESATIVADO:
-- PASSE_PREMIUM_PRODUTO_ID = 0 (ver o aviso abaixo).
--
-- ============================================================================
-- ATENÇÃO: O PASSE PREMIUM ESTÁ DESATIVADO
-- ============================================================================
-- PASSE_PREMIUM_PRODUTO_ID está em 0, que significa "produto não
-- configurado". Enquanto ele for 0, ComprarPassePremium devolve
-- "🚧 Em breve!" sem abrir nenhuma compra e nenhum Robux é cobrado.
-- Para ATIVAR depois, crie o Developer Product "Passe de Batalha
-- Premium" no Creator Dashboard, copie o ID e cole em
-- PASSE_PREMIUM_PRODUTO_ID abaixo. O passo a passo exato está em
-- hidden_files/notas-monetizacao.md.
-- A entrega do premium acontece no ProcessReceipt central do
-- RerollService (o produto é registrado lá no Init deste serviço).

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PasseService = {}

-- DataService (ouro e inventário, para entregar as recompensas).
local DataService = nil
local dataServiceOk, dataServiceModulo = pcall(function()
	return require(script.Parent:WaitForChild("DataService"))
end)
if dataServiceOk and dataServiceModulo then
	DataService = dataServiceModulo
else
	warn("[PasseService] DataService não encontrado; recompensas de ouro e itens indisponíveis.")
end

-- CosmeticoService (para entregar os cosméticos de recompensa).
local CosmeticoService = nil
local cosmeticoServiceOk, cosmeticoServiceModulo = pcall(function()
	return require(script.Parent:WaitForChild("CosmeticoService"))
end)
if cosmeticoServiceOk and cosmeticoServiceModulo then
	CosmeticoService = cosmeticoServiceModulo
else
	warn("[PasseService] CosmeticoService não encontrado; recompensas de cosmético indisponíveis.")
end

-- RerollService (registro central de produtos Robux). Carregado no Init.
local RerollService = nil

-- Módulos compartilhados, só para os nomes de exibição das recompensas.
local Itens = nil
pcall(function()
	Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
end)
local Cosmeticos = nil
pcall(function()
	Cosmeticos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmeticos"))
end)

-- ============================================================================
-- Configuração
-- ============================================================================

-- ID do Developer Product "Passe de Batalha Premium" no Creator Dashboard.
-- 0 = produto NÃO configurado = passe premium DESATIVADO.
local PASSE_PREMIUM_PRODUTO_ID = 0

-- Preço sugerido em Robux para o passe premium (só vale depois de
-- configurar o ID acima; o preço real é o definido no Creator Dashboard).
local PRECO_PREMIUM_SUGERIDO = 399

-- Nome do produto, como ele aparece no Creator Dashboard.
local NOME_PRODUTO_PREMIUM = "Passe de Batalha Premium"

PasseService.PASSE_PREMIUM_PRODUTO_ID = PASSE_PREMIUM_PRODUTO_ID
PasseService.PRECO_PREMIUM_SUGERIDO = PRECO_PREMIUM_SUGERIDO
PasseService.NOME_PRODUTO_PREMIUM = NOME_PRODUTO_PREMIUM

-- Regras do passe.
local NIVEIS = 20
local XP_POR_NIVEL = 100
local XP_ABATE = 10
local XP_LOGIN_DIARIO = 50
local XP_MAXIMO = NIVEIS * XP_POR_NIVEL

local MENSAGEM_EM_BREVE_PREMIUM = "🚧 Em breve! O Passe Premium chega em breve."

-- ============================================================================
-- Recompensas (nível 1 a 20; trilha grátis e trilha premium)
-- ============================================================================

-- Tipos de recompensa: "Ouro" {Qtd}, "Item" {Id, Qtd} (ver Itens.lua),
-- "Cosmetico" {Id} (ver Cosmeticos.lua).
local RECOMPENSAS = {
	{ Gratis = { Tipo = "Ouro", Qtd = 100 }, Premium = { Tipo = "Ouro", Qtd = 200 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_vida", Qtd = 2 }, Premium = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 2 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 150 }, Premium = { Tipo = "Ouro", Qtd = 300 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_mana", Qtd = 2 }, Premium = { Tipo = "Item", Id = "pocao_mana_grande", Qtd = 2 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 200 }, Premium = { Tipo = "Cosmetico", Id = "aura_gelo" } },
	{ Gratis = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 1 }, Premium = { Tipo = "Ouro", Qtd = 500 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 250 }, Premium = { Tipo = "Item", Id = "pocao_forca", Qtd = 2 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_forca", Qtd = 1 }, Premium = { Tipo = "Ouro", Qtd = 600 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 300 }, Premium = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 3 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 2 }, Premium = { Tipo = "Cosmetico", Id = "mascara_oni" } },
	{ Gratis = { Tipo = "Ouro", Qtd = 350 }, Premium = { Tipo = "Ouro", Qtd = 800 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_mana_grande", Qtd = 2 }, Premium = { Tipo = "Item", Id = "pocao_forca", Qtd = 3 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 400 }, Premium = { Tipo = "Ouro", Qtd = 1000 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_forca", Qtd = 2 }, Premium = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 5 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 500 }, Premium = { Tipo = "Ouro", Qtd = 1200 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_vida_grande", Qtd = 3 }, Premium = { Tipo = "Item", Id = "pocao_mana_grande", Qtd = 5 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 600 }, Premium = { Tipo = "Ouro", Qtd = 1500 } },
	{ Gratis = { Tipo = "Item", Id = "pocao_forca", Qtd = 3 }, Premium = { Tipo = "Item", Id = "pocao_forca", Qtd = 5 } },
	{ Gratis = { Tipo = "Ouro", Qtd = 800 }, Premium = { Tipo = "Ouro", Qtd = 2000 } },
	{ Gratis = { Tipo = "Cosmetico", Id = "capa_heroi" }, Premium = { Tipo = "Cosmetico", Id = "asas_anjo" } },
}

-- Nome de exibição de um item do inventário (para a interface).
local function NomeItem(itemId)
	if Itens and type(Itens.BuscarPorId) == "function" then
		local ok, item = pcall(Itens.BuscarPorId, itemId)
		if ok and type(item) == "table" and item.Nome then
			return item.Nome
		end
	end
	return itemId
end

-- Nome de exibição de uma recompensa (para a interface).
local function NomeRecompensa(recompensa)
	if recompensa.Tipo == "Ouro" then
		return tostring(recompensa.Qtd) .. " de ouro"
	elseif recompensa.Tipo == "Item" then
		return tostring(recompensa.Qtd) .. "x " .. NomeItem(recompensa.Id)
	elseif recompensa.Tipo == "Cosmetico" then
		local nome = recompensa.Id
		if Cosmeticos then
			local cosmetico = Cosmeticos.Buscar(recompensa.Id)
			if cosmetico then
				nome = cosmetico.Nome
			end
		end
		return nome .. " (cosmético)"
	end
	return "Recompensa"
end

-- Devolve a lista de recompensas com nomes, para o cliente montar a tela.
local function SerializarRecompensas()
	local lista = {}
	for nivel, recompensa in ipairs(RECOMPENSAS) do
		table.insert(lista, {
			Nivel = nivel,
			Gratis = {
				Tipo = recompensa.Gratis.Tipo,
				Id = recompensa.Gratis.Id,
				Qtd = recompensa.Gratis.Qtd,
				Nome = NomeRecompensa(recompensa.Gratis),
			},
			Premium = {
				Tipo = recompensa.Premium.Tipo,
				Id = recompensa.Premium.Id,
				Qtd = recompensa.Premium.Qtd,
				Nome = NomeRecompensa(recompensa.Premium),
			},
		})
	end
	return lista
end

-- ============================================================================
-- Persistência própria: DataStore "Passe_v1" + fallback em memória
-- ============================================================================

local NOME_DATASTORE_PASSE = "Passe_v1"

local datastorePasse = nil
local datastorePasseOk, datastorePasseErro = pcall(function()
	datastorePasse = DataStoreService:GetDataStore(NOME_DATASTORE_PASSE)
end)
if not datastorePasseOk then
	warn("[PasseService] Não foi possível abrir o DataStore do passe, usando memória: " .. tostring(datastorePasseErro))
end

-- Reserva em memória por UserId (usada quando o DataStore falha ou no Studio).
local MemoriaPasse = {}

-- Remotes guardados no Init (para os avisos de subida de nível).
local Remotes = nil

local function ChavePasse(userId)
	return "jogador_" .. tostring(userId)
end

local function DadosPadraoPasse()
	return {
		XP = 0,
		Premium = false,
		ResgatadosGratis = {},
		ResgatadosPremium = {},
		UltimoDiaBonus = 0,
	}
end

-- Devolve os dados do passe do jogador (sempre válidos).
local function CarregarPasse(userId)
	if MemoriaPasse[userId] then
		return MemoriaPasse[userId]
	end

	local dados = nil
	if datastorePasse then
		local ok, resultado = pcall(function()
			return datastorePasse:GetAsync(ChavePasse(userId))
		end)
		if ok and type(resultado) == "table" then
			dados = resultado
		elseif not ok then
			warn("[PasseService] Falha ao carregar o passe do jogador " .. tostring(userId) .. ": " .. tostring(resultado))
		end
	end

	if type(dados) ~= "table" then
		dados = DadosPadraoPasse()
	end
	if type(dados.XP) ~= "number" then
		dados.XP = 0
	end
	if dados.Premium == nil then
		dados.Premium = false
	end
	if type(dados.ResgatadosGratis) ~= "table" then
		dados.ResgatadosGratis = {}
	end
	if type(dados.ResgatadosPremium) ~= "table" then
		dados.ResgatadosPremium = {}
	end
	if type(dados.UltimoDiaBonus) ~= "number" then
		dados.UltimoDiaBonus = 0
	end

	MemoriaPasse[userId] = dados
	return dados
end

-- Grava os dados do passe do jogador (DataStore + memória).
local function SalvarPasse(userId, dados)
	MemoriaPasse[userId] = dados
	if datastorePasse then
		local ok, erro = pcall(function()
			datastorePasse:SetAsync(ChavePasse(userId), dados)
		end)
		if not ok then
			warn("[PasseService] Falha ao salvar o passe do jogador " .. tostring(userId) .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Verifica se uma lista de níveis contém um nível.
local function ListaContem(lista, nivel)
	for _, valor in ipairs(lista) do
		if valor == nivel then
			return true
		end
	end
	return false
end

-- Envia uma notificação na tela do jogador, quando o remote existir.
local function Notificar(player, texto)
	if Remotes then
		local evento = Remotes:FindFirstChild("RE_Notificar")
		if evento then
			pcall(function()
				evento:FireClient(player, texto)
			end)
		end
	end
end

-- ============================================================================
-- Nível e XP
-- ============================================================================

-- Calcula o nível do passe a partir do XP total (1 a 20).
local function CalcularNivel(xp)
	local nivel = math.floor(xp / XP_POR_NIVEL) + 1
	if nivel < 1 then
		nivel = 1
	end
	if nivel > NIVEIS then
		nivel = NIVEIS
	end
	return nivel
end

-- Soma XP do passe ao jogador (com teto no nível 20) e avisa se ele
-- subiu de nível. Devolve o nível atual depois de somar.
local function AdicionarXP(player, quantidade)
	if type(quantidade) ~= "number" or quantidade <= 0 then
		return CalcularNivel(CarregarPasse(player.UserId).XP)
	end
	local dados = CarregarPasse(player.UserId)
	local nivelAntes = CalcularNivel(dados.XP)
	dados.XP = math.min(XP_MAXIMO, dados.XP + math.floor(quantidade))
	SalvarPasse(player.UserId, dados)
	local nivelDepois = CalcularNivel(dados.XP)
	if nivelDepois > nivelAntes then
		Notificar(player, "🏆 Você subiu para o nível " .. tostring(nivelDepois) .. " do Passe de Batalha!")
	end
	return nivelDepois
end

-- Expõe o nível e o XP do jogador para outros serviços.
function PasseService.ObterNivel(player)
	return CalcularNivel(CarregarPasse(player.UserId).XP)
end

function PasseService.ObterXP(player)
	return CarregarPasse(player.UserId).XP
end

-- Bônus diário de login: 50 XP no primeiro login do dia. O "dia" é o
-- número de dias desde 01/01/1970 (UTC), para não depender de fuso horário.
local function AplicarBonusDiario(player)
	local dados = CarregarPasse(player.UserId)
	local diaHoje = math.floor(os.time() / 86400)
	if dados.UltimoDiaBonus == diaHoje then
		return
	end
	dados.UltimoDiaBonus = diaHoje
	SalvarPasse(player.UserId, dados)
	AdicionarXP(player, XP_LOGIN_DIARIO)
	Notificar(player, "🎁 Bônus diário do Passe: +50 XP! Volte amanhã para ganhar de novo.")
end

-- ============================================================================
-- Entrega de recompensas
-- ============================================================================

-- Entrega uma recompensa ao jogador. Devolve true quando entregou.
-- Ouro e itens vão para os dados do jogador (DataService); cosméticos
-- vão para a posse de cosméticos (CosmeticoService).
local function ConcederRecompensa(player, recompensa)
	if recompensa.Tipo == "Ouro" then
		if not DataService then
			return false, "Serviço de dados indisponível."
		end
		local dados = DataService.ObterDados(player)
		dados.Ouro = (dados.Ouro or 0) + (recompensa.Qtd or 0)
		DataService.SalvarDados(player, dados)
		DataService.EnviarDados(player)
		return true
	elseif recompensa.Tipo == "Item" then
		if not DataService then
			return false, "Serviço de dados indisponível."
		end
		local dados = DataService.ObterDados(player)
		local achou = false
		for _, entrada in ipairs(dados.Inventario) do
			if entrada.Id == recompensa.Id then
				entrada.Qtd = entrada.Qtd + (recompensa.Qtd or 1)
				achou = true
				break
			end
		end
		if not achou then
			table.insert(dados.Inventario, { Id = recompensa.Id, Qtd = recompensa.Qtd or 1 })
		end
		DataService.SalvarDados(player, dados)
		DataService.EnviarDados(player)
		return true
	elseif recompensa.Tipo == "Cosmetico" then
		if not CosmeticoService then
			return false, "Serviço de cosméticos indisponível."
		end
		local ok, concedido = pcall(CosmeticoService.ConcederCosmetico, player, recompensa.Id)
		if ok and concedido then
			return true
		end
		return false, "Não foi possível entregar o cosmético."
	end
	return false, "Recompensa inválida."
end

-- ============================================================================
-- Operações do passe (remotes)
-- ============================================================================

-- Devolve o estado do passe do jogador para o cliente montar a tela.
local function ObterPasse(player)
	local dados = CarregarPasse(player.UserId)
	local nivel = CalcularNivel(dados.XP)
	local xpNoNivel = dados.XP - (nivel - 1) * XP_POR_NIVEL
	if nivel >= NIVEIS then
		xpNoNivel = XP_POR_NIVEL
	end
	return {
		Sucesso = true,
		XP = dados.XP,
		Nivel = nivel,
		XPNoNivel = xpNoNivel,
		XPParaNivel = XP_POR_NIVEL,
		Premium = dados.Premium,
		ResgatadosGratis = dados.ResgatadosGratis,
		ResgatadosPremium = dados.ResgatadosPremium,
		Recompensas = SerializarRecompensas(),
	}
end

-- Resgata a recompensa de um nível (grátis ou premium). Devolve
-- {Sucesso, Mensagem} e o estado atualizado quando resgata.
local function ResgatarRecompensa(player, nivel, premium)
	nivel = tonumber(nivel)
	if not nivel or nivel < 1 or nivel > NIVEIS then
		return { Sucesso = false, Mensagem = "Nível inválido." }
	end
	nivel = math.floor(nivel)
	premium = premium == true

	local dados = CarregarPasse(player.UserId)
	local nivelAtual = CalcularNivel(dados.XP)
	if nivel > nivelAtual then
		return { Sucesso = false, Mensagem = "Você ainda não chegou no nível " .. tostring(nivel) .. " do passe." }
	end

	local listaResgatados = dados.ResgatadosGratis
	if premium then
		listaResgatados = dados.ResgatadosPremium
	end
	if ListaContem(listaResgatados, nivel) then
		return { Sucesso = false, Mensagem = "Você já resgatou essa recompensa." }
	end

	if premium and not dados.Premium then
		return { Sucesso = false, Mensagem = "A trilha premium está travada. Desbloqueie o Passe Premium." }
	end

	local recompensa = RECOMPENSAS[nivel]
	local alvo = recompensa.Gratis
	if premium then
		alvo = recompensa.Premium
	end

	local entregue, erroEntrega = ConcederRecompensa(player, alvo)
	if not entregue then
		return { Sucesso = false, Mensagem = erroEntrega or "Não foi possível entregar a recompensa." }
	end

	table.insert(listaResgatados, nivel)
	SalvarPasse(player.UserId, dados)

	local estado = ObterPasse(player)
	estado.Mensagem = "Você resgatou: " .. NomeRecompensa(alvo) .. "!"
	return estado
end

-- ============================================================================
-- Passe premium (compra por Robux — DESATIVADO enquanto o ID for 0)
-- ============================================================================

-- Abre a janela de compra do Passe Premium. Se o produto não está
-- configurado (ID 0), devolve "em breve" sem chamar nada.
local function ComprarPassePremium(player)
	if PASSE_PREMIUM_PRODUTO_ID == 0 then
		return { Sucesso = false, Mensagem = MENSAGEM_EM_BREVE_PREMIUM }
	end
	local dados = CarregarPasse(player.UserId)
	if dados.Premium then
		return { Sucesso = false, Mensagem = "Você já tem o Passe Premium." }
	end
	local ok, erro = pcall(function()
		MarketplaceService:PromptProductPurchase(player, PASSE_PREMIUM_PRODUTO_ID)
	end)
	if not ok then
		warn("[PasseService] Falha ao abrir a compra do passe premium para " .. player.Name .. ": " .. tostring(erro))
		return { Sucesso = false, Mensagem = "Não foi possível abrir a compra. Tente de novo." }
	end
	return { Sucesso = true, Mensagem = "Abrindo a compra do Passe Premium..." }
end

-- Marca o passe premium como comprado (chamado pelo ProcessReceipt do
-- RerollService, via produto registrado). Devolve true quando marcou.
local function ConcederPremiumPorUserId(userId)
	local dados = CarregarPasse(userId)
	dados.Premium = true
	SalvarPasse(userId, dados)
	return true
end

-- ============================================================================
-- Gancho de abates (EventoAbate) e entrada dos jogadores
-- ============================================================================

-- Conecta um BindableEvent EventoAbate para dar 10 XP por abate.
local function ConectarEventoAbate(evento)
	if not evento or not evento:IsA("BindableEvent") then
		return
	end
	if evento:GetAttribute("PasseConectado") then
		return
	end
	evento:SetAttribute("PasseConectado", true)
	evento.Event:Connect(function(player, inimigoId)
		if typeof(player) == "Instance" and player:IsA("Player") then
			AdicionarXP(player, XP_ABATE)
		end
	end)
end

local function AoEntrar(player)
	AplicarBonusDiario(player)
end

-- ============================================================================
-- Inicialização
-- ============================================================================

local iniciado = false

-- Inicializa o serviço: registra o produto premium no RerollService,
-- cria os remotes, conecta o gancho de abates e o bônus diário de login.
-- "remotes" é opcional: sem ele, o serviço procura a pasta
-- ReplicatedStorage/Remotes sozinho.
function PasseService.Init(remotes)
	if iniciado then
		return
	end
	iniciado = true

	-- RerollService (registro central de produtos Robux).
	local rerollOk, rerollModulo = pcall(function()
		return require(script.Parent:WaitForChild("RerollService"))
	end)
	if rerollOk and rerollModulo then
		RerollService = rerollModulo
	else
		warn("[PasseService] RerollService não encontrado; produto do passe premium não será registrado.")
	end

	-- Registra o produto do passe premium no RerollService. Hoje o ID
	-- está em 0, então nada é registrado: o premium segue desligado.
	if RerollService and PASSE_PREMIUM_PRODUTO_ID ~= 0 then
		local registrado = RerollService.RegistrarProduto(PASSE_PREMIUM_PRODUTO_ID, function(jogador, receiptInfo)
			return ConcederPremiumPorUserId(receiptInfo.PlayerId)
		end)
		if not registrado then
			warn("[PasseService] Não foi possível registrar o produto do passe premium.")
		end
	end

	-- Remotes (cria os que ainda não existirem).
	local pastaRemotes = remotes
	if not pastaRemotes then
		pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		if not pastaRemotes then
			pastaRemotes = Instance.new("Folder")
			pastaRemotes.Name = "Remotes"
			pastaRemotes.Parent = ReplicatedStorage
		end
	end
	Remotes = pastaRemotes

	local function ObterOuCriarRemote(nome)
		local remote = pastaRemotes:FindFirstChild(nome)
		if not remote then
			remote = Instance.new("RemoteFunction")
			remote.Name = nome
			remote.Parent = pastaRemotes
		end
		return remote
	end

	ObterOuCriarRemote("RF_ObterPasse").OnServerInvoke = function(player)
		return ObterPasse(player)
	end
	ObterOuCriarRemote("RF_ResgatarRecompensaPasse").OnServerInvoke = function(player, nivel, premium)
		return ResgatarRecompensa(player, nivel, premium)
	end
	ObterOuCriarRemote("RF_ComprarPassePremium").OnServerInvoke = function(player)
		return ComprarPassePremium(player)
	end

	-- Gancho de abates: o EventoAbate vive no ServerStorage (criado pelo
	-- Main) e pode ter cópia no ServerScriptService. Conecta os que já
	-- existem e os que aparecerem depois.
	ConectarEventoAbate(ServerStorage:FindFirstChild("EventoAbate"))
	ConectarEventoAbate(ServerScriptService:FindFirstChild("EventoAbate"))
	ServerStorage.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			ConectarEventoAbate(filho)
		end
	end)
	ServerScriptService.ChildAdded:Connect(function(filho)
		if filho.Name == "EventoAbate" then
			ConectarEventoAbate(filho)
		end
	end)

	-- Bônus diário de login ao entrar (e para quem já está no jogo).
	Players.PlayerAdded:Connect(function(player)
		task.spawn(AoEntrar, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local dados = MemoriaPasse[player.UserId]
		if dados then
			SalvarPasse(player.UserId, dados)
			MemoriaPasse[player.UserId] = nil
		end
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(AoEntrar, player)
	end

	if PASSE_PREMIUM_PRODUTO_ID == 0 then
		print("[PasseService] Passe de Batalha pronto: 20 níveis, trilha grátis ativa, premium DESATIVADO (ID 0).")
	else
		print("[PasseService] Passe de Batalha pronto: 20 níveis, premium ativo (produto " .. tostring(PASSE_PREMIUM_PRODUTO_ID) .. ").")
	end
end

return PasseService
