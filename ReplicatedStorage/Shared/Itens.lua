-- Local no Studio: ReplicatedStorage/Shared/Itens.lua
-- O que faz: catálogo com todos os itens do jogo — armas de cada classe,
-- armaduras, poções, acessórios e materiais. Cada item tem Id, Nome,
-- Descricao, Tipo, Raridade, Preco e os bônus (Dano, Defesa, Vida, Cura).
-- Campos de bônus não usados por um item ficam com 0.

local Itens = {}

-- Os números de balanceamento (raridades de item e fração de venda)
-- vêm de Balanceamento.lua. Se o módulo não existir, os valores de
-- reserva abaixo são usados, iguais aos originais.
local Balanceamento = nil
local moduloBalanceamento = script.Parent:FindFirstChild("Balanceamento")
if moduloBalanceamento then
	local ok, resultado = pcall(require, moduloBalanceamento)
	if ok and resultado then
		Balanceamento = resultado
	end
end

-- Fração do preço devolvida na venda (hoje: metade do preço de compra).
local function ObterFracaoVenda()
	if Balanceamento and Balanceamento.ECONOMIA and Balanceamento.ECONOMIA.FracaoVenda then
		return Balanceamento.ECONOMIA.FracaoVenda
	end
	return 0.5
end

-- Tipos usados: "Arma", "Armadura", "Pocao", "Acessorio", "Material".
Itens.Lista = {
	-- Armas: espadas (Guerreiro)
	{ Id = "espada_madeira", Nome = "Espada de Madeira", Descricao = "Uma espada simples de treino, feita de madeira.", Tipo = "Arma", Raridade = "Comum", Preco = 20, Dano = 3, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "espada_ferro", Nome = "Espada de Ferro", Descricao = "Espada resistente forjada em ferro.", Tipo = "Arma", Raridade = "Incomum", Preco = 80, Dano = 8, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "espada_aco", Nome = "Espada de Aço", Descricao = "Espada afiada de aço, a arma clássica do Guerreiro.", Tipo = "Arma", Raridade = "Raro", Preco = 200, Dano = 15, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "espada_dragao", Nome = "Espada de Dragão", Descricao = "Espada lendária forjada com escamas de dragão.", Tipo = "Arma", Raridade = "Lendario", Preco = 1200, Dano = 35, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armas: cajados (Mago)
	{ Id = "cajado_aprendiz", Nome = "Cajado de Aprendiz", Descricao = "Cajado simples para quem está começando na magia.", Tipo = "Arma", Raridade = "Comum", Preco = 25, Dano = 4, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "cajado_arcano", Nome = "Cajado Arcano", Descricao = "Cajado que canaliza energia arcana com força.", Tipo = "Arma", Raridade = "Raro", Preco = 220, Dano = 16, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "cajado_ancestral", Nome = "Cajado Ancestral", Descricao = "Cajado antigo com poder arcano imenso.", Tipo = "Arma", Raridade = "Epico", Preco = 600, Dano = 26, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armas: arcos (Arqueiro)
	{ Id = "arco_curto", Nome = "Arco Curto", Descricao = "Arco leve e rápido, bom para caçar.", Tipo = "Arma", Raridade = "Comum", Preco = 25, Dano = 4, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "arco_longo", Nome = "Arco Longo", Descricao = "Arco de longo alcance, preciso e forte.", Tipo = "Arma", Raridade = "Raro", Preco = 210, Dano = 15, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "arco_tempestade", Nome = "Arco da Tempestade", Descricao = "Arco carregado com o poder dos raios.", Tipo = "Arma", Raridade = "Epico", Preco = 650, Dano = 27, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armas: adagas (Assassino)
	{ Id = "adagas_sombra", Nome = "Adagas Sombrias", Descricao = "Adagas negras e silenciosas, feitas para as sombras.", Tipo = "Arma", Raridade = "Raro", Preco = 230, Dano = 17, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "adagas_veneno", Nome = "Adagas de Veneno", Descricao = "Adagas com lâminas envenenadas que corroem o inimigo.", Tipo = "Arma", Raridade = "Epico", Preco = 620, Dano = 26, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armas: martelos (Paladino)
	{ Id = "martelo_sagrado", Nome = "Martelo Sagrado", Descricao = "Martelo abençoado que brilha com luz sagrada.", Tipo = "Arma", Raridade = "Raro", Preco = 240, Dano = 16, Defesa = 2, Vida = 0, Cura = 0 },
	{ Id = "martelo_justica", Nome = "Martelo da Justiça", Descricao = "Martelo pesado que esmaga o mal com justiça divina.", Tipo = "Arma", Raridade = "Epico", Preco = 680, Dano = 28, Defesa = 3, Vida = 0, Cura = 0 },
	-- Armas: foices (Necromante)
	{ Id = "foice_alma", Nome = "Foice da Alma", Descricao = "Foice que corta a alma dos inimigos.", Tipo = "Arma", Raridade = "Raro", Preco = 230, Dano = 17, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "foice_morte", Nome = "Foice da Morte", Descricao = "A foice do próprio ceifador, temida por todos.", Tipo = "Arma", Raridade = "Lendario", Preco = 1300, Dano = 36, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armas: varinhas (Druida)
	{ Id = "varinha_natureza", Nome = "Varinha da Natureza", Descricao = "Varinha feita de galho vivo, cheia de energia da floresta.", Tipo = "Arma", Raridade = "Raro", Preco = 210, Dano = 14, Defesa = 0, Vida = 10, Cura = 0 },
	{ Id = "varinha_druida", Nome = "Varinha do Druida Ancião", Descricao = "Varinha de um druida lendário, com o poder da floresta inteira.", Tipo = "Arma", Raridade = "Epico", Preco = 640, Dano = 24, Defesa = 0, Vida = 20, Cura = 0 },
	-- Armas: machados (Berserker)
	{ Id = "machado_guerra", Nome = "Machado de Guerra", Descricao = "Machado pesado de batalha, feito para esmagar.", Tipo = "Arma", Raridade = "Raro", Preco = 250, Dano = 18, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "machado_berserker", Nome = "Machado do Berserker", Descricao = "Machado enorme que só um berserker furioso consegue empunhar.", Tipo = "Arma", Raridade = "Lendario", Preco = 1400, Dano = 38, Defesa = 0, Vida = 0, Cura = 0 },
	-- Armaduras
	{ Id = "armadura_couro", Nome = "Armadura de Couro", Descricao = "Armadura leve de couro, boa para começar a aventura.", Tipo = "Armadura", Raridade = "Comum", Preco = 30, Dano = 0, Defesa = 4, Vida = 10, Cura = 0 },
	{ Id = "armadura_ferro", Nome = "Armadura de Ferro", Descricao = "Armadura pesada de ferro, protege bem contra golpes.", Tipo = "Armadura", Raridade = "Incomum", Preco = 100, Dano = 0, Defesa = 9, Vida = 20, Cura = 0 },
	{ Id = "manto_magico", Nome = "Manto Mágico", Descricao = "Manto tecido com fios mágicos, leve e resistente.", Tipo = "Armadura", Raridade = "Raro", Preco = 180, Dano = 0, Defesa = 8, Vida = 15, Cura = 0 },
	{ Id = "manto_arcano", Nome = "Manto Arcano", Descricao = "Manto arcano que amplia o poder de quem o veste.", Tipo = "Armadura", Raridade = "Epico", Preco = 550, Dano = 5, Defesa = 14, Vida = 30, Cura = 0 },
	{ Id = "armadura_dragao", Nome = "Armadura de Dragão", Descricao = "Armadura lendária feita com escamas de dragão ancião.", Tipo = "Armadura", Raridade = "Lendario", Preco = 1500, Dano = 0, Defesa = 25, Vida = 80, Cura = 0 },
	{ Id = "armadura_sombra", Nome = "Armadura Sombria", Descricao = "Armadura negra que se mistura com as sombras.", Tipo = "Armadura", Raridade = "Epico", Preco = 600, Dano = 0, Defesa = 16, Vida = 40, Cura = 0 },
	-- Poções
	{ Id = "pocao_vida", Nome = "Poção de Vida", Descricao = "Recupera 50 de vida ao usar.", Tipo = "Pocao", Raridade = "Comum", Preco = 15, Dano = 0, Defesa = 0, Vida = 0, Cura = 50 },
	{ Id = "pocao_vida_grande", Nome = "Poção de Vida Grande", Descricao = "Recupera 150 de vida ao usar.", Tipo = "Pocao", Raridade = "Incomum", Preco = 40, Dano = 0, Defesa = 0, Vida = 0, Cura = 150 },
	{ Id = "pocao_mana", Nome = "Poção de Mana", Descricao = "Recupera 50 de mana ao usar.", Tipo = "Pocao", Raridade = "Comum", Preco = 15, Dano = 0, Defesa = 0, Vida = 0, Cura = 50 },
	{ Id = "pocao_mana_grande", Nome = "Poção de Mana Grande", Descricao = "Recupera 150 de mana ao usar.", Tipo = "Pocao", Raridade = "Incomum", Preco = 40, Dano = 0, Defesa = 0, Vida = 0, Cura = 150 },
	{ Id = "pocao_forca", Nome = "Poção de Força", Descricao = "Aumenta o dano por um tempo ao usar.", Tipo = "Pocao", Raridade = "Raro", Preco = 60, Dano = 10, Defesa = 0, Vida = 0, Cura = 0 },
	-- Acessórios
	{ Id = "anel_forca", Nome = "Anel de Força", Descricao = "Anel que aumenta o dano de quem o usa.", Tipo = "Acessorio", Raridade = "Incomum", Preco = 90, Dano = 5, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "anel_sorte", Nome = "Anel da Sorte", Descricao = "Anel que atrai a sorte para o seu dono.", Tipo = "Acessorio", Raridade = "Raro", Preco = 150, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "amuleto_vida", Nome = "Amuleto da Vida", Descricao = "Amuleto que aumenta a vida máxima de quem o usa.", Tipo = "Acessorio", Raridade = "Raro", Preco = 160, Dano = 0, Defesa = 0, Vida = 40, Cura = 0 },
	{ Id = "amuleto_mana", Nome = "Amuleto de Mana", Descricao = "Amuleto que amplia a reserva de mana.", Tipo = "Acessorio", Raridade = "Incomum", Preco = 90, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	-- Materiais (usados em trocas e drops de inimigos)
	{ Id = "erva_cura", Nome = "Erva de Cura", Descricao = "Erva medicinal da Floresta Verde, usada em poções.", Tipo = "Material", Raridade = "Comum", Preco = 5, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "cristal_gelo", Nome = "Cristal de Gelo", Descricao = "Cristal gelado da Montanha de Gelo, brilha com frio intenso.", Tipo = "Material", Raridade = "Raro", Preco = 50, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "escama_dragao", Nome = "Escama de Dragão", Descricao = "Escama rara de dragão, material lendário de forja.", Tipo = "Material", Raridade = "Epico", Preco = 200, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "minerio_ferro", Nome = "Minério de Ferro", Descricao = "Minério bruto usado pelo ferreiro para forjar armas.", Tipo = "Material", Raridade = "Comum", Preco = 8, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "essencia_sombra", Nome = "Essência Sombria", Descricao = "Essência escura do Pântano Sombrio, usada em magias.", Tipo = "Material", Raridade = "Raro", Preco = 60, Dano = 0, Defesa = 0, Vida = 0, Cura = 0 },
	-- Itens DIVINOS (nível mínimo 30, zona Dragão): só podem ser
	-- comprados ou dropados depois do desbloqueio (ver
	-- Balanceamento.ItemDesbloqueado). Não entram nas lojas comuns.
	{ Id = "espada_divina_aethelgard", Nome = "Espada Divina de Aethelgard", Descricao = "Espada sagrada forjada na luz de Aethelgard, a cidade dos deuses.", Tipo = "Arma", Raridade = "Divino", Preco = 8000, Dano = 90, Defesa = 0, Vida = 0, Cura = 0 },
	{ Id = "armadura_divina_aethelgard", Nome = "Armadura Divina de Aethelgard", Descricao = "Armadura banhada em luz divina, quase impossível de atravessar.", Tipo = "Armadura", Raridade = "Divino", Preco = 7500, Dano = 0, Defesa = 60, Vida = 300, Cura = 0 },
	-- Itens SUPREMOS (nível mínimo 40, zona Dragão): os itens mais
	-- fortes do jogo, com atributos enormes, muito acima de qualquer
	-- outro item. EXCLUSIVOS DA ZONA HARDCORE: não são vendidos em
	-- loja nenhuma e nenhum outro monstro, chefe ou dungeon os dropa.
	-- Só caem dos chefes/monstros mais fortes da Zona Hardcore, com
	-- 0,1% de chance (Origem = "ZonaHardcore", ChanceDrop = 0.001).
	-- "EfeitoVisual" é o efeito único do item (aura dourada).
	{ Id = "espada_suprema_guardiao", Nome = "Espada Suprema do Guardião", Descricao = "A espada do Guardião Supremo, envolta numa aura dourada que cega os inimigos. A arma mais poderosa já forjada.", Tipo = "Arma", Raridade = "Supremo", Preco = 30000, Dano = 250, Defesa = 0, Vida = 0, Cura = 0, Origem = "ZonaHardcore", ChanceDrop = 0.001, Fonte = "Chefes da Zona Hardcore", EfeitoVisual = "Aura dourada" },
	{ Id = "armadura_suprema_guardiao", Nome = "Armadura Suprema do Guardião", Descricao = "Armadura do Guardião Supremo, envolta numa aura dourada que repele qualquer golpe. Feita para aguentar o golpe de um dragão.", Tipo = "Armadura", Raridade = "Supremo", Preco = 28000, Dano = 0, Defesa = 120, Vida = 1200, Cura = 0, Origem = "ZonaHardcore", ChanceDrop = 0.001, Fonte = "Chefes da Zona Hardcore", EfeitoVisual = "Aura dourada" },
	{ Id = "espada_suprema_malachar", Nome = "Espada Suprema de Malachar", Descricao = "Espada forjada nas chamas negras de Malachar, envolta numa aura carmesim que devora a luz ao redor.", Tipo = "Arma", Raridade = "Supremo", Preco = 32000, Dano = 280, Defesa = 0, Vida = 0, Cura = 0, Origem = "ZonaHardcore", ChanceDrop = 0.001, Fonte = "Chefes da Zona Hardcore", EfeitoVisual = "Aura carmesim" },
}

-- As 8 raridades de item do jogo, com cor, multiplicador e travas
-- de desbloqueio (nível mínimo e zona mínima). Os valores vêm de
-- Balanceamento.ITENS.Raridades; abaixo estão os valores de reserva,
-- usados só se o Balanceamento não existir.
local RARIDADES_RESERVA = {
	{ Nome = "Comum", Cor = Color3.fromRGB(200, 200, 200), CorTexto = "#C8C8C8", Multiplicador = 1.0, NivelMinimo = 1, ZonaMinima = "Floresta", Ordem = 1 },
	{ Nome = "Incomum", Cor = Color3.fromRGB(80, 200, 80), CorTexto = "#50C850", Multiplicador = 1.25, NivelMinimo = 3, ZonaMinima = "Deserto", Ordem = 2 },
	{ Nome = "Raro", Cor = Color3.fromRGB(80, 140, 255), CorTexto = "#508CFF", Multiplicador = 1.6, NivelMinimo = 6, ZonaMinima = "Gelo", Ordem = 3 },
	{ Nome = "Epico", Cor = Color3.fromRGB(170, 80, 220), CorTexto = "#AA50DC", Multiplicador = 2.1, NivelMinimo = 10, ZonaMinima = "Pantano", Ordem = 4 },
	{ Nome = "Lendario", Cor = Color3.fromRGB(255, 150, 40), CorTexto = "#FF9628", Multiplicador = 2.8, NivelMinimo = 15, ZonaMinima = "Vulcao", Ordem = 5 },
	{ Nome = "Mitico", Cor = Color3.fromRGB(255, 60, 120), CorTexto = "#FF3C78", Multiplicador = 4.0, NivelMinimo = 20, ZonaMinima = "Vulcao", Ordem = 6 },
	{ Nome = "Divino", Cor = Color3.fromRGB(255, 215, 0), CorTexto = "#FFD700", Multiplicador = 6.0, NivelMinimo = 30, ZonaMinima = "Dragao", Ordem = 7 },
	{ Nome = "Supremo", Cor = Color3.fromRGB(255, 255, 255), CorTexto = "#FFFFFF", Multiplicador = 9.0, NivelMinimo = 40, ZonaMinima = "Dragao", Ordem = 8, Origem = "ZonaHardcore", ChanceDrop = 0.001, Fonte = "Chefes da Zona Hardcore" },
}
if Balanceamento and Balanceamento.ITENS and Balanceamento.ITENS.Raridades then
	Itens.Raridades = Balanceamento.ITENS.Raridades
else
	Itens.Raridades = RARIDADES_RESERVA
end

-- Acesso rápido por nome de raridade: Itens.RaridadesPorNome["Divino"]
Itens.RaridadesPorNome = {}
for _, raridade in ipairs(Itens.Raridades) do
	Itens.RaridadesPorNome[raridade.Nome] = raridade
end

-- Acesso rápido por Id: Itens.PorId["espada_ferro"]
Itens.PorId = {}
for _, item in ipairs(Itens.Lista) do
	Itens.PorId[item.Id] = item
end

-- Devolve a tabela do item pelo Id, ou nil se não existir.
function Itens.BuscarPorId(id)
	return Itens.PorId[id]
end

-- Atalho de BuscarPorId, com o nome que os serviços usam (ShopService
-- chama ObterItem quando ele existe). Devolve o item ou nil.
function Itens.ObterItem(id)
	return Itens.PorId[id]
end

-- Devolve um array com todos os itens de um tipo ("Arma", "Pocao", etc.).
function Itens.ListarPorTipo(tipo)
	local resultado = {}
	for _, item in ipairs(Itens.Lista) do
		if item.Tipo == tipo then
			table.insert(resultado, item)
		end
	end
	return resultado
end

-- Devolve um array com todos os itens de uma raridade ("Comum", "Raro", etc.).
function Itens.ListarPorRaridade(raridade)
	local resultado = {}
	for _, item in ipairs(Itens.Lista) do
		if item.Raridade == raridade then
			table.insert(resultado, item)
		end
	end
	return resultado
end

-- Preço de venda de um item (fração do preço de compra, arredondado).
-- A fração vive em Balanceamento.ECONOMIA.FracaoVenda (hoje: metade).
function Itens.PrecoDeVenda(id)
	local item = Itens.PorId[id]
	if not item then
		return 0
	end
	return math.floor(item.Preco * ObterFracaoVenda() + 0.5)
end

-- Devolve um array com os itens já desbloqueados para o jogador.
-- nivelJogador é o nível atual; zonaAtualId é opcional (Id curto ou
-- nome da zona). Itens Divinos e Supremos só aparecem depois do
-- nível 30/40 (e da zona Dragão, quando a zona for informada).
function Itens.ListarDesbloqueados(nivelJogador, zonaAtualId)
	local resultado = {}
	for _, item in ipairs(Itens.Lista) do
		local desbloqueado = false
		if Balanceamento and Balanceamento.ItemDesbloqueado then
			local ok, valor = pcall(Balanceamento.ItemDesbloqueado, item, nivelJogador, zonaAtualId)
			desbloqueado = ok and valor == true
		else
			local raridade = Itens.RaridadesPorNome[item.Raridade]
			desbloqueado = raridade and (nivelJogador or 1) >= (raridade.NivelMinimo or 1)
		end
		if desbloqueado then
			table.insert(resultado, item)
		end
	end
	return resultado
end

return Itens
