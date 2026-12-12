-- ShopService.lua
-- Onde vai no Studio: ServerScriptService/Services/ShopService.lua (ModuleScript)
-- O que faz: gerencia as 3 lojas do jogo (ferreiro, poções e geral), a venda
-- de itens do jogador (50% do preço, na loja geral) e as trocas do Zé do
-- Escambo. Conecta RF_ComprarItem, RF_VenderItem e RF_TrocarItem, e dispara
-- RE_AtualizarDados após cada operação.
-- Os ids de itens seguem ReplicatedStorage/Shared/Itens.lua (snake_case).
-- Como o cliente (ShopUI) usa ids em PascalCase e lojas com outros nomes,
-- este serviço normaliza os ids recebidos (ver NormalizarItemId e
-- ALIAS_LOJAS) para a compra/venda/troca funcionar dos dois lados.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopService = {}

local Remotes = nil
local DataService = nil
local DadosLocais = {}

-- ============================================================================
-- Acesso aos dados do jogador (com cópia local de segurança)
-- ============================================================================

local function CriarDadosPadrao()
	return {
		JaRolou = false,
		Raridade = "Comum",
		Classe = "Nenhuma",
		Atributos = {Vida = 100, VidaMax = 100, Mana = 50, ManaMax = 50, Dano = 10, Defesa = 0, Velocidade = 16, Sorte = 0},
		Poder = 0,
		Nivel = 1,
		XP = 0,
		Ouro = 100,
		Inventario = {},
		Equipado = {Arma = nil, Armadura = nil, Acessorio = nil},
		QuestsAtivas = {},
		QuestsConcluidas = {},
		DungeonsConcluidas = {},
	}
end

local function ObterDados(player)
	if DataService ~= nil then
		local metodos = {"ObterDados", "GetData", "Obter", "GetPlayerData"}
		for _, nome in ipairs(metodos) do
			local fn = DataService[nome]
			if type(fn) == "function" then
				-- Primeiro tenta a chamada simples (método definido com ".");
				-- depois a chamada com self (método definido com ":").
				local ok, dados = pcall(fn, player)
				if ok and type(dados) == "table" then
					return dados
				end
				local ok2, dados2 = pcall(fn, DataService, player)
				if ok2 and type(dados2) == "table" then
					return dados2
				end
			end
		end
	end
	local dados = DadosLocais[player]
	if dados == nil then
		dados = CriarDadosPadrao()
		DadosLocais[player] = dados
	end
	return dados
end

local function SalvarDados(player, dados)
	if DataService ~= nil then
		local metodos = {"SalvarDados", "SaveData", "Salvar", "SetData"}
		for _, nome in ipairs(metodos) do
			local fn = DataService[nome]
			if type(fn) == "function" then
				local ok, resultado = pcall(fn, player, dados)
				if ok and resultado then
					return true
				end
				local ok2, resultado2 = pcall(fn, DataService, player, dados)
				if ok2 and resultado2 then
					return true
				end
			end
		end
	end
	DadosLocais[player] = dados
	return true
end

local function EnviarDados(player)
	local dados = ObterDados(player)
	SalvarDados(player, dados)
	if Remotes ~= nil then
		local evento = Remotes:FindFirstChild("RE_AtualizarDados")
		if evento ~= nil then
			pcall(function()
				evento:FireClient(player, dados)
			end)
		end
	end
end

local function Notificar(player, texto)
	if Remotes ~= nil then
		local evento = Remotes:FindFirstChild("RE_Notificar")
		if evento ~= nil then
			pcall(function()
				evento:FireClient(player, texto)
			end)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	DadosLocais[player] = nil
end)

-- ============================================================================
-- Catálogo de itens (preços de segurança, usados se o módulo Itens não existir)
-- Espelha ReplicatedStorage/Shared/Itens.lua (mesmos ids, nomes e preços).
-- ============================================================================

local TABELA_ITENS = {
	espada_madeira = {Nome = "Espada de Madeira", Preco = 20, Raridade = "Comum"},
	espada_ferro = {Nome = "Espada de Ferro", Preco = 80, Raridade = "Incomum"},
	espada_aco = {Nome = "Espada de Aço", Preco = 200, Raridade = "Raro"},
	espada_dragao = {Nome = "Espada de Dragão", Preco = 1200, Raridade = "Lendario"},
	cajado_aprendiz = {Nome = "Cajado de Aprendiz", Preco = 25, Raridade = "Comum"},
	cajado_arcano = {Nome = "Cajado Arcano", Preco = 220, Raridade = "Raro"},
	cajado_ancestral = {Nome = "Cajado Ancestral", Preco = 600, Raridade = "Epico"},
	arco_curto = {Nome = "Arco Curto", Preco = 25, Raridade = "Comum"},
	arco_longo = {Nome = "Arco Longo", Preco = 210, Raridade = "Raro"},
	arco_tempestade = {Nome = "Arco da Tempestade", Preco = 650, Raridade = "Epico"},
	adagas_sombra = {Nome = "Adagas Sombrias", Preco = 230, Raridade = "Raro"},
	adagas_veneno = {Nome = "Adagas de Veneno", Preco = 620, Raridade = "Epico"},
	martelo_sagrado = {Nome = "Martelo Sagrado", Preco = 240, Raridade = "Raro"},
	martelo_justica = {Nome = "Martelo da Justiça", Preco = 680, Raridade = "Epico"},
	foice_alma = {Nome = "Foice da Alma", Preco = 230, Raridade = "Raro"},
	foice_morte = {Nome = "Foice da Morte", Preco = 1300, Raridade = "Lendario"},
	varinha_natureza = {Nome = "Varinha da Natureza", Preco = 210, Raridade = "Raro"},
	varinha_druida = {Nome = "Varinha do Druida Ancião", Preco = 640, Raridade = "Epico"},
	machado_guerra = {Nome = "Machado de Guerra", Preco = 250, Raridade = "Raro"},
	machado_berserker = {Nome = "Machado do Berserker", Preco = 1400, Raridade = "Lendario"},
	armadura_couro = {Nome = "Armadura de Couro", Preco = 30, Raridade = "Comum"},
	armadura_ferro = {Nome = "Armadura de Ferro", Preco = 100, Raridade = "Incomum"},
	manto_magico = {Nome = "Manto Mágico", Preco = 180, Raridade = "Raro"},
	manto_arcano = {Nome = "Manto Arcano", Preco = 550, Raridade = "Epico"},
	armadura_dragao = {Nome = "Armadura de Dragão", Preco = 1500, Raridade = "Lendario"},
	armadura_sombra = {Nome = "Armadura Sombria", Preco = 600, Raridade = "Epico"},
	pocao_vida = {Nome = "Poção de Vida", Preco = 15, Raridade = "Comum"},
	pocao_vida_grande = {Nome = "Poção de Vida Grande", Preco = 40, Raridade = "Incomum"},
	pocao_mana = {Nome = "Poção de Mana", Preco = 15, Raridade = "Comum"},
	pocao_mana_grande = {Nome = "Poção de Mana Grande", Preco = 40, Raridade = "Incomum"},
	pocao_forca = {Nome = "Poção de Força", Preco = 60, Raridade = "Raro"},
	anel_forca = {Nome = "Anel de Força", Preco = 90, Raridade = "Incomum"},
	anel_sorte = {Nome = "Anel da Sorte", Preco = 150, Raridade = "Raro"},
	amuleto_vida = {Nome = "Amuleto da Vida", Preco = 160, Raridade = "Raro"},
	amuleto_mana = {Nome = "Amuleto de Mana", Preco = 90, Raridade = "Incomum"},
	erva_cura = {Nome = "Erva de Cura", Preco = 5, Raridade = "Comum"},
	cristal_gelo = {Nome = "Cristal de Gelo", Preco = 50, Raridade = "Raro"},
	escama_dragao = {Nome = "Escama de Dragão", Preco = 200, Raridade = "Epico"},
	minerio_ferro = {Nome = "Minério de Ferro", Preco = 8, Raridade = "Comum"},
	essencia_sombra = {Nome = "Essência Sombria", Preco = 60, Raridade = "Raro"},
}

local ItensModulo = nil
local TentouCarregarItens = false

local function BuscarModuloItens()
	if TentouCarregarItens then
		return ItensModulo
	end
	TentouCarregarItens = true
	local pasta = ReplicatedStorage:FindFirstChild("Shared")
	if pasta ~= nil then
		local modulo = pasta:FindFirstChild("Itens")
		if modulo ~= nil then
			local ok, resultado = pcall(require, modulo)
			if ok then
				ItensModulo = resultado
			end
		end
	end
	return ItensModulo
end

-- Devolve a tabela do item (Nome, Preco, Raridade), do módulo Itens ou da tabela local.
-- O módulo real usa Itens.BuscarPorId(id) e Itens.PorId[id].
local function ObterItem(itemId)
	local modulo = BuscarModuloItens()
	if modulo ~= nil then
		if type(modulo.BuscarPorId) == "function" then
			local ok, item = pcall(modulo.BuscarPorId, itemId)
			if ok and type(item) == "table" then
				return item
			end
		end
		if type(modulo.ObterItem) == "function" then
			local ok, item = pcall(modulo.ObterItem, itemId)
			if ok and type(item) == "table" then
				return item
			end
		end
		if type(modulo.PorId) == "table" and type(modulo.PorId[itemId]) == "table" then
			return modulo.PorId[itemId]
		end
		if type(modulo[itemId]) == "table" then
			return modulo[itemId]
		end
		if type(modulo.Itens) == "table" and type(modulo.Itens[itemId]) == "table" then
			return modulo.Itens[itemId]
		end
	end
	return TABELA_ITENS[itemId]
end

local function NomeDoItem(itemId)
	local item = ObterItem(itemId)
	if item ~= nil then
		return item.Nome or item.nome or itemId
	end
	return itemId
end

local function PrecoDoItem(itemId)
	local item = ObterItem(itemId)
	if item ~= nil then
		return item.Preco or item.preco or 10
	end
	return 10
end

-- Preço de venda: metade do preço de compra (usa Itens.PrecoDeVenda se existir).
local function PrecoDeVendaDoItem(itemId)
	local modulo = BuscarModuloItens()
	if modulo ~= nil and type(modulo.PrecoDeVenda) == "function" then
		local ok, valor = pcall(modulo.PrecoDeVenda, itemId)
		if ok and type(valor) == "number" and valor >= 1 then
			return valor
		end
	end
	local valor = math.floor(PrecoDoItem(itemId) * 0.5)
	if valor < 1 then
		valor = 1
	end
	return valor
end

-- ============================================================================
-- Compatibilidade com o cliente (ShopUI usa ids em PascalCase)
-- ============================================================================

-- Converte ids do cliente (ex.: "EspadaFerro") para os ids do Itens.lua
-- (ex.: "espada_ferro"). Ids já em snake_case passam direto.
local ALIAS_ITENS = {
	EspadaFerro = "espada_ferro",
	EspadaAco = "espada_aco",
	ArcoCaca = "arco_curto",
	ArcoElfico = "arco_longo",
	CajadoAprendiz = "cajado_aprendiz",
	CajadoArcano = "cajado_arcano",
	AdagaSombra = "adagas_sombra",
	MachadoGuerra = "machado_guerra",
	ArmaduraCouro = "armadura_couro",
	ArmaduraFerro = "armadura_ferro",
	ArmaduraDragao = "armadura_dragao",
	MantoMago = "manto_magico",
	AnelSorte = "anel_sorte",
	AmuletoVida = "amuleto_vida",
	ColarMana = "amuleto_mana",
	PocaoVida = "pocao_vida",
	PocaoMana = "pocao_mana",
	PocaoGrandeVida = "pocao_vida_grande",
	ElixirPoder = "pocao_forca",
	BolsaEter = "essencia_sombra",
	EscamaDragao = "escama_dragao",
}

local function NormalizarItemId(itemId)
	if type(itemId) ~= "string" then
		return itemId
	end
	if ALIAS_ITENS[itemId] ~= nil then
		return ALIAS_ITENS[itemId]
	end
	return itemId
end

-- ============================================================================
-- Inventário
-- ============================================================================

local function ContarItem(dados, itemId)
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			return entrada.Qtd
		end
	end
	return 0
end

local function AdicionarItem(dados, itemId, qtd)
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + qtd
			return
		end
	end
	table.insert(dados.Inventario, {Id = itemId, Qtd = qtd})
end

-- Remove qtd do item. Devolve false se o jogador não tiver o suficiente.
local function RemoverItem(dados, itemId, qtd)
	for indice, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			if entrada.Qtd < qtd then
				return false
			end
			entrada.Qtd = entrada.Qtd - qtd
			if entrada.Qtd <= 0 then
				table.remove(dados.Inventario, indice)
			end
			return true
		end
	end
	return false
end

local function EstaEquipado(dados, itemId)
	if dados.Equipado == nil then
		return false
	end
	return dados.Equipado.Arma == itemId or dados.Equipado.Armadura == itemId or dados.Equipado.Acessorio == itemId
end

-- ============================================================================
-- Lojas e trocas
-- ============================================================================

local LOJAS = {
	ferreiro = {
		Nome = "Ferraria do Grom",
		Itens = {"espada_madeira", "espada_ferro", "espada_aco", "espada_dragao", "cajado_aprendiz", "cajado_arcano", "cajado_ancestral", "arco_curto", "arco_longo", "arco_tempestade", "adagas_sombra", "adagas_veneno", "martelo_sagrado", "martelo_justica", "foice_alma", "foice_morte", "varinha_natureza", "varinha_druida", "machado_guerra", "machado_berserker", "armadura_couro", "armadura_ferro", "manto_magico", "manto_arcano", "armadura_dragao", "armadura_sombra"},
	},
	pocoes = {
		Nome = "Poções da Lia",
		Itens = {"pocao_vida", "pocao_vida_grande", "pocao_mana", "pocao_mana_grande", "pocao_forca"},
	},
	geral = {
		Nome = "Mercado do Barto",
		Itens = {"erva_cura", "cristal_gelo", "escama_dragao", "minerio_ferro", "essencia_sombra", "pocao_vida", "pocao_mana", "anel_forca", "anel_sorte", "amuleto_vida", "amuleto_mana"},
	},
}

-- Nomes de loja usados pelo cliente (ShopUI) e o id interno correspondente.
local ALIAS_LOJAS = {
	Geral = "geral",
	Armas = "ferreiro",
	Armaduras = "ferreiro",
	Pocoes = "pocoes",
}

-- Ofertas de troca do Zé do Escambo. Custo é uma lista de {Id, Qtd}.
-- As trocas "troca_*" são as do contrato; "Troca1" a "Troca4" são as
-- ofertas que o cliente (ShopUI) mostra, com os itens reais equivalentes.
local TROCAS = {
	{
		Id = "troca_erva_pocao",
		Nome = "3 Ervas de Cura por 1 Poção de Vida",
		Custo = {{Id = "erva_cura", Qtd = 3}},
		Recebe = {Id = "pocao_vida", Qtd = 1},
	},
	{
		Id = "troca_minerio_espada",
		Nome = "5 Minérios de Ferro por 1 Espada de Aço",
		Custo = {{Id = "minerio_ferro", Qtd = 5}},
		Recebe = {Id = "espada_aco", Qtd = 1},
	},
	{
		Id = "troca_cristal_anel",
		Nome = "3 Cristais de Gelo por 1 Anel de Força",
		Custo = {{Id = "cristal_gelo", Qtd = 3}},
		Recebe = {Id = "anel_forca", Qtd = 1},
	},
	{
		Id = "troca_escama_armadura",
		Nome = "5 Escamas de Dragão por 1 Armadura de Dragão",
		Custo = {{Id = "escama_dragao", Qtd = 5}},
		Recebe = {Id = "armadura_dragao", Qtd = 1},
	},
	{
		Id = "troca_minerio_armadura",
		Nome = "10 Minérios de Ferro por 1 Armadura de Ferro",
		Custo = {{Id = "minerio_ferro", Qtd = 10}},
		Recebe = {Id = "armadura_ferro", Qtd = 1},
	},
	{
		Id = "Troca1",
		Nome = "3x Essência Sombria por 2x Poção de Vida Grande",
		Custo = {{Id = "essencia_sombra", Qtd = 3}},
		Recebe = {Id = "pocao_vida_grande", Qtd = 2},
	},
	{
		Id = "Troca2",
		Nome = "5x Poção de Vida por 1x Poção de Força",
		Custo = {{Id = "pocao_vida", Qtd = 5}},
		Recebe = {Id = "pocao_forca", Qtd = 1},
	},
	{
		Id = "Troca3",
		Nome = "1x Escama de Dragão por 1x Armadura de Dragão",
		Custo = {{Id = "escama_dragao", Qtd = 1}},
		Recebe = {Id = "armadura_dragao", Qtd = 1},
	},
	{
		Id = "Troca4",
		Nome = "2x Essência Sombria + 2x Poção de Mana por 1x Anel da Sorte",
		Custo = {{Id = "essencia_sombra", Qtd = 2}, {Id = "pocao_mana", Qtd = 2}},
		Recebe = {Id = "anel_sorte", Qtd = 1},
	},
}

local function ObterTroca(trocaId)
	for _, troca in ipairs(TROCAS) do
		if troca.Id == trocaId then
			return troca
		end
	end
	return nil
end

local function ResolverLoja(lojaId)
	if type(lojaId) ~= "string" then
		return nil
	end
	if LOJAS[lojaId] ~= nil then
		return LOJAS[lojaId]
	end
	local alias = ALIAS_LOJAS[lojaId]
	if alias ~= nil then
		return LOJAS[alias]
	end
	return nil
end

-- ============================================================================
-- Operações de loja
-- ============================================================================

function ShopService.ComprarItem(player, lojaId, itemId)
	if type(lojaId) ~= "string" or type(itemId) ~= "string" then
		return {Sucesso = false, Mensagem = "Loja ou item inválido."}
	end
	itemId = NormalizarItemId(itemId)
	local loja = ResolverLoja(lojaId)
	if loja == nil then
		return {Sucesso = false, Mensagem = "Essa loja não existe."}
	end
	local vende = false
	for _, id in ipairs(loja.Itens) do
		if id == itemId then
			vende = true
			break
		end
	end
	if not vende then
		return {Sucesso = false, Mensagem = "Essa loja não vende esse item."}
	end
	local preco = PrecoDoItem(itemId)
	local dados = ObterDados(player)
	if dados.Ouro < preco then
		return {Sucesso = false, Mensagem = "Você não tem ouro suficiente. Faltam " .. tostring(preco - dados.Ouro) .. " de ouro."}
	end
	dados.Ouro = dados.Ouro - preco
	AdicionarItem(dados, itemId, 1)
	EnviarDados(player)
	Notificar(player, "Você comprou " .. NomeDoItem(itemId) .. " por " .. tostring(preco) .. " de ouro!")
	return {Sucesso = true, Mensagem = "Você comprou " .. NomeDoItem(itemId) .. " por " .. tostring(preco) .. " de ouro!"}
end

function ShopService.VenderItem(player, itemId, qtd)
	if type(itemId) ~= "string" then
		return {Sucesso = false, Mensagem = "Item inválido."}
	end
	itemId = NormalizarItemId(itemId)
	qtd = tonumber(qtd) or 1
	qtd = math.floor(qtd)
	if qtd <= 0 then
		return {Sucesso = false, Mensagem = "Quantidade inválida."}
	end
	local dados = ObterDados(player)
	if ContarItem(dados, itemId) < qtd then
		return {Sucesso = false, Mensagem = "Você não tem " .. NomeDoItem(itemId) .. " suficiente para vender."}
	end
	if EstaEquipado(dados, itemId) then
		return {Sucesso = false, Mensagem = "Você não pode vender um item equipado. Desequipe-o primeiro."}
	end
	local precoUnitario = PrecoDeVendaDoItem(itemId)
	local total = precoUnitario * qtd
	RemoverItem(dados, itemId, qtd)
	dados.Ouro = dados.Ouro + total
	EnviarDados(player)
	Notificar(player, "Você vendeu " .. tostring(qtd) .. "x " .. NomeDoItem(itemId) .. " por " .. tostring(total) .. " de ouro!")
	return {Sucesso = true, Mensagem = "Você vendeu " .. tostring(qtd) .. "x " .. NomeDoItem(itemId) .. " por " .. tostring(total) .. " de ouro!"}
end

function ShopService.TrocarItem(player, trocaId)
	if type(trocaId) ~= "string" then
		return {Sucesso = false, Mensagem = "Troca inválida."}
	end
	local troca = ObterTroca(trocaId)
	if troca == nil then
		return {Sucesso = false, Mensagem = "Essa troca não existe."}
	end
	local dados = ObterDados(player)
	for _, custo in ipairs(troca.Custo) do
		if ContarItem(dados, custo.Id) < custo.Qtd then
			return {Sucesso = false, Mensagem = "Você precisa de " .. tostring(custo.Qtd) .. "x " .. NomeDoItem(custo.Id) .. " para essa troca."}
		end
	end
	for _, custo in ipairs(troca.Custo) do
		RemoverItem(dados, custo.Id, custo.Qtd)
	end
	AdicionarItem(dados, troca.Recebe.Id, troca.Recebe.Qtd)
	EnviarDados(player)
	Notificar(player, "Troca feita! Você recebeu " .. tostring(troca.Recebe.Qtd) .. "x " .. NomeDoItem(troca.Recebe.Id) .. ".")
	return {Sucesso = true, Mensagem = "Troca feita! Você recebeu " .. tostring(troca.Recebe.Qtd) .. "x " .. NomeDoItem(troca.Recebe.Id) .. "."}
end

-- Devolve a lista de itens de uma loja, com nome e preço, para o cliente montar a vitrine.
function ShopService.ObterLoja(lojaId)
	local loja = ResolverLoja(lojaId)
	if loja == nil then
		return nil
	end
	local itens = {}
	for _, itemId in ipairs(loja.Itens) do
		local item = ObterItem(itemId)
		table.insert(itens, {
			Id = itemId,
			Nome = NomeDoItem(itemId),
			Preco = PrecoDoItem(itemId),
			Raridade = (item ~= nil and (item.Raridade or item.raridade)) or "Comum",
		})
	end
	return {Id = lojaId, Nome = loja.Nome, Itens = itens}
end

function ShopService.ObterTodasLojas()
	local lista = {}
	for lojaId, _ in pairs(LOJAS) do
		table.insert(lista, ShopService.ObterLoja(lojaId))
	end
	return lista
end

function ShopService.ObterTrocas()
	return TROCAS
end

-- ============================================================================
-- Inicialização
-- ============================================================================

function ShopService.Init(remotes, dataService)
	Remotes = remotes
	DataService = dataService
	-- Se o Main chamar Init só com os remotes, busca o DataService vizinho.
	if DataService == nil then
		pcall(function()
			local modulo = script.Parent:FindFirstChild("DataService")
			if modulo ~= nil then
				DataService = require(modulo)
			end
		end)
	end

	local rfComprar = Remotes:FindFirstChild("RF_ComprarItem")
	if rfComprar ~= nil and rfComprar:IsA("RemoteFunction") then
		rfComprar.OnServerInvoke = function(player, lojaId, itemId)
			return ShopService.ComprarItem(player, lojaId, itemId)
		end
	end

	local rfVender = Remotes:FindFirstChild("RF_VenderItem")
	if rfVender ~= nil and rfVender:IsA("RemoteFunction") then
		rfVender.OnServerInvoke = function(player, itemId, qtd)
			return ShopService.VenderItem(player, itemId, qtd)
		end
	end

	local rfTrocar = Remotes:FindFirstChild("RF_TrocarItem")
	if rfTrocar ~= nil and rfTrocar:IsA("RemoteFunction") then
		rfTrocar.OnServerInvoke = function(player, trocaId)
			return ShopService.TrocarItem(player, trocaId)
		end
	end

	-- RF_ObterLoja (extra, fora do contrato): o cliente precisa ver o estoque
	-- antes de comprar. Sem lojaId, devolve todas as lojas.
	local rfObterLoja = Remotes:FindFirstChild("RF_ObterLoja")
	if rfObterLoja ~= nil and rfObterLoja:IsA("RemoteFunction") then
		rfObterLoja.OnServerInvoke = function(player, lojaId)
			if type(lojaId) == "string" and lojaId ~= "" then
				return ShopService.ObterLoja(lojaId)
			end
			return ShopService.ObterTodasLojas()
		end
	end

	-- RF_ObterTrocas (extra, fora do contrato): lista as ofertas do Zé.
	local rfObterTrocas = Remotes:FindFirstChild("RF_ObterTrocas")
	if rfObterTrocas ~= nil and rfObterTrocas:IsA("RemoteFunction") then
		rfObterTrocas.OnServerInvoke = function(player)
			return ShopService.ObterTrocas()
		end
	end
end

return ShopService
