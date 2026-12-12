-- Local no Studio: ServerScriptService/Services/CosmeticoService.lua
-- O que faz: gerencia a loja de cosméticos estilo anime do jogo.
-- Cria a NPC "Yuki, a Estilista" com uma barraca perto da praça, vende
-- cosméticos por ouro ou por Robux, guarda o que cada jogador possui e
-- tem equipado (DataStore próprio "Cosmeticos_v1", com fallback em
-- memória) e constrói os visuais no personagem com Welds.
--
-- COSMÉTICOS DE ROBUX: todos os ProdutoId do catálogo (Cosmeticos.lua)
-- estão em 0 hoje, ou seja, a venda por Robux está DESATIVADA. Quando
-- os IDs forem configurados, este serviço registra cada produto no
-- RerollService (RegistrarProduto) e a entrega acontece no ProcessReceipt
-- central do RerollService. O passo a passo está em
-- hidden_files/notas-monetizacao.md.
-- Os cosméticos de OURO já funcionam: comprar, equipar e desequipar.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cosmeticos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmeticos"))

local CosmeticoService = {}

-- DataService (ouro e envio de dados ao cliente). Carregado com pcall:
-- se ele não existir, a compra com ouro devolve erro em vez de quebrar.
local DataService = nil
local dataServiceOk, dataServiceModulo = pcall(function()
	return require(script.Parent:WaitForChild("DataService"))
end)
if dataServiceOk and dataServiceModulo then
	DataService = dataServiceModulo
else
	warn("[CosmeticoService] DataService não encontrado; compra com ouro indisponível.")
end

-- RerollService (registro central de produtos Robux). Carregado no Init,
-- com pcall, para o serviço não quebrar se ele ainda não existir.
local RerollService = nil

-- Mensagem padrão enquanto a venda por Robux está desativada.
local MENSAGEM_EM_BREVE_ROBUX = "🚧 Em breve! Este cosmético poderá ser comprado com Robux em breve."

-- ============================================================================
-- Loja rotativa: 4 cosméticos "em destaque" a cada 6 horas
-- ============================================================================

-- A vitrine de destaques troca a cada 6 horas. O sorteio é determinístico
-- por período (não depende de sorteio guardado): qualquer servidor, em
-- qualquer momento do mesmo período de 6 horas, mostra os mesmos 4
-- destaques. Os em destaque ganham 10% de desconto no preço em OURO
-- (o preço em Robux não muda).
local DURACAO_DESTAQUE_SEGUNDOS = 6 * 3600
local QUANTIDADE_DESTAQUES = 4
local DESCONTO_DESTAQUE = 0.10

-- Devolve o número do período atual de 6 horas (desde 01/01/1970).
local function ObterPeriodoDestaque()
	return math.floor(os.time() / DURACAO_DESTAQUE_SEGUNDOS)
end

-- Gerador pseudoaleatório determinístico local (não mexe no math.random
-- global do jogo). Devolve números entre 0 e 1 a partir de uma semente.
local function CriarGeradorDeterministico(semente)
	local estado = (semente % 2147483647) + 1
	return function()
		estado = (estado * 1103515245 + 12345) % 2147483648
		return estado / 2147483648
	end
end

-- Sorteia os 4 destaques do período atual (sempre os mesmos 4 dentro
-- das mesmas 6 horas). Devolve uma lista com os Ids.
local function SortearDestaques()
	local aleatorio = CriarGeradorDeterministico(ObterPeriodoDestaque())
	local indices = {}
	for indice = 1, #Cosmeticos.Lista do
		indices[indice] = indice
	end
	-- Embaralha os índices com o gerador determinístico (Fisher-Yates).
	for indice = #indices, 2, -1 do
		local outro = math.floor(aleatorio() * indice) + 1
		indices[indice], indices[outro] = indices[outro], indices[indice]
	end
	local destaques = {}
	for indice = 1, math.min(QUANTIDADE_DESTAQUES, #indices) do
		table.insert(destaques, Cosmeticos.Lista[indices[indice]].Id)
	end
	return destaques
end

-- Devolve os Ids em destaque no período atual (calculado na hora, sem cache).
local function ObterDestaques()
	return SortearDestaques()
end

-- Devolve quantos segundos faltam para a vitrine de destaques trocar.
local function TempoRestanteDestaque()
	return DURACAO_DESTAQUE_SEGUNDOS - (os.time() % DURACAO_DESTAQUE_SEGUNDOS)
end

-- Verifica se um cosmético está em destaque no período atual.
local function EstaEmDestaque(cosmeticoId)
	for _, id in ipairs(ObterDestaques()) do
		if id == cosmeticoId then
			return true
		end
	end
	return false
end

-- Devolve o preço em OURO atual de um cosmético (com 10% de desconto
-- quando ele está em destaque). Devolve nil se não for vendido por ouro.
local function PrecoOuroAtual(cosmetico)
	if not cosmetico.PrecoOuro then
		return nil
	end
	if EstaEmDestaque(cosmetico.Id) then
		return math.floor(cosmetico.PrecoOuro * (1 - DESCONTO_DESTAQUE))
	end
	return cosmetico.PrecoOuro
end

-- Devolve os preços em ouro atuais de todos os cosméticos
-- ({ [id] = preco }), para o cliente mostrar o desconto.
local function ObterPrecosOuroAtuais()
	local precos = {}
	for _, cosmetico in ipairs(Cosmeticos.Lista) do
		local preco = PrecoOuroAtual(cosmetico)
		if preco then
			precos[cosmetico.Id] = preco
		end
	end
	return precos
end

-- ============================================================================
-- Persistência própria: DataStore "Cosmeticos_v1" + fallback em memória
-- ============================================================================

local NOME_DATASTORE_COSMETICOS = "Cosmeticos_v1"

local datastoreCosmeticos = nil
local datastoreCosmeticosOk, datastoreCosmeticosErro = pcall(function()
	datastoreCosmeticos = DataStoreService:GetDataStore(NOME_DATASTORE_COSMETICOS)
end)
if not datastoreCosmeticosOk then
	warn("[CosmeticoService] Não foi possível abrir o DataStore de cosméticos, usando memória: " .. tostring(datastoreCosmeticosErro))
end

-- Reserva em memória por UserId (usada quando o DataStore falha ou no Studio).
local MemoriaCosmeticos = {}

local function ChaveCosmeticos(userId)
	return "jogador_" .. tostring(userId)
end

-- Devolve os dados de cosméticos do jogador: {Possuidos = {ids}, Equipados = {ids}}.
local function CarregarCosmeticos(userId)
	if MemoriaCosmeticos[userId] then
		return MemoriaCosmeticos[userId]
	end

	local dados = nil
	if datastoreCosmeticos then
		local ok, resultado = pcall(function()
			return datastoreCosmeticos:GetAsync(ChaveCosmeticos(userId))
		end)
		if ok and type(resultado) == "table" then
			dados = resultado
		elseif not ok then
			warn("[CosmeticoService] Falha ao carregar cosméticos do jogador " .. tostring(userId) .. ": " .. tostring(resultado))
		end
	end

	if type(dados) ~= "table" then
		dados = { Possuidos = {}, Equipados = {} }
	end
	if type(dados.Possuidos) ~= "table" then
		dados.Possuidos = {}
	end
	if type(dados.Equipados) ~= "table" then
		dados.Equipados = {}
	end

	MemoriaCosmeticos[userId] = dados
	return dados
end

-- Grava os dados de cosméticos do jogador (DataStore + memória).
local function SalvarCosmeticos(userId, dados)
	MemoriaCosmeticos[userId] = dados
	if datastoreCosmeticos then
		local ok, erro = pcall(function()
			datastoreCosmeticos:SetAsync(ChaveCosmeticos(userId), dados)
		end)
		if not ok then
			warn("[CosmeticoService] Falha ao salvar cosméticos do jogador " .. tostring(userId) .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Verifica se uma lista de ids contém um id.
local function ListaContem(lista, id)
	for _, valor in ipairs(lista) do
		if valor == id then
			return true
		end
	end
	return false
end

-- Remove um id de uma lista (se existir).
local function RemoverDaLista(lista, id)
	for indice, valor in ipairs(lista) do
		if valor == id then
			table.remove(lista, indice)
			return true
		end
	end
	return false
end

-- Concede um cosmético ao jogador (usado na entrega da compra Robux).
-- Devolve true quando o cosmético passou a ser dele.
local function ConcederCosmeticoPorUserId(userId, cosmeticoId)
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return false
	end
	local dados = CarregarCosmeticos(userId)
	if ListaContem(dados.Possuidos, cosmeticoId) then
		return true
	end
	table.insert(dados.Possuidos, cosmeticoId)
	SalvarCosmeticos(userId, dados)
	return true
end

-- Expõe a concessão para outros serviços (ex.: testes ou eventos).
function CosmeticoService.ConcederCosmetico(player, cosmeticoId)
	return ConcederCosmeticoPorUserId(player.UserId, cosmeticoId)
end

-- ============================================================================
-- Construção dos visuais no personagem (Welds)
-- ============================================================================

-- Devolve a parte do personagem onde prender, aceitando R6 e R15.
-- "Cabeca" -> Head; "Torso"/"Costas" -> Torso (R6) ou UpperTorso (R15);
-- "Raiz" -> HumanoidRootPart (usado pelas auras).
local function ObterAncora(character, prende)
	if prende == "Cabeca" then
		return character:FindFirstChild("Head")
	elseif prende == "Torso" or prende == "Costas" then
		return character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
	elseif prende == "Raiz" then
		return character:FindFirstChild("HumanoidRootPart")
	end
	return nil
end

-- Cria um ParticleEmitter a partir da especificação de efeito.
local function CriarParticleEmitter(especificacao)
	local emissor = Instance.new("ParticleEmitter")
	emissor.Color = ColorSequence.new(especificacao.Cor or Color3.fromRGB(255, 255, 255))
	emissor.Size = NumberSequence.new(especificacao.Tamanho or 0.5)
	emissor.Lifetime = NumberRange.new((especificacao.TempoVida or 0.8) * 0.5, especificacao.TempoVida or 0.8)
	emissor.Rate = especificacao.Taxa or 30
	emissor.Speed = NumberRange.new(especificacao.Velocidade or 3)
	emissor.EmissionDirection = Enum.NormalId.Top
	emissor.SpreadAngle = Vector2.new(30, 30)
	return emissor
end

-- Cria um PointLight a partir da especificação de efeito.
local function CriarPointLight(especificacao)
	local luz = Instance.new("PointLight")
	luz.Color = especificacao.Cor or Color3.fromRGB(255, 255, 255)
	luz.Range = especificacao.Alcance or 8
	luz.Brightness = especificacao.Brinho or 2
	return luz
end

-- Constrói as partes de um cosmético no personagem, presas com Welds.
-- Chapéus vão na Head, capas e armas decorativas nas costas do Torso,
-- auras usam uma parte invisível na HumanoidRootPart com ParticleEmitter
-- e PointLight. As partes ficam dentro de um Model chamado
-- "Cosmetico_<id>", para o desequipar remover tudo de uma vez.
-- Se o cosmético tiver ShirtId/PantsId, cria a Shirt/Pants no personagem.
local function ConstruirCosmetico(character, cosmetico)
	if not character or not cosmetico then
		return false
	end

	-- Remove a versão antiga do mesmo cosmético, se houver.
	local antigo = character:FindFirstChild("Cosmetico_" .. cosmetico.Id)
	if antigo then
		antigo:Destroy()
	end
	local camisaAntiga = character:FindFirstChild("CosmeticoShirt_" .. cosmetico.Id)
	if camisaAntiga then
		camisaAntiga:Destroy()
	end
	local calcaAntiga = character:FindFirstChild("CosmeticoPants_" .. cosmetico.Id)
	if calcaAntiga then
		calcaAntiga:Destroy()
	end

	local pasta = Instance.new("Model")
	pasta.Name = "Cosmetico_" .. cosmetico.Id
	pasta.Parent = character

	for _, parteSpec in ipairs(cosmetico.Partes or {}) do
		local ancora = ObterAncora(character, parteSpec.Prende)
		if ancora then
			local parte = Instance.new("Part")
			parte.Name = parteSpec.Nome
			parte.Size = parteSpec.Tamanho or Vector3.new(1, 1, 1)
			parte.Color = parteSpec.Cor or Color3.fromRGB(255, 255, 255)
			parte.Material = parteSpec.Material or Enum.Material.SmoothPlastic
			parte.Transparency = parteSpec.Transparencia or 0
			parte.CanCollide = false
			parte.Anchored = false
			parte.Massless = true
			parte.TopSurface = Enum.SurfaceType.Smooth
			parte.BottomSurface = Enum.SurfaceType.Smooth
			parte.Parent = pasta

			local rotacao = parteSpec.Rotacao or Vector3.new(0, 0, 0)
			local weld = Instance.new("Weld")
			weld.Part0 = ancora
			weld.Part1 = parte
			weld.C0 = CFrame.new(parteSpec.Deslocamento or Vector3.new(0, 0, 0))
				* CFrame.Angles(math.rad(rotacao.X), math.rad(rotacao.Y), math.rad(rotacao.Z))
			weld.Parent = parte

			-- Efeitos (auras): ParticleEmitter e/ou PointLight na parte.
			for _, efeito in ipairs(parteSpec.Efeitos or {}) do
				if efeito.Tipo == "ParticleEmitter" then
					local emissor = CriarParticleEmitter(efeito)
					emissor.Parent = parte
				elseif efeito.Tipo == "PointLight" then
					local luz = CriarPointLight(efeito)
					luz.Parent = parte
				end
			end
		end
	end

	-- Shirt/Pants do catálogo, quando o cosmético tiver os IDs colados
	-- (hoje todos estão em 0; ver Cosmeticos.lua e notas-cosmeticos.md).
	if cosmetico.ShirtId and cosmetico.ShirtId > 0 then
		local shirt = Instance.new("Shirt")
		shirt.Name = "CosmeticoShirt_" .. cosmetico.Id
		shirt.ShirtTemplate = "rbxassetid://" .. tostring(cosmetico.ShirtId)
		shirt.Parent = character
	end
	if cosmetico.PantsId and cosmetico.PantsId > 0 then
		local pants = Instance.new("Pants")
		pants.Name = "CosmeticoPants_" .. cosmetico.Id
		pants.PantsTemplate = "rbxassetid://" .. tostring(cosmetico.PantsId)
		pants.Parent = character
	end

	return true
end

-- Remove as partes de um cosmético do personagem.
local function RemoverCosmetico(character, cosmeticoId)
	if not character then
		return
	end
	local pasta = character:FindFirstChild("Cosmetico_" .. cosmeticoId)
	if pasta then
		pasta:Destroy()
	end
	local camisa = character:FindFirstChild("CosmeticoShirt_" .. cosmeticoId)
	if camisa then
		camisa:Destroy()
	end
	local calca = character:FindFirstChild("CosmeticoPants_" .. cosmeticoId)
	if calca then
		calca:Destroy()
	end
end

-- Aplica todos os cosméticos equipados do jogador no personagem atual.
-- Espera a Head e a HumanoidRootPart existirem antes de construir.
local function AplicarEquipados(player)
	local character = player.Character
	if not character then
		return
	end
	character:WaitForChild("Head", 5)
	character:WaitForChild("HumanoidRootPart", 5)
	if not player.Parent then
		return
	end
	local dados = CarregarCosmeticos(player.UserId)
	for _, cosmeticoId in ipairs(dados.Equipados) do
		local cosmetico = Cosmeticos.Buscar(cosmeticoId)
		if cosmetico then
			pcall(ConstruirCosmetico, character, cosmetico)
		end
	end
end

-- ============================================================================
-- Operações da loja (remotes)
-- ============================================================================

-- Devolve o estado de cosméticos do jogador para o cliente montar a loja.
-- Inclui os destaques da loja rotativa, o tempo que falta para trocar e
-- os preços em ouro atuais (com o desconto de 10% dos em destaque).
local function ObterCosmeticos(player)
	local dados = CarregarCosmeticos(player.UserId)
	return {
		Sucesso = true,
		Possuidos = dados.Possuidos,
		Equipados = dados.Equipados,
		Destaques = ObterDestaques(),
		TempoRestanteDestaque = TempoRestanteDestaque(),
		PrecosOuro = ObterPrecosOuroAtuais(),
	}
end

-- Compra com ouro: valida o ouro e a posse, desconta, adiciona aos
-- Possuidos e atualiza os dados do jogador. Devolve {Sucesso, Mensagem,
-- Possuidos, Equipados}.
local function ComprarCosmetico(player, cosmeticoId)
	if type(cosmeticoId) ~= "string" then
		return { Sucesso = false, Mensagem = "Cosmético inválido." }
	end
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return { Sucesso = false, Mensagem = "Cosmético não encontrado." }
	end
	if not cosmetico.PrecoOuro then
		return { Sucesso = false, Mensagem = "Este cosmético não é vendido por ouro." }
	end
	if not DataService then
		return { Sucesso = false, Mensagem = "Serviço de dados indisponível. Tente de novo." }
	end

	local dadosCosmeticos = CarregarCosmeticos(player.UserId)
	if ListaContem(dadosCosmeticos.Possuidos, cosmeticoId) then
		return { Sucesso = false, Mensagem = "Você já possui " .. cosmetico.Nome .. "." }
	end

	local dados = DataService.ObterDados(player)
	local precoAtual = PrecoOuroAtual(cosmetico)
	if (dados.Ouro or 0) < precoAtual then
		return { Sucesso = false, Mensagem = "Você não tem ouro suficiente. Faltam " .. tostring(precoAtual - (dados.Ouro or 0)) .. " de ouro." }
	end

	dados.Ouro = dados.Ouro - precoAtual
	table.insert(dadosCosmeticos.Possuidos, cosmeticoId)
	SalvarCosmeticos(player.UserId, dadosCosmeticos)
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)

	return {
		Sucesso = true,
		Mensagem = "Você comprou " .. cosmetico.Nome .. " por " .. tostring(precoAtual) .. " de ouro!",
		Possuidos = dadosCosmeticos.Possuidos,
		Equipados = dadosCosmeticos.Equipados,
	}
end

-- Compra com Robux: se o ProdutoId não está configurado (0), devolve
-- "em breve". Senão, registra o produto no RerollService (por garantia)
-- e abre a janela de compra do Roblox. A ENTREGA do item acontece no
-- ProcessReceipt do RerollService, não aqui.
local function ComprarCosmeticoRobux(player, cosmeticoId)
	if type(cosmeticoId) ~= "string" then
		return { Sucesso = false, Mensagem = "Cosmético inválido." }
	end
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return { Sucesso = false, Mensagem = "Cosmético não encontrado." }
	end
	if not cosmetico.PrecoRobux then
		return { Sucesso = false, Mensagem = "Este cosmético não é vendido por Robux." }
	end
	if not cosmetico.ProdutoId or cosmetico.ProdutoId == 0 then
		return { Sucesso = false, Mensagem = MENSAGEM_EM_BREVE_ROBUX }
	end

	local dadosCosmeticos = CarregarCosmeticos(player.UserId)
	if ListaContem(dadosCosmeticos.Possuidos, cosmeticoId) then
		return { Sucesso = false, Mensagem = "Você já possui " .. cosmetico.Nome .. "." }
	end

	-- Garante o registro do produto antes de abrir a compra.
	if RerollService then
		local idCosmetico = cosmetico.Id
		local idProduto = cosmetico.ProdutoId
		pcall(function()
			RerollService.RegistrarProduto(idProduto, function(jogador, receiptInfo)
				return ConcederCosmeticoPorUserId(receiptInfo.PlayerId, idCosmetico)
			end)
		end)
	end

	local ok, erro = pcall(function()
		MarketplaceService:PromptProductPurchase(player, cosmetico.ProdutoId)
	end)
	if not ok then
		warn("[CosmeticoService] Falha ao abrir a compra de " .. cosmetico.Id .. " para " .. player.Name .. ": " .. tostring(erro))
		return { Sucesso = false, Mensagem = "Não foi possível abrir a compra. Tente de novo." }
	end
	return { Sucesso = true, Mensagem = "Abrindo a compra de " .. cosmetico.Nome .. "..." }
end

-- Equipa um cosmético que o jogador possui: constrói as partes no
-- personagem e guarda nos Equipados. Devolve {Sucesso, Mensagem,
-- Possuidos, Equipados}.
local function EquiparCosmetico(player, cosmeticoId)
	if type(cosmeticoId) ~= "string" then
		return { Sucesso = false, Mensagem = "Cosmético inválido." }
	end
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return { Sucesso = false, Mensagem = "Cosmético não encontrado." }
	end
	local dados = CarregarCosmeticos(player.UserId)
	if not ListaContem(dados.Possuidos, cosmeticoId) then
		return { Sucesso = false, Mensagem = "Você ainda não possui " .. cosmetico.Nome .. "." }
	end
	if ListaContem(dados.Equipados, cosmeticoId) then
		return { Sucesso = false, Mensagem = cosmetico.Nome .. " já está equipado." }
	end

	table.insert(dados.Equipados, cosmeticoId)
	SalvarCosmeticos(player.UserId, dados)

	local character = player.Character
	if character then
		pcall(ConstruirCosmetico, character, cosmetico)
	end

	return {
		Sucesso = true,
		Mensagem = "Você equipou " .. cosmetico.Nome .. ".",
		Possuidos = dados.Possuidos,
		Equipados = dados.Equipados,
	}
end

-- Desequipa um cosmético: remove as partes do personagem e tira dos
-- Equipados. Devolve {Sucesso, Mensagem, Possuidos, Equipados}.
local function DesequiparCosmetico(player, cosmeticoId)
	if type(cosmeticoId) ~= "string" then
		return { Sucesso = false, Mensagem = "Cosmético inválido." }
	end
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return { Sucesso = false, Mensagem = "Cosmético não encontrado." }
	end
	local dados = CarregarCosmeticos(player.UserId)
	if not ListaContem(dados.Equipados, cosmeticoId) then
		return { Sucesso = false, Mensagem = cosmetico.Nome .. " não está equipado." }
	end

	RemoverDaLista(dados.Equipados, cosmeticoId)
	SalvarCosmeticos(player.UserId, dados)
	RemoverCosmetico(player.Character, cosmeticoId)

	return {
		Sucesso = true,
		Mensagem = "Você desequiou " .. cosmetico.Nome .. ".",
		Possuidos = dados.Possuidos,
		Equipados = dados.Equipados,
	}
end

-- Testes ativos por UserId: { [cosmeticoId] = os.clock() da expiração }.
-- Serve para um segundo teste estender o tempo, em vez de o primeiro
-- temporizador remover o visual antes da hora.
local TestesAtivos = {}

-- Testa um cosmético: equipa no personagem do jogador por 30 segundos
-- para ele ver como fica antes de comprar, e depois remove sozinho.
-- Não precisa possuir o cosmético. Se o jogador comprar e equipar o
-- cosmético durante o teste, o temporizador não remove nada.
-- Devolve {Sucesso, Mensagem}.
local function TestarCosmetico(player, cosmeticoId)
	if type(cosmeticoId) ~= "string" then
		return { Sucesso = false, Mensagem = "Cosmético inválido." }
	end
	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if not cosmetico then
		return { Sucesso = false, Mensagem = "Cosmético não encontrado." }
	end
	local dados = CarregarCosmeticos(player.UserId)
	if ListaContem(dados.Equipados, cosmeticoId) then
		return { Sucesso = false, Mensagem = cosmetico.Nome .. " já está equipado." }
	end
	local character = player.Character
	if not character then
		return { Sucesso = false, Mensagem = "Seu personagem não está pronto." }
	end

	pcall(ConstruirCosmetico, character, cosmetico)

	local userId = player.UserId
	TestesAtivos[userId] = TestesAtivos[userId] or {}
	-- 30 segundos a partir deste teste (um novo teste estende o prazo).
	TestesAtivos[userId][cosmeticoId] = os.clock() + 30

	task.delay(30, function()
		local testes = TestesAtivos[userId]
		if not testes then
			return
		end
		local expiracao = testes[cosmeticoId]
		if not expiracao then
			return
		end
		-- Um teste mais recente estendeu o prazo: não remove agora.
		if os.clock() < expiracao then
			return
		end
		testes[cosmeticoId] = nil
		if not player.Parent then
			return
		end
		-- O jogador comprou e equipou durante o teste: mantém o visual.
		local dadosAtuais = CarregarCosmeticos(userId)
		if ListaContem(dadosAtuais.Equipados, cosmeticoId) then
			return
		end
		RemoverCosmetico(player.Character, cosmeticoId)
	end)

	return { Sucesso = true, Mensagem = "Testando " .. cosmetico.Nome .. " por 30 segundos! 👀" }
end

Players.PlayerRemoving:Connect(function(player)
	TestesAtivos[player.UserId] = nil
end)

-- Expõe os destaques da loja rotativa para outros serviços.
CosmeticoService.ObterDestaques = ObterDestaques
CosmeticoService.TempoRestanteDestaque = TempoRestanteDestaque
CosmeticoService.PrecoOuroAtual = PrecoOuroAtual

-- ============================================================================
-- NPC "Yuki, a Estilista" e a barraca da loja de cosméticos
-- ============================================================================

-- Posição da barraca, perto da praça (a praça tem 120 studs de diâmetro,
-- centrada em 0,0,0; este ponto fica livre, a poucos passos do Barto).
local POSICAO_BARRACA = Vector3.new(45, 0, 20)

-- Cria uma parte ancorada da barraca ou do corpo da Yuki.
local function CriarParteBarraca(pai, nome, tamanho, cor, cframeBase, deslocamento, material)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.Color = cor
	parte.Material = material or Enum.Material.SmoothPlastic
	parte.Anchored = true
	parte.CanCollide = true
	parte.CFrame = cframeBase * CFrame.new(deslocamento)
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Parent = pai
	return parte
end

-- Cria a placa com o nome acima da cabeça da Yuki.
local function CriarPlacaNome(modelo, cabeca, nome, titulo)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlacaNome"
	gui.Adornee = cabeca
	gui.Size = UDim2.new(0, 220, 0, 50)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.AlwaysOnTop = true
	gui.Parent = modelo

	local textoNome = Instance.new("TextLabel")
	textoNome.Name = "Nome"
	textoNome.Size = UDim2.new(1, 0, 0.55, 0)
	textoNome.Position = UDim2.new(0, 0, 0, 0)
	textoNome.BackgroundTransparency = 1
	textoNome.Font = Enum.Font.GothamBold
	textoNome.TextSize = 18
	textoNome.TextColor3 = Color3.fromRGB(255, 150, 220)
	textoNome.TextStrokeTransparency = 0.5
	textoNome.Text = nome
	textoNome.Parent = gui

	local textoTitulo = Instance.new("TextLabel")
	textoTitulo.Name = "Titulo"
	textoTitulo.Size = UDim2.new(1, 0, 0.45, 0)
	textoTitulo.Position = UDim2.new(0, 0, 0.55, 0)
	textoTitulo.BackgroundTransparency = 1
	textoTitulo.Font = Enum.Font.Gotham
	textoTitulo.TextSize = 14
	textoTitulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	textoTitulo.TextStrokeTransparency = 0.5
	textoTitulo.Text = titulo
	textoTitulo.Parent = gui
end

-- Devolve o CFrame base da barraca: posição (45, 0, 20) com a frente
-- (-Z local) apontando para o centro da praça (0, 0, 0).
local function ObterBaseBarraca()
	local direcaoPraca = Vector3.new(-POSICAO_BARRACA.X, 0, -POSICAO_BARRACA.Z)
	local rotY = math.deg(math.atan2(-direcaoPraca.X, -direcaoPraca.Z))
	return CFrame.new(POSICAO_BARRACA) * CFrame.Angles(0, math.rad(rotY), 0)
end

-- Cria a Yuki e a barraca. A barraca fica virada para o centro da praça.
local function CriarYukiEBarraca()
	local base = ObterBaseBarraca()

	local pasta = Instance.new("Folder")
	pasta.Name = "LojaCosmeticos"
	pasta.Parent = Workspace

	-- Barraca: balcão, dois postes, telhado rosa e placa.
	CriarParteBarraca(pasta, "Balcao", Vector3.new(4, 2, 1), Color3.fromRGB(150, 90, 50), base, Vector3.new(0, 1, -2.5), Enum.Material.Wood)
	CriarParteBarraca(pasta, "PosteEsquerdo", Vector3.new(0.4, 5, 0.4), Color3.fromRGB(120, 70, 40), base, Vector3.new(-2.2, 2.5, -2.5), Enum.Material.Wood)
	CriarParteBarraca(pasta, "PosteDireito", Vector3.new(0.4, 5, 0.4), Color3.fromRGB(120, 70, 40), base, Vector3.new(2.2, 2.5, -2.5), Enum.Material.Wood)
	CriarParteBarraca(pasta, "Telhado", Vector3.new(6, 0.3, 4), Color3.fromRGB(255, 120, 180), base, Vector3.new(0, 5.2, -1.5), Enum.Material.SmoothPlastic)

	-- Placa "LOJA DE COSMÉTICOS" na frente do telhado.
	local placa = CriarParteBarraca(pasta, "Placa", Vector3.new(5, 1.2, 0.2), Color3.fromRGB(60, 30, 60), base, Vector3.new(0, 4.2, -3.4), Enum.Material.SmoothPlastic)
	local guiPlaca = Instance.new("SurfaceGui")
	guiPlaca.Name = "GuiPlaca"
	guiPlaca.Face = Enum.NormalId.Front
	guiPlaca.Parent = placa
	local textoPlaca = Instance.new("TextLabel")
	textoPlaca.Name = "TextoPlaca"
	textoPlaca.Size = UDim2.new(1, 0, 1, 0)
	textoPlaca.BackgroundTransparency = 1
	textoPlaca.Font = Enum.Font.GothamBold
	textoPlaca.TextSize = 28
	textoPlaca.TextColor3 = Color3.fromRGB(255, 150, 220)
	textoPlaca.TextWrapped = true
	textoPlaca.Text = "LOJA DE COSMÉTICOS"
	textoPlaca.Parent = guiPlaca

	-- Yuki: corpo estilo R6, atrás do balcão, com um laço rosa na cabeça.
	local modelo = Instance.new("Model")
	modelo.Name = "Yuki, a Estilista"

	local raiz = CriarParteBarraca(modelo, "HumanoidRootPart", Vector3.new(2, 2, 1), Color3.fromRGB(255, 150, 200), base, Vector3.new(0, 3, 0))
	modelo.PrimaryPart = raiz
	CriarParteBarraca(modelo, "Torso", Vector3.new(2, 2, 1), Color3.fromRGB(255, 150, 200), base, Vector3.new(0, 4, 0))
	local cabeca = CriarParteBarraca(modelo, "Head", Vector3.new(1.4, 1.2, 1.2), Color3.fromRGB(255, 220, 180), base, Vector3.new(0, 5.6, 0))
	CriarParteBarraca(modelo, "Left Arm", Vector3.new(1, 2, 1), Color3.fromRGB(255, 150, 200), base, Vector3.new(-1.5, 4, 0))
	CriarParteBarraca(modelo, "Right Arm", Vector3.new(1, 2, 1), Color3.fromRGB(255, 150, 200), base, Vector3.new(1.5, 4, 0))
	CriarParteBarraca(modelo, "Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(90, 60, 140), base, Vector3.new(-0.5, 2, 0))
	CriarParteBarraca(modelo, "Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(90, 60, 140), base, Vector3.new(0.5, 2, 0))
	-- Laço rosa na cabeça, para reconhecer a Yuki de longe.
	CriarParteBarraca(modelo, "LacoEsquerdo", Vector3.new(0.5, 0.5, 0.2), Color3.fromRGB(255, 60, 140), base, Vector3.new(-0.5, 6.2, -0.2))
	CriarParteBarraca(modelo, "LacoDireito", Vector3.new(0.5, 0.5, 0.2), Color3.fromRGB(255, 60, 140), base, Vector3.new(0.5, 6.2, -0.2))
	CriarParteBarraca(modelo, "LacoMeio", Vector3.new(0.3, 0.3, 0.25), Color3.fromRGB(220, 30, 110), base, Vector3.new(0, 6.2, -0.2))

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = "Yuki, a Estilista"
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = modelo

	CriarPlacaNome(modelo, cabeca, "Yuki", "a Estilista")

	-- ProximityPrompt: o cliente abre a loja de cosméticos pelo atributo Tipo.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptYuki"
	prompt.ActionText = "Ver cosméticos"
	prompt.ObjectText = "Yuki, a Estilista"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Tipo", "Cosmeticos")
	prompt:SetAttribute("NPCId", "Yuki")
	prompt.Parent = raiz

	modelo.Parent = Workspace
	return modelo
end

-- ============================================================================
-- Vitrine: 3 manequins com os cosméticos mais raros, perto da loja
-- ============================================================================

-- Os 3 cosméticos mais raros do catálogo, na ordem da vitrine
-- (Mítico primeiro, depois os dois Lendários mais visíveis).
local VITRINE_COSMETICOS = { "coroa_rei", "asas_anjo", "armadura_dourada" }

-- Cria um manequim simples (sem Humanoid) vestindo um cosmético.
-- As partes são ancoradas, como as da Yuki; o cosmético é preso com
-- Welds pelo mesmo ConstruirCosmetico usado nos jogadores.
local function CriarManequim(pasta, nome, cframeBase, deslocamento, cosmeticoId)
	local modelo = Instance.new("Model")
	modelo.Name = nome

	CriarParteBarraca(modelo, "HumanoidRootPart", Vector3.new(2, 2, 1), Color3.fromRGB(70, 70, 80), cframeBase, deslocamento + Vector3.new(0, 3, 0))
	CriarParteBarraca(modelo, "Torso", Vector3.new(2, 2, 1), Color3.fromRGB(70, 70, 80), cframeBase, deslocamento + Vector3.new(0, 4, 0))
	CriarParteBarraca(modelo, "Head", Vector3.new(1.4, 1.2, 1.2), Color3.fromRGB(220, 200, 180), cframeBase, deslocamento + Vector3.new(0, 5.6, 0))
	CriarParteBarraca(modelo, "Left Arm", Vector3.new(1, 2, 1), Color3.fromRGB(70, 70, 80), cframeBase, deslocamento + Vector3.new(-1.5, 4, 0))
	CriarParteBarraca(modelo, "Right Arm", Vector3.new(1, 2, 1), Color3.fromRGB(70, 70, 80), cframeBase, deslocamento + Vector3.new(1.5, 4, 0))
	CriarParteBarraca(modelo, "Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(50, 50, 60), cframeBase, deslocamento + Vector3.new(-0.5, 2, 0))
	CriarParteBarraca(modelo, "Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(50, 50, 60), cframeBase, deslocamento + Vector3.new(0.5, 2, 0))

	modelo.Parent = pasta

	local cosmetico = Cosmeticos.Buscar(cosmeticoId)
	if cosmetico then
		pcall(ConstruirCosmetico, modelo, cosmetico)
	end
	return modelo
end

-- Cria a vitrine: 3 manequins em frente à barraca, com uma placa
-- "✨ VITRINE — OS MAIS RAROS" acima deles.
local function CriarVitrine()
	local pasta = Workspace:FindFirstChild("LojaCosmeticos")
	if not pasta then
		pasta = Instance.new("Folder")
		pasta.Name = "LojaCosmeticos"
		pasta.Parent = Workspace
	end

	local base = ObterBaseBarraca()

	-- Plataforma da vitrine, em frente à barraca.
	CriarParteBarraca(pasta, "PlataformaVitrine", Vector3.new(12, 0.5, 3), Color3.fromRGB(90, 60, 110), base, Vector3.new(0, 0.25, -5.5), Enum.Material.Slate)

	-- Os 3 manequins, lado a lado sobre a plataforma.
	local deslocamentos = {
		Vector3.new(-4, 0, -5.5),
		Vector3.new(0, 0, -5.5),
		Vector3.new(4, 0, -5.5),
	}
	for indice, cosmeticoId in ipairs(VITRINE_COSMETICOS) do
		CriarManequim(pasta, "ManequimVitrine" .. tostring(indice), base, deslocamentos[indice], cosmeticoId)
	end

	-- Placa da vitrine, acima dos manequins.
	local placa = CriarParteBarraca(pasta, "PlacaVitrine", Vector3.new(9, 1.2, 0.2), Color3.fromRGB(60, 30, 60), base, Vector3.new(0, 7, -5.5), Enum.Material.SmoothPlastic)
	local guiPlaca = Instance.new("SurfaceGui")
	guiPlaca.Name = "GuiPlacaVitrine"
	guiPlaca.Face = Enum.NormalId.Front
	guiPlaca.Parent = placa
	local textoPlaca = Instance.new("TextLabel")
	textoPlaca.Name = "TextoPlacaVitrine"
	textoPlaca.Size = UDim2.new(1, 0, 1, 0)
	textoPlaca.BackgroundTransparency = 1
	textoPlaca.Font = Enum.Font.GothamBold
	textoPlaca.TextSize = 26
	textoPlaca.TextColor3 = Color3.fromRGB(255, 210, 60)
	textoPlaca.TextWrapped = true
	textoPlaca.Text = "✨ VITRINE — OS MAIS RAROS"
	textoPlaca.Parent = guiPlaca
end

-- ============================================================================
-- Inicialização
-- ============================================================================

local iniciado = false

-- Inicializa o serviço: carrega o RerollService e registra os produtos
-- Robux dos cosméticos, cria os remotes, cria a Yuki com a barraca e
-- conecta o reaplicar dos cosméticos equipados ao entrar/respawnar.
-- "remotes" é opcional: sem ele, o serviço procura a pasta
-- ReplicatedStorage/Remotes sozinho.
function CosmeticoService.Init(remotes)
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
		warn("[CosmeticoService] RerollService não encontrado; produtos Robux não serão registrados.")
	end

	-- Registra os produtos Robux dos cosméticos no RerollService. Hoje
	-- todos os ProdutoId estão em 0, então nada é registrado: a venda por
	-- Robux segue desligada até os IDs serem configurados no catálogo.
	if RerollService then
		for _, cosmetico in ipairs(Cosmeticos.Lista) do
			if cosmetico.ProdutoId and cosmetico.ProdutoId > 0 then
				local idCosmetico = cosmetico.Id
				local idProduto = cosmetico.ProdutoId
				local registrado = RerollService.RegistrarProduto(idProduto, function(jogador, receiptInfo)
					return ConcederCosmeticoPorUserId(receiptInfo.PlayerId, idCosmetico)
				end)
				if not registrado then
					warn("[CosmeticoService] Não foi possível registrar o produto " .. tostring(idProduto) .. " (" .. idCosmetico .. ").")
				end
			end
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

	local function ObterOuCriarRemote(nome)
		local remote = pastaRemotes:FindFirstChild(nome)
		if not remote then
			remote = Instance.new("RemoteFunction")
			remote.Name = nome
			remote.Parent = pastaRemotes
		end
		return remote
	end

	ObterOuCriarRemote("RF_ComprarCosmetico").OnServerInvoke = function(player, cosmeticoId)
		return ComprarCosmetico(player, cosmeticoId)
	end
	ObterOuCriarRemote("RF_ComprarCosmeticoRobux").OnServerInvoke = function(player, cosmeticoId)
		return ComprarCosmeticoRobux(player, cosmeticoId)
	end
	ObterOuCriarRemote("RF_EquiparCosmetico").OnServerInvoke = function(player, cosmeticoId)
		return EquiparCosmetico(player, cosmeticoId)
	end
	ObterOuCriarRemote("RF_DesequiparCosmetico").OnServerInvoke = function(player, cosmeticoId)
		return DesequiparCosmetico(player, cosmeticoId)
	end
	ObterOuCriarRemote("RF_TestarCosmetico").OnServerInvoke = function(player, cosmeticoId)
		return TestarCosmetico(player, cosmeticoId)
	end
	ObterOuCriarRemote("RF_ObterCosmeticos").OnServerInvoke = function(player)
		return ObterCosmeticos(player)
	end

	-- Cria a Yuki e a barraca (se já existir uma, não duplica).
	if not Workspace:FindFirstChild("LojaCosmeticos") then
		local ok, erro = pcall(CriarYukiEBarraca)
		if not ok then
			warn("[CosmeticoService] Falha ao criar a Yuki e a barraca: " .. tostring(erro))
		end
	end

	-- Cria a vitrine com os 3 manequins (se ainda não existir).
	local pastaLoja = Workspace:FindFirstChild("LojaCosmeticos")
	if not pastaLoja or not pastaLoja:FindFirstChild("PlacaVitrine") then
		local ok, erro = pcall(CriarVitrine)
		if not ok then
			warn("[CosmeticoService] Falha ao criar a vitrine: " .. tostring(erro))
		end
	end

	-- Reaplica os cosméticos equipados quando o personagem nasce.
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.spawn(AplicarEquipados, player)
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		player.CharacterAdded:Connect(function()
			task.spawn(AplicarEquipados, player)
		end)
		task.spawn(AplicarEquipados, player)
	end

	print("[CosmeticoService] Loja de cosméticos pronta: 16 cosméticos, Yuki na praça, vitrine com os mais raros e destaques rotativos a cada 6 horas.")
end

return CosmeticoService
