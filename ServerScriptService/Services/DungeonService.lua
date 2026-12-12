-- DungeonService.lua
-- Onde vai no Studio: ServerScriptService/Services/DungeonService.lua (ModuleScript)
-- O que faz: gerencia as 4 dungeons do jogo. RF_EntrarDungeon checa o nível
-- mínimo, teleporta o jogador para a arena (y=500), inicia 3 ondas de
-- inimigos (2, 3 e 4) e depois o chefe. Ao derrotar o chefe, dá loot (ouro +
-- item sorteado por raridade + item garantido do loot do chefe), marca a
-- dungeon como concluída e teleporta o jogador de volta à praça.
-- RF_SairDungeon volta à praça. Se o jogador morrer na dungeon, ele volta
-- à praça e a dungeon reinicia.
-- Os inimigos e chefes seguem ReplicatedStorage/Shared/Inimigos.lua
-- (BuscarInimigo / BuscarChefe); sem o módulo, vale a tabela local.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local DungeonService = {}

local Remotes = nil
local DataService = nil
local DadosLocais = {}

-- Praça central, para onde o jogador volta ao sair ou morrer na dungeon.
local POSICAO_PRACA = Vector3.new(0, 10, 0)

-- AntiCheatService é carregado com preguiça (FindFirstChild + pcall),
-- para o DungeonService não depender dele na hora de carregar: se ele
-- não existir, as recompensas são normais e o jogo não quebra.
local antiCheatServiceCache = nil

local function ObterAntiCheatService()
	if not antiCheatServiceCache then
		local modulo = script.Parent:FindFirstChild("AntiCheatService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				antiCheatServiceCache = servico
			end
		end
	end
	return antiCheatServiceCache
end

-- Devolve true quando o jogador está marcado (shadowban): não ganha
-- XP, ouro nem itens.
local function JogadorMarcado(player)
	local servico = ObterAntiCheatService()
	if servico and servico.EstaMarcado then
		local ok, resultado = pcall(servico.EstaMarcado, player)
		return ok and resultado == true
	end
	return false
end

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
-- Eventos entre serviços (o EventoAbate vive no ServerStorage, criado pelo Main)
-- ============================================================================

local function ObterEventoAbate()
	local evento = ServerStorage:FindFirstChild("EventoAbate")
	if evento ~= nil then
		return evento
	end
	return ServerScriptService:FindFirstChild("EventoAbate")
end

-- Avisa o QuestService que o jogador obteve um item (ex.: escama de dragão).
local function AvisarColeta(player, itemId)
	local evento = ServerScriptService:FindFirstChild("EventoColeta")
	if evento ~= nil and evento:IsA("BindableEvent") then
		pcall(function()
			evento:Fire(player, itemId)
		end)
	end
end

-- Avisa o QuestService (e o CombatService, se escutar) que um inimigo morreu.
-- O progresso de quest é limitado ao necessário, então um aviso duplicado
-- (CombatService + DungeonService) não conta duas vezes.
local function AvisarAbate(player, inimigoId)
	local evento = ObterEventoAbate()
	if evento ~= nil and evento:IsA("BindableEvent") then
		pcall(function()
			evento:Fire(player, inimigoId)
		end)
	end
end

-- Avisa o QuestService que o jogador concluiu uma dungeon.
local function AvisarDungeonConcluida(player, dungeonId)
	local evento = ServerScriptService:FindFirstChild("EventoDungeonConcluida")
	if evento ~= nil and evento:IsA("BindableEvent") then
		pcall(function()
			evento:Fire(player, dungeonId)
		end)
	end
end

-- ============================================================================
-- Catálogo de itens (nomes de segurança, usados se o módulo Itens não existir)
-- Espelha ReplicatedStorage/Shared/Itens.lua.
-- ============================================================================

local NOMES_ITENS = {
	espada_madeira = "Espada de Madeira",
	espada_ferro = "Espada de Ferro",
	espada_aco = "Espada de Aço",
	espada_dragao = "Espada de Dragão",
	cajado_aprendiz = "Cajado de Aprendiz",
	cajado_arcano = "Cajado Arcano",
	cajado_ancestral = "Cajado Ancestral",
	arco_curto = "Arco Curto",
	arco_longo = "Arco Longo",
	arco_tempestade = "Arco da Tempestade",
	adagas_sombra = "Adagas Sombrias",
	adagas_veneno = "Adagas de Veneno",
	martelo_sagrado = "Martelo Sagrado",
	martelo_justica = "Martelo da Justiça",
	foice_alma = "Foice da Alma",
	foice_morte = "Foice da Morte",
	varinha_natureza = "Varinha da Natureza",
	varinha_druida = "Varinha do Druida Ancião",
	machado_guerra = "Machado de Guerra",
	machado_berserker = "Machado do Berserker",
	armadura_couro = "Armadura de Couro",
	armadura_ferro = "Armadura de Ferro",
	manto_magico = "Manto Mágico",
	manto_arcano = "Manto Arcano",
	armadura_dragao = "Armadura de Dragão",
	armadura_sombra = "Armadura Sombria",
	pocao_vida = "Poção de Vida",
	pocao_vida_grande = "Poção de Vida Grande",
	pocao_mana = "Poção de Mana",
	pocao_mana_grande = "Poção de Mana Grande",
	pocao_forca = "Poção de Força",
	anel_forca = "Anel de Força",
	anel_sorte = "Anel da Sorte",
	amuleto_vida = "Amuleto da Vida",
	amuleto_mana = "Amuleto de Mana",
	erva_cura = "Erva de Cura",
	cristal_gelo = "Cristal de Gelo",
	escama_dragao = "Escama de Dragão",
	minerio_ferro = "Minério de Ferro",
	essencia_sombra = "Essência Sombria",
}

local ItensModulo = nil
local TentouCarregarItens = false

local function NomeDoItem(itemId)
	if NOMES_ITENS[itemId] ~= nil then
		return NOMES_ITENS[itemId]
	end
	if not TentouCarregarItens then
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
	end
	if ItensModulo ~= nil then
		if type(ItensModulo.BuscarPorId) == "function" then
			local ok, item = pcall(ItensModulo.BuscarPorId, itemId)
			if ok and type(item) == "table" then
				return item.Nome or item.nome or itemId
			end
		end
		if type(ItensModulo.PorId) == "table" and type(ItensModulo.PorId[itemId]) == "table" then
			return ItensModulo.PorId[itemId].Nome or ItensModulo.PorId[itemId].nome or itemId
		end
	end
	return itemId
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

-- ============================================================================
-- Definição das dungeons e dos inimigos
-- ============================================================================

local DUNGEONS = {
	caverna = {
		Nome = "Caverna dos Goblins",
		NivelMinimo = 5,
		ChefeId = "rei_goblin",
		ChefeNome = "Rei Goblin",
		Inimigos = {"slime_verde", "lobo_cinzento"},
		Multiplicador = 1,
		OuroMin = 200,
		OuroMax = 400,
		ItemGarantido = "espada_aco",
	},
	templo = {
		Nome = "Templo Perdido",
		NivelMinimo = 10,
		ChefeId = "guardiao_templo",
		ChefeNome = "Guardião do Templo",
		Inimigos = {"mumia", "escorpiao"},
		Multiplicador = 1.5,
		OuroMin = 400,
		OuroMax = 700,
		ItemGarantido = "anel_forca",
	},
	castelo = {
		Nome = "Castelo Sombrio",
		NivelMinimo = 15,
		ChefeId = "rei_sombrio",
		ChefeNome = "Rei Sombrio",
		Inimigos = {"morto_vivo", "bruxa_pantano"},
		Multiplicador = 2,
		OuroMin = 700,
		OuroMax = 1200,
		ItemGarantido = "manto_magico",
	},
	dragao = {
		Nome = "Covil do Dragão",
		NivelMinimo = 20,
		ChefeId = "dragao_anciao",
		ChefeNome = "Dragão Ancião",
		Inimigos = {"demonio_lava", "golem_magma"},
		Multiplicador = 3,
		OuroMin = 1200,
		OuroMax = 2000,
		ItemGarantido = "armadura_dragao",
	},
}

-- Posição reserva das arenas (y=500), usada se o pad do WorldBuilder não existir.
-- Espelha as arenas reais: caverna (0,500,0), templo (300,500,0),
-- castelo (0,500,300) e dragão (300,500,300).
local ARENAS_RESERVA = {
	caverna = Vector3.new(0, 500, 0),
	templo = Vector3.new(300, 500, 0),
	castelo = Vector3.new(0, 500, 300),
	dragao = Vector3.new(300, 500, 300),
}

-- Estatísticas de segurança dos inimigos, usadas se o módulo Inimigos não existir.
-- Espelha ReplicatedStorage/Shared/Inimigos.lua (mesmos ids, vida, dano e cor).
local TABELA_INIMIGOS = {
	slime_verde = {Nome = "Slime Verde", Vida = 30, Dano = 5, Velocidade = 10, Cor = Color3.fromRGB(80, 200, 80)},
	lobo_cinzento = {Nome = "Lobo Cinzento", Vida = 50, Dano = 9, Velocidade = 13, Cor = Color3.fromRGB(140, 140, 140)},
	escorpiao = {Nome = "Escorpião", Vida = 90, Dano = 14, Velocidade = 12, Cor = Color3.fromRGB(200, 160, 60)},
	mumia = {Nome = "Múmia", Vida = 130, Dano = 18, Velocidade = 11, Cor = Color3.fromRGB(220, 200, 150)},
	golem_gelo = {Nome = "Golem de Gelo", Vida = 200, Dano = 24, Velocidade = 10, Cor = Color3.fromRGB(160, 210, 240)},
	lobo_branco = {Nome = "Lobo Branco", Vida = 180, Dano = 28, Velocidade = 13, Cor = Color3.fromRGB(240, 240, 245)},
	morto_vivo = {Nome = "Morto-vivo", Vida = 280, Dano = 34, Velocidade = 11, Cor = Color3.fromRGB(100, 140, 90)},
	bruxa_pantano = {Nome = "Bruxa do Pântano", Vida = 320, Dano = 40, Velocidade = 12, Cor = Color3.fromRGB(120, 60, 160)},
	demonio_lava = {Nome = "Demônio de Lava", Vida = 450, Dano = 50, Velocidade = 12, Cor = Color3.fromRGB(220, 60, 30)},
	golem_magma = {Nome = "Golem de Magma", Vida = 550, Dano = 58, Velocidade = 10, Cor = Color3.fromRGB(180, 50, 20)},
	rei_goblin = {Nome = "Rei Goblin", Vida = 400, Dano = 25, Velocidade = 12, Cor = Color3.fromRGB(60, 160, 60)},
	guardiao_templo = {Nome = "Guardião do Templo", Vida = 800, Dano = 40, Velocidade = 11, Cor = Color3.fromRGB(200, 170, 90)},
	rei_sombrio = {Nome = "Rei Sombrio", Vida = 1500, Dano = 60, Velocidade = 12, Cor = Color3.fromRGB(60, 30, 90)},
	dragao_anciao = {Nome = "Dragão Ancião", Vida = 3000, Dano = 90, Velocidade = 10, Cor = Color3.fromRGB(200, 40, 40)},
}

local InimigosModulo = nil
local TentouCarregarInimigos = false

-- Devolve as estatísticas de um inimigo (ou chefe), do módulo Inimigos ou da tabela local.
-- O módulo real usa Inimigos.BuscarInimigo(id), Inimigos.BuscarChefe(id),
-- Inimigos.Lista[id] e Inimigos.Chefes[id].
local function ObterInimigo(inimigoId)
	if not TentouCarregarInimigos then
		TentouCarregarInimigos = true
		local pasta = ReplicatedStorage:FindFirstChild("Shared")
		if pasta ~= nil then
			local modulo = pasta:FindFirstChild("Inimigos")
			if modulo ~= nil then
				local ok, resultado = pcall(require, modulo)
				if ok then
					InimigosModulo = resultado
				end
			end
		end
	end
	if InimigosModulo ~= nil then
		if type(InimigosModulo.BuscarInimigo) == "function" then
			local ok, inimigo = pcall(InimigosModulo.BuscarInimigo, inimigoId)
			if ok and type(inimigo) == "table" then
				return inimigo
			end
		end
		if type(InimigosModulo.BuscarChefe) == "function" then
			local ok, chefe = pcall(InimigosModulo.BuscarChefe, inimigoId)
			if ok and type(chefe) == "table" then
				return chefe
			end
		end
		if type(InimigosModulo.Lista) == "table" and type(InimigosModulo.Lista[inimigoId]) == "table" then
			return InimigosModulo.Lista[inimigoId]
		end
		if type(InimigosModulo.Chefes) == "table" and type(InimigosModulo.Chefes[inimigoId]) == "table" then
			return InimigosModulo.Chefes[inimigoId]
		end
		if type(InimigosModulo.ObterInimigo) == "function" then
			local ok, inimigo = pcall(InimigosModulo.ObterInimigo, inimigoId)
			if ok and type(inimigo) == "table" then
				return inimigo
			end
		end
		if type(InimigosModulo[inimigoId]) == "table" then
			return InimigosModulo[inimigoId]
		end
	end
	return TABELA_INIMIGOS[inimigoId]
end

-- Devolve a lista de itens que o chefe pode dropar (campo Loot do módulo Inimigos).
local function ObterLootChefe(chefeId)
	local chefe = ObterInimigo(chefeId)
	if chefe ~= nil and type(chefe.Loot) == "table" and #chefe.Loot > 0 then
		return chefe.Loot
	end
	return nil
end

-- ============================================================================
-- Loot por raridade (ids e raridades seguem Itens.lua: Comum, Incomum,
-- Raro, Epico e Lendario, sem acento)
-- ============================================================================

local LOOT_POR_RARIDADE = {
	Comum = {"espada_madeira", "cajado_aprendiz", "arco_curto", "armadura_couro", "pocao_vida", "pocao_mana", "erva_cura", "minerio_ferro"},
	Incomum = {"espada_ferro", "armadura_ferro", "pocao_vida_grande", "pocao_mana_grande", "anel_forca", "amuleto_mana"},
	Raro = {"espada_aco", "cajado_arcano", "arco_longo", "adagas_sombra", "martelo_sagrado", "foice_alma", "varinha_natureza", "machado_guerra", "manto_magico", "pocao_forca", "anel_sorte", "cristal_gelo", "essencia_sombra"},
	Epico = {"cajado_ancestral", "arco_tempestade", "adagas_veneno", "martelo_justica", "varinha_druida", "manto_arcano", "armadura_sombra", "escama_dragao"},
	Lendario = {"espada_dragao", "foice_morte", "machado_berserker", "armadura_dragao"},
}

-- Pesos do sorteio de raridade do loot (soma 100).
local PESOS_RARIDADE = {
	{ Raridade = "Comum", Peso = 50 },
	{ Raridade = "Incomum", Peso = 25 },
	{ Raridade = "Raro", Peso = 15 },
	{ Raridade = "Epico", Peso = 7 },
	{ Raridade = "Lendario", Peso = 3 },
}

local function SortearItemPorRaridade()
	local sorteio = math.random(1, 100)
	local acumulado = 0
	local raridadeEscolhida = "Comum"
	for _, entrada in ipairs(PESOS_RARIDADE) do
		acumulado = acumulado + entrada.Peso
		if sorteio <= acumulado then
			raridadeEscolhida = entrada.Raridade
			break
		end
	end
	local lista = LOOT_POR_RARIDADE[raridadeEscolhida]
	local itemId = lista[math.random(1, #lista)]
	return itemId, raridadeEscolhida
end

-- ============================================================================
-- Estado das dungeons (um por jogador)
-- ============================================================================

local EstadoDungeon = {}

local function TeleportarPara(player, posicao)
	local personagem = player.Character
	if personagem == nil then
		return false
	end
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if raiz == nil then
		return false
	end
	personagem:PivotTo(CFrame.new(posicao))
	return true
end

local function ObterPosicaoArena(dungeonId, tipoPad, indiceOnda)
	local nomePad = ""
	if tipoPad == "chefe" then
		nomePad = "SpawnChefe_" .. dungeonId
	else
		nomePad = "SpawnOnda_" .. dungeonId .. "_" .. tostring(indiceOnda)
	end
	local pad = Workspace:FindFirstChild(nomePad, true)
	if pad ~= nil and pad:IsA("BasePart") then
		return pad.Position
	end
	local base = ARENAS_RESERVA[dungeonId] or Vector3.new(0, 500, 0)
	if tipoPad == "chefe" then
		return base
	end
	return base + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
end

-- ============================================================================
-- Criação de inimigos
-- ============================================================================

local function CriarPlacaNome(cabeca, nome)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlacaNome"
	gui.Size = UDim2.new(0, 160, 0, 30)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = false
	gui.Parent = cabeca
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = "Nome"
	rotulo.Size = UDim2.new(1, 0, 1, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.GothamBold
	rotulo.TextSize = 18
	rotulo.TextColor3 = Color3.fromRGB(255, 80, 80)
	rotulo.TextStrokeTransparency = 0
	rotulo.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	rotulo.Text = nome
	rotulo.Parent = gui
end

local function CriarInimigo(inimigoId, posicao, multiplicador, dono)
	local base = ObterInimigo(inimigoId)
	if base == nil then
		return nil
	end
	local vida = math.floor((base.Vida or base.vida or 50) * multiplicador)
	local dano = math.floor((base.Dano or base.dano or 8) * multiplicador)
	local velocidade = base.Velocidade or base.velocidade or 12
	local nome = base.Nome or base.nome or inimigoId
	local cor = base.Cor or base.cor or Color3.fromRGB(150, 0, 0)
	local ehChefe = (inimigoId == "rei_goblin" or inimigoId == "guardiao_templo" or inimigoId == "rei_sombrio" or inimigoId == "dragao_anciao")

	local modelo = Instance.new("Model")
	modelo.Name = nome
	modelo:SetAttribute("InimigoId", inimigoId)
	modelo:SetAttribute("Dono", dono.UserId)
	modelo:SetAttribute("Dano", dano)

	local raiz = Instance.new("Part")
	raiz.Name = "HumanoidRootPart"
	raiz.Size = Vector3.new(2, 2, 1)
	raiz.Position = posicao + Vector3.new(0, 3, 0)
	raiz.Color = cor
	raiz.Material = Enum.Material.SmoothPlastic
	raiz.Anchored = false
	raiz.CanCollide = true
	raiz.Parent = modelo
	modelo.PrimaryPart = raiz

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Position = posicao + Vector3.new(0, 4, 0)
	torso.Color = cor
	torso.Material = Enum.Material.SmoothPlastic
	torso.Anchored = false
	torso.CanCollide = false
	torso.Parent = modelo

	local cabeca = Instance.new("Part")
	cabeca.Name = "Head"
	cabeca.Size = Vector3.new(1.4, 1.2, 1.2)
	cabeca.Position = posicao + Vector3.new(0, 5.6, 0)
	cabeca.Color = cor
	cabeca.Material = Enum.Material.SmoothPlastic
	cabeca.Anchored = false
	cabeca.CanCollide = false
	cabeca.Parent = modelo

	-- Junta as partes com soldas para o corpo não desmontar.
	local function Soldar(parteA, parteB, deslocamento)
		local solda = Instance.new("Weld")
		solda.Part0 = parteA
		solda.Part1 = parteB
		solda.C0 = CFrame.new(deslocamento)
		solda.Parent = parteA
	end
	Soldar(raiz, torso, Vector3.new(0, 1, 0))
	Soldar(torso, cabeca, Vector3.new(0, 1.6, 0))

	-- Chefes são maiores.
	if ehChefe then
		modelo:SetAttribute("Chefe", true)
		local escala = 1.6
		raiz.Size = raiz.Size * escala
		torso.Size = torso.Size * escala
		cabeca.Size = cabeca.Size * escala
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = nome
	humanoid.MaxHealth = vida
	humanoid.Health = vida
	humanoid.WalkSpeed = velocidade
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOnTop
	humanoid.Parent = modelo

	CriarPlacaNome(cabeca, nome)

	modelo.Parent = Workspace
	return modelo, humanoid
end

-- IA simples: o inimigo anda até o jogador e bate quando chega perto.
local function IniciarIA(inimigo, humanoid, dono, dungeonId)
	task.spawn(function()
		local ultimoAtaque = 0
		while humanoid.Health > 0 and inimigo.Parent ~= nil do
			local estado = EstadoDungeon[dono]
			if estado == nil or estado.DungeonId ~= dungeonId or not estado.Ativa then
				break
			end
			local personagem = dono.Character
			local alvo = nil
			if personagem ~= nil then
				alvo = personagem:FindFirstChild("HumanoidRootPart")
			end
			if alvo ~= nil then
				local distancia = (alvo.Position - inimigo.PrimaryPart.Position).Magnitude
				if distancia > 4 then
					humanoid:MoveTo(alvo.Position)
				else
					local agora = tick()
					if agora - ultimoAtaque >= 1.2 then
						ultimoAtaque = agora
						local alvoHumanoide = personagem:FindFirstChildOfClass("Humanoid")
						if alvoHumanoide ~= nil and alvoHumanoide.Health > 0 then
							alvoHumanoide:TakeDamage(inimigo:GetAttribute("Dano") or 10)
						end
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

-- ============================================================================
-- Ondas e chefe
-- ============================================================================

local TAMANHOS_ONDA = {2, 3, 4}

local function LimparInimigos(estado)
	for _, inimigo in ipairs(estado.Inimigos) do
		if inimigo ~= nil and inimigo.Parent ~= nil then
			inimigo:Destroy()
		end
	end
	estado.Inimigos = {}
	estado.Vivos = 0
end

local function DarLootChefe(player, dungeonId)
	local def = DUNGEONS[dungeonId]
	local dados = ObterDados(player)
	-- Shadowban (AntiCheatService): jogador marcado vence a dungeon,
	-- mas não recebe ouro nem itens do chefe.
	local marcado = JogadorMarcado(player)
	local ouro = 0
	if not marcado then
		ouro = math.random(def.OuroMin, def.OuroMax)
		dados.Ouro = dados.Ouro + ouro
	end

	local itemSorteado, raridade = SortearItemPorRaridade()
	if not marcado then
		AdicionarItem(dados, itemSorteado, 1)
		AvisarColeta(player, itemSorteado)
	end

	-- Item garantido: sorteado da lista de loot do chefe (Inimigos.Chefes[id].Loot);
	-- se o módulo não existir, usa o item garantido da tabela da dungeon.
	local itemGarantido = def.ItemGarantido
	local lootChefe = ObterLootChefe(def.ChefeId)
	if lootChefe ~= nil then
		itemGarantido = lootChefe[math.random(1, #lootChefe)]
	end
	if not marcado then
		AdicionarItem(dados, itemGarantido, 1)
		AvisarColeta(player, itemGarantido)
	end

	-- No Covil do Dragão, o chefe também deixa 2 escamas de dragão.
	if dungeonId == "dragao" and not marcado then
		AdicionarItem(dados, "escama_dragao", 2)
		AvisarColeta(player, "escama_dragao")
		AvisarColeta(player, "escama_dragao")
	end

	local jaTem = false
	for _, id in ipairs(dados.DungeonsConcluidas) do
		if id == dungeonId then
			jaTem = true
			break
		end
	end
	if not jaTem then
		table.insert(dados.DungeonsConcluidas, dungeonId)
	end

	EnviarDados(player)
	Notificar(player, "Você derrotou o " .. def.ChefeNome .. "! Loot: " .. tostring(ouro) .. " de ouro, " .. NomeDoItem(itemSorteado) .. " (" .. raridade .. ") e " .. NomeDoItem(itemGarantido) .. "!")
	AvisarDungeonConcluida(player, dungeonId)
end

local function IniciarOnda(player, estado, numeroOnda)
	local def = DUNGEONS[estado.DungeonId]
	estado.Onda = numeroOnda
	estado.Vivos = 0
	local quantidade = TAMANHOS_ONDA[numeroOnda]
	for i = 1, quantidade do
		local tipoId = def.Inimigos[((i - 1) % #def.Inimigos) + 1]
		local posicao = ObterPosicaoArena(estado.DungeonId, "onda", numeroOnda)
		posicao = posicao + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
		local modelo, humanoid = CriarInimigo(tipoId, posicao, def.Multiplicador, player)
		if modelo ~= nil then
			table.insert(estado.Inimigos, modelo)
			estado.Vivos = estado.Vivos + 1
			IniciarIA(modelo, humanoid, player, estado.DungeonId)
			humanoid.Died:Connect(function()
				DungeonService.RegistrarMorteInimigo(player, modelo, tipoId, false)
			end)
		end
	end
	Notificar(player, def.Nome .. " — Onda " .. tostring(numeroOnda) .. " de 3! Derrote " .. tostring(quantidade) .. " inimigos!")
end

local function IniciarChefe(player, estado)
	local def = DUNGEONS[estado.DungeonId]
	estado.Onda = 4
	estado.Vivos = 0
	local posicao = ObterPosicaoArena(estado.DungeonId, "chefe", 0)
	local modelo, humanoid = CriarInimigo(def.ChefeId, posicao, 1, player)
	if modelo ~= nil then
		table.insert(estado.Inimigos, modelo)
		estado.Vivos = 1
		estado.Chefe = modelo
		IniciarIA(modelo, humanoid, player, estado.DungeonId)
		humanoid.Died:Connect(function()
			DungeonService.RegistrarMorteInimigo(player, modelo, def.ChefeId, true)
		end)
		Notificar(player, "O " .. def.ChefeNome .. " apareceu! Derrote-o para vencer a dungeon!")
	else
		warn("[DungeonService] Falha ao criar o chefe " .. def.ChefeId)
		DungeonService.FinalizarDungeon(player, false, "O chefe não pôde ser criado.")
	end
end

-- Chamado quando um inimigo da dungeon morre (via Humanoid.Died).
function DungeonService.RegistrarMorteInimigo(player, modelo, inimigoId, ehChefe)
	local estado = EstadoDungeon[player]
	if estado == nil or not estado.Ativa then
		return
	end
	-- Avisa o QuestService para contar abate/chefe e drops (escamas, ervas).
	AvisarAbate(player, inimigoId)
	estado.Vivos = estado.Vivos - 1
	if estado.Vivos < 0 then
		estado.Vivos = 0
	end
	task.delay(1, function()
		if modelo ~= nil and modelo.Parent ~= nil then
			modelo:Destroy()
		end
	end)
	if ehChefe then
		estado.Chefe = nil
		DarLootChefe(player, estado.DungeonId)
		DungeonService.FinalizarDungeon(player, true, "Você venceu a " .. DUNGEONS[estado.DungeonId].Nome .. "!")
		return
	end
	if estado.Vivos <= 0 then
		if estado.Onda < 3 then
			task.wait(2)
			local estadoAtual = EstadoDungeon[player]
			if estadoAtual ~= nil and estadoAtual.Ativa and estadoAtual == estado then
				IniciarOnda(player, estado, estado.Onda + 1)
			end
		else
			task.wait(2)
			local estadoAtual = EstadoDungeon[player]
			if estadoAtual ~= nil and estadoAtual.Ativa and estadoAtual == estado then
				IniciarChefe(player, estado)
			end
		end
	end
end

-- ============================================================================
-- Entrar, sair e finalizar
-- ============================================================================

function DungeonService.EntrarDungeon(player, dungeonId)
	if type(dungeonId) ~= "string" then
		return {Sucesso = false, Mensagem = "Dungeon inválida."}
	end
	local def = DUNGEONS[dungeonId]
	if def == nil then
		return {Sucesso = false, Mensagem = "Essa dungeon não existe."}
	end
	if EstadoDungeon[player] ~= nil and EstadoDungeon[player].Ativa then
		return {Sucesso = false, Mensagem = "Você já está dentro de uma dungeon. Saia dela primeiro."}
	end
	local dados = ObterDados(player)
	if dados.Nivel < def.NivelMinimo then
		return {Sucesso = false, Mensagem = "Você precisa do nível " .. tostring(def.NivelMinimo) .. " para entrar na " .. def.Nome .. ". Seu nível: " .. tostring(dados.Nivel) .. "."}
	end
	local personagem = player.Character
	if personagem == nil then
		return {Sucesso = false, Mensagem = "Seu personagem não está pronto. Tente de novo."}
	end
	local posicaoChefe = ObterPosicaoArena(dungeonId, "chefe", 0)
	local posicaoEntrada = posicaoChefe + Vector3.new(0, 5, 12)
	EstadoDungeon[player] = {
		DungeonId = dungeonId,
		Onda = 0,
		Vivos = 0,
		Chefe = nil,
		Ativa = true,
		Inimigos = {},
	}
	if not TeleportarPara(player, posicaoEntrada) then
		EstadoDungeon[player] = nil
		return {Sucesso = false, Mensagem = "Não foi possível teleportar você para a dungeon."}
	end
	-- Atributo que o cliente lê para mostrar o botão "Sair da dungeon".
	player:SetAttribute("NaDungeon", dungeonId)
	Notificar(player, "Você entrou na " .. def.Nome .. "! Prepare-se para a primeira onda...")
	task.delay(2, function()
		local estado = EstadoDungeon[player]
		if estado ~= nil and estado.Ativa and estado.DungeonId == dungeonId then
			IniciarOnda(player, estado, 1)
		end
	end)
	return {Sucesso = true, Mensagem = "Você entrou na " .. def.Nome .. "!"}
end

function DungeonService.SairDungeon(player)
	local estado = EstadoDungeon[player]
	if estado == nil or not estado.Ativa then
		player:SetAttribute("NaDungeon", nil)
		TeleportarPara(player, POSICAO_PRACA)
		return {Sucesso = true, Mensagem = "Você voltou à praça."}
	end
	LimparInimigos(estado)
	estado.Ativa = false
	EstadoDungeon[player] = nil
	player:SetAttribute("NaDungeon", nil)
	TeleportarPara(player, POSICAO_PRACA)
	Notificar(player, "Você saiu da dungeon e voltou à praça.")
	return {Sucesso = true, Mensagem = "Você saiu da dungeon e voltou à praça."}
end

-- Finaliza a dungeon (vitória ou falha): limpa inimigos e volta à praça.
function DungeonService.FinalizarDungeon(player, venceu, mensagem)
	local estado = EstadoDungeon[player]
	if estado ~= nil then
		LimparInimigos(estado)
		estado.Ativa = false
		EstadoDungeon[player] = nil
	end
	player:SetAttribute("NaDungeon", nil)
	TeleportarPara(player, POSICAO_PRACA)
	if mensagem ~= nil and mensagem ~= "" then
		Notificar(player, mensagem)
	end
	if venceu then
		EnviarDados(player)
	end
	return {Sucesso = venceu, Mensagem = mensagem or ""}
end

-- Se o jogador morrer dentro da dungeon, ele volta à praça e a dungeon reinicia.
local function ObservarMorte(player)
	player.CharacterAdded:Connect(function(personagem)
		local humanoid = personagem:WaitForChild("Humanoid", 10)
		if humanoid == nil then
			return
		end
		humanoid.Died:Connect(function()
			local estado = EstadoDungeon[player]
			if estado ~= nil and estado.Ativa then
				Notificar(player, "Você caiu na dungeon... Voltando à praça.")
				task.spawn(function()
					player.CharacterAdded:Wait()
					task.wait(0.5)
					DungeonService.FinalizarDungeon(player, false, "Você caiu na dungeon e voltou à praça.")
				end)
			end
		end)
	end)
end

-- Devolve a lista de dungeons com nível mínimo e se o jogador já concluiu.
function DungeonService.ObterDungeons(player)
	local dados = ObterDados(player)
	local lista = {}
	for dungeonId, def in pairs(DUNGEONS) do
		local concluida = false
		for _, id in ipairs(dados.DungeonsConcluidas) do
			if id == dungeonId then
				concluida = true
				break
			end
		end
		table.insert(lista, {
			Id = dungeonId,
			Nome = def.Nome,
			NivelMinimo = def.NivelMinimo,
			ChefeNome = def.ChefeNome,
			Concluida = concluida,
		})
	end
	return lista
end

-- ============================================================================
-- Inicialização
-- ============================================================================

function DungeonService.Init(remotes, dataService)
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

	-- BindableEvent para avisar o QuestService quando uma dungeon é concluída.
	if ServerScriptService:FindFirstChild("EventoDungeonConcluida") == nil then
		local eventoDungeon = Instance.new("BindableEvent")
		eventoDungeon.Name = "EventoDungeonConcluida"
		eventoDungeon.Parent = ServerScriptService
	end

	for _, player in ipairs(Players:GetPlayers()) do
		ObservarMorte(player)
	end
	Players.PlayerAdded:Connect(function(player)
		ObservarMorte(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local estado = EstadoDungeon[player]
		if estado ~= nil then
			LimparInimigos(estado)
			EstadoDungeon[player] = nil
		end
	end)

	local rfEntrar = Remotes:FindFirstChild("RF_EntrarDungeon")
	if rfEntrar ~= nil and rfEntrar:IsA("RemoteFunction") then
		rfEntrar.OnServerInvoke = function(player, dungeonId)
			return DungeonService.EntrarDungeon(player, dungeonId)
		end
	end

	local rfSair = Remotes:FindFirstChild("RF_SairDungeon")
	if rfSair ~= nil and rfSair:IsA("RemoteFunction") then
		rfSair.OnServerInvoke = function(player)
			return DungeonService.SairDungeon(player)
		end
	end

	-- RF_ObterDungeons (extra, fora do contrato): o cliente precisa listar as
	-- dungeons, o nível mínimo e o que já foi concluído.
	local rfObter = Remotes:FindFirstChild("RF_ObterDungeons")
	if rfObter ~= nil and rfObter:IsA("RemoteFunction") then
		rfObter.OnServerInvoke = function(player)
			return DungeonService.ObterDungeons(player)
		end
	end

	-- Liga os prompts dos portais de dungeon criados pelo WorldBuilder
	-- (eles nascem com Enabled = false): o cliente chama
	-- RF_EntrarDungeon quando o jogador aciona o prompt no portal.
	for _, objeto in ipairs(Workspace:GetDescendants()) do
		if objeto:IsA("BasePart") and string.sub(objeto.Name, 1, 13) == "PortalDungeon" then
			local prompt = objeto:FindFirstChild("EntrarDungeon")
			if prompt ~= nil and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = true
			end
		end
	end
end

return DungeonService
