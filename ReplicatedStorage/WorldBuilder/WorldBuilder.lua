-- WorldBuilder.lua
-- ONDE COLOCAR NO ROBLOX STUDIO:
--   ReplicatedStorage > WorldBuilder (um ModuleScript com este conteudo).
--   Depois, um Script em ServerScriptService faz:
--     local WorldBuilder = require(game:GetService("ReplicatedStorage"):WaitForChild("WorldBuilder"))
--     WorldBuilder.Build()
-- O QUE FAZ:
--   Constroi o mundo inteiro do jogo "Roleta do Destino RPG" em tempo de
--   execucao, a partir de um Baseplate vazio: praca central com a Roleta do
--   Destino, vila com 5 construcoes e ancoras de NPC, 5 zonas/biomas com
--   decoracao e pads de inimigos, 4 portais de dungeon, 4 arenas no ceu
--   (y = 500), caminhos de pedra, postes de luz e a iluminacao global.
--   Expansao das cidades (adicionada depois, sem mover nada do que ja
--   existia): 5 cidades, uma por bioma, cada uma com mini-praca, a sua
--   propria Roleta do Destino em miniatura, 3 construcoes e 3 ancoras
--   de NPC; pontos de interesse (acampamento, ruinas, lago e a Torre
--   do Poder); caminhos de pedra ligando as cidades entre si; clima
--   por bioma com ParticleEmitter (neve, brasas, chuva e polen);
--   e 2 pads de inimigos a mais por zona (pads 5 e 6).
--   Adendo (elites e visual polido): 1 elite e 1 mini-chefe por bioma
--   (ver Inimigos.lua), com 2 pads "SpawnElite_<Zona>_<n>" e 1 pad
--   "SpawnMiniChefe_<Zona>" por zona; iluminacao com Atmosphere,
--   SunRaysEffect e BloomEffect; lago com agua em duas camadas e um
--   rio ligando-o ao Pantano; decoracao mais densa (mais arvores,
--   pedras e flores, mais 1 orbe de luz colorido por bioma).
--   Regiao pirata: 7a cidade, o Porto dos Corsarios, com o Mar de
--   verdade a sudoeste (centro (-400, 0, 300)), 2 navios piratas,
--   3 ilhas com palmeiras e baus, farol, e 4 pads de monstros
--   marinhos ("SpawnInimigo_Mar_1" a "_4").
--   Este modulo SO constroi o mundo. Nao cria nenhum script de gameplay,
--   nenhum sistema de combate, roleta, NPC ou dungeon. Outros modulos
--   dependem dos nomes e das posicoes definidos aqui, por isso eles nao
--   devem ser alterados sem avisar os outros modulos.
--   Todos os textos estao em pt-BR e todos os comentarios em portugues.

local WorldBuilder = {}

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

-- Nomes das pastas criadas no Workspace, na ordem do contrato.
-- "Cidades" foi adicionada pela expansão das cidades: guarda as
-- mini-praças e as mini-roletas das 5 cidades dos biomas.
local NOMES_PASTAS = { "Mundo", "Vila", "Zonas", "Dungeons", "NPCs", "Spawns", "Cidades" }

-- Cores da Roleta do Destino, na ordem: cinza, verde, azul, roxo, laranja, rosa.
local CORES_ROLETA = {
	Color3.fromRGB(150, 150, 150),
	Color3.fromRGB(0, 170, 60),
	Color3.fromRGB(0, 120, 255),
	Color3.fromRGB(150, 0, 200),
	Color3.fromRGB(255, 140, 0),
	Color3.fromRGB(255, 80, 180),
}

--------------------------------------------------------------------------------
-- Funcoes auxiliares
--------------------------------------------------------------------------------

-- Cria (ou recria, vazia) uma pasta com o nome dado, filha do Workspace.
local function NovaPasta(nome)
	local antiga = Workspace:FindFirstChild(nome)
	if antiga then
		antiga:Destroy()
	end
	local pasta = Instance.new("Folder")
	pasta.Name = nome
	pasta.Parent = Workspace
	return pasta
end

-- Cria uma parte ancorada com os parametros mais usados.
-- forma pode ser Enum.PartType.Block, Cylinder, Ball ou Wedge.
-- Quando forma nao e informada, usa Block.
local function CriarParte(pai, nome, tamanho, cframe, cor, material, transparencia, podeColidir, forma)
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.CFrame = cframe
	parte.Color = cor
	if material then
		parte.Material = material
	else
		parte.Material = Enum.Material.SmoothPlastic
	end
	if transparencia then
		parte.Transparency = transparencia
	else
		parte.Transparency = 0
	end
	if podeColidir == nil then
		parte.CanCollide = true
	else
		parte.CanCollide = podeColidir
	end
	parte.Anchored = true
	if forma then
		parte.Shape = forma
	end
	parte.Parent = pai
	return parte
end

-- Atalho para criar uma parte em uma posicao, sem rotacao.
local function CriarParteEm(pai, nome, tamanho, posicao, cor, material, transparencia, podeColidir, forma)
	return CriarParte(pai, nome, tamanho, CFrame.new(posicao), cor, material, transparencia, podeColidir, forma)
end

-- Cria uma placa vertical com texto em pt-BR.
-- A placa e uma parte fina com um SurfaceGui na face +Z (a face "de tras"
-- da parte), de modo que rotY = 0 deixa o texto virado para +Z (para o sul).
-- texto pode conter "\n" para quebrar linha. Retorna a parte da placa.
local function CriarPlaca(pai, nome, posicao, tamanho, texto, corFundo, corTexto, rotY)
	local cframe = CFrame.new(posicao) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	local placa = CriarParte(pai, nome, tamanho, cframe, corFundo, Enum.Material.Wood, 0, false)
	-- Moldura simples: uma parte um pouco maior e mais escura atras da placa.
	local moldura = CriarParte(pai, nome .. "_Moldura", tamanho + Vector3.new(1, 1, 0.2),
		cframe * CFrame.new(0, 0, -0.3), Color3.fromRGB(60, 40, 20), Enum.Material.Wood, 0, false)
	moldura.Name = nome .. "_Moldura"

	local gui = Instance.new("SurfaceGui")
	gui.Name = "PlacaGui"
	gui.Face = Enum.NormalId.Back
	gui.AlwaysOnTop = false
	gui.Parent = placa

	local rotulo = Instance.new("TextLabel")
	rotulo.Name = "Texto"
	rotulo.Size = UDim2.new(1, 0, 1, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Text = texto
	rotulo.TextColor3 = corTexto or Color3.fromRGB(255, 255, 255)
	rotulo.TextScaled = true
	rotulo.Font = Enum.Font.GothamBold
	rotulo.TextWrapped = true
	rotulo.Parent = gui

	return placa
end

-- Cria um pad invisivel, sem colisao, usado como ponto de spawn.
-- O pad fica com o topo em y = posicao.Y + 0.5 (o centro fica em posicao.Y).
local function CriarPad(pai, nome, posicao)
	return CriarParteEm(pai, nome, Vector3.new(4, 1, 4), posicao,
		Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 1, false)
end

-- Devolve uma posicao aleatoria dentro de um circulo de raio dado ao redor
-- de um centro, no chao (y = 0). Usa math.random, com semente fixa em Build,
-- para o mundo ficar igual a cada vez que o jogo inicia.
local function PosicaoAleatoriaNaZona(centro, raioMinimo, raioMaximo)
	local angulo = math.random() * math.pi * 2
	local raio = raioMinimo + math.random() * (raioMaximo - raioMinimo)
	local x = centro.X + math.cos(angulo) * raio
	local z = centro.Z + math.sin(angulo) * raio
	return Vector3.new(x, 0, z)
end

--------------------------------------------------------------------------------
-- Decoracao das zonas
--------------------------------------------------------------------------------

-- Arvore comum: tronco de madeira e copa redonda verde.
local function CriarArvore(pai, posicao, corCopa)
	local alturaTronco = 6 + math.random() * 3
	local tronco = CriarParteEm(pai, "Tronco", Vector3.new(alturaTronco, 2, 2),
		posicao + Vector3.new(0, alturaTronco / 2, 0),
		Color3.fromRGB(110, 70, 35), Enum.Material.Wood, 0, true,
		Enum.PartType.Cylinder)
	tronco.Orientation = Vector3.new(0, 0, 90)
	local tamanhoCopa = 7 + math.random() * 3
	CriarParteEm(pai, "Copa", Vector3.new(tamanhoCopa, tamanhoCopa, tamanhoCopa),
		posicao + Vector3.new(0, alturaTronco + tamanhoCopa * 0.3, 0),
		corCopa, Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Ball)
end

-- Arbusto redondo e baixo.
local function CriarArbusto(pai, posicao, cor)
	local tamanho = 2 + math.random() * 2
	CriarParteEm(pai, "Arbusto", Vector3.new(tamanho, tamanho * 0.7, tamanho),
		posicao + Vector3.new(0, tamanho * 0.35, 0),
		cor, Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
end

-- Pinheiro de gelo: tronco curto e 3 camadas de discos cada vez menores.
local function CriarPinheiroGelo(pai, posicao)
	CriarParteEm(pai, "Tronco", Vector3.new(3, 2, 2),
		posicao + Vector3.new(0, 1.5, 0),
		Color3.fromRGB(90, 60, 35), Enum.Material.Wood, 0, true,
		Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	local camadas = { 9, 7, 5 }
	for i, diametro in ipairs(camadas) do
		local altura = 3 + (i - 1) * 3
		CriarParteEm(pai, "CamadaGelo", Vector3.new(2, diametro, diametro),
			posicao + Vector3.new(0, altura, 0),
			Color3.fromRGB(170, 220, 240), Enum.Material.SmoothPlastic, 0, true,
			Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	end
end

-- Cacto: tronco vertical com dois bracos.
local function CriarCacto(pai, posicao)
	local altura = 5 + math.random() * 3
	local cor = Color3.fromRGB(40, 160, 60)
	CriarParteEm(pai, "CactoTronco", Vector3.new(altura, 2.5, 2.5),
		posicao + Vector3.new(0, altura / 2, 0),
		cor, Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	-- Braco da esquerda.
	CriarParteEm(pai, "CactoBraco", Vector3.new(3, 1.5, 1.5),
		posicao + Vector3.new(-1.5, altura * 0.6, 0),
		cor, Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	-- Braco da direita, um pouco mais alto.
	CriarParteEm(pai, "CactoBraco", Vector3.new(3, 1.5, 1.5),
		posicao + Vector3.new(1.5, altura * 0.75, 0),
		cor, Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
end

-- Pedra cinzenta achatada, de tamanho aleatorio.
local function CriarPedra(pai, posicao, cor)
	local tamanho = 3 + math.random() * 4
	CriarParteEm(pai, "Pedra", Vector3.new(tamanho, tamanho * 0.6, tamanho),
		posicao + Vector3.new(0, tamanho * 0.3, 0),
		cor or Color3.fromRGB(130, 130, 130), Enum.Material.Slate, 0, true,
		Enum.PartType.Ball)
end

-- Cristal de gelo: bloco fino, levemente transparente e brilhante.
local function CriarCristal(pai, posicao)
	local altura = 4 + math.random() * 4
	local cframe = CFrame.new(posicao + Vector3.new(0, altura / 2, 0))
		* CFrame.Angles(0, math.rad(math.random(0, 180)), math.rad(math.random(-15, 15)))
	CriarParte(pai, "Cristal", Vector3.new(2, altura, 2), cframe,
		Color3.fromRGB(120, 210, 255), Enum.Material.Neon, 0.3, false)
end

-- Arvore retorcida do pantano: tronco inclinado e copa escura e roxa.
local function CriarArvoreRetorcida(pai, posicao)
	local alturaTronco = 7 + math.random() * 3
	local inclinacao = math.random(-20, 20)
	local tronco = CriarParte(pai, "TroncoRetorcido", Vector3.new(alturaTronco, 2, 2),
		CFrame.new(posicao + Vector3.new(0, alturaTronco / 2, 0))
			* CFrame.Angles(0, 0, math.rad(inclinacao)),
		Color3.fromRGB(50, 35, 25), Enum.Material.Wood, 0, true,
		Enum.PartType.Cylinder)
	tronco.Orientation = Vector3.new(0, 0, 90 + inclinacao)
	local tamanhoCopa = 6 + math.random() * 3
	CriarParteEm(pai, "CopaSombria", Vector3.new(tamanhoCopa, tamanhoCopa * 0.7, tamanhoCopa),
		posicao + Vector3.new(inclinacao * 0.1, alturaTronco + 2, 0),
		Color3.fromRGB(80, 40, 110), Enum.Material.SmoothPlastic, 0, true,
		Enum.PartType.Ball)
end

-- Flor: caule fino verde e flor redonda colorida (rosa, amarelo,
-- branco, roxo ou laranja, sorteada).
local function CriarFlor(pai, posicao)
	local coresFlor = {
		Color3.fromRGB(255, 120, 180), Color3.fromRGB(255, 220, 80),
		Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 100, 220),
		Color3.fromRGB(255, 140, 60),
	}
	CriarParteEm(pai, "CauleFlor", Vector3.new(1.5, 0.4, 0.4),
		posicao + Vector3.new(0, 0.75, 0), Color3.fromRGB(40, 140, 50),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	CriarParteEm(pai, "Flor", Vector3.new(1.2, 1.2, 1.2),
		posicao + Vector3.new(0, 1.8, 0),
		coresFlor[math.random(1, #coresFlor)], Enum.Material.SmoothPlastic, 0, false,
		Enum.PartType.Ball)
end

-- Orbe de luz flutuante do bioma: esfera Neon com PointLight na cor
-- do bioma. E a iluminacao local colorida de cada zona (o ceu e unico
-- para o mundo todo, entao a cor do bioma vem das luzes, das
-- particulas de clima e da cor do terreno).
local function CriarOrbeLuz(pai, centro, cor)
	local orbe = CriarParteEm(pai, "OrbeLuz", Vector3.new(2, 2, 2),
		centro + Vector3.new(0, 8, 0), cor, Enum.Material.Neon, 0, false,
		Enum.PartType.Ball)
	local luz = Instance.new("PointLight")
	luz.Name = "LuzBioma"
	luz.Color = cor
	luz.Range = 25
	luz.Brightness = 1.5
	luz.Parent = orbe
end

-- Nuvem de nevoa do pantano: parte grande, escura e bem transparente.
local function CriarNevoa(pai, posicao)
	local largura = 12 + math.random() * 10
	CriarParteEm(pai, "Nevoa", Vector3.new(largura, 4, largura),
		posicao + Vector3.new(0, 3, 0),
		Color3.fromRGB(40, 30, 60), Enum.Material.SmoothPlastic, 0.8, false,
		Enum.PartType.Ball)
end

--------------------------------------------------------------------------------
-- Praca, vila e caminhos
--------------------------------------------------------------------------------

-- Constroi a praca central e a Roleta do Destino.
local function ConstruirPraca(pastaMundo)
	-- Chao circular da praca, com 120 studs de diametro e o topo em y = 0.
	local chao = CriarParteEm(pastaMundo, "ChaoPraca", Vector3.new(2, 120, 120),
		Vector3.new(0, -1, 0), Color3.fromRGB(180, 170, 150), Enum.Material.Slate,
		0, true, Enum.PartType.Cylinder)
	chao.Orientation = Vector3.new(0, 0, 90)

	-- Anel decorativo ao redor do centro da praca.
	local anel = CriarParteEm(pastaMundo, "AnelPraca", Vector3.new(1, 40, 40),
		Vector3.new(0, 0.2, 0), Color3.fromRGB(200, 170, 60), Enum.Material.SmoothPlastic,
		0, false, Enum.PartType.Cylinder)
	anel.Orientation = Vector3.new(0, 0, 90)

	-- Base da roleta: plataforma de pedra e suporte de madeira.
	CriarParteEm(pastaMundo, "BaseRoleta", Vector3.new(12, 3, 10),
		Vector3.new(0, 1.5, 0), Color3.fromRGB(120, 120, 120), Enum.Material.Slate, 0, true)
	CriarParteEm(pastaMundo, "SuporteRoleta", Vector3.new(4, 4, 4),
		Vector3.new(0, 5, 0), Color3.fromRGB(110, 70, 35), Enum.Material.Wood, 0, true)

	-- Roda vertical: disco escuro com 30 studs de diametro, centro em y = 20.
	-- O cilindro tem o eixo em X por padrao; girar 90 graus em Y deixa o
	-- eixo em Z, ou seja, a roda fica em pe, virada para o sul (+Z).
	local centroRoda = Vector3.new(0, 20, 0)
	local disco = CriarParteEm(pastaMundo, "RodaDestino", Vector3.new(2, 30, 30),
		centroRoda, Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic, 0, true,
		Enum.PartType.Cylinder)
	disco.Orientation = Vector3.new(0, 90, 0)

	-- Aro dourado um pouco maior, atras do disco, para dar acabamento.
	local aro = CriarParteEm(pastaMundo, "AroRoleta", Vector3.new(1, 32, 32),
		centroRoda + Vector3.new(0, 0, -0.8), Color3.fromRGB(200, 170, 60),
		Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder)
	aro.Orientation = Vector3.new(0, 90, 0)

	-- 6 segmentos coloridos na face da roda. Cada segmento e um painel
	-- retangular radial, girado 60 graus em relacao ao anterior.
	for i = 1, 6 do
		local angulo = math.rad((i - 1) * 60)
		local deslocamento = Vector3.new(math.sin(angulo), math.cos(angulo), 0) * 8
		local cframe = CFrame.new(centroRoda + deslocamento + Vector3.new(0, 0, 1.3))
			* CFrame.Angles(0, 0, -angulo)
		CriarParte(pastaMundo, "SegmentoRoleta_" .. i, Vector3.new(6, 11, 1), cframe,
			CORES_ROLETA[i], Enum.Material.SmoothPlastic, 0, false)
	end

	-- Cubo central dourado da roda.
	local cubo = CriarParteEm(pastaMundo, "CuboRoleta", Vector3.new(1.5, 5, 5),
		centroRoda + Vector3.new(0, 0, 1.5), Color3.fromRGB(220, 180, 60),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Cylinder)
	cubo.Orientation = Vector3.new(0, 90, 0)

	-- Ponteiro no topo da roda, apontando para baixo, em forma de losango.
	local ponteiro = CriarParte(pastaMundo, "PonteiroRoleta", Vector3.new(3, 3, 1),
		CFrame.new(0, 37, 1.5) * CFrame.Angles(0, 0, math.rad(45)),
		Color3.fromRGB(220, 180, 60), Enum.Material.Neon, 0, false)
	ponteiro.Name = "PonteiroRoleta"
	CriarParteEm(pastaMundo, "HastePonteiro", Vector3.new(1, 4, 1),
		Vector3.new(0, 39, 0), Color3.fromRGB(60, 60, 60), Enum.Material.SmoothPlastic, 0, false)

	-- Placas da roleta, viradas para o sul, onde o jogador chega.
	CriarPlaca(pastaMundo, "PlacaRoletaTitulo", Vector3.new(0, 6, 10),
		Vector3.new(20, 5, 1), "ROLETA DO DESTINO",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 220, 100), 0)
	CriarPlaca(pastaMundo, "PlacaRoletaAviso", Vector3.new(0, 2.5, 12),
		Vector3.new(24, 4, 1), "Gire uma vez. Seu destino e para sempre.",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), 0)
end

-- Constroi uma casa simples: corpo, telhado de duas aguas, porta, janelas
-- e placa com o nome. A casa fica virada para "alvo" (por padrao, a praca
-- central (0, 0, 0)); as casas das cidades passam o centro da propria
-- cidade como alvo, para ficarem viradas para a praca da cidade.
-- Retorna o CFrame da base da casa, para posicionar a ancora do NPC.
local function CriarCasa(pastaVila, nome, posicao, corParede, corTelhado, alvo)
	alvo = alvo or Vector3.new(0, 0, 0)
	local direcaoPraca = alvo - Vector3.new(posicao.X, 0, posicao.Z)
	local rotY = math.deg(math.atan2(direcaoPraca.X, direcaoPraca.Z))
	local base = CFrame.new(posicao) * CFrame.Angles(0, math.rad(rotY), 0)

	-- Corpo da casa.
	CriarParte(pastaVila, nome .. "_Corpo", Vector3.new(12, 7, 10),
		base * CFrame.new(0, 3.5, 0), corParede, Enum.Material.Wood, 0, true)
	-- Telhado de duas aguas: dois planos inclinados que se encontram no topo.
	CriarParte(pastaVila, nome .. "_TelhadoA", Vector3.new(13, 0.8, 6.5),
		base * CFrame.new(0, 8, -2.8) * CFrame.Angles(math.rad(35), 0, 0),
		corTelhado, Enum.Material.Slate, 0, true)
	CriarParte(pastaVila, nome .. "_TelhadoB", Vector3.new(13, 0.8, 6.5),
		base * CFrame.new(0, 8, 2.8) * CFrame.Angles(math.rad(-35), 0, 0),
		corTelhado, Enum.Material.Slate, 0, true)
	-- Porta na frente (+Z local) e duas janelas ao lado dela.
	CriarParte(pastaVila, nome .. "_Porta", Vector3.new(3, 5, 0.6),
		base * CFrame.new(0, 2.5, 5.1), Color3.fromRGB(70, 45, 20),
		Enum.Material.Wood, 0, false)
	CriarParte(pastaVila, nome .. "_JanelaA", Vector3.new(2.5, 2.5, 0.4),
		base * CFrame.new(-3.5, 4, 5.1), Color3.fromRGB(255, 230, 150),
		Enum.Material.SmoothPlastic, 0, false)
	CriarParte(pastaVila, nome .. "_JanelaB", Vector3.new(2.5, 2.5, 0.4),
		base * CFrame.new(3.5, 4, 5.1), Color3.fromRGB(255, 230, 150),
		Enum.Material.SmoothPlastic, 0, false)
	-- Placa com o nome da construcao, acima da porta.
	local posicaoPlaca = (base * CFrame.new(0, 7.5, 5.8)).Position
	CriarPlaca(pastaVila, "Placa_" .. nome, posicaoPlaca,
		Vector3.new(11, 3, 1), nome, Color3.fromRGB(60, 40, 20),
		Color3.fromRGB(255, 255, 255), rotY)

	return base
end

-- Constroi as 5 construcoes da vila e as ancoras invisiveis dos NPCs.
local function ConstruirVila(pastaVila, pastaNPCs)
	local casas = {
		{ nome = "Ferraria do Grom", posicao = Vector3.new(55, 0, -30),
			corParede = Color3.fromRGB(150, 110, 70), corTelhado = Color3.fromRGB(90, 90, 90),
			ancora = "NPC_Ferreiro" },
		{ nome = "Loja de Pocoes da Lia", posicao = Vector3.new(-55, 0, -30),
			corParede = Color3.fromRGB(120, 180, 120), corTelhado = Color3.fromRGB(150, 60, 90),
			ancora = "NPC_Lia" },
		{ nome = "Emporio do Barto", posicao = Vector3.new(55, 0, 35),
			corParede = Color3.fromRGB(190, 160, 110), corTelhado = Color3.fromRGB(60, 90, 140),
			ancora = "NPC_Barto" },
		{ nome = "Casa do Elder Maro", posicao = Vector3.new(-55, 0, 35),
			corParede = Color3.fromRGB(170, 140, 190), corTelhado = Color3.fromRGB(70, 70, 110),
			ancora = "NPC_Maro" },
		{ nome = "Tenda do Ze do Escambo", posicao = Vector3.new(0, 0, 62),
			corParede = Color3.fromRGB(200, 130, 60), corTelhado = Color3.fromRGB(180, 50, 50),
			ancora = "NPC_Ze" },
	}
	for _, casa in ipairs(casas) do
		local base = CriarCasa(pastaVila, casa.nome, casa.posicao, casa.corParede, casa.corTelhado)
		-- Ancora invisivel do NPC, 9 studs a frente da porta.
		local posicaoAncora = (base * CFrame.new(0, 0.5, 9)).Position
		CriarParteEm(pastaNPCs, casa.ancora, Vector3.new(3, 1, 3), posicaoAncora,
			Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 1, false)
	end
end

-- Poste de luz da vila: poste de madeira, lampada neon e, em metade dos
-- postes, uma luz de verdade (PointLight) para nao pesar o jogo.
local function CriarPoste(pastaMundo, posicao, comLuz)
	CriarParteEm(pastaMundo, "Poste", Vector3.new(6, 0.8, 0.8),
		posicao + Vector3.new(0, 3, 0), Color3.fromRGB(80, 55, 30),
		Enum.Material.Wood, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	local lampada = CriarParteEm(pastaMundo, "Lampada", Vector3.new(2, 2, 2),
		posicao + Vector3.new(0, 6.5, 0), Color3.fromRGB(255, 220, 120),
		Enum.Material.Neon, 0, false, Enum.PartType.Ball)
	if comLuz then
		local luz = Instance.new("PointLight")
		luz.Name = "LuzPoste"
		luz.Color = Color3.fromRGB(255, 220, 140)
		luz.Range = 18
		luz.Brightness = 1.5
		luz.Parent = lampada
	end
end

-- Caminho de pedra em linha reta entre dois pontos do chao.
local function CriarCaminho(pastaMundo, nome, inicio, fim)
	local meio = (inicio + fim) / 2
	local distancia = (fim - inicio).Magnitude
	local direcao = fim - inicio
	local rotY = math.deg(math.atan2(direcao.X, direcao.Z))
	CriarParte(pastaMundo, nome, Vector3.new(7, 0.4, distancia),
		CFrame.new(meio + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, math.rad(rotY), 0),
		Color3.fromRGB(150, 150, 145), Enum.Material.Slate, 0, false)
end

--------------------------------------------------------------------------------
-- Zonas / biomas
--------------------------------------------------------------------------------

-- Dados das 5 zonas: nome, id usado nos pads, centro, cor do chao e nivel.
local ZONAS = {
	{ nome = "Floresta Verde", id = "Floresta", centro = Vector3.new(0, 0, -200),
		corChao = Color3.fromRGB(34, 139, 34), nivel = "Nv. 1 a 5" },
	{ nome = "Deserto", id = "Deserto", centro = Vector3.new(250, 0, -100),
		corChao = Color3.fromRGB(215, 185, 125), nivel = "Nv. 6 a 10" },
	{ nome = "Montanha de Gelo", id = "Gelo", centro = Vector3.new(-250, 0, -100),
		corChao = Color3.fromRGB(220, 235, 245), nivel = "Nv. 11 a 15" },
	{ nome = "Pantano Sombrio", id = "Pantano", centro = Vector3.new(0, 0, 250),
		corChao = Color3.fromRGB(45, 80, 55), nivel = "Nv. 16 a 20" },
	{ nome = "Vulcao", id = "Vulcao", centro = Vector3.new(250, 0, 200),
		corChao = Color3.fromRGB(60, 60, 65), nivel = "Nv. 21 ou mais" },
}

-- Decora uma zona conforme o bioma dela. A decoracao foi adensada na
-- expansao das cidades (mais arvores, pedras e flores por zona), mas
-- sem dobrar tudo: dobrar tudo passaria de 900 partes no mundo todo
-- com as 5 cidades novas (ver notas-cidades.md). Cada zona ganha
-- tambem 3 flores e 1 orbe de luz flutuante na cor do bioma.
local function DecorarZona(pastaZonas, zona)
	local centro = zona.centro
	if zona.id == "Floresta" then
		for i = 1, 32 do
			CriarArvore(pastaZonas, PosicaoAleatoriaNaZona(centro, 20, 80),
				Color3.fromRGB(20, 120, 40))
		end
		for i = 1, 20 do
			CriarArbusto(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80),
				Color3.fromRGB(30, 140, 50))
		end
	elseif zona.id == "Deserto" then
		for i = 1, 18 do
			CriarCacto(pastaZonas, PosicaoAleatoriaNaZona(centro, 20, 80))
		end
		for i = 1, 20 do
			CriarPedra(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80),
				Color3.fromRGB(170, 150, 110))
		end
	elseif zona.id == "Gelo" then
		for i = 1, 24 do
			CriarPinheiroGelo(pastaZonas, PosicaoAleatoriaNaZona(centro, 20, 80))
		end
		for i = 1, 18 do
			CriarCristal(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80))
		end
		for i = 1, 10 do
			CriarPedra(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80),
				Color3.fromRGB(200, 215, 230))
		end
	elseif zona.id == "Pantano" then
		for i = 1, 20 do
			CriarArvoreRetorcida(pastaZonas, PosicaoAleatoriaNaZona(centro, 20, 80))
		end
		for i = 1, 14 do
			CriarNevoa(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 75))
		end
		for i = 1, 12 do
			CriarArbusto(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80),
				Color3.fromRGB(50, 30, 70))
		end
	elseif zona.id == "Vulcao" then
		for i = 1, 22 do
			CriarPedra(pastaZonas, PosicaoAleatoriaNaZona(centro, 15, 80),
				Color3.fromRGB(45, 45, 50))
		end
		-- Rios de lava: faixas longas, finas e emissivas sobre o chao.
		for i = 1, 5 do
			local posicao = PosicaoAleatoriaNaZona(centro, 20, 60)
			local rotY = math.random(0, 180)
			CriarParte(pastaZonas, "RioLava", Vector3.new(4, 0.6, 34),
				CFrame.new(posicao + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.rad(rotY), 0),
				Color3.fromRGB(255, 100, 0), Enum.Material.Neon, 0, false)
		end
		-- Pocinhas de lava: discos emissivos no chao.
		for i = 1, 8 do
			local poco = CriarParteEm(pastaZonas, "PocoLava", Vector3.new(0.6, 10, 10),
				PosicaoAleatoriaNaZona(centro, 15, 70) + Vector3.new(0, 0.3, 0),
				Color3.fromRGB(255, 120, 0), Enum.Material.Neon, 0, false,
				Enum.PartType.Cylinder)
			poco.Orientation = Vector3.new(0, 0, 90)
		end
	end
	-- Flores espalhadas pela zona (3 por zona, fora da praca da cidade).
	for i = 1, 3 do
		CriarFlor(pastaZonas, PosicaoAleatoriaNaZona(centro, 30, 80))
	end
	-- Orbe de luz flutuante na cor do bioma.
	local coresOrbe = {
		Floresta = Color3.fromRGB(150, 255, 120),
		Deserto = Color3.fromRGB(255, 220, 120),
		Gelo = Color3.fromRGB(140, 220, 255),
		Pantano = Color3.fromRGB(180, 100, 255),
		Vulcao = Color3.fromRGB(255, 120, 40),
	}
	CriarOrbeLuz(pastaZonas, centro, coresOrbe[zona.id] or Color3.fromRGB(255, 255, 255))
end

-- Constroi o chao, a placa e os 6 pads de inimigos de cada zona.
local function ConstruirZonas(pastaZonas, pastaSpawns)
	for _, zona in ipairs(ZONAS) do
		-- Chao circular da zona, com 170 studs de diametro e o topo em y = 0.
		local chao = CriarParteEm(pastaZonas, "Chao_" .. zona.id, Vector3.new(2, 170, 170),
			zona.centro + Vector3.new(0, -1, 0), zona.corChao, Enum.Material.SmoothPlastic,
			0, true, Enum.PartType.Cylinder)
		chao.Orientation = Vector3.new(0, 0, 90)

		-- Placa com o nome e o nivel recomendado, na borda voltada para a praca.
		local direcaoPraca = Vector3.new(-zona.centro.X, 0, -zona.centro.Z)
		local distanciaPraca = direcaoPraca.Magnitude
		local direcaoUnit = direcaoPraca / distanciaPraca
		local rotY = math.deg(math.atan2(direcaoUnit.X, direcaoUnit.Z))
		local posicaoPlaca = zona.centro + direcaoUnit * 80 + Vector3.new(0, 3, 0)
		CriarPlaca(pastaZonas, "Placa_" .. zona.id, posicaoPlaca,
			Vector3.new(18, 6, 1), zona.nome .. "\n" .. zona.nivel,
			Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), rotY)

		-- 6 pads de spawn de inimigos, espalhados pela zona.
		-- Os pads 5 e 6 foram adicionados pela expansão das cidades.
		local deslocamentos = {
			Vector3.new(-35, 0, -35), Vector3.new(35, 0, -35),
			Vector3.new(-35, 0, 35), Vector3.new(35, 0, 35),
			Vector3.new(0, 0, -55), Vector3.new(0, 0, 55),
		}
		for n = 1, 6 do
			local posicaoPad = zona.centro + deslocamentos[n] + Vector3.new(0, 0.5, 0)
			CriarPad(pastaSpawns, "SpawnInimigo_" .. zona.id .. "_" .. n, posicaoPad)
		end

		-- 2 pads de elite e 1 pad de mini-chefe (expansão dos monstros).
		-- O CombatService.SpawnDePads só procura pads "SpawnInimigo_",
		-- então estes pads não geram monstros sozinhos: o spawn deles
		-- precisa de um gancho próprio (ver notas-cidades.md).
		local deslocamentosElite = { Vector3.new(-55, 0, 0), Vector3.new(55, 0, 0) }
		for n = 1, 2 do
			local posicaoPad = zona.centro + deslocamentosElite[n] + Vector3.new(0, 0.5, 0)
			CriarPad(pastaSpawns, "SpawnElite_" .. zona.id .. "_" .. n, posicaoPad)
		end
		local posicaoMiniChefe = zona.centro + Vector3.new(0, 0, -70) + Vector3.new(0, 0.5, 0)
		CriarPad(pastaSpawns, "SpawnMiniChefe_" .. zona.id, posicaoMiniChefe)

		DecorarZona(pastaZonas, zona)
	end
end

--------------------------------------------------------------------------------
-- Cidades dos biomas (expansao das cidades)
--------------------------------------------------------------------------------

-- Dados das 5 cidades, uma por bioma, no centro da zona correspondente.
-- Os centros sao EXATAMENTE os mesmos das zonas (ver ZONAS acima) e da
-- tabela de Cidades.lua; nada do mundo antigo foi movido para caber aqui.
-- "casas" tem 3 construcoes por cidade, com nome, deslocamento em relacao
-- ao centro da cidade e cores de parede e telhado.
local CIDADES = {
	{
		id = "VilaVerdejante", nome = "Vila Verdejante", bioma = "Floresta Verde",
		centro = Vector3.new(0, 0, -200), cor = Color3.fromRGB(34, 139, 34),
		casas = {
			{ nome = "Casa do Guarda Florestal", deslocamento = Vector3.new(28, 0, -18),
				corParede = Color3.fromRGB(150, 110, 70), corTelhado = Color3.fromRGB(40, 120, 50) },
			{ nome = "Loja de Ervas da Flora", deslocamento = Vector3.new(-28, 0, -18),
				corParede = Color3.fromRGB(120, 180, 120), corTelhado = Color3.fromRGB(150, 60, 90) },
			{ nome = "Taverna Verdejante", deslocamento = Vector3.new(0, 0, 30),
				corParede = Color3.fromRGB(190, 160, 110), corTelhado = Color3.fromRGB(60, 90, 140) },
		},
	},
	{
		id = "VilaAreia", nome = "Vila Areia", bioma = "Deserto",
		centro = Vector3.new(250, 0, -100), cor = Color3.fromRGB(215, 185, 125),
		casas = {
			{ nome = "Casa do Mercador Areia", deslocamento = Vector3.new(28, 0, -18),
				corParede = Color3.fromRGB(200, 170, 110), corTelhado = Color3.fromRGB(180, 120, 60) },
			{ nome = "Loja de Tapetes do Saad", deslocamento = Vector3.new(-28, 0, -18),
				corParede = Color3.fromRGB(220, 190, 130), corTelhado = Color3.fromRGB(150, 60, 60) },
			{ nome = "Taverna do Oasis", deslocamento = Vector3.new(0, 0, 30),
				corParede = Color3.fromRGB(190, 150, 100), corTelhado = Color3.fromRGB(90, 90, 90) },
		},
	},
	{
		id = "VilaNeve", nome = "Vila Neve", bioma = "Montanha de Gelo",
		centro = Vector3.new(-250, 0, -100), cor = Color3.fromRGB(170, 220, 240),
		casas = {
			{ nome = "Casa do Cacador de Gelo", deslocamento = Vector3.new(28, 0, -18),
				corParede = Color3.fromRGB(180, 190, 200), corTelhado = Color3.fromRGB(90, 130, 180) },
			{ nome = "Loja de Peles da Nieve", deslocamento = Vector3.new(-28, 0, -18),
				corParede = Color3.fromRGB(200, 210, 220), corTelhado = Color3.fromRGB(60, 90, 140) },
			{ nome = "Taverna do Fogo Quente", deslocamento = Vector3.new(0, 0, 30),
				corParede = Color3.fromRGB(170, 150, 130), corTelhado = Color3.fromRGB(180, 50, 50) },
		},
	},
	{
		id = "VilaBruma", nome = "Vila Bruma", bioma = "Pântano Sombrio",
		centro = Vector3.new(0, 0, 250), cor = Color3.fromRGB(120, 60, 160),
		casas = {
			{ nome = "Casa da Vidente Bruma", deslocamento = Vector3.new(28, 0, -18),
				corParede = Color3.fromRGB(140, 110, 170), corTelhado = Color3.fromRGB(70, 40, 110) },
			{ nome = "Loja de Pocoes da Bruma", deslocamento = Vector3.new(-28, 0, -18),
				corParede = Color3.fromRGB(110, 140, 110), corTelhado = Color3.fromRGB(80, 40, 110) },
			{ nome = "Taverna da Nevoa", deslocamento = Vector3.new(0, 0, 30),
				corParede = Color3.fromRGB(150, 130, 110), corTelhado = Color3.fromRGB(60, 60, 90) },
		},
	},
	{
		id = "VilaBrasa", nome = "Vila Brasa", bioma = "Vulcão",
		centro = Vector3.new(250, 0, 200), cor = Color3.fromRGB(255, 100, 0),
		casas = {
			{ nome = "Ferraria da Brasa", deslocamento = Vector3.new(28, 0, -18),
				corParede = Color3.fromRGB(150, 110, 70), corTelhado = Color3.fromRGB(90, 90, 90) },
			{ nome = "Loja de Minerios do Ferro", deslocamento = Vector3.new(-28, 0, -18),
				corParede = Color3.fromRGB(180, 140, 100), corTelhado = Color3.fromRGB(180, 50, 50) },
			{ nome = "Taverna do Magma", deslocamento = Vector3.new(0, 0, 30),
				corParede = Color3.fromRGB(190, 160, 110), corTelhado = Color3.fromRGB(60, 60, 65) },
		},
	},
}

-- Constroi uma copia visual menor da Roleta do Destino, com o mesmo
-- formato da roleta central: disco escuro, aro dourado, 6 segmentos
-- coloridos, cubo central e ponteiro no topo. E so decoracao: o giro
-- de verdade continua sendo feito pela Roleta do Destino central,
-- pela interface (RouletteUI). A mini-roleta tem cerca de metade do
-- tamanho da central (disco de 16 studs, centro em y = 11).
local function ConstruirMiniRoleta(pastaCidades, centro, nomeCidade)
	local prefixo = "MiniRoleta_" .. nomeCidade

	-- Base de pedra e suporte de madeira.
	CriarParteEm(pastaCidades, prefixo .. "_Base", Vector3.new(7, 2, 6),
		centro + Vector3.new(0, 1, 0), Color3.fromRGB(120, 120, 120),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaCidades, prefixo .. "_Suporte", Vector3.new(2.5, 2.5, 2.5),
		centro + Vector3.new(0, 3, 0), Color3.fromRGB(110, 70, 35),
		Enum.Material.Wood, 0, true)

	-- Roda vertical: disco escuro com 16 studs de diametro, centro em y = 11.
	local centroRoda = centro + Vector3.new(0, 11, 0)
	local disco = CriarParteEm(pastaCidades, prefixo .. "_Roda", Vector3.new(1.5, 16, 16),
		centroRoda, Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic, 0, true,
		Enum.PartType.Cylinder)
	disco.Orientation = Vector3.new(0, 90, 0)

	-- Aro dourado um pouco maior, atras do disco.
	local aro = CriarParteEm(pastaCidades, prefixo .. "_Aro", Vector3.new(1, 17.5, 17.5),
		centroRoda + Vector3.new(0, 0, -0.6), Color3.fromRGB(200, 170, 60),
		Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder)
	aro.Orientation = Vector3.new(0, 90, 0)

	-- 6 segmentos coloridos na face da roda, girados 60 graus entre si.
	for i = 1, 6 do
		local angulo = math.rad((i - 1) * 60)
		local deslocamento = Vector3.new(math.sin(angulo), math.cos(angulo), 0) * 4.5
		local cframe = CFrame.new(centroRoda + deslocamento + Vector3.new(0, 0, 1))
			* CFrame.Angles(0, 0, -angulo)
		CriarParte(pastaCidades, prefixo .. "_Segmento_" .. i, Vector3.new(3.5, 6, 0.8), cframe,
			CORES_ROLETA[i], Enum.Material.SmoothPlastic, 0, false)
	end

	-- Cubo central dourado e ponteiro no topo da roda.
	local cubo = CriarParteEm(pastaCidades, prefixo .. "_Cubo", Vector3.new(1.2, 3, 3),
		centroRoda + Vector3.new(0, 0, 1.2), Color3.fromRGB(220, 180, 60),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Cylinder)
	cubo.Orientation = Vector3.new(0, 90, 0)
	CriarParte(pastaCidades, prefixo .. "_Ponteiro", Vector3.new(2, 2, 0.8),
		CFrame.new(centro + Vector3.new(0, 20.5, 1.2)) * CFrame.Angles(0, 0, math.rad(45)),
		Color3.fromRGB(220, 180, 60), Enum.Material.Neon, 0, false)
	CriarParteEm(pastaCidades, prefixo .. "_HastePonteiro", Vector3.new(0.8, 2.5, 0.8),
		centro + Vector3.new(0, 22, 0), Color3.fromRGB(60, 60, 60),
		Enum.Material.SmoothPlastic, 0, false)
end

-- Constroi uma cidade: mini-praca circular com a mini-roleta no centro,
-- placa com o nome da cidade, 3 construcoes com placa e 3 ancoras
-- invisiveis de NPC ("NPC_<IdCidade>_1/2/3") na frente das portas.
local function ConstruirCidade(pastaCidades, pastaVila, pastaNPCs, cidade)
	local centro = cidade.centro

	-- Chao circular da mini-praca, com 44 studs de diametro e o topo em y = 0.
	local chao = CriarParteEm(pastaCidades, "Praca_" .. cidade.id, Vector3.new(2, 44, 44),
		centro + Vector3.new(0, -1, 0), Color3.fromRGB(180, 170, 150),
		Enum.Material.Slate, 0, true, Enum.PartType.Cylinder)
	chao.Orientation = Vector3.new(0, 0, 90)

	-- Anel decorativo com a cor da cidade ao redor do centro da praca.
	local anel = CriarParteEm(pastaCidades, "Anel_" .. cidade.id, Vector3.new(1, 26, 26),
		centro + Vector3.new(0, 0.2, 0), cidade.cor, Enum.Material.SmoothPlastic,
		0, false, Enum.PartType.Cylinder)
	anel.Orientation = Vector3.new(0, 0, 90)

	-- A mini-roleta fica no centro da praca, virada para o sul (+Z).
	ConstruirMiniRoleta(pastaCidades, centro, cidade.id)

	-- Placa com o nome e o bioma da cidade, na borda voltada para a praca central.
	local direcaoPraca = Vector3.new(-centro.X, 0, -centro.Z)
	local distanciaPraca = direcaoPraca.Magnitude
	local direcaoUnit = direcaoPraca / distanciaPraca
	local rotY = math.deg(math.atan2(direcaoUnit.X, direcaoUnit.Z))
	local posicaoPlaca = centro + direcaoUnit * 24 + Vector3.new(0, 3, 0)
	CriarPlaca(pastaCidades, "Placa_" .. cidade.id, posicaoPlaca,
		Vector3.new(16, 6, 1), cidade.nome .. "\n" .. cidade.bioma,
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), rotY)

	-- 3 construcoes ao redor da praca, viradas para o centro da cidade,
	-- cada uma com a sua ancora invisivel de NPC na frente da porta.
	for i, casa in ipairs(cidade.casas) do
		local posicaoCasa = centro + casa.deslocamento
		local base = CriarCasa(pastaVila, casa.nome, posicaoCasa,
			casa.corParede, casa.corTelhado, centro)
		local posicaoAncora = (base * CFrame.new(0, 0.5, 9)).Position
		CriarParteEm(pastaNPCs, "NPC_" .. cidade.id .. "_" .. i, Vector3.new(3, 1, 3),
			posicaoAncora, Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic, 1, false)
	end
end

-- Constroi as 5 cidades dos biomas.
local function ConstruirCidades(pastaCidades, pastaVila, pastaNPCs)
	for _, cidade in ipairs(CIDADES) do
		ConstruirCidade(pastaCidades, pastaVila, pastaNPCs, cidade)
	end
end

--------------------------------------------------------------------------------
-- Pontos de interesse entre as cidades
--------------------------------------------------------------------------------

-- Acampamento de viajantes: duas tendas, fogueira com luz e troncos.
-- Fica no quadrante sudoeste, entre a praca e o Pantano, fora das zonas.
local function ConstruirAcampamento(pastaMundo)
	local centro = Vector3.new(-80, 0, 80)
	-- Tenda 1: base e telhado triangular (Wedge).
	CriarParteEm(pastaMundo, "Acampamento_Tenda1Base", Vector3.new(8, 1, 6),
		centro + Vector3.new(-8, 0.5, 0), Color3.fromRGB(200, 130, 60),
		Enum.Material.SmoothPlastic, 0, true)
	CriarParte(pastaMundo, "Acampamento_Tenda1Telhado", Vector3.new(8, 4, 6),
		CFrame.new(centro + Vector3.new(-8, 3, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(180, 90, 50), Enum.Material.SmoothPlastic, 0, true,
		Enum.PartType.Wedge)
	-- Tenda 2, virada para o outro lado.
	CriarParteEm(pastaMundo, "Acampamento_Tenda2Base", Vector3.new(8, 1, 6),
		centro + Vector3.new(8, 0.5, -4), Color3.fromRGB(200, 130, 60),
		Enum.Material.SmoothPlastic, 0, true)
	CriarParte(pastaMundo, "Acampamento_Tenda2Telhado", Vector3.new(8, 4, 6),
		CFrame.new(centro + Vector3.new(8, 3, -4)) * CFrame.Angles(0, math.rad(-90), 0),
		Color3.fromRGB(180, 90, 50), Enum.Material.SmoothPlastic, 0, true,
		Enum.PartType.Wedge)
	-- Fogueira: circulo de pedras e chama neon com luz.
	for i = 1, 6 do
		local angulo = math.rad((i - 1) * 60)
		CriarParteEm(pastaMundo, "Acampamento_PedraFogueira",
			Vector3.new(1.5, 1.5, 1.5),
			centro + Vector3.new(math.cos(angulo) * 2.5, 0.7, math.sin(angulo) * 2.5),
			Color3.fromRGB(130, 130, 130), Enum.Material.Slate, 0, true,
			Enum.PartType.Ball)
	end
	local chama = CriarParteEm(pastaMundo, "Acampamento_Chama", Vector3.new(2, 3, 2),
		centro + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 140, 0),
		Enum.Material.Neon, 0, false, Enum.PartType.Ball)
	local luz = Instance.new("PointLight")
	luz.Name = "LuzFogueira"
	luz.Color = Color3.fromRGB(255, 160, 60)
	luz.Range = 20
	luz.Brightness = 2
	luz.Parent = chama
	-- Troncos para sentar ao redor da fogueira.
	CriarParteEm(pastaMundo, "Acampamento_TroncoA", Vector3.new(5, 1, 1),
		centro + Vector3.new(0, 0.5, 7), Color3.fromRGB(110, 70, 35),
		Enum.Material.Wood, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	CriarParteEm(pastaMundo, "Acampamento_TroncoB", Vector3.new(5, 1, 1),
		centro + Vector3.new(0, 0.5, -7), Color3.fromRGB(110, 70, 35),
		Enum.Material.Wood, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	CriarPlaca(pastaMundo, "Placa_Acampamento", centro + Vector3.new(0, 4, 14),
		Vector3.new(16, 4, 1), "Acampamento\nDescanse aqui, viajante.",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), 0)
end

-- Ruinas antigas: pilares quebrados de alturas diferentes e blocos caidos.
-- Ficam no quadrante noroeste, entre a Floresta e a Montanha de Gelo.
local function ConstruirRuinas(pastaMundo)
	local centro = Vector3.new(-120, 0, -180)
	local alturas = { 10, 6, 12, 4 }
	local posicoes = {
		Vector3.new(-6, 0, -6), Vector3.new(6, 0, -6),
		Vector3.new(-6, 0, 6), Vector3.new(6, 0, 6),
	}
	for i, posicao in ipairs(posicoes) do
		CriarParteEm(pastaMundo, "Ruinas_Pilar" .. i, Vector3.new(3, alturas[i], 3),
			centro + posicao + Vector3.new(0, alturas[i] / 2, 0),
			Color3.fromRGB(140, 140, 135), Enum.Material.Slate, 0, true)
	end
	-- Blocos caidos no chao, levemente girados.
	CriarParte(pastaMundo, "Ruinas_BlocoCaidoA", Vector3.new(5, 2, 3),
		CFrame.new(centro + Vector3.new(0, 1, -12)) * CFrame.Angles(0, math.rad(30), 0),
		Color3.fromRGB(130, 130, 125), Enum.Material.Slate, 0, true)
	CriarParte(pastaMundo, "Ruinas_BlocoCaidoB", Vector3.new(4, 2, 3),
		CFrame.new(centro + Vector3.new(10, 1, 10)) * CFrame.Angles(0, math.rad(-20), 0),
		Color3.fromRGB(130, 130, 125), Enum.Material.Slate, 0, true)
	-- Chao de pedra das ruinas.
	local chao = CriarParteEm(pastaMundo, "Ruinas_Chao", Vector3.new(1, 30, 30),
		centro + Vector3.new(0, 0.1, 0), Color3.fromRGB(150, 150, 145),
		Enum.Material.Slate, 0, false, Enum.PartType.Cylinder)
	chao.Orientation = Vector3.new(0, 0, 90)
	CriarPlaca(pastaMundo, "Placa_Ruinas", centro + Vector3.new(0, 4, 18),
		Vector3.new(16, 4, 1), "Ruinas Antigas\nQuem construiu isto?",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), 0)
end

-- Lago Espelho: agua de verdade em duas camadas transparentes azuis
-- (uma mais escura embaixo e uma mais clara em cima, para dar
-- profundidade), pedras na margem e um rio que sai do lago em direcao
-- ao Pantano Sombrio. Fica no quadrante sudeste, entre o Pantano e o
-- Vulcao. Partes de agua sao SmoothPlastic transparente: nao existe
-- material de agua para partes no Roblox, so no terreno.
local function ConstruirLago(pastaMundo)
	local centro = Vector3.new(120, 0, 120)
	-- Camada de baixo: azul escuro, mais transparente.
	local aguaFundo = CriarParteEm(pastaMundo, "Lago_AguaFundo", Vector3.new(1, 50, 50),
		centro + Vector3.new(0, 0.15, 0), Color3.fromRGB(30, 90, 180),
		Enum.Material.SmoothPlastic, 0.3, false, Enum.PartType.Cylinder)
	aguaFundo.Orientation = Vector3.new(0, 0, 90)
	-- Camada de cima: azul claro, menos transparente, com brilho da agua.
	local agua = CriarParteEm(pastaMundo, "Lago_Agua", Vector3.new(1, 50, 50),
		centro + Vector3.new(0, 0.35, 0), Color3.fromRGB(60, 140, 220),
		Enum.Material.SmoothPlastic, 0.45, false, Enum.PartType.Cylinder)
	agua.Orientation = Vector3.new(0, 0, 90)
	for i = 1, 5 do
		local angulo = math.rad((i - 1) * 72)
		CriarPedra(pastaMundo, centro + Vector3.new(math.cos(angulo) * 26, 0, math.sin(angulo) * 26),
			Color3.fromRGB(130, 130, 130))
	end
	-- Rio ligando o lago ao Pantano: 3 trechos de agua azul e
	-- transparente, levemente girados para acompanhar a curva.
	local trechosRio = {
		{ centro = Vector3.new(100, 0, 145), rotY = -25 },
		{ centro = Vector3.new(72, 0, 178), rotY = -35 },
		{ centro = Vector3.new(42, 0, 210), rotY = -30 },
	}
	for i, trecho in ipairs(trechosRio) do
		CriarParte(pastaMundo, "Rio_Trecho" .. i, Vector3.new(8, 0.5, 42),
			CFrame.new(trecho.centro + Vector3.new(0, 0.25, 0))
				* CFrame.Angles(0, math.rad(trecho.rotY), 0),
			Color3.fromRGB(60, 140, 220), Enum.Material.SmoothPlastic, 0.4, false)
	end
	CriarPlaca(pastaMundo, "Placa_Lago", centro + Vector3.new(0, 4, 30),
		Vector3.new(16, 4, 1), "Lago Espelho\nAs aguas refletem o ceu.",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), 0)
end

-- Torre do Poder: a torre alta e escura do Rei Sombrio Malachar, com o
-- topo brilhante. Fica em (0, 0, -380), alem da Floresta Verde, fora de
-- todas as zonas. E o destino final da jornada: derrotar Malachar e
-- virar a Lenda Viva.
local function ConstruirTorreDoPoder(pastaMundo)
	local centro = Vector3.new(0, 0, -380)
	-- Base larga de pedra escura.
	CriarParteEm(pastaMundo, "Torre_Base", Vector3.new(26, 4, 26),
		centro + Vector3.new(0, 2, 0), Color3.fromRGB(50, 45, 60),
		Enum.Material.Slate, 0, true)
	-- Torre: cilindro alto e escuro, com 70 studs de altura.
	local torre = CriarParteEm(pastaMundo, "Torre_Corpo", Vector3.new(70, 18, 18),
		centro + Vector3.new(0, 4 + 35, 0), Color3.fromRGB(35, 25, 50),
		Enum.Material.Slate, 0, true, Enum.PartType.Cylinder)
	torre.Orientation = Vector3.new(0, 0, 90)
	-- Ameias no topo da torre.
	for _, deslocamento in ipairs({
		Vector3.new(-8, 0, -8), Vector3.new(8, 0, -8),
		Vector3.new(-8, 0, 8), Vector3.new(8, 0, 8),
	}) do
		CriarParteEm(pastaMundo, "Torre_Ameia", Vector3.new(4, 3, 3),
			centro + deslocamento + Vector3.new(0, 75, 0),
			Color3.fromRGB(35, 25, 50), Enum.Material.Slate, 0, true)
	end
	-- Topo brilhante: orbe roxo neon com luz, visivel de longe.
	local orbe = CriarParteEm(pastaMundo, "Torre_Orbe", Vector3.new(8, 8, 8),
		centro + Vector3.new(0, 78, 0), Color3.fromRGB(160, 40, 220),
		Enum.Material.Neon, 0, false, Enum.PartType.Ball)
	local luz = Instance.new("PointLight")
	luz.Name = "LuzTorre"
	luz.Color = Color3.fromRGB(170, 60, 230)
	luz.Range = 40
	luz.Brightness = 2
	luz.Parent = orbe
	-- Porta escura na frente da torre, virada para a Floresta (sul).
	CriarParteEm(pastaMundo, "Torre_Porta", Vector3.new(6, 10, 1),
		centro + Vector3.new(0, 5, 9.5), Color3.fromRGB(20, 15, 30),
		Enum.Material.SmoothPlastic, 0, false)
	CriarPlaca(pastaMundo, "Placa_Torre", centro + Vector3.new(0, 14, 12),
		Vector3.new(24, 6, 1), "Torre do Poder\nLar do Rei Sombrio Malachar",
		Color3.fromRGB(30, 15, 40), Color3.fromRGB(200, 120, 255), 0)
end

-- Constroi os 4 pontos de interesse entre as cidades.
local function ConstruirPontosInteresse(pastaMundo)
	ConstruirAcampamento(pastaMundo)
	ConstruirRuinas(pastaMundo)
	ConstruirLago(pastaMundo)
	ConstruirTorreDoPoder(pastaMundo)
end

-- Caminhos de pedra ligando as 5 cidades entre si, em anel:
-- Verdejante -> Areia -> Brasa -> Bruma -> Neve -> Verdejante.
-- Cada caminho vai da borda de uma mini-praca ate a borda da outra,
-- sem passar por cima das pracas nem da praca central.
local function ConstruirCaminhosEntreCidades(pastaMundo)
	local ordem = { "VilaVerdejante", "VilaAreia", "VilaBrasa", "VilaBruma", "VilaNeve" }
	local centros = {}
	for _, cidade in ipairs(CIDADES) do
		centros[cidade.id] = cidade.centro
	end
	for i = 1, #ordem do
		local idA = ordem[i]
		local idB = ordem[(i % #ordem) + 1]
		local centroA = centros[idA]
		local centroB = centros[idB]
		local direcao = centroB - centroA
		local distancia = direcao.Magnitude
		local direcaoUnit = direcao / distancia
		local inicio = centroA + direcaoUnit * 24
		local fim = centroB - direcaoUnit * 24
		CriarCaminho(pastaMundo, "Caminho_Cidades_" .. idA .. "_" .. idB, inicio, fim)
	end
end

--------------------------------------------------------------------------------
-- Clima por bioma (ParticleEmitter)
--------------------------------------------------------------------------------

-- Cria um emissor de clima sobre uma zona: uma parte invisivel e sem
-- colisao, bem acima do chao, com um ParticleEmitter que solta as
-- particulas para baixo (ou flutuando, no caso do polen).
-- "config" traz Cor, Tamanho, Taxa, TempoVida, Velocidade, Angulo e
-- se as particulas emitem luz propria (EmissaoLuz).
local function CriarEmissorClima(pastaZonas, nome, centro, altura, config)
	local emissor = CriarParteEm(pastaZonas, "Clima_" .. nome, Vector3.new(160, 1, 160),
		centro + Vector3.new(0, altura, 0), Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic, 1, false)
	local particulas = Instance.new("ParticleEmitter")
	particulas.Name = "Particulas_" .. nome
	particulas.Color = ColorSequence.new(config.Cor)
	particulas.Size = NumberSequence.new(config.Tamanho)
	particulas.Transparency = NumberSequence.new(config.Transparencia or 0)
	particulas.Lifetime = NumberRange.new(config.TempoVida[1], config.TempoVida[2])
	particulas.Rate = config.Taxa
	particulas.Speed = NumberRange.new(config.Velocidade[1], config.Velocidade[2])
	particulas.SpreadAngle = Vector2.new(config.Angulo, config.Angulo)
	particulas.EmissionDirection = config.Direcao or Enum.NormalId.Bottom
	particulas.LightEmission = config.EmissaoLuz or 0
	particulas.Parent = emissor
	return emissor
end

-- Um clima por bioma: neve na Montanha de Gelo, brasas no Vulcao,
-- chuva fina no Pantano e polen/vaga-lumes na Floresta Verde.
-- O Deserto nao tem clima: o ceu limpo faz parte do bioma.
local function ConstruirClima(pastaZonas)
	-- Neve caindo: flocos brancos, lentos, sobre a Montanha de Gelo.
	CriarEmissorClima(pastaZonas, "Neve", Vector3.new(-250, 0, -100), 45, {
		Cor = Color3.fromRGB(255, 255, 255), Tamanho = 1.5, Taxa = 150,
		TempoVida = { 8, 12 }, Velocidade = { 6, 10 }, Angulo = 15,
	})
	-- Cinzas e brasas: particulas laranja que brilham sobre o Vulcao.
	CriarEmissorClima(pastaZonas, "Brasas", Vector3.new(250, 0, 200), 25, {
		Cor = Color3.fromRGB(255, 140, 0), Tamanho = 1, Taxa = 80,
		TempoVida = { 4, 6 }, Velocidade = { 4, 8 }, Angulo = 35,
		Transparencia = 0.1, EmissaoLuz = 0.8,
	})
	-- Chuva fina: gotas azuis e rapidas sobre o Pantano Sombrio.
	CriarEmissorClima(pastaZonas, "Chuva", Vector3.new(0, 0, 250), 45, {
		Cor = Color3.fromRGB(150, 200, 255), Tamanho = 0.4, Taxa = 250,
		TempoVida = { 3, 4 }, Velocidade = { 30, 40 }, Angulo = 5,
		Transparencia = 0.2,
	})
	-- Polen e vaga-lumes: particulas verde-amareladas que flutuam
	-- devagar sobre a Floresta Verde.
	CriarEmissorClima(pastaZonas, "Polen", Vector3.new(0, 0, -200), 8, {
		Cor = Color3.fromRGB(200, 255, 100), Tamanho = 0.9, Taxa = 50,
		TempoVida = { 6, 10 }, Velocidade = { 1, 3 }, Angulo = 180,
		Transparencia = 0.2, EmissaoLuz = 1, Direcao = Enum.NormalId.Top,
	})
end

--------------------------------------------------------------------------------
-- Regiao pirata (Porto dos Corsarios e o Mar)
--------------------------------------------------------------------------------

-- Centro do Mar e da cidade pirata. O Mar fica a sudoeste do mapa,
-- longe de todas as zonas: a zona mais proxima e o Pantano, a mais de
-- 400 studs do centro do Mar, e nada do mundo antigo foi movido.
local CENTRO_MAR = Vector3.new(-400, 0, 300)
local CENTRO_PIRATA = Vector3.new(-275, 0, 225)
local RAIO_MAR = 120

-- Palmeira: tronco inclinado, 4 folhas achatadas no topo e 2 cocos.
local function CriarPalmeira(pai, posicao)
	local topo = posicao + Vector3.new(0, 7, 0)
	CriarParte(pai, "TroncoPalmeira", Vector3.new(7, 1, 1),
		CFrame.new(posicao + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(12)),
		Color3.fromRGB(110, 70, 35), Enum.Material.Wood, 0, true, Enum.PartType.Cylinder)
	local folhas = {
		Vector3.new(2.5, 0.5, 0), Vector3.new(-2.5, 0.5, 0),
		Vector3.new(0, 0.5, 2.5), Vector3.new(0, 0.5, -2.5),
	}
	for _, deslocamento in ipairs(folhas) do
		CriarParteEm(pai, "FolhaPalmeira", Vector3.new(4, 0.6, 2),
			topo + deslocamento, Color3.fromRGB(30, 140, 50),
			Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
	end
	CriarParteEm(pai, "Coco", Vector3.new(0.8, 0.8, 0.8),
		topo + Vector3.new(0.8, -0.5, 0), Color3.fromRGB(90, 60, 30),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
	CriarParteEm(pai, "Coco", Vector3.new(0.8, 0.8, 0.8),
		topo + Vector3.new(-0.8, -0.5, 0), Color3.fromRGB(90, 60, 30),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
end

-- Bau decorativo de tesouro: caixa de madeira, tampa e fechadura dourada.
local function CriarBau(pai, posicao, rotY)
	local base = CFrame.new(posicao) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	CriarParte(pai, "Bau_Base", Vector3.new(3, 1.5, 2),
		base * CFrame.new(0, 0.75, 0), Color3.fromRGB(110, 70, 35),
		Enum.Material.Wood, 0, true)
	CriarParte(pai, "Bau_Tampa", Vector3.new(3, 1, 2),
		base * CFrame.new(0, 2, 0), Color3.fromRGB(140, 90, 45),
		Enum.Material.Wood, 0, true)
	CriarParte(pai, "Bau_Fechadura", Vector3.new(0.6, 0.8, 0.3),
		base * CFrame.new(0, 1.5, 1.1), Color3.fromRGB(220, 180, 60),
		Enum.Material.SmoothPlastic, 0, false)
end

-- Uma ilha pequena: disco de areia, 2 palmeiras e 1 bau de tesouro.
local function CriarIlha(pastaMundo, centro, rotY)
	local areia = CriarParteEm(pastaMundo, "Ilha_Areia", Vector3.new(1, 30, 30),
		centro + Vector3.new(0, 0, 0), Color3.fromRGB(220, 200, 140),
		Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder)
	areia.Orientation = Vector3.new(0, 0, 90)
	CriarPalmeira(pastaMundo, centro + Vector3.new(-6, 0.5, -4))
	CriarPalmeira(pastaMundo, centro + Vector3.new(7, 0.5, 5))
	CriarBau(pastaMundo, centro + Vector3.new(0, 0.5, -8), rotY or 0)
end

-- Navio pirata: casco de madeira, proa levantada, popa alta, mastro,
-- 2 velas vermelhas, ninho de corvo e bandeira preta com caveira
-- BRANCA generica (bola branca, olhos pretos e ossos cruzados).
-- Nenhum simbolo de obra existente: so caveira e ossos, o desenho
-- classico de bandeira pirata.
local function CriarNavioPirata(pastaMundo, nome, centro, rotY)
	local base = CFrame.new(centro) * CFrame.Angles(0, math.rad(rotY), 0)
	-- Casco e convés.
	CriarParte(pastaMundo, nome .. "_Casco", Vector3.new(18, 4, 7),
		base * CFrame.new(0, 2, 0), Color3.fromRGB(90, 60, 35),
		Enum.Material.Wood, 0, true)
	CriarParte(pastaMundo, nome .. "_Conves", Vector3.new(18, 0.6, 7),
		base * CFrame.new(0, 4.2, 0), Color3.fromRGB(120, 80, 45),
		Enum.Material.Wood, 0, true)
	-- Proa levantada na frente (+X local) e popa alta atras (-X local).
	CriarParte(pastaMundo, nome .. "_Proa", Vector3.new(4, 3, 7),
		base * CFrame.new(10, 3, 0) * CFrame.Angles(0, 0, math.rad(-30)),
		Color3.fromRGB(90, 60, 35), Enum.Material.Wood, 0, true)
	CriarParte(pastaMundo, nome .. "_Popa", Vector3.new(5, 3, 7),
		base * CFrame.new(-8, 5, 0), Color3.fromRGB(90, 60, 35),
		Enum.Material.Wood, 0, true)
	-- Mastro: cilindro vertical do conves ate y = 22.
	local mastro = CriarParte(pastaMundo, nome .. "_Mastro", Vector3.new(18, 1.2, 1.2),
		base * CFrame.new(0, 13, 0), Color3.fromRGB(80, 55, 30),
		Enum.Material.Wood, 0, true, Enum.PartType.Cylinder)
	mastro.Orientation = Vector3.new(0, 0, 90)
	-- 2 velas vermelhas presas ao mastro.
	CriarParte(pastaMundo, nome .. "_VelaBaixa", Vector3.new(7, 5, 0.5),
		base * CFrame.new(0, 11, 0), Color3.fromRGB(140, 30, 30),
		Enum.Material.SmoothPlastic, 0, false)
	CriarParte(pastaMundo, nome .. "_VelaAlta", Vector3.new(5, 4, 0.5),
		base * CFrame.new(0, 17, 0), Color3.fromRGB(140, 30, 30),
		Enum.Material.SmoothPlastic, 0, false)
	-- Ninho de corvo no topo do mastro.
	local ninho = CriarParte(pastaMundo, nome .. "_Ninho", Vector3.new(1, 3, 3),
		base * CFrame.new(0, 21, 0), Color3.fromRGB(90, 60, 35),
		Enum.Material.Wood, 0, true, Enum.PartType.Cylinder)
	ninho.Orientation = Vector3.new(0, 0, 90)
	-- Bandeira preta no topo, com caveira branca generica na face +Z.
	CriarParte(pastaMundo, nome .. "_Bandeira", Vector3.new(3, 2, 0.3),
		base * CFrame.new(2, 21, 0), Color3.fromRGB(20, 20, 20),
		Enum.Material.SmoothPlastic, 0, false)
	-- Cabeca da caveira: bola branca.
	CriarParte(pastaMundo, nome .. "_Caveira", Vector3.new(1, 1, 0.6),
		base * CFrame.new(2, 21.2, 0.35), Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
	-- Olhos: 2 bolinhas pretas.
	CriarParte(pastaMundo, nome .. "_OlhoA", Vector3.new(0.3, 0.3, 0.3),
		base * CFrame.new(1.7, 21.3, 0.7), Color3.fromRGB(0, 0, 0),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
	CriarParte(pastaMundo, nome .. "_OlhoB", Vector3.new(0.3, 0.3, 0.3),
		base * CFrame.new(2.3, 21.3, 0.7), Color3.fromRGB(0, 0, 0),
		Enum.Material.SmoothPlastic, 0, false, Enum.PartType.Ball)
	-- Mandibula e ossos cruzados embaixo da cabeca.
	CriarParte(pastaMundo, nome .. "_Mandibula", Vector3.new(0.8, 0.5, 0.3),
		base * CFrame.new(2, 20.6, 0.35), Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic, 0, false)
	CriarParte(pastaMundo, nome .. "_OssoA", Vector3.new(1.6, 0.25, 0.25),
		base * CFrame.new(2, 20.1, 0.35) * CFrame.Angles(0, 0, math.rad(45)),
		Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 0, false)
	CriarParte(pastaMundo, nome .. "_OssoB", Vector3.new(1.6, 0.25, 0.25),
		base * CFrame.new(2, 20.1, 0.35) * CFrame.Angles(0, 0, math.rad(-45)),
		Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 0, false)
end

-- Farol do porto: torre listrada de branco e vermelho, plataforma no
-- topo e luz amarela Neon com PointLight. A porta fica virada para a
-- praca da cidade (norte). Retorna a posicao da porta, para a ancora
-- do NPC.
local function CriarFarol(pastaMundo, posicao)
	local coresFaixa = {
		Color3.fromRGB(240, 240, 240), Color3.fromRGB(200, 40, 40),
		Color3.fromRGB(240, 240, 240),
	}
	for i = 1, 3 do
		local faixa = CriarParteEm(pastaMundo, "Farol_Faixa" .. i, Vector3.new(8, 8, 8),
			posicao + Vector3.new(0, (i - 1) * 8 + 4, 0), coresFaixa[i],
			Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder)
		faixa.Orientation = Vector3.new(0, 0, 90)
	end
	local plataforma = CriarParteEm(pastaMundo, "Farol_Plataforma", Vector3.new(1, 10, 10),
		posicao + Vector3.new(0, 24.5, 0), Color3.fromRGB(60, 60, 65),
		Enum.Material.Slate, 0, true, Enum.PartType.Cylinder)
	plataforma.Orientation = Vector3.new(0, 0, 90)
	local luzFarol = CriarParteEm(pastaMundo, "Farol_Luz", Vector3.new(3, 3, 3),
		posicao + Vector3.new(0, 27, 0), Color3.fromRGB(255, 230, 120),
		Enum.Material.Neon, 0, false, Enum.PartType.Ball)
	local luz = Instance.new("PointLight")
	luz.Name = "LuzFarol"
	luz.Color = Color3.fromRGB(255, 230, 120)
	luz.Range = 30
	luz.Brightness = 2
	luz.Parent = luzFarol
	-- Porta escura virada para a praca da cidade (norte, -Z local).
	CriarParteEm(pastaMundo, "Farol_Porta", Vector3.new(3, 5, 0.6),
		posicao + Vector3.new(0, 2.5, -4.2), Color3.fromRGB(70, 45, 20),
		Enum.Material.Wood, 0, false)
	return posicao + Vector3.new(0, 0.5, -9)
end

-- Constroi o Mar: agua em duas camadas transparentes azuis (igual ao
-- lago, maior), espuma branca na borda e 3 ilhas com palmeiras e baus.
local function ConstruirMar(pastaMundo)
	-- Camada de baixo: azul escuro; camada de cima: azul claro.
	local aguaFundo = CriarParteEm(pastaMundo, "Mar_AguaFundo",
		Vector3.new(1, RAIO_MAR * 2, RAIO_MAR * 2),
		CENTRO_MAR + Vector3.new(0, -0.3, 0), Color3.fromRGB(30, 90, 180),
		Enum.Material.SmoothPlastic, 0.3, false, Enum.PartType.Cylinder)
	aguaFundo.Orientation = Vector3.new(0, 0, 90)
	local agua = CriarParteEm(pastaMundo, "Mar_Agua",
		Vector3.new(1, RAIO_MAR * 2, RAIO_MAR * 2),
		CENTRO_MAR + Vector3.new(0, -0.15, 0), Color3.fromRGB(60, 140, 220),
		Enum.Material.SmoothPlastic, 0.45, false, Enum.PartType.Cylinder)
	agua.Orientation = Vector3.new(0, 0, 90)
	-- Espuma branca na borda: disco um pouco maior que a agua, entre
	-- as duas camadas, mais 6 bolhas de espuma espalhadas na costa.
	local espuma = CriarParteEm(pastaMundo, "Mar_Espuma",
		Vector3.new(1, RAIO_MAR * 2 + 12, RAIO_MAR * 2 + 12),
		CENTRO_MAR + Vector3.new(0, -0.2, 0), Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic, 0.6, false, Enum.PartType.Cylinder)
	espuma.Orientation = Vector3.new(0, 0, 90)
	for i = 1, 6 do
		local angulo = math.rad((i - 1) * 60 + 15)
		local posicao = CENTRO_MAR + Vector3.new(
			math.cos(angulo) * (RAIO_MAR + 2), 0, math.sin(angulo) * (RAIO_MAR + 2))
		CriarParteEm(pastaMundo, "Mar_BolhaEspuma", Vector3.new(2.5, 2.5, 2.5),
			posicao + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic, 0.5, false, Enum.PartType.Ball)
	end
	-- 3 ilhas pequenas com palmeiras e baus de tesouro.
	CriarIlha(pastaMundo, Vector3.new(-450, 0, 330), 20)
	CriarIlha(pastaMundo, Vector3.new(-360, 0, 350), -30)
	CriarIlha(pastaMundo, Vector3.new(-420, 0, 240), 60)
	-- 2 navios piratas sobre o Mar.
	CriarNavioPirata(pastaMundo, "Navio1", Vector3.new(-430, 0, 280), 30)
	CriarNavioPirata(pastaMundo, "Navio2", Vector3.new(-365, 0, 320), -40)
end

-- Constroi o Porto dos Corsarios: mini-praca com a sua propria Roleta
-- do Destino em miniatura, placa com o nome, taverna e mercado (casas
-- normais) e o farol, com 3 ancoras invisiveis de NPC ("NPC_Pirata_1",
-- "NPC_Pirata_2" e "NPC_Pirata_3").
local function ConstruirPortoDosCorsarios(pastaMundo, pastaCidades, pastaVila, pastaNPCs)
	local centro = CENTRO_PIRATA
	local corCidade = Color3.fromRGB(30, 60, 140)

	-- Chao circular da mini-praca, com 44 studs de diametro e o topo em y = 0.
	local chao = CriarParteEm(pastaCidades, "Praca_pirata", Vector3.new(2, 44, 44),
		centro + Vector3.new(0, -1, 0), Color3.fromRGB(180, 170, 150),
		Enum.Material.Slate, 0, true, Enum.PartType.Cylinder)
	chao.Orientation = Vector3.new(0, 0, 90)

	-- Anel decorativo azul-escuro ao redor do centro da praca.
	local anel = CriarParteEm(pastaCidades, "Anel_pirata", Vector3.new(1, 26, 26),
		centro + Vector3.new(0, 0.2, 0), corCidade, Enum.Material.SmoothPlastic,
		0, false, Enum.PartType.Cylinder)
	anel.Orientation = Vector3.new(0, 0, 90)

	-- A mini-roleta fica no centro da praca.
	ConstruirMiniRoleta(pastaCidades, centro, "pirata")

	-- Placa com o nome e o bioma, na borda voltada para a praca central.
	local direcaoPraca = Vector3.new(-centro.X, 0, -centro.Z)
	local distanciaPraca = direcaoPraca.Magnitude
	local direcaoUnit = direcaoPraca / distanciaPraca
	local rotY = math.deg(math.atan2(direcaoUnit.X, direcaoUnit.Z))
	local posicaoPlaca = centro + direcaoUnit * 24 + Vector3.new(0, 3, 0)
	CriarPlaca(pastaCidades, "Placa_pirata", posicaoPlaca,
		Vector3.new(16, 6, 1), "Porto dos Corsários\nMar",
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), rotY)

	-- Taverna e mercado: casas normais viradas para a praca da cidade.
	local casas = {
		{ nome = "Taverna do Corsário", deslocamento = Vector3.new(28, 0, -18),
			corParede = Color3.fromRGB(150, 110, 70), corTelhado = Color3.fromRGB(90, 90, 90),
			ancora = "NPC_Pirata_1" },
		{ nome = "Mercado do Porto", deslocamento = Vector3.new(-28, 0, -18),
			corParede = Color3.fromRGB(190, 160, 110), corTelhado = Color3.fromRGB(60, 90, 140),
			ancora = "NPC_Pirata_2" },
	}
	for _, casa in ipairs(casas) do
		local posicaoCasa = centro + casa.deslocamento
		local base = CriarCasa(pastaVila, casa.nome, posicaoCasa,
			casa.corParede, casa.corTelhado, centro)
		local posicaoAncora = (base * CFrame.new(0, 0.5, 9)).Position
		CriarParteEm(pastaNPCs, casa.ancora, Vector3.new(3, 1, 3),
			posicaoAncora, Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic, 1, false)
	end

	-- Farol: a terceira construcao, ao sul da praca, perto do Mar.
	local posicaoAncoraFarol = CriarFarol(pastaMundo, centro + Vector3.new(0, 0, 30))
	CriarParteEm(pastaNPCs, "NPC_Pirata_3", Vector3.new(3, 1, 3),
		posicaoAncoraFarol, Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic, 1, false)
end

-- Constroi a regiao pirata inteira: o Mar, o Porto dos Corsarios, o
-- caminho de pedra da praca central ate o porto e os 4 pads de
-- monstros marinhos ("SpawnInimigo_Mar_1" a "_4"). Os monstros do Mar
-- entram no sorteio do CombatService pela zona "Mar" de Inimigos.lua.
local function ConstruirRegiaoPirata(pastaMundo, pastaCidades, pastaVila, pastaNPCs, pastaSpawns)
	ConstruirMar(pastaMundo)
	ConstruirPortoDosCorsarios(pastaMundo, pastaCidades, pastaVila, pastaNPCs)

	-- Caminho de pedra da praca central ate a borda da praca pirata.
	local direcao = CENTRO_PIRATA - Vector3.new(0, 0, 0)
	local distancia = direcao.Magnitude
	local direcaoUnit = direcao / distancia
	local inicio = direcaoUnit * 45
	local fim = CENTRO_PIRATA - direcaoUnit * 24
	CriarCaminho(pastaMundo, "Caminho_Pirata", inicio, fim)

	-- 4 pads de monstros marinhos, no Mar e perto das ilhas.
	local posicoesPads = {
		Vector3.new(-370, 0, 280), Vector3.new(-440, 0, 320),
		Vector3.new(-400, 0, 350), Vector3.new(-345, 0, 335),
	}
	for n, posicaoPad in ipairs(posicoesPads) do
		CriarPad(pastaSpawns, "SpawnInimigo_Mar_" .. n, posicaoPad + Vector3.new(0, 0.5, 0))
	end
end

--------------------------------------------------------------------------------
-- Portais e arenas de dungeon
--------------------------------------------------------------------------------

-- Dados dos 4 portais: id, nome, posicao no mundo, nivel minimo e cor.
local PORTAIS = {
	{ id = "caverna", nomePortal = "Caverna", nome = "Portal da Caverna", posicao = Vector3.new(0, 0, -140),
		nivel = 5, cor = Color3.fromRGB(120, 90, 200) },
	{ id = "templo", nomePortal = "Templo", nome = "Portal do Templo", posicao = Vector3.new(190, 0, -80),
		nivel = 10, cor = Color3.fromRGB(255, 210, 60) },
	{ id = "castelo", nomePortal = "Castelo", nome = "Portal do Castelo", posicao = Vector3.new(0, 0, 190),
		nivel = 15, cor = Color3.fromRGB(160, 40, 180) },
	{ id = "dragao", nomePortal = "Dragao", nome = "Portal do Dragao", posicao = Vector3.new(190, 0, 160),
		nivel = 20, cor = Color3.fromRGB(255, 60, 40) },
}

-- Constroi um portal vertical brilhante com placa, moldura e um
-- ProximityPrompt desativado. A entrada na dungeon e por RemoteFunction,
-- por isso o prompt fica com Enabled = false por enquanto.
local function CriarPortal(pastaDungeons, portal)
	local base = portal.posicao
	-- Moldura: dois pilares e uma viga no topo.
	CriarParteEm(pastaDungeons, "Portal_" .. portal.id .. "_PilarA", Vector3.new(2, 16, 2),
		base + Vector3.new(-6, 8, 0), Color3.fromRGB(90, 90, 95),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaDungeons, "Portal_" .. portal.id .. "_PilarB", Vector3.new(2, 16, 2),
		base + Vector3.new(6, 8, 0), Color3.fromRGB(90, 90, 95),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaDungeons, "Portal_" .. portal.id .. "_Viga", Vector3.new(14, 2, 2),
		base + Vector3.new(0, 17, 0), Color3.fromRGB(90, 90, 95),
		Enum.Material.Slate, 0, true)
	-- Painel brilhante do portal. O nome e exatamente o do contrato
	-- ("PortalDungeon_Caverna" etc.) e o id vai no atributo DungeonId.
	local painel = CriarParteEm(pastaDungeons, "PortalDungeon_" .. portal.nomePortal,
		Vector3.new(10, 14, 1), base + Vector3.new(0, 8, 0),
		portal.cor, Enum.Material.Neon, 0.2, false)
	painel:SetAttribute("DungeonId", portal.id)
	painel:SetAttribute("NivelMinimo", portal.nivel)

	-- Placa acima do portal, virada para a praca.
	local direcaoPraca = Vector3.new(-base.X, 0, -base.Z)
	local rotY = math.deg(math.atan2(direcaoPraca.X, direcaoPraca.Z))
	CriarPlaca(pastaDungeons, "Placa_Portal_" .. portal.id,
		base + Vector3.new(0, 21, 0), Vector3.new(18, 4, 1),
		portal.nome .. "\nNv. minimo " .. portal.nivel,
		Color3.fromRGB(60, 40, 20), Color3.fromRGB(255, 255, 255), rotY)

	-- Prompt desativado por enquanto; a entrada sera por RemoteFunction.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EntrarDungeon"
	prompt.ActionText = "Entrar na dungeon"
	prompt.ObjectText = portal.nome
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.Enabled = false
	prompt.Parent = painel
end

-- Constroi uma arena de dungeon no ceu, com chao, paredes, 4 tochas com
-- luz, o pad do chefe no centro e 3 pads de ondas de inimigos.
local function CriarArena(pastaDungeons, id, centro)
	-- Chao da arena, com 60 x 60 studs e o topo em y = centro.Y.
	CriarParteEm(pastaDungeons, "Arena" .. id .. "_Chao", Vector3.new(60, 2, 60),
		centro + Vector3.new(0, -1, 0), Color3.fromRGB(100, 100, 105),
		Enum.Material.Slate, 0, true)
	-- Paredes ao redor da arena.
	CriarParteEm(pastaDungeons, "Arena" .. id .. "_ParedeNorte", Vector3.new(60, 10, 2),
		centro + Vector3.new(0, 5, -29), Color3.fromRGB(80, 80, 85),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaDungeons, "Arena" .. id .. "_ParedeSul", Vector3.new(60, 10, 2),
		centro + Vector3.new(0, 5, 29), Color3.fromRGB(80, 80, 85),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaDungeons, "Arena" .. id .. "_ParedeLeste", Vector3.new(2, 10, 60),
		centro + Vector3.new(29, 5, 0), Color3.fromRGB(80, 80, 85),
		Enum.Material.Slate, 0, true)
	CriarParteEm(pastaDungeons, "Arena" .. id .. "_ParedeOeste", Vector3.new(2, 10, 60),
		centro + Vector3.new(-29, 5, 0), Color3.fromRGB(80, 80, 85),
		Enum.Material.Slate, 0, true)

	-- 4 tochas nos cantos, com chama neon e PointLight.
	local cantos = {
		Vector3.new(-25, 0, -25), Vector3.new(25, 0, -25),
		Vector3.new(-25, 0, 25), Vector3.new(25, 0, 25),
	}
	for _, canto in ipairs(cantos) do
		CriarParteEm(pastaDungeons, "Arena" .. id .. "_Tocha", Vector3.new(1, 4, 1),
			centro + canto + Vector3.new(0, 2, 0), Color3.fromRGB(110, 70, 35),
			Enum.Material.Wood, 0, true, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
		local chama = CriarParteEm(pastaDungeons, "Arena" .. id .. "_Chama",
			Vector3.new(2, 2, 2), centro + canto + Vector3.new(0, 4.5, 0),
			Color3.fromRGB(255, 140, 0), Enum.Material.Neon, 0, false, Enum.PartType.Ball)
		local luz = Instance.new("PointLight")
		luz.Name = "LuzTocha"
		luz.Color = Color3.fromRGB(255, 160, 60)
		luz.Range = 18
		luz.Brightness = 2
		luz.Parent = chama
	end

	-- Pad do chefe no centro da arena.
	CriarPad(pastaDungeons, "SpawnChefe_" .. id, centro + Vector3.new(0, 0.5, 0))
	-- 3 pads de ondas de inimigos.
	local ondas = {
		Vector3.new(-15, 0, -15), Vector3.new(15, 0, -15), Vector3.new(0, 0, 15),
	}
	for n = 1, 3 do
		CriarPad(pastaDungeons, "SpawnOnda_" .. id .. "_" .. n,
			centro + ondas[n] + Vector3.new(0, 0.5, 0))
	end
end

-- Constroi os 4 portais e as 4 arenas.
local function ConstruirDungeons(pastaDungeons)
	for _, portal in ipairs(PORTAIS) do
		CriarPortal(pastaDungeons, portal)
	end

	local arenas = {
		{ id = "caverna", centro = Vector3.new(0, 500, 0) },
		{ id = "templo", centro = Vector3.new(300, 500, 0) },
		{ id = "castelo", centro = Vector3.new(0, 500, 300) },
		{ id = "dragao", centro = Vector3.new(300, 500, 300) },
	}
	for _, arena in ipairs(arenas) do
		CriarArena(pastaDungeons, arena.id, arena.centro)
	end
end

--------------------------------------------------------------------------------
-- Iluminacao global
--------------------------------------------------------------------------------

local function ConfigurarIluminacao()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(70, 70, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 120)
	Lighting.FogColor = Color3.fromRGB(180, 200, 220)
	Lighting.FogEnd = 1500

	-- Atmosfera suave: da profundidade ao ceu sem escurecer o mundo.
	-- Se ja existir uma Atmosphere (Build chamado duas vezes), reusa.
	local atmosfera = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosfera then
		atmosfera = Instance.new("Atmosphere")
		atmosfera.Parent = Lighting
	end
	atmosfera.Density = 0.3
	atmosfera.Offset = 0.25
	atmosfera.Color = Color3.fromRGB(180, 200, 220)
	atmosfera.Decay = Color3.fromRGB(90, 110, 130)
	atmosfera.Glare = 0.2
	atmosfera.Haze = 1.5

	-- Raios de sol suaves ao redor do sol.
	local raios = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if not raios then
		raios = Instance.new("SunRaysEffect")
		raios.Parent = Lighting
	end
	raios.Intensity = 0.15
	raios.Spread = 0.7

	-- Brilho suave nas partes Neon (lava, cristais, tochas, orbe da torre).
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.4
	bloom.Size = 24
	bloom.Threshold = 0.9
end

--------------------------------------------------------------------------------
-- Funcao publica
--------------------------------------------------------------------------------

-- Constroi o mundo inteiro. Pode ser chamada uma vez ao iniciar o servidor;
-- se for chamada de novo, as pastas antigas sao removidas e o mundo e
-- reconstruido do zero, para nao duplicar as partes.
function WorldBuilder.Build()
	-- Semente fixa: as arvores e pedras caem sempre nos mesmos lugares.
	math.randomseed(20261211)

	local pastaMundo = NovaPasta("Mundo")
	local pastaVila = NovaPasta("Vila")
	local pastaZonas = NovaPasta("Zonas")
	local pastaDungeons = NovaPasta("Dungeons")
	local pastaNPCs = NovaPasta("NPCs")
	local pastaSpawns = NovaPasta("Spawns")
	local pastaCidades = NovaPasta("Cidades")

	ConfigurarIluminacao()
	ConstruirPraca(pastaMundo)
	ConstruirVila(pastaVila, pastaNPCs)

	-- Postes de luz ao redor da praca, a cada 45 graus.
	for i = 1, 8 do
		local angulo = math.rad((i - 1) * 45)
		local posicao = Vector3.new(math.cos(angulo) * 35, 0, math.sin(angulo) * 35)
		CriarPoste(pastaMundo, posicao, i % 2 == 1)
	end

	ConstruirZonas(pastaZonas, pastaSpawns)

	-- Expansao das cidades: cidades dos biomas, pontos de interesse,
	-- caminhos entre as cidades e clima por bioma. Nada acima foi
	-- movido ou removido para caber aqui.
	ConstruirCidades(pastaCidades, pastaVila, pastaNPCs)
	ConstruirPontosInteresse(pastaMundo)
	ConstruirCaminhosEntreCidades(pastaMundo)
	ConstruirClima(pastaZonas)

	-- Regiao pirata: o Mar a sudoeste, com navios, ilhas e o Porto
	-- dos Corsarios. Tambem nao move nada do que ja existe.
	ConstruirRegiaoPirata(pastaMundo, pastaCidades, pastaVila, pastaNPCs, pastaSpawns)

	-- Caminhos de pedra da praca ate a borda de cada zona.
	for _, zona in ipairs(ZONAS) do
		local direcao = Vector3.new(zona.centro.X, 0, zona.centro.Z)
		local distancia = direcao.Magnitude
		local direcaoUnit = direcao / distancia
		local inicio = direcaoUnit * 45
		local fim = direcaoUnit * (distancia - 80)
		CriarCaminho(pastaMundo, "Caminho_" .. zona.id, inicio, fim)
	end

	ConstruirDungeons(pastaDungeons)
end

return WorldBuilder
