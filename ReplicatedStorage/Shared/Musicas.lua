-- Local no Studio: ReplicatedStorage/Shared/Musicas.lua
-- O que faz: tabela de configuracao da trilha sonora do jogo — uma
-- musica por bioma, uma por situacao de combate e uma por chefe.
--
-- ATENCAO — LEIA ANTES DE MEXER:
-- Musica de verdade no Roblox exige audios ENVIADOS para a plataforma
-- (cada audio vira um asset com um ID numerico). NENHUM ID aqui foi
-- inventado: todos os AudioId estao em 0, que significa "sem musica
-- configurada". O jogo toca SILENCIO enquanto o AudioId for 0 — sem
-- erro, sem travar. Para colocar musica de verdade, envie os audios
-- (ver hidden_files/notas-musica.md) e cole o ID numerico no campo
-- AudioId da trilha, no formato "rbxassetid://123456789".
--
-- LICENCA: so use musicas ORIGINAIS (compostas para o jogo) ou com
-- licenca que permita uso em jogo (ex.: dominio publico, Creative
-- Commons, biblioteca de audio do Roblox). NUNCA coloque aqui musica
-- comercial com copyright (ex.: musica famosa de artista): alem de
-- infringir direitos autorais, o Roblox pode silenciar o audio e
-- punir o jogo.
--
-- "Volume" vai de 0 (mudo) a 1 (maximo) e e o volume BASE da trilha;
-- o jogador ainda pode baixar o volume ou mutar tudo no botao de
-- musica (ver MusicUI.client.lua). "Nome" e o nome que aparece na
-- janelinha de musica do jogador.

local Musicas = {}

-- Trilha de cada bioma (exploracao). A chave e o Id curto da zona
-- (o mesmo de Inimigos.lua e do WorldBuilder).
Musicas.Biomas = {
	Floresta = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha da Floresta Verde",
		Descricao = "Musica calma de floresta, para explorar a Vila Verdejante e os arredores.",
	},
	Deserto = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha do Deserto",
		Descricao = "Musica quente e misteriosa, para as dunas da Vila Areia.",
	},
	Gelo = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha da Montanha de Gelo",
		Descricao = "Musica fria e suave, para a neve da Vila Neve.",
	},
	Pantano = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha do Pântano Sombrio",
		Descricao = "Musica tensa e enevoada, para a Vila Bruma.",
	},
	Vulcao = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha do Vulcão",
		Descricao = "Musica pesada e ardente, para a Vila Brasa e o Vulcão.",
	},
	Mar = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha do Mar Pirata",
		Descricao = "Musica de aventura no mar, para o Porto dos Corsários.",
	},
	Cidade = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha de Aethelgard",
		Descricao = "Musica tranquila da capital, para a praça central e a Roleta do Destino.",
	},
	Hardcore = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha do Abismo de Malachar",
		Descricao = "Musica sombria e opressora, para a Zona Hardcore.",
	},
}

-- Trilhas por situacao de combate.
-- "Exploracao" e a trilha generica de quando o jogador esta andando
-- sem lutar. Ela so toca se o bioma atual NAO tiver musica propria
-- (AudioId 0): a trilha do bioma sempre tem prioridade sobre ela.
-- "Combate" toca quando o jogador usa uma habilidade ou causa dano, e
-- fica por 8 segundos sem acao antes de voltar a trilha do bioma.
Musicas.Situacoes = {
	Exploracao = {
		AudioId = 0, Volume = 0.5,
		Nome = "Trilha de Exploração",
		Descricao = "Musica generica de viagem, usada quando o bioma atual nao tem trilha propria.",
	},
	Combate = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha de Combate",
		Descricao = "Musica agitada de batalha, enquanto o jogador esta lutando.",
	},
}

-- Trilha de cada chefe. A chave e o Id do chefe em Inimigos.lua
-- (Inimigos.Chefes para os chefes de dungeon, Inimigos.Lista com
-- MiniChefe = true para os mini-chefes). A musica do chefe tem
-- prioridade sobre a de combate e a do bioma enquanto houver um chefe
-- a menos de 80 studs do jogador.
Musicas.Chefes = {
	-- Chefes de dungeon (Inimigos.Chefes).
	rei_goblin = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Rei Goblin",
		Descricao = "Musica de chefe da Caverna dos Goblins.",
	},
	guardiao_templo = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Guardião do Templo",
		Descricao = "Musica de chefe do Templo Perdido.",
	},
	rei_sombrio = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Rei Sombrio",
		Descricao = "Musica de chefe do Castelo Sombrio.",
	},
	dragao_anciao = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Dragão Ancião",
		Descricao = "Musica de chefe do Covil do Dragão.",
	},
	-- Mini-chefes de zona (Inimigos.Lista, MiniChefe = true).
	rei_slime = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Rei Slime",
		Descricao = "Musica do mini-chefe da Floresta Verde.",
	},
	general_escorpiao = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do General Escorpião",
		Descricao = "Musica do mini-chefe do Deserto.",
	},
	rainha_nevasca = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha da Rainha da Nevasca",
		Descricao = "Musica da mini-chefe da Montanha de Gelo.",
	},
	bruxa_ancia = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha da Bruxa Anciã",
		Descricao = "Musica da mini-chefe do Pântano Sombrio.",
	},
	senhor_lava = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Senhor da Lava",
		Descricao = "Musica do mini-chefe do Vulcão.",
	},
	-- Chefe da Zona Hardcore (Abismo de Malachar). Os chefes que
	-- aparecem la sao os mais fortes do jogo (senhor_lava,
	-- dragao_anciao, bruxa_ancia e rei_sombrio, ver PvPService.lua),
	-- e cada um ja tem sua trilha acima. Esta entrada e a trilha de
	-- RESERVA: ela toca quando ha um chefe por perto dentro da Zona
	-- Hardcore mas o Id dele nao foi reconhecido (por exemplo, um
	-- chefe futuro que ainda nao entrou nesta tabela).
	chefe_hardcore = {
		AudioId = 0, Volume = 0.6,
		Nome = "Trilha do Chefe do Abismo",
		Descricao = "Musica de chefe generica da Zona Hardcore (Abismo de Malachar).",
	},
}

-- Centros e raios das zonas, usados pelo cliente para descobrir em
-- qual bioma o jogador esta (pela posicao do personagem). Os valores
-- sao os mesmos do WorldBuilder.lua e de Cidades.lua: o centro da
-- zona e o mesmo da cidade do bioma. "Raio" e a distancia horizontal
-- (em studs) a partir do centro para a zona valer.
-- Cidade = praça central de Aethelgard (0, 0, 0), onde fica a Roleta.
-- Mar = regiao pirata a sudoeste, centro (-400, 0, 300).
-- Hardcore = arena do Abismo de Malachar, no ceu (centro (0, 800, 0),
-- ver PvPService.lua); "YMin"/"YMax" limitam a altura da zona.
Musicas.Zonas = {
	{ Id = "Floresta", Centro = Vector3.new(0, 0, -200), Raio = 110 },
	{ Id = "Deserto", Centro = Vector3.new(250, 0, -100), Raio = 110 },
	{ Id = "Gelo", Centro = Vector3.new(-250, 0, -100), Raio = 110 },
	{ Id = "Pantano", Centro = Vector3.new(0, 0, 250), Raio = 110 },
	{ Id = "Vulcao", Centro = Vector3.new(250, 0, 200), Raio = 110 },
	{ Id = "Mar", Centro = Vector3.new(-400, 0, 300), Raio = 140 },
	{ Id = "Cidade", Centro = Vector3.new(0, 0, 0), Raio = 60 },
	{ Id = "Hardcore", Centro = Vector3.new(0, 800, 0), Raio = 70, YMin = 780, YMax = 830 },
}

-- Distancia maxima (em studs) para a musica de um chefe comecar.
Musicas.DISTANCIA_CHEFE = 80

-- Tempo (em segundos) sem usar habilidade nem causar dano para o
-- "modo combate" acabar e a musica voltar a trilha do bioma.
Musicas.TEMPO_COMBATE = 8

-- Duracao do fade (em segundos) ao trocar de musica.
Musicas.TEMPO_FADE = 1

-- Devolve a trilha do bioma pelo Id ("Floresta", "Deserto", ...),
-- ou nil se nao existir.
function Musicas.BuscarBioma(idBioma)
	return Musicas.Biomas[idBioma]
end

-- Devolve a trilha do chefe pelo Id ("rei_goblin", "rei_slime", ...),
-- ou nil se nao existir.
function Musicas.BuscarChefe(idChefe)
	return Musicas.Chefes[idChefe]
end

-- Devolve true quando o Id e de um chefe com trilha propria.
function Musicas.EhChefe(idChefe)
	return Musicas.Chefes[idChefe] ~= nil
end

-- Devolve true quando a trilha tem um audio configurado (AudioId
-- diferente de 0). AudioId = 0 significa "sem musica configurada".
function Musicas.TemAudio(trilha)
	return type(trilha) == "table" and (trilha.AudioId or 0) ~= 0
end

return Musicas
