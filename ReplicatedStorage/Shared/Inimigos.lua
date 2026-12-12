-- Local no Studio: ReplicatedStorage/Shared/Inimigos.lua
-- O que faz: define os inimigos de cada zona do mundo e os chefes das
-- dungeons, com nível, vida, dano, recompensa de XP e ouro, cor, tamanho
-- e, no caso dos chefes, a lista de itens que podem dropar (Loot).

local Inimigos = {}

-- Zonas do mundo, com o nível recomendado e os inimigos que aparecem nela.
-- "Inimigos" guarda os Ids dos inimigos da zona.
-- "Id" é o identificador curto usado pelo WorldBuilder nos pads de spawn
-- ("SpawnInimigo_<Id>_<n>", ex.: "SpawnInimigo_Floresta_1").
Inimigos.Zonas = {
	{
		Id = "Floresta",
		Nome = "Floresta Verde",
		NivelMin = 1,
		NivelMax = 5,
		Inimigos = { "slime_verde", "lobo_cinzento", "javali_selvagem", "goblin_arqueiro" },
	},
	{
		Id = "Deserto",
		Nome = "Deserto",
		NivelMin = 6,
		NivelMax = 10,
		Inimigos = { "escorpiao", "mumia", "escorpiao_dourado", "mumia_ancia" },
	},
	{
		Id = "Gelo",
		Nome = "Montanha de Gelo",
		NivelMin = 11,
		NivelMax = 15,
		Inimigos = { "golem_gelo", "lobo_branco", "raposa_gelo", "elemental_gelo" },
	},
	{
		Id = "Pantano",
		Nome = "Pântano Sombrio",
		NivelMin = 16,
		NivelMax = 20,
		Inimigos = { "morto_vivo", "bruxa_pantano", "sapo_venenoso", "zumbi_pantano" },
	},
	{
		Id = "Vulcao",
		Nome = "Vulcão",
		NivelMin = 21,
		NivelMax = 99,
		Inimigos = { "demonio_lava", "golem_magma", "diabrete_fogo", "espirito_magma" },
	},
	-- Região pirata, no mar a sudoeste do mapa. Os monstros marinhos
	-- só aparecem lá, nos pads "SpawnInimigo_Mar_<n>" do WorldBuilder.
	{
		Id = "Mar",
		Nome = "Mar",
		NivelMin = 12,
		NivelMax = 25,
		Inimigos = { "caranguejo_gigante", "tubarao_dentado", "serpente_marinha", "pirata_fantasma" },
	},
}

-- Todos os inimigos comuns, acessados pelo Id.
-- Tamanho é o tamanho do corpo do inimigo em studs (Vector3).
Inimigos.Lista = {
	slime_verde = {
		Id = "slime_verde", Nome = "Slime Verde", Nivel = 1,
		Vida = 30, Dano = 5, XP = 10, Ouro = 5,
		Cor = Color3.fromRGB(80, 200, 80), Tamanho = Vector3.new(2, 1.5, 2),
	},
	lobo_cinzento = {
		Id = "lobo_cinzento", Nome = "Lobo Cinzento", Nivel = 3,
		Vida = 50, Dano = 9, XP = 18, Ouro = 9,
		Cor = Color3.fromRGB(140, 140, 140), Tamanho = Vector3.new(2.5, 1.5, 3),
	},
	escorpiao = {
		Id = "escorpiao", Nome = "Escorpião", Nivel = 6,
		Vida = 90, Dano = 14, XP = 30, Ouro = 15,
		Cor = Color3.fromRGB(200, 160, 60), Tamanho = Vector3.new(2.5, 1.5, 3),
	},
	mumia = {
		Id = "mumia", Nome = "Múmia", Nivel = 8,
		Vida = 130, Dano = 18, XP = 40, Ouro = 20,
		Cor = Color3.fromRGB(220, 200, 150), Tamanho = Vector3.new(2, 3, 2),
	},
	golem_gelo = {
		Id = "golem_gelo", Nome = "Golem de Gelo", Nivel = 11,
		Vida = 200, Dano = 24, XP = 55, Ouro = 28,
		Cor = Color3.fromRGB(160, 210, 240), Tamanho = Vector3.new(3, 4, 3),
	},
	lobo_branco = {
		Id = "lobo_branco", Nome = "Lobo Branco", Nivel = 13,
		Vida = 180, Dano = 28, XP = 60, Ouro = 30,
		Cor = Color3.fromRGB(240, 240, 245), Tamanho = Vector3.new(2.5, 1.5, 3),
	},
	morto_vivo = {
		Id = "morto_vivo", Nome = "Morto-vivo", Nivel = 16,
		Vida = 280, Dano = 34, XP = 75, Ouro = 38,
		Cor = Color3.fromRGB(100, 140, 90), Tamanho = Vector3.new(2, 3, 2),
	},
	bruxa_pantano = {
		Id = "bruxa_pantano", Nome = "Bruxa do Pântano", Nivel = 18,
		Vida = 320, Dano = 40, XP = 90, Ouro = 45,
		Cor = Color3.fromRGB(120, 60, 160), Tamanho = Vector3.new(2, 3, 2),
	},
	demonio_lava = {
		Id = "demonio_lava", Nome = "Demônio de Lava", Nivel = 21,
		Vida = 450, Dano = 50, XP = 120, Ouro = 60,
		Cor = Color3.fromRGB(220, 60, 30), Tamanho = Vector3.new(3, 3.5, 3),
	},
	golem_magma = {
		Id = "golem_magma", Nome = "Golem de Magma", Nivel = 23,
		Vida = 550, Dano = 58, XP = 140, Ouro = 70,
		Cor = Color3.fromRGB(180, 50, 20), Tamanho = Vector3.new(3.5, 4.5, 3.5),
	},
	-- Monstros novos da expansão das cidades (2 por bioma). Eles entram
	-- no sorteio de spawn da zona pelo CombatService.SpawnDePads, que
	-- sorteia entre todos os Ids da lista "Inimigos" da zona.
	-- "Drops" lista os Ids de itens (ver Itens.lua) que o monstro pode
	-- deixar cair; o CombatService continua sorteando o drop pela zona.
	javali_selvagem = {
		Id = "javali_selvagem", Nome = "Javali Selvagem", Nivel = 2,
		Vida = 40, Dano = 7, XP = 14, Ouro = 7,
		Cor = Color3.fromRGB(120, 85, 50), Tamanho = Vector3.new(2.5, 1.5, 3),
		Drops = { "erva_cura" },
	},
	goblin_arqueiro = {
		Id = "goblin_arqueiro", Nome = "Goblin Arqueiro", Nivel = 4,
		Vida = 60, Dano = 11, XP = 22, Ouro = 11,
		Cor = Color3.fromRGB(40, 120, 50), Tamanho = Vector3.new(2, 3, 2),
		Drops = { "erva_cura", "minerio_ferro" },
	},
	escorpiao_dourado = {
		Id = "escorpiao_dourado", Nome = "Escorpião Dourado", Nivel = 9,
		Vida = 150, Dano = 20, XP = 45, Ouro = 22,
		Cor = Color3.fromRGB(230, 180, 40), Tamanho = Vector3.new(3, 2, 3.5),
		Drops = { "minerio_ferro" },
	},
	mumia_ancia = {
		Id = "mumia_ancia", Nome = "Múmia Anciã", Nivel = 10,
		Vida = 170, Dano = 22, XP = 50, Ouro = 25,
		Cor = Color3.fromRGB(200, 180, 130), Tamanho = Vector3.new(2, 3.5, 2),
		Drops = { "essencia_sombra", "minerio_ferro" },
	},
	raposa_gelo = {
		Id = "raposa_gelo", Nome = "Raposa de Gelo", Nivel = 12,
		Vida = 160, Dano = 26, XP = 58, Ouro = 29,
		Cor = Color3.fromRGB(190, 225, 245), Tamanho = Vector3.new(2.5, 1.5, 3),
		Drops = { "cristal_gelo" },
	},
	elemental_gelo = {
		Id = "elemental_gelo", Nome = "Elemental de Gelo", Nivel = 14,
		Vida = 240, Dano = 30, XP = 68, Ouro = 34,
		Cor = Color3.fromRGB(120, 200, 255), Tamanho = Vector3.new(3, 4, 3),
		Drops = { "cristal_gelo" },
	},
	sapo_venenoso = {
		Id = "sapo_venenoso", Nome = "Sapo Venenoso", Nivel = 17,
		Vida = 300, Dano = 36, XP = 82, Ouro = 41,
		Cor = Color3.fromRGB(60, 180, 60), Tamanho = Vector3.new(2.5, 1.5, 2.5),
		Drops = { "erva_cura", "essencia_sombra" },
	},
	zumbi_pantano = {
		Id = "zumbi_pantano", Nome = "Zumbi do Pântano", Nivel = 19,
		Vida = 360, Dano = 44, XP = 95, Ouro = 48,
		Cor = Color3.fromRGB(80, 110, 70), Tamanho = Vector3.new(2, 3, 2),
		Drops = { "essencia_sombra" },
	},
	diabrete_fogo = {
		Id = "diabrete_fogo", Nome = "Diabrete de Fogo", Nivel = 22,
		Vida = 500, Dano = 54, XP = 130, Ouro = 65,
		Cor = Color3.fromRGB(255, 120, 30), Tamanho = Vector3.new(2, 2.5, 2),
		Drops = { "escama_dragao" },
	},
	espirito_magma = {
		Id = "espirito_magma", Nome = "Espírito de Magma", Nivel = 24,
		Vida = 620, Dano = 62, XP = 150, Ouro = 75,
		Cor = Color3.fromRGB(255, 80, 0), Tamanho = Vector3.new(3, 4, 3),
		Drops = { "escama_dragao", "cristal_gelo" },
	},
	-- ELITES E MINI-CHEFES (1 de cada por bioma). Eles NÃO entram na
	-- lista "Inimigos" da zona de propósito: os pads comuns sorteiam
	-- só monstros comuns, e um elite não pode nascer num pad comum.
	-- Eles nascem nos pads próprios do WorldBuilder ("SpawnElite_" e
	-- "SpawnMiniChefe_") e são achados pelas funções ElitesDaZona e
	-- MiniChefeDaZona abaixo. "Zona" é o Id curto da zona.
	-- "AuraCor" é a cor da aura do monstro; "Mecanica" é o ataque
	-- especial do mini-chefe ("slam", "invocar" ou "furia") e fica
	-- nil no elite. "ChanceSpawn" é a chance de o monstro nascer
	-- quando o pad é verificado (1 = sempre). "TempoRespawn" é o
	-- tempo em segundos para ele renascer, maior que os 10 segundos
	-- dos monstros comuns. Os drops são bem melhores que os dos
	-- comuns da mesma zona.
	javali_gigante = {
		Id = "javali_gigante", Nome = "Javali Gigante ELITE", Nivel = 5,
		Vida = 220, Dano = 20, XP = 90, Ouro = 45,
		Cor = Color3.fromRGB(100, 65, 35), Tamanho = Vector3.new(4, 2.5, 5),
		Drops = { "pocao_vida_grande", "erva_cura", "minerio_ferro" },
		Zona = "Floresta", Elite = true, MiniChefe = false,
		AuraCor = Color3.fromRGB(120, 200, 80), Mecanica = nil,
		ChanceSpawn = 0.5, TempoRespawn = 60,
	},
	rei_slime = {
		Id = "rei_slime", Nome = "Rei Slime — MINI-CHEFE", Nivel = 6,
		Vida = 250, Dano = 30, XP = 300, Ouro = 150,
		Cor = Color3.fromRGB(60, 220, 90), Tamanho = Vector3.new(5, 4, 5),
		Drops = { "pocao_vida_grande", "anel_forca", "espada_ferro" },
		Zona = "Floresta", Elite = false, MiniChefe = true,
		AuraCor = Color3.fromRGB(80, 255, 120), Mecanica = "slam",
		ChanceSpawn = 1, TempoRespawn = 180,
	},
	escorpiao_rei = {
		Id = "escorpiao_rei", Nome = "Escorpião Rei ELITE", Nivel = 10,
		Vida = 380, Dano = 35, XP = 140, Ouro = 70,
		Cor = Color3.fromRGB(240, 190, 50), Tamanho = Vector3.new(4.5, 2.5, 5),
		Drops = { "pocao_vida_grande", "minerio_ferro", "pocao_forca" },
		Zona = "Deserto", Elite = true, MiniChefe = false,
		AuraCor = Color3.fromRGB(255, 210, 60), Mecanica = nil,
		ChanceSpawn = 0.5, TempoRespawn = 60,
	},
	general_escorpiao = {
		Id = "general_escorpiao", Nome = "General Escorpião — MINI-CHEFE", Nivel = 12,
		Vida = 700, Dano = 45, XP = 500, Ouro = 250,
		Cor = Color3.fromRGB(200, 150, 40), Tamanho = Vector3.new(5, 4, 6),
		Drops = { "espada_aco", "anel_forca", "pocao_vida_grande" },
		Zona = "Deserto", Elite = false, MiniChefe = true,
		AuraCor = Color3.fromRGB(255, 180, 40), Mecanica = "invocar",
		ChanceSpawn = 1, TempoRespawn = 180,
	},
	lobo_alfa_gelo = {
		Id = "lobo_alfa_gelo", Nome = "Lobo Alfa de Gelo ELITE", Nivel = 15,
		Vida = 550, Dano = 45, XP = 200, Ouro = 100,
		Cor = Color3.fromRGB(200, 230, 250), Tamanho = Vector3.new(4, 2.5, 5),
		Drops = { "cristal_gelo", "pocao_vida_grande", "pocao_mana_grande" },
		Zona = "Gelo", Elite = true, MiniChefe = false,
		AuraCor = Color3.fromRGB(140, 220, 255), Mecanica = nil,
		ChanceSpawn = 0.5, TempoRespawn = 60,
	},
	rainha_nevasca = {
		Id = "rainha_nevasca", Nome = "Rainha da Nevasca — MINI-CHEFE", Nivel = 17,
		Vida = 1600, Dano = 60, XP = 800, Ouro = 400,
		Cor = Color3.fromRGB(180, 220, 255), Tamanho = Vector3.new(4, 5.5, 4),
		Drops = { "cajado_arcano", "manto_magico", "cristal_gelo" },
		Zona = "Gelo", Elite = false, MiniChefe = true,
		AuraCor = Color3.fromRGB(120, 200, 255), Mecanica = "furia",
		ChanceSpawn = 1, TempoRespawn = 180,
	},
	sapo_gigante_venenoso = {
		Id = "sapo_gigante_venenoso", Nome = "Sapo Gigante Venenoso ELITE", Nivel = 20,
		Vida = 800, Dano = 55, XP = 280, Ouro = 140,
		Cor = Color3.fromRGB(50, 160, 50), Tamanho = Vector3.new(4.5, 3, 4.5),
		Drops = { "essencia_sombra", "pocao_vida_grande", "erva_cura" },
		Zona = "Pantano", Elite = true, MiniChefe = false,
		AuraCor = Color3.fromRGB(90, 220, 90), Mecanica = nil,
		ChanceSpawn = 0.5, TempoRespawn = 60,
	},
	bruxa_ancia = {
		Id = "bruxa_ancia", Nome = "Bruxa Anciã — MINI-CHEFE", Nivel = 22,
		Vida = 2200, Dano = 75, XP = 1100, Ouro = 550,
		Cor = Color3.fromRGB(140, 60, 180), Tamanho = Vector3.new(4, 5.5, 4),
		Drops = { "adagas_veneno", "armadura_sombra", "essencia_sombra" },
		Zona = "Pantano", Elite = false, MiniChefe = true,
		AuraCor = Color3.fromRGB(170, 80, 220), Mecanica = "invocar",
		ChanceSpawn = 1, TempoRespawn = 180,
	},
	golem_magma_maior = {
		Id = "golem_magma_maior", Nome = "Golem de Magma Maior ELITE", Nivel = 25,
		Vida = 1200, Dano = 70, XP = 400, Ouro = 200,
		Cor = Color3.fromRGB(200, 60, 20), Tamanho = Vector3.new(5, 6, 5),
		Drops = { "escama_dragao", "pocao_vida_grande", "pocao_forca" },
		Zona = "Vulcao", Elite = true, MiniChefe = false,
		AuraCor = Color3.fromRGB(255, 110, 30), Mecanica = nil,
		ChanceSpawn = 0.5, TempoRespawn = 60,
	},
	senhor_lava = {
		Id = "senhor_lava", Nome = "Senhor da Lava — MINI-CHEFE", Nivel = 28,
		Vida = 3500, Dano = 95, XP = 1600, Ouro = 800,
		Cor = Color3.fromRGB(230, 50, 20), Tamanho = Vector3.new(6, 6, 6),
		Drops = { "espada_dragao", "armadura_dragao", "escama_dragao" },
		Zona = "Vulcao", Elite = false, MiniChefe = true,
		AuraCor = Color3.fromRGB(255, 90, 20), Mecanica = "slam",
		ChanceSpawn = 1, TempoRespawn = 180,
	},
	-- Monstros marinhos da região pirata (níveis 12 a 25). Eles só
	-- aparecem no Mar, nos pads "SpawnInimigo_Mar_1" a "_4", e entram
	-- no sorteio do CombatService pela zona "Mar" acima.
	caranguejo_gigante = {
		Id = "caranguejo_gigante", Nome = "Caranguejo Gigante", Nivel = 12,
		Vida = 200, Dano = 26, XP = 58, Ouro = 29,
		Cor = Color3.fromRGB(220, 80, 40), Tamanho = Vector3.new(3, 1.5, 3),
		Drops = { "minerio_ferro", "pocao_vida_grande" },
	},
	tubarao_dentado = {
		Id = "tubarao_dentado", Nome = "Tubarão Dentado", Nivel = 15,
		Vida = 320, Dano = 38, XP = 85, Ouro = 42,
		Cor = Color3.fromRGB(90, 110, 140), Tamanho = Vector3.new(2.5, 2, 4.5),
		Drops = { "escama_dragao", "pocao_vida" },
	},
	serpente_marinha = {
		Id = "serpente_marinha", Nome = "Serpente Marinha", Nivel = 18,
		Vida = 420, Dano = 46, XP = 105, Ouro = 52,
		Cor = Color3.fromRGB(40, 130, 110), Tamanho = Vector3.new(2, 2, 6),
		Drops = { "essencia_sombra", "cristal_gelo" },
	},
	pirata_fantasma = {
		Id = "pirata_fantasma", Nome = "Pirata Fantasma", Nivel = 22,
		Vida = 600, Dano = 58, XP = 140, Ouro = 70,
		Cor = Color3.fromRGB(180, 190, 210), Tamanho = Vector3.new(2, 3, 2),
		Drops = { "essencia_sombra", "anel_forca", "pocao_vida_grande" },
	},
}

-- Chefes das dungeons. "Loot" é a lista de Ids de itens que o chefe
-- pode dropar quando é derrotado (o DungeonService sorteia entre eles).
Inimigos.Chefes = {
	rei_goblin = {
		Id = "rei_goblin", Nome = "Rei Goblin", Nivel = 5,
		Vida = 400, Dano = 25, XP = 200, Ouro = 100,
		Cor = Color3.fromRGB(60, 160, 60), Tamanho = Vector3.new(3, 3.5, 3),
		Dungeon = "Caverna dos Goblins",
		Loot = { "espada_ferro", "pocao_vida_grande", "anel_forca" },
	},
	guardiao_templo = {
		Id = "guardiao_templo", Nome = "Guardião do Templo", Nivel = 10,
		Vida = 800, Dano = 40, XP = 400, Ouro = 200,
		Cor = Color3.fromRGB(200, 170, 90), Tamanho = Vector3.new(3.5, 4.5, 3.5),
		Dungeon = "Templo Perdido",
		Loot = { "cajado_arcano", "manto_arcano", "cristal_gelo" },
	},
	rei_sombrio = {
		Id = "rei_sombrio", Nome = "Rei Sombrio", Nivel = 15,
		Vida = 1500, Dano = 60, XP = 700, Ouro = 350,
		Cor = Color3.fromRGB(60, 30, 90), Tamanho = Vector3.new(3.5, 4.5, 3.5),
		Dungeon = "Castelo Sombrio",
		Loot = { "adagas_veneno", "armadura_sombra", "essencia_sombra" },
	},
	dragao_anciao = {
		Id = "dragao_anciao", Nome = "Dragão Ancião", Nivel = 20,
		Vida = 3000, Dano = 90, XP = 1200, Ouro = 600,
		Cor = Color3.fromRGB(200, 40, 40), Tamanho = Vector3.new(6, 5, 8),
		Dungeon = "Covil do Dragão",
		Loot = { "espada_dragao", "armadura_dragao", "escama_dragao" },
	},
}

-- Devolve a tabela do inimigo pelo Id, ou nil se não existir.
function Inimigos.BuscarInimigo(id)
	return Inimigos.Lista[id]
end

-- Devolve a tabela do chefe pelo Id, ou nil se não existir.
function Inimigos.BuscarChefe(id)
	return Inimigos.Chefes[id]
end

-- Devolve a tabela da zona pelo nome ou pelo Id curto, ou nil.
function Inimigos.BuscarZona(nomeOuIdZona)
	for _, zona in ipairs(Inimigos.Zonas) do
		if zona.Nome == nomeOuIdZona or zona.Id == nomeOuIdZona then
			return zona
		end
	end
	return nil
end

-- Devolve um array com as tabelas dos inimigos de uma zona.
-- Aceita o nome ("Floresta Verde") ou o Id curto ("Floresta").
function Inimigos.InimigosDaZona(nomeOuIdZona)
	local zona = Inimigos.BuscarZona(nomeOuIdZona)
	local resultado = {}
	if not zona then
		return resultado
	end
	for _, id in ipairs(zona.Inimigos) do
		local inimigo = Inimigos.Lista[id]
		if inimigo then
			table.insert(resultado, inimigo)
		end
	end
	return resultado
end

-- Devolve um array com as tabelas dos ELITES de uma zona.
-- Aceita o nome ("Floresta Verde") ou o Id curto ("Floresta").
-- Os elites não estão na lista "Inimigos" da zona: eles nascem só nos
-- pads "SpawnElite_<Zona>_<n>" do WorldBuilder.
function Inimigos.ElitesDaZona(nomeOuIdZona)
	local zona = Inimigos.BuscarZona(nomeOuIdZona)
	local resultado = {}
	if not zona then
		return resultado
	end
	for _, inimigo in pairs(Inimigos.Lista) do
		if inimigo.Elite and inimigo.Zona == zona.Id then
			table.insert(resultado, inimigo)
		end
	end
	return resultado
end

-- Devolve a tabela do MINI-CHEFE de uma zona, ou nil.
-- Aceita o nome ("Floresta Verde") ou o Id curto ("Floresta").
-- O mini-chefe nasce só no pad "SpawnMiniChefe_<Zona>" do WorldBuilder.
function Inimigos.MiniChefeDaZona(nomeOuIdZona)
	local zona = Inimigos.BuscarZona(nomeOuIdZona)
	if not zona then
		return nil
	end
	for _, inimigo in pairs(Inimigos.Lista) do
		if inimigo.MiniChefe and inimigo.Zona == zona.Id then
			return inimigo
		end
	end
	return nil
end

-- Devolve o chefe de uma dungeon pelo nome da dungeon, ou nil.
function Inimigos.ChefeDaDungeon(nomeDungeon)
	for _, chefe in pairs(Inimigos.Chefes) do
		if chefe.Dungeon == nomeDungeon then
			return chefe
		end
	end
	return nil
end

return Inimigos
