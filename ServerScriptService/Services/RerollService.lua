-- Local no Studio: ServerScriptService/Services/RerollService.lua
-- O que faz: centraliza a lógica do reroll PAGO da Roleta do Destino
-- ("Nova Chance na Roleta") e o registro central de produtos Robux do
-- jogo (reroll e cosméticos). É também o único lugar que define
-- MarketplaceService.ProcessReceipt, para não haver dois ProcessReceipt
-- competindo no jogo.
--
-- ============================================================================
-- ATENÇÃO: A VENDA ESTÁ DESATIVADA
-- ============================================================================
-- PRODUTO_NOVA_CHANCE_ID está em 0, que significa "produto não
-- configurado". Enquanto ele for 0:
--   - SolicitarCompraReroll NÃO abre nenhuma compra e devolve a mensagem
--     "🚧 Em breve! A Nova Chance na Roleta chega em breve.";
--   - RF_UsarNovaChance devolve a mesma mensagem, sem consumir nada e
--     sem sortear nada;
--   - nenhum Robux é cobrado de ninguém.
-- Para ATIVAR a venda depois, crie o Developer Product "Nova Chance na
-- Roleta" no Creator Dashboard, copie o ID do produto e cole em
-- PRODUTO_NOVA_CHANCE_ID abaixo. O passo a passo exato está em
-- hidden_files/notas-monetizacao.md.
-- O sorteio inicial do jogo continua único e gratuito: nada aqui rola a
-- roleta de graça, e o reroll só existe quando o jogador tem uma chance
-- comprada guardada.
--
-- COMO FUNCIONA (quando ativado):
-- 1. O jogador compra o produto no Creator Dashboard (99 Robux sugeridos).
-- 2. O Roblox chama ProcessReceipt; o serviço concede 1 chance ao jogador
--    (DataStore "RerollChances_v1", com fallback em memória).
-- 3. Um dia, a interface vai chamar RF_UsarNovaChance, que consome 1
--    chance e sorteia um novo destino (raridade por peso, classe
--    disponível, atributos com variação de +-10% vezes o multiplicador
--    da raridade e Poder calculado igual ao do jogo).
-- HOJE nenhuma interface chama RF_UsarNovaChance: o recurso existe, mas
-- está dormente. O botão da interface só mostra "em breve".

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Raridades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Raridades"))
local Classes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))

local RerollService = {}

-- ============================================================================
-- Configuração (mudar aqui para ativar a venda — ver notas-monetizacao.md)
-- ============================================================================

-- ID do Developer Product "Nova Chance na Roleta" no Creator Dashboard.
-- 0 = produto NÃO configurado = venda DESATIVADA.
local PRODUTO_NOVA_CHANCE_ID = 0

-- Preço sugerido em Robux para o produto (só vale depois de configurar
-- o ID acima; o preço real é o que for definido no Creator Dashboard).
local PRECO_ROBUX_SUGERIDO = 99

-- Nome do produto, como ele aparece no Creator Dashboard e na loja.
local NOME_PRODUTO = "Nova Chance na Roleta"

-- Expõe a configuração para outros serviços lerem (sem poder mudar).
RerollService.PRODUTO_NOVA_CHANCE_ID = PRODUTO_NOVA_CHANCE_ID
RerollService.PRECO_ROBUX_SUGERIDO = PRECO_ROBUX_SUGERIDO
RerollService.NOME_PRODUTO = NOME_PRODUTO

-- Mensagem padrão enquanto a venda está desativada.
local MENSAGEM_EM_BREVE = "🚧 Em breve! A Nova Chance na Roleta chega em breve."

-- ============================================================================
-- Chances de reroll (DataStore próprio + fallback em memória)
-- ============================================================================

local NOME_DATASTORE_CHANCES = "RerollChances_v1"

local datastoreChances = nil
local datastoreChancesOk, datastoreChancesErro = pcall(function()
	datastoreChances = DataStoreService:GetDataStore(NOME_DATASTORE_CHANCES)
end)
if not datastoreChancesOk then
	warn("[RerollService] Não foi possível abrir o DataStore de chances, usando memória: " .. tostring(datastoreChancesErro))
end

-- Reserva em memória por UserId (usada quando o DataStore falha ou no Studio).
local MemoriaChances = {}

local function ChaveChances(userId)
	return "jogador_" .. tostring(userId)
end

-- Lê quantas chances o jogador tem (0 se nunca comprou nenhuma).
local function ObterChancesPorUserId(userId)
	if MemoriaChances[userId] ~= nil then
		return MemoriaChances[userId]
	end
	local chances = 0
	if datastoreChances then
		local ok, resultado = pcall(function()
			return datastoreChances:GetAsync(ChaveChances(userId))
		end)
		if ok and type(resultado) == "number" then
			chances = resultado
		elseif not ok then
			warn("[RerollService] Falha ao ler chances do jogador " .. tostring(userId) .. ": " .. tostring(resultado))
		end
	end
	MemoriaChances[userId] = chances
	return chances
end

-- Grava quantas chances o jogador tem (DataStore + memória).
local function DefinirChancesPorUserId(userId, quantidade)
	quantidade = math.max(0, math.floor(quantidade))
	MemoriaChances[userId] = quantidade
	if datastoreChances then
		local ok, erro = pcall(function()
			datastoreChances:SetAsync(ChaveChances(userId), quantidade)
		end)
		if not ok then
			warn("[RerollService] Falha ao salvar chances do jogador " .. tostring(userId) .. ": " .. tostring(erro))
			return false
		end
	end
	return true
end

-- Soma chances ao jogador (usado quando a compra é confirmada).
-- Devolve o total de chances depois de somar.
local function ConcederChancePorUserId(userId, quantidade)
	quantidade = quantidade or 1
	if type(quantidade) ~= "number" or quantidade <= 0 then
		return ObterChancesPorUserId(userId)
	end
	local total = ObterChancesPorUserId(userId) + math.floor(quantidade)
	DefinirChancesPorUserId(userId, total)
	return total
end

-- Devolve quantas chances de reroll o jogador tem.
function RerollService.ObterChances(player)
	return ObterChancesPorUserId(player.UserId)
end

-- Concede chances de reroll ao jogador (só o servidor chama).
function RerollService.ConcederChance(player, quantidade)
	return ConcederChancePorUserId(player.UserId, quantidade)
end

-- ============================================================================
-- Registro central de produtos Robux
-- ============================================================================

-- Produtos registrados: [productId] = funcaoAoComprar(player, receiptInfo).
-- A função deve devolver true quando a entrega foi feita, ou false quando
-- ainda não foi possível entregar (o ProcessReceipt devolve
-- NotProcessedYet e o Roblox tenta de novo depois).
local ProdutosRegistrados = {}

-- Registra um produto Robux com a função que entrega o que foi comprado.
-- Usado pelo CosmeticoService para os cosméticos de Robux. Devolve true
-- quando o registro foi feito. ProdutoId inválido (0 ou negativo) não
-- registra nada: é assim que os produtos ainda não configurados ficam
-- de fora do ProcessReceipt.
function RerollService.RegistrarProduto(productId, funcaoAoComprar)
	if type(productId) ~= "number" or productId <= 0 then
		return false
	end
	if type(funcaoAoComprar) ~= "function" then
		return false
	end
	ProdutosRegistrados[productId] = funcaoAoComprar
	return true
end

-- Devolve a função registrada para um produto, ou nil.
function RerollService.ObterProdutoRegistrado(productId)
	return ProdutosRegistrados[productId]
end

-- ============================================================================
-- Compra da Nova Chance
-- ============================================================================

-- Abre a janela de compra do produto "Nova Chance na Roleta".
-- Se o produto não está configurado (ID 0), devolve "em breve" sem
-- chamar nada. Devolve {Sucesso, Mensagem}.
function RerollService.SolicitarCompraReroll(player)
	if PRODUTO_NOVA_CHANCE_ID == 0 then
		return { Sucesso = false, Mensagem = MENSAGEM_EM_BREVE }
	end
	local ok, erro = pcall(function()
		MarketplaceService:PromptProductPurchase(player, PRODUTO_NOVA_CHANCE_ID)
	end)
	if not ok then
		warn("[RerollService] Falha ao abrir a compra para " .. player.Name .. ": " .. tostring(erro))
		return { Sucesso = false, Mensagem = "Não foi possível abrir a compra. Tente de novo." }
	end
	return { Sucesso = true, Mensagem = "Abrindo a compra da Nova Chance..." }
end

-- ============================================================================
-- Sorteio local do reroll (não depende do RouletteService)
-- ============================================================================

-- Sorteia um atributo base com variação de +-10% e aplica o multiplicador
-- da raridade. Mesma fórmula do sorteio inicial do jogo.
local function SortearAtributoLocal(valorBase, multiplicador)
	local variacao = 0.9 + math.random() * 0.2
	return Util.Arredondar(valorBase * variacao * multiplicador)
end

-- Sorteia um destino novo (raridade, classe, atributos e Poder) SEM
-- checar chances e SEM gravar nada no jogador. É a lógica pura do
-- sorteio, igual à do sorteio inicial: raridade por peso, classe
-- disponível para a raridade, atributos com variação e Poder calculado
-- com Classes.CalcularPoder. Devolve {Raridade, Classe, Atributos, Poder}
-- ou nil quando não há classe disponível.
local function SortearDestinoLocal()
	local raridade = Raridades.SortearRaridade()

	local disponiveis = Classes.ClassesDisponiveis(raridade.Nome)
	if #disponiveis == 0 then
		return nil
	end
	local classe = disponiveis[math.random(1, #disponiveis)]

	local base = classe.AtributosBase
	local atributos = {
		Vida = SortearAtributoLocal(base.Vida, raridade.Multiplicador),
		Mana = SortearAtributoLocal(base.Mana, raridade.Multiplicador),
		Dano = SortearAtributoLocal(base.Dano, raridade.Multiplicador),
		Defesa = SortearAtributoLocal(base.Defesa, raridade.Multiplicador),
		Velocidade = SortearAtributoLocal(base.Velocidade, raridade.Multiplicador),
		Sorte = SortearAtributoLocal(base.Sorte, raridade.Multiplicador),
	}
	atributos.VidaMax = atributos.Vida
	atributos.ManaMax = atributos.Mana

	local poder = Classes.CalcularPoder(atributos)

	return {
		Raridade = raridade.Nome,
		Classe = classe.Nome,
		Atributos = atributos,
		Poder = poder,
	}
end

-- Usa 1 chance de reroll e sorteia um novo destino para o jogador.
-- Enquanto o produto não está configurado (ID 0) ou o jogador não tem
-- chances, devolve {Sucesso = false, Mensagem = "🚧 Em breve!..."} sem
-- consumir nada. Em caso de sucesso devolve
-- {Sucesso = true, Raridade, Classe, Atributos, Poder}.
-- ATENÇÃO: este remote existe para o futuro e NENHUMA interface do jogo
-- o chama hoje. O destino sorteado aqui é apenas devolvido; aplicar o
-- novo destino aos dados do jogador (trocar Raridade/Classe/Atributos/
-- Poder e reaplicar o visual da classe) faz parte do trabalho de
-- ativação, quando a interface do reroll for ligada (ver
-- hidden_files/notas-monetizacao.md).
local function UsarNovaChance(player)
	if PRODUTO_NOVA_CHANCE_ID == 0 then
		return { Sucesso = false, Mensagem = MENSAGEM_EM_BREVE }
	end

	local userId = player.UserId
	local chances = ObterChancesPorUserId(userId)
	if chances <= 0 then
		return { Sucesso = false, Mensagem = MENSAGEM_EM_BREVE }
	end

	local destino = SortearDestinoLocal()
	if not destino then
		return { Sucesso = false, Mensagem = "Não foi possível sortear um novo destino. Tente de novo." }
	end

	-- A chance só é consumida depois do sorteio dar certo.
	DefinirChancesPorUserId(userId, chances - 1)

	return {
		Sucesso = true,
		Raridade = destino.Raridade,
		Classe = destino.Classe,
		Atributos = destino.Atributos,
		Poder = destino.Poder,
	}
end

-- ============================================================================
-- ProcessReceipt (definido UMA única vez, no Init)
-- ============================================================================

-- Processa o recibo de uma compra Robux. O produto da Nova Chance concede
-- 1 chance ao jogador. Produtos registrados (cosméticos) são despachados
-- para a função registrada. Produtos desconhecidos devolvem
-- NotProcessedYet, para o Roblox tentar entregar de novo depois.
local function ProcessarRecibo(receiptInfo)
	local productId = receiptInfo.ProductId
	local userId = receiptInfo.PlayerId

	-- Nova Chance na Roleta: concede 1 chance (vale mesmo se o jogador
	-- já saiu do jogo, pois a chance é guardada por UserId).
	if productId == PRODUTO_NOVA_CHANCE_ID and PRODUTO_NOVA_CHANCE_ID ~= 0 then
		ConcederChancePorUserId(userId, 1)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Cosméticos e outros produtos registrados.
	local funcaoAoComprar = ProdutosRegistrados[productId]
	if funcaoAoComprar then
		local player = Players:GetPlayerByUserId(userId)
		local ok, entregue = pcall(funcaoAoComprar, player, receiptInfo)
		if ok and entregue then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if not ok then
			warn("[RerollService] Erro ao entregar o produto " .. tostring(productId) .. ": " .. tostring(entregue))
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Produto desconhecido: não é nosso, deixa o Roblox tentar de novo.
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- ============================================================================
-- Inicialização
-- ============================================================================

local processReceiptDefinido = false

-- Inicializa o serviço: cria os remotes RF_UsarNovaChance e
-- RF_SolicitarCompraReroll (se ainda não existirem) e define o
-- ProcessReceipt UMA única vez. "remotes" é opcional: sem ele, o serviço
-- procura a pasta ReplicatedStorage/Remotes sozinho.
function RerollService.Init(remotes)
	local pastaRemotes = remotes
	if not pastaRemotes then
		pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		if not pastaRemotes then
			pastaRemotes = Instance.new("Folder")
			pastaRemotes.Name = "Remotes"
			pastaRemotes.Parent = ReplicatedStorage
		end
	end

	local rfUsar = pastaRemotes:FindFirstChild("RF_UsarNovaChance")
	if not rfUsar then
		rfUsar = Instance.new("RemoteFunction")
		rfUsar.Name = "RF_UsarNovaChance"
		rfUsar.Parent = pastaRemotes
	end
	rfUsar.OnServerInvoke = function(player)
		return UsarNovaChance(player)
	end

	local rfSolicitar = pastaRemotes:FindFirstChild("RF_SolicitarCompraReroll")
	if not rfSolicitar then
		rfSolicitar = Instance.new("RemoteFunction")
		rfSolicitar.Name = "RF_SolicitarCompraReroll"
		rfSolicitar.Parent = pastaRemotes
	end
	rfSolicitar.OnServerInvoke = function(player)
		return RerollService.SolicitarCompraReroll(player)
	end

	-- O ProcessReceipt só pode ser definido uma vez por servidor.
	if not processReceiptDefinido then
		processReceiptDefinido = true
		local ok, erro = pcall(function()
			MarketplaceService.ProcessReceipt = function(receiptInfo)
				return ProcessarRecibo(receiptInfo)
			end
		end)
		if not ok then
			warn("[RerollService] Não foi possível definir o ProcessReceipt: " .. tostring(erro))
		end
	end

	if PRODUTO_NOVA_CHANCE_ID == 0 then
		print("[RerollService] Nova Chance DESATIVADA (PRODUTO_NOVA_CHANCE_ID = 0). Ver hidden_files/notas-monetizacao.md para ativar.")
	else
		print("[RerollService] Nova Chance ativa: produto " .. tostring(PRODUTO_NOVA_CHANCE_ID) .. " (" .. tostring(PRECO_ROBUX_SUGERIDO) .. " Robux sugeridos).")
	end
end

return RerollService
