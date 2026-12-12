-- Local no Studio: ReplicatedStorage/Shared/Frutas.lua
-- O que faz: catálogo com as 13 Frutas do Poder do jogo — poderes
-- inspirados em conceitos genéricos de animes (borracha, fogo, gelo,
-- luz, terremoto, sombra, relâmpago, vento, gravidade, ilusão, sangue,
-- plantas e metal), todos com NOMES ORIGINAIS criados para o jogo.
-- Nenhum nome, personagem ou frase de obra existente é usado aqui.
--
-- Cada fruta tem: Id, Nome, Conceito (a inspiração genérica),
-- Descricao, Raridade, Cor (cor do efeito e da interface),
-- HabilidadeAtiva {Nome, Descricao, Dano, Cooldown, Alcance, Tipo} e
-- Passivo {Nome, Descricao, Efeito}.
--
-- Tipos de habilidade (iguais aos de Classes.lua):
-- "Dano" (dano direto num alvo), "Area" (dano em volta do jogador),
-- "Cura" (recupera vida; o campo Dano guarda a quantidade curada),
-- "Escudo" (proteção temporária), "Movimento" (deslocamento rápido).
--
-- Raridades seguem ReplicatedStorage/Shared/Raridades.lua:
-- Comum, Incomum, Raro, Epico, Lendario e Mitico.

local Frutas = {}

-- Pesos do sorteio de fruta por raridade (drop do mar e mercador).
-- Não há fruta Comum: a mais fraca é Incomum.
local PESO_POR_RARIDADE = {
	Incomum = 40,
	Raro = 30,
	Epico = 18,
	Lendario = 9,
	Mitico = 3,
}

-- Preço de venda no Mercador de Frutas, por raridade (em ouro).
local PRECO_POR_RARIDADE = {
	Comum = 100,
	Incomum = 250,
	Raro = 600,
	Epico = 1500,
	Lendario = 4000,
	Mitico = 10000,
}

Frutas.Lista = {
	{
		Id = "elastica",
		Nome = "Fruta Elástica",
		Conceito = "poder de borracha",
		Descricao = "Seu corpo fica elástico como borracha: socos e chutes alcançam muito mais longe e os golpes inimigos doem menos.",
		Raridade = "Raro",
		Cor = Color3.fromRGB(230, 90, 90),
		HabilidadeAtiva = { Nome = "Punho Esticado", Descricao = "Estica o braço e desfere um soco à distância no inimigo mais próximo.", Dano = 60, Cooldown = 6, Alcance = 20, Tipo = "Dano" },
		Passivo = { Nome = "Corpo de Borracha", Descricao = "O corpo elástico absorve parte dos golpes.", Efeito = "Defesa +8" },
	},
	{
		Id = "chama_rubra",
		Nome = "Fruta Chama Rubra",
		Conceito = "poder de fogo",
		Descricao = "Seu corpo queima com chamas vermelhas: cada golpe carrega fogo e você pode explodir em chamas ao redor.",
		Raridade = "Raro",
		Cor = Color3.fromRGB(255, 110, 30),
		HabilidadeAtiva = { Nome = "Explosão Ígnea", Descricao = "Uma explosão de fogo atinge todos os inimigos ao redor.", Dano = 70, Cooldown = 8, Alcance = 12, Tipo = "Area" },
		Passivo = { Nome = "Pele Quente", Descricao = "As chamas do corpo aumentam o dano dos seus ataques.", Efeito = "Dano +6" },
	},
	{
		Id = "gelo_eterno",
		Nome = "Fruta Gelo Eterno",
		Conceito = "poder de gelo",
		Descricao = "Você controla o frio absoluto: congela o ar, cria lâminas de gelo e resiste ao frio como ninguém.",
		Raridade = "Epico",
		Cor = Color3.fromRGB(140, 210, 255),
		HabilidadeAtiva = { Nome = "Lâmina Glacial", Descricao = "Lança uma lâmina de gelo que corta o inimigo mais distante.", Dano = 80, Cooldown = 7, Alcance = 25, Tipo = "Dano" },
		Passivo = { Nome = "Sangue Frio", Descricao = "O frio endurece sua pele contra os golpes.", Efeito = "Defesa +10" },
	},
	{
		Id = "luz_celeste",
		Nome = "Fruta Luz Celeste",
		Conceito = "poder de luz",
		Descricao = "Você se transforma em luz pura: move-se na velocidade da luz e dispara raios celestes devastadores.",
		Raridade = "Mitico",
		Cor = Color3.fromRGB(255, 240, 150),
		HabilidadeAtiva = { Nome = "Raio Celeste", Descricao = "Um feixe de luz cai do céu e atinge todos os inimigos ao redor.", Dano = 120, Cooldown = 12, Alcance = 18, Tipo = "Area" },
		Passivo = { Nome = "Aura Radiante", Descricao = "A luz do seu corpo acelera seus passos e fortalece seus golpes.", Efeito = "Velocidade +6, Dano +10" },
	},
	{
		Id = "tremor_terrestre",
		Nome = "Fruta Tremor Terrestre",
		Conceito = "poder de terremoto",
		Descricao = "Seus punhos racham o chão: cada soco provoca um tremor que derruba tudo ao redor.",
		Raridade = "Lendario",
		Cor = Color3.fromRGB(200, 200, 210),
		HabilidadeAtiva = { Nome = "Terremoto", Descricao = "Um tremor violento sacode o chão e fere todos os inimigos próximos.", Dano = 110, Cooldown = 14, Alcance = 15, Tipo = "Area" },
		Passivo = { Nome = "Punhos da Terra", Descricao = "A força dos tremores mora nos seus punhos.", Efeito = "Dano +12" },
	},
	{
		Id = "sombra_viva",
		Nome = "Fruta Sombra Viva",
		Conceito = "poder de sombra",
		Descricao = "Sua sombra ganha vida: ela se move sozinha, corta os inimigos e esconde você na escuridão.",
		Raridade = "Lendario",
		Cor = Color3.fromRGB(90, 50, 140),
		HabilidadeAtiva = { Nome = "Lâmina Sombria", Descricao = "Sua sombra se estende e corta o inimigo mais próximo com uma lâmina escura.", Dano = 95, Cooldown = 9, Alcance = 15, Tipo = "Dano" },
		Passivo = { Nome = "Fusão com a Sombra", Descricao = "Você se move como uma sombra, mais rápido e silencioso.", Efeito = "Velocidade +8" },
	},
	{
		Id = "relampago_azul",
		Nome = "Fruta Relâmpago Azul",
		Conceito = "poder de relâmpago",
		Descricao = "Relâmpagos azuis correm pelo seu corpo: você dispara raios que saltam de inimigo em inimigo.",
		Raridade = "Epico",
		Cor = Color3.fromRGB(90, 160, 255),
		HabilidadeAtiva = { Nome = "Relâmpago em Cadeia", Descricao = "Um raio azul atinge todos os inimigos ao redor, saltando entre eles.", Dano = 85, Cooldown = 8, Alcance = 16, Tipo = "Area" },
		Passivo = { Nome = "Pele Condutora", Descricao = "A eletricidade do corpo acelera seus reflexos e seus golpes.", Efeito = "Velocidade +5, Dano +6" },
	},
	{
		Id = "vendaval",
		Nome = "Fruta Vendaval",
		Conceito = "poder de vento",
		Descricao = "Você comanda o vento: rajadas cortantes voam das suas mãos e seus passos ficam leves como uma brisa.",
		Raridade = "Incomum",
		Cor = Color3.fromRGB(180, 230, 180),
		HabilidadeAtiva = { Nome = "Rajada Cortante", Descricao = "Uma rajada de vento afiada corta o inimigo mais distante.", Dano = 45, Cooldown = 5, Alcance = 22, Tipo = "Dano" },
		Passivo = { Nome = "Passo Leve", Descricao = "O vento empurra seus passos, deixando você mais veloz.", Efeito = "Velocidade +6" },
	},
	{
		Id = "peso_do_mundo",
		Nome = "Fruta Peso do Mundo",
		Conceito = "poder de gravidade",
		Descricao = "Você controla a gravidade: esmaga os inimigos com um peso imenso e fica firme como uma montanha.",
		Raridade = "Epico",
		Cor = Color3.fromRGB(120, 90, 200),
		HabilidadeAtiva = { Nome = "Esmagamento Gravitacional", Descricao = "A gravidade aperta todos os inimigos ao redor contra o chão.", Dano = 90, Cooldown = 10, Alcance = 14, Tipo = "Area" },
		Passivo = { Nome = "Âncora Pesada", Descricao = "Seu corpo fica pesado e difícil de derrubar.", Efeito = "Defesa +12" },
	},
	{
		Id = "espelho_da_mente",
		Nome = "Fruta Espelho da Mente",
		Conceito = "poder de ilusão",
		Descricao = "Você cria ilusões perfeitas: espelhos falsos confundem os inimigos e você some bem diante dos olhos deles.",
		Raridade = "Raro",
		Cor = Color3.fromRGB(255, 150, 220),
		HabilidadeAtiva = { Nome = "Miragem", Descricao = "Você desaparece numa ilusão e reaparece alguns passos à frente.", Dano = 0, Cooldown = 8, Alcance = 20, Tipo = "Movimento" },
		Passivo = { Nome = "Mente Blindada", Descricao = "Sua mente treinada em ilusões enxerga oportunidades que ninguém vê.", Efeito = "Sorte +8" },
	},
	{
		Id = "mare_vermelha",
		Nome = "Fruta Maré Vermelha",
		Conceito = "poder de sangue",
		Descricao = "Você comanda o sangue: lâminas vermelhas cortam os inimigos e cada golpe devolve parte da sua vida.",
		Raridade = "Epico",
		Cor = Color3.fromRGB(200, 30, 50),
		HabilidadeAtiva = { Nome = "Lâmina Carmesim", Descricao = "Uma lâmina de sangue corta o inimigo próximo e devolve parte do dano como vida.", Dano = 85, Cooldown = 7, Alcance = 12, Tipo = "Dano" },
		Passivo = { Nome = "Sede de Batalha", Descricao = "O sangue dos inimigos alimenta a sua força.", Efeito = "Dano +8" },
	},
	{
		Id = "sussurro_da_selva",
		Nome = "Fruta Sussurro da Selva",
		Conceito = "poder de plantas",
		Descricao = "As plantas obedecem à sua voz: espinhos brotam do chão, vinhas prendem os inimigos e a selva cura seus ferimentos.",
		Raridade = "Incomum",
		Cor = Color3.fromRGB(60, 180, 90),
		HabilidadeAtiva = { Nome = "Espinhos Vivos", Descricao = "Espinhos brotam do chão e ferem todos os inimigos ao redor.", Dano = 40, Cooldown = 6, Alcance = 10, Tipo = "Area" },
		Passivo = { Nome = "Regeneração Natural", Descricao = "A energia da selva fecha seus ferimentos aos poucos.", Efeito = "Recupera 2 de vida por segundo" },
	},
	{
		Id = "pele_de_aco",
		Nome = "Fruta Pele de Aço",
		Conceito = "poder de metal",
		Descricao = "Sua pele vira aço: nenhuma lâmina comum atravessa você, e sua defesa fica quase impenetrável.",
		Raridade = "Incomum",
		Cor = Color3.fromRGB(170, 170, 180),
		HabilidadeAtiva = { Nome = "Muralha de Aço", Descricao = "Uma barreira de metal protege você de todo dano por 6 segundos.", Dano = 0, Cooldown = 15, Alcance = 0, Tipo = "Escudo" },
		Passivo = { Nome = "Pele de Aço", Descricao = "A pele de metal absorve os golpes inimigos.", Efeito = "Defesa +15" },
	},
}

-- Acesso rápido por Id: Frutas.PorId["chama_rubra"]
Frutas.PorId = {}
for _, fruta in ipairs(Frutas.Lista) do
	Frutas.PorId[fruta.Id] = fruta
end

-- Devolve a tabela da fruta pelo Id, ou nil se o Id não existir.
function Frutas.Buscar(id)
	return Frutas.PorId[id]
end

-- Devolve o preço de venda de uma fruta (em ouro), pela raridade dela.
-- Fruta desconhecida custa 100 de ouro.
function Frutas.Preco(frutaId)
	local fruta = Frutas.PorId[frutaId]
	if fruta then
		return PRECO_POR_RARIDADE[fruta.Raridade] or 100
	end
	return 100
end

-- Sorteia uma raridade respeitando os pesos de PESO_POR_RARIDADE.
-- Devolve o nome da raridade sorteada.
function Frutas.SortearRaridade()
	local pesoTotal = 0
	for _, peso in pairs(PESO_POR_RARIDADE) do
		pesoTotal = pesoTotal + peso
	end
	local sorteio = math.random() * pesoTotal
	local acumulado = 0
	-- Ordem fixa (do mais comum ao mais raro) para o sorteio ser estável.
	for _, nome in ipairs({ "Incomum", "Raro", "Epico", "Lendario", "Mitico" }) do
		acumulado = acumulado + PESO_POR_RARIDADE[nome]
		if sorteio <= acumulado then
			return nome
		end
	end
	return "Incomum"
end

-- Sorteia uma fruta aleatória, primeiro pela raridade (pesos acima) e
-- depois entre as frutas daquela raridade. Devolve a tabela da fruta.
function Frutas.SortearFruta()
	local raridade = Frutas.SortearRaridade()
	local candidatas = {}
	for _, fruta in ipairs(Frutas.Lista) do
		if fruta.Raridade == raridade then
			table.insert(candidatas, fruta)
		end
	end
	if #candidatas == 0 then
		return Frutas.Lista[math.random(1, #Frutas.Lista)]
	end
	return candidatas[math.random(1, #candidatas)]
end

-- Sorteia "quantidade" frutas diferentes (sem repetir o Id).
-- Se pedir mais frutas do que existem, devolve todas.
function Frutas.SortearFrutasDiferentes(quantidade)
	local copia = {}
	for _, fruta in ipairs(Frutas.Lista) do
		table.insert(copia, fruta)
	end
	local sorteadas = {}
	while #sorteadas < quantidade and #copia > 0 do
		local indice = math.random(1, #copia)
		table.insert(sorteadas, copia[indice])
		table.remove(copia, indice)
	end
	return sorteadas
end

return Frutas
