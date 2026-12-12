-- Local no Studio: ReplicatedStorage/Shared/Balanceamento.lua
-- O que faz: o ÚNICO lugar com números de balanceamento do jogo.
-- Roleta, classes, itens, monstros, combate, economia e eventos leem
-- daqui. Para rebalancear o jogo, mexa SÓ neste arquivo: os outros
-- módulos (Raridades, Classes, Itens) leem estes números e mantêm os
-- nomes, os formatos e as funções públicas de sempre.
--
-- Regras deste arquivo:
-- * Só números e tabelas de configuração, mais 3 funções ajudantes
--   puras (sem acesso ao jogo). Nada aqui cria Instance nem mexe em dados.
-- * Sintaxe Lua 5.1 (sem anotações de tipo, sem +=, sem continue).
-- * Os valores de MONSTROS são números-ALVO por zona: os valores reais
--   ainda estão em Inimigos.lua e serão migrados para cá depois
--   (ver hidden_files/notas-balanceamento.md, seção de migração pendente).
-- * "Dragao" não é uma zona de mundo em Inimigos.lua: é a zona final
--   (Covil do Dragão, dungeon do Dragão Ancião). Itens Divinos e
--   Supremos pedem ZonaMinima "Dragao" e, na prática, desbloqueiam
--   pelo nível (30 e 40); o dia em que existir uma zona de mundo
--   "Dragao", a trava de zona passa a valer de verdade.

local Balanceamento = {}

-- =====================================================================
-- ROLETA — sorteio de raridade do personagem ao nascer.
-- Peso é a chance em 100 (a soma tem que dar 100). Multiplicador é
-- aplicado aos atributos base da classe sorteada (uma única vez).
-- As cores continuam em Raridades.lua (apresentação, não balanceamento).
-- =====================================================================
Balanceamento.ROLETA = {
	{ Nome = "Comum",    Peso = 50,  Multiplicador = 1.0 },
	{ Nome = "Incomum",  Peso = 25,  Multiplicador = 1.25 },
	{ Nome = "Raro",     Peso = 15,  Multiplicador = 1.6 },
	{ Nome = "Epico",    Peso = 7,   Multiplicador = 2.1 },
	{ Nome = "Lendario", Peso = 2.5, Multiplicador = 2.8 },
	{ Nome = "Mitico",   Peso = 0.5, Multiplicador = 4.0 },
}

-- =====================================================================
-- CLASSES — atributos base de cada classe (nível 1, raridade Comum) e
-- quanto cada atributo cresce por nível. Os valores atuais são os
-- mesmos que já estavam em Classes.lua; só mudaram de lugar.
-- CrescimentoPorNivel é o bônus SOMADO ao subir de nível (ver
-- CombatService.GanharXP): hoje é fixo, sem multiplicar pela raridade.
-- =====================================================================
Balanceamento.CLASSES = {
	AtributosBase = {
		Guerreiro = { Vida = 120, Mana = 40,  Dano = 18, Defesa = 12, Velocidade = 10, Sorte = 5 },
		Mago      = { Vida = 70,  Mana = 120, Dano = 26, Defesa = 5,  Velocidade = 9,  Sorte = 8 },
		Arqueiro  = { Vida = 85,  Mana = 60,  Dano = 22, Defesa = 7,  Velocidade = 16, Sorte = 10 },
		Assassino = { Vida = 80,  Mana = 70,  Dano = 28, Defesa = 6,  Velocidade = 20, Sorte = 14 },
		Paladino  = { Vida = 130, Mana = 80,  Dano = 16, Defesa = 14, Velocidade = 8,  Sorte = 6 },
		Necromante = { Vida = 75, Mana = 130, Dano = 24, Defesa = 6,  Velocidade = 8,  Sorte = 9 },
		Druida    = { Vida = 95,  Mana = 110, Dano = 18, Defesa = 9,  Velocidade = 10, Sorte = 12 },
		Berserker = { Vida = 140, Mana = 30,  Dano = 30, Defesa = 8,  Velocidade = 12, Sorte = 4 },
	},

	-- Bônus por nível ganho (valores atuais do CombatService.GanharXP).
	-- VidaMax e ManaMax somam no máximo; Dano e Defesa somam na base.
	CrescimentoPorNivel = {
		VidaMax = 15,
		ManaMax = 5,
		Dano = 2,
		Defesa = 1,
	},

	-- Pesos da fórmula de Poder (Classes.CalcularPoder):
	-- Poder = Vida x 0.1 + Dano x 3 + Defesa x 2 + Velocidade x 1 + Sorte x 2.
	FormulaPoder = {
		Vida = 0.1,
		Dano = 3,
		Defesa = 2,
		Velocidade = 1,
		Sorte = 2,
	},
}

-- =====================================================================
-- ITENS — as 8 raridades de item do jogo.
-- Multiplicador: força relativa da raridade (usado como referência
-- para precificar e criar itens novos; um item da raridade X deve ter
-- bônus e preço próximos do padrão da raridade anterior x Multiplicador).
-- NivelMinimo e ZonaMinima: liberação progressiva. Um item só pode ser
-- comprado ou dropado quando o jogador já alcançou o nível mínimo E já
-- chegou na zona mínima (ver ItemDesbloqueado abaixo). As raridades
-- altas (Divino nv 30, Supremo nv 40) nunca aparecem antes disso.
-- O SUPREMO tem uma regra a mais (ver ZONA_HARDCORE abaixo): ele NÃO
-- é vendido em loja nenhuma e só dropa dos chefes/monstros mais
-- fortes da Zona Hardcore, com 0,1% de chance.
-- ZonasOrdem dá a ordem de progressão das zonas (1 = início, 6 = fim).
-- =====================================================================
Balanceamento.ITENS = {
	Raridades = {
		{ Nome = "Comum",    Cor = Color3.fromRGB(200, 200, 200), CorTexto = "#C8C8C8", Multiplicador = 1.0, NivelMinimo = 1,  ZonaMinima = "Floresta", Ordem = 1 },
		{ Nome = "Incomum",  Cor = Color3.fromRGB(80, 200, 80),   CorTexto = "#50C850", Multiplicador = 1.25, NivelMinimo = 3,  ZonaMinima = "Deserto",  Ordem = 2 },
		{ Nome = "Raro",     Cor = Color3.fromRGB(80, 140, 255),  CorTexto = "#508CFF", Multiplicador = 1.6,  NivelMinimo = 6,  ZonaMinima = "Gelo",     Ordem = 3 },
		{ Nome = "Epico",    Cor = Color3.fromRGB(170, 80, 220),  CorTexto = "#AA50DC", Multiplicador = 2.1,  NivelMinimo = 10, ZonaMinima = "Pantano",  Ordem = 4 },
		{ Nome = "Lendario", Cor = Color3.fromRGB(255, 150, 40),  CorTexto = "#FF9628", Multiplicador = 2.8,  NivelMinimo = 15, ZonaMinima = "Vulcao",   Ordem = 5 },
		{ Nome = "Mitico",   Cor = Color3.fromRGB(255, 60, 120),  CorTexto = "#FF3C78", Multiplicador = 4.0,  NivelMinimo = 20, ZonaMinima = "Vulcao",   Ordem = 6 },
		{ Nome = "Divino",   Cor = Color3.fromRGB(255, 215, 0),   CorTexto = "#FFD700", Multiplicador = 6.0,  NivelMinimo = 30, ZonaMinima = "Dragao",   Ordem = 7 },
		{ Nome = "Supremo",  Cor = Color3.fromRGB(255, 255, 255), CorTexto = "#FFFFFF", Multiplicador = 9.0,  NivelMinimo = 40, ZonaMinima = "Dragao",   Ordem = 8,
			Origem = "ZonaHardcore", ChanceDrop = 0.001, Fonte = "Chefes da Zona Hardcore" },
	},

	-- Ordem de progressão das zonas. Aceita o Id curto ("Floresta",
	-- "Gelo", "Vulcao") e o nome completo ("Floresta Verde",
	-- "Montanha de Gelo", "Covil do Dragão").
	ZonasOrdem = {
		Floresta = 1, ["Floresta Verde"] = 1,
		Deserto = 2,
		Gelo = 3, ["Montanha de Gelo"] = 3,
		Pantano = 4, ["Pântano Sombrio"] = 4,
		Vulcao = 5, ["Vulcão"] = 5,
		Dragao = 6, ["Covil do Dragão"] = 6,
	},
}

-- =====================================================================
-- ZONA HARDCORE — ÚNICA fonte de itens Supremos.
-- REGRA DE EXCLUSIVIDADE: nenhum outro lugar do jogo dropa item
-- Supremo — nem loja, nem outra dungeon, nem outro monstro. As lojas
-- só vendem até Mitico, e nenhum loot genérico inclui Supremos.
-- Um item Supremo só cai dos chefes/monstros mais fortes da Zona
-- Hardcore, com 0,1% de chance (ChanceDropSupremo = 0.001) por abate.
-- A Zona Hardcore ainda não existe no mundo (não há zona "Hardcore"
-- em Inimigos.lua): quando ela for criada, o loot dos chefes dela é
-- o único lugar que pode sortear os Ids Supremos de Itens.lua.
-- =====================================================================
Balanceamento.ZONA_HARDCORE = {
	Nome = "Zona Hardcore",
	-- Chance de um chefe/monstro mais forte da Zona Hardcore dropar
	-- um item Supremo ao ser derrotado: 0,1%.
	ChanceDropSupremo = 0.001,
	Fonte = "Chefes da Zona Hardcore",
	-- Nível mínimo para entrar na Zona Hardcore (regra do PvPService:
	-- 40 horas de tempo ativo acumulado + nível 30). O DROP do Supremo
	-- continua travado no nível 40 (ver ItemDesbloqueado): entrar na
	-- zona aos 30 não basta para receber um Supremo.
	NivelMinimoEntrada = 30,
	RaridadeMaximaNasLojas = "Mitico",
}

-- =====================================================================
-- MONSTROS — números-ALVO por zona (ainda NÃO são os valores em uso).
-- Os valores reais continuam em Inimigos.lua e serão migrados para cá
-- na integração (passo a passo em notas-balanceamento.md). Os alvos
-- abaixo foram calculados a partir dos monstros atuais de cada zona:
-- Vida/Dano/XP/Ouro são a faixa de um monstro COMUM da zona.
-- Regra de ouro: mini-chefe tem vida de 5x a 10x a de um monstro comum
-- da zona, NUNCA 50x. Elite fica entre 2x e 5x. Chefe de dungeon fica
-- entre 5x e 10x o comum da zona da dungeon.
-- =====================================================================
Balanceamento.MONSTROS = {
	-- Faixas de referência de um monstro comum da zona.
	PorZona = {
		Floresta = { NivelMin = 1,  NivelMax = 5,  Vida = { 30, 60 },   Dano = { 5, 11 },  XP = { 10, 22 },  Ouro = { 5, 11 } },
		Deserto  = { NivelMin = 6,  NivelMax = 10, Vida = { 90, 170 },  Dano = { 14, 22 }, XP = { 30, 50 },  Ouro = { 15, 25 } },
		Gelo     = { NivelMin = 11, NivelMax = 15, Vida = { 160, 240 }, Dano = { 24, 30 }, XP = { 55, 68 },  Ouro = { 28, 34 } },
		Pantano  = { NivelMin = 16, NivelMax = 20, Vida = { 280, 360 }, Dano = { 34, 44 }, XP = { 75, 95 },  Ouro = { 38, 48 } },
		Vulcao   = { NivelMin = 21, NivelMax = 28, Vida = { 450, 620 }, Dano = { 50, 62 }, XP = { 120, 150 }, Ouro = { 60, 75 } },
		-- Zona final (Covil do Dragão): ainda não há monstros comuns de
		-- mundo aqui; a faixa é o alvo para quando a zona existir.
		Dragao   = { NivelMin = 29, NivelMax = 50, Vida = { 800, 1500 }, Dano = { 70, 95 }, XP = { 200, 400 }, Ouro = { 100, 200 } },
	},

	-- Multiplicadores em cima do monstro comum da mesma zona.
	Elite = { Vida = 3, Dano = 1.5, XP = 3, Ouro = 3 },
	MiniChefe = { VidaMin = 5, VidaMax = 10, Dano = 2, XP = 8, Ouro = 8 },
	ChefeDungeon = { VidaMin = 5, VidaMax = 10, Dano = 2, XP = 8, Ouro = 8 },

	-- Respawn em segundos (valores atuais de Inimigos.lua/CombatService).
	Respawn = { Comum = 10, Elite = 60, MiniChefe = 180 },
	ChanceSpawnElite = 0.5,
}

-- =====================================================================
-- COMBATE — fórmulas e constantes do combate (valores atuais, tirados
-- do CombatService; quando a migração acontecer, o CombatService lê
-- daqui em vez de ter os números escritos nele).
-- =====================================================================
Balanceamento.COMBATE = {
	-- XP para subir do nível N para N+1: 100 x N.
	XPBasePorNivel = 100,

	-- Crítico: chance = ChanceBase + Sorte x PorSorte, até no máximo
	-- ChanceMaxima. Dano crítico = dano x MultiplicadorCritico.
	Critico = { ChanceBase = 5, PorSorte = 0.5, ChanceMaxima = 30, MultiplicadorCritico = 2 },

	-- Drops de monstros comuns: chance de dropar um material da zona.
	Drop = {
		ChanceMaterial = 0.25,
		DropsPorZona = {
			["Floresta Verde"] = { "erva_cura", "minerio_ferro" },
			["Deserto"] = { "minerio_ferro", "erva_cura" },
			["Montanha de Gelo"] = { "cristal_gelo", "minerio_ferro" },
			["Pântano Sombrio"] = { "essencia_sombra", "erva_cura" },
			["Vulcão"] = { "escama_dragao", "cristal_gelo" },
		},
	},

	-- Distâncias em studs e tempos em segundos.
	AlcanceCorpoACorpo = 8,
	AlcanceAtaqueInimigo = 4,
	DistanciaPerseguicao = 40,
	IntervaloAtaqueInimigo = 1.5,
	CooldownAtaqueBasico = 0.5,

	-- A Defesa reduz o dano recebido: dano - (Defesa x FatorDefesa),
	-- com no mínimo DanoMinimo (valores atuais do CombatService).
	FatorDefesa = 0.5,
	DanoMinimo = 1,

	-- Habilidades que roubam vida (Fúria Sangrenta, Dreno de Alma)
	-- recuperam esta fração do dano causado como vida.
	FracaoRouboVida = 0.3,

	-- Bônus temporário de dano (habilidades futuras do Tipo "Buff").
	BuffDano = { Duracao = 8, Multiplicador = 1.5 },

	-- Killstreak: abates seguidos sem morrer. A 3 abates "TRIPLO
	-- ABATE!", a 5 "FÚRIA!" e a 10 "LENDÁRIO!", com bônus de ouro/XP.
	Killstreak = {
		{ Abates = 3,  Titulo = "TRIPLO ABATE!", BonusOuro = 25,  BonusXP = 0 },
		{ Abates = 5,  Titulo = "FÚRIA!",        BonusOuro = 50,  BonusXP = 50 },
		{ Abates = 10, Titulo = "LENDÁRIO!",     BonusOuro = 150, BonusXP = 150 },
	},
}

-- =====================================================================
-- ECONOMIA — dinheiro do jogo.
-- FracaoVenda: vender um item devolve esta fração do preço de compra.
-- OuroInicial: ouro com que um jogador novo começa (hoje: 0).
-- =====================================================================
Balanceamento.ECONOMIA = {
	FracaoVenda = 0.5,
	OuroInicial = 0,
}

-- =====================================================================
-- EVENTOS — timers dos eventos do servidor (valores atuais do
-- EventService; quando a migração acontecer, o EventService lê daqui).
-- Todos os tempos estão em segundos.
-- =====================================================================
Balanceamento.EVENTOS = {
	IntervaloChefeMundial = 3600,   -- 60 minutos entre chefes mundiais
	IntervaloInvasao = 1800,        -- 30 minutos entre invasões
	IntervaloXPDobro = 7200,        -- 2 horas entre janelas de XP em dobro
	DuracaoXPDobro = 1200,          -- 20 minutos de XP em dobro
	PrimeiroXPDobro = 1800,         -- 30 minutos até o primeiro XP em dobro
	IntervaloTorneio = 21600,       -- 6 horas entre torneios
	DuracaoFilaTorneio = 120,       -- 2 minutos de fila aberta do torneio
	TempoMaximoOnda = 120,          -- segundos para limpar uma onda de invasão
	OuroChefeMundial = 500,
	XPChefeMundial = 500,
}

-- =====================================================================
-- CURVA_PODER — números-ALVO da progressão do jogador (fim de jogo).
-- VidaMaxAlvo é a vida máxima esperada de um jogador com raridade
-- Mitico e equipamento da zona, por nível. DanoAlvo e DefesaAlvo são
-- os atributos totais (base + equipamento) esperados no mesmo nível.
-- ATENÇÃO: hoje o jogo NÃO chega nestes números. Com o crescimento
-- atual (+15 VidaMax por nível, sem multiplicar pela raridade), um
-- Berserker Mitico chega a ~2.500 de vida no nível 40 com equipamento
-- Supremo. Para chegar aos ~10.000 do alvo é preciso a mudança
-- descrita em notas-balanceamento.md (crescimento por nível
-- multiplicado pela raridade + Vida dos itens Divinos/Supremos).
-- Estes alvos existem para guiar essa mudança, não para fingir que
-- ela já aconteceu.
-- =====================================================================
Balanceamento.CURVA_PODER = {
	NivelMaxAlvo = 40,
	VidaMaxAlvo = {
		[1] = { Min = 70, Max = 560 },
		[10] = { Min = 400, Max = 1200 },
		[20] = { Min = 1000, Max = 3000 },
		[30] = { Min = 2500, Max = 6000 },
		[40] = { Min = 5000, Max = 10000 },
	},
	DanoAlvo = {
		[1] = { Min = 18, Max = 120 },
		[10] = { Min = 40, Max = 180 },
		[20] = { Min = 70, Max = 250 },
		[30] = { Min = 110, Max = 350 },
		[40] = { Min = 150, Max = 450 },
	},
	DefesaAlvo = {
		[1] = { Min = 5, Max = 50 },
		[10] = { Min = 15, Max = 80 },
		[20] = { Min = 30, Max = 120 },
		[30] = { Min = 50, Max = 180 },
		[40] = { Min = 80, Max = 250 },
	},
}

-- =====================================================================
-- FUNÇÕES AJUDANTES (puras: só leem as tabelas acima)
-- =====================================================================

-- Devolve a tabela da raridade de ITEM pelo nome, ou nil.
function Balanceamento.ObterRaridadeItem(nomeRaridade)
	for _, raridade in ipairs(Balanceamento.ITENS.Raridades) do
		if raridade.Nome == nomeRaridade then
			return raridade
		end
	end
	return nil
end

-- Diz se um item já está desbloqueado para o jogador.
-- item pode ser a tabela do item (com o campo Raridade) ou o nome da
-- raridade ("Divino", "Supremo"...). nivelJogador é o nível atual.
-- zonaAtualId é opcional: o Id curto ("Floresta", "Vulcao", "Dragao")
-- ou o nome da zona ("Floresta Verde", "Covil do Dragão"). Sem a zona,
-- só o nível é verificado. Com a zona, o jogador também precisa já
-- ter chegado na zona mínima da raridade.
-- REGRA: nenhum item Divino/Supremo pode ser comprado ou dropado
-- antes do desbloqueio. Quem vende (ShopService) ou sorteia loot
-- (CombatService, DungeonService) tem que chamar esta função antes de
-- entregar o item; a aplicação nos loots fica para a integração.
function Balanceamento.ItemDesbloqueado(item, nivelJogador, zonaAtualId)
	local nomeRaridade = nil
	if type(item) == "string" then
		nomeRaridade = item
	elseif type(item) == "table" then
		nomeRaridade = item.Raridade
	end
	local raridade = Balanceamento.ObterRaridadeItem(nomeRaridade)
	if not raridade then
		return false
	end
	if (nivelJogador or 1) < (raridade.NivelMinimo or 1) then
		return false
	end
	if zonaAtualId ~= nil then
		local ordemZona = Balanceamento.ITENS.ZonasOrdem[zonaAtualId]
		local ordemMinima = Balanceamento.ITENS.ZonasOrdem[raridade.ZonaMinima]
		if ordemZona and ordemMinima and ordemZona < ordemMinima then
			return false
		end
	end
	return true
end

-- Calcula os atributos de uma classe num nível, com o multiplicador
-- da raridade sorteada — o mesmo cálculo que a roleta e o ganho de
-- nível fazem hoje: atributos base x multiplicador, mais o crescimento
-- por nível (fixo, sem multiplicar pela raridade). Velocidade e Sorte
-- não crescem com o nível. Devolve nil se a classe não existir.
function Balanceamento.AtributosNoNivel(nomeClasse, nivel, multiplicadorRaridade)
	local base = Balanceamento.CLASSES.AtributosBase[nomeClasse]
	if not base then
		return nil
	end
	nivel = math.max(1, nivel or 1)
	local mult = multiplicadorRaridade or 1
	local crescimento = Balanceamento.CLASSES.CrescimentoPorNivel
	local niveisGanhos = nivel - 1
	return {
		VidaMax = math.floor((base.Vida * mult + crescimento.VidaMax * niveisGanhos) + 0.5),
		ManaMax = math.floor((base.Mana * mult + crescimento.ManaMax * niveisGanhos) + 0.5),
		Dano = math.floor((base.Dano * mult + crescimento.Dano * niveisGanhos) + 0.5),
		Defesa = math.floor((base.Defesa * mult + crescimento.Defesa * niveisGanhos) + 0.5),
		Velocidade = base.Velocidade,
		Sorte = base.Sorte,
	}
end

return Balanceamento
