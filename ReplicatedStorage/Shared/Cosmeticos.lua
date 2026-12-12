-- Local no Studio: ReplicatedStorage/Shared/Cosmeticos.lua
-- O que faz: catálogo com os 16 cosméticos estilo anime do jogo.
-- Cada cosmético tem: Id, Nome, Descricao, Raridade, PrecoOuro (ou nil),
-- PrecoRobux (ou nil), ProdutoId (0 = não configurado, venda desligada),
-- Tipo, Partes (a especificação de construção) e ShirtId/PantsId.
--
-- COMO LER A ESPECIFICAÇÃO DE "Partes":
-- Cada parte tem: Nome, Tamanho (Vector3), Cor (Color3), Prende (onde a
-- parte é presa com Weld: "Cabeca", "Torso", "Costas" ou "Raiz"),
-- Deslocamento (Vector3, posição em relação à parte onde prende),
-- Rotacao (Vector3, em graus) e Efeitos (lista, opcional).
-- Efeitos possíveis:
--   { Tipo = "ParticleEmitter", Cor, Taxa, Tamanho, TempoVida, Velocidade }
--   { Tipo = "PointLight", Cor, Alcance, Brilho }
-- O CosmeticoService lê esta tabela e constrói as partes no personagem.
--
-- SHIRT/PANTS: ShirtId e PantsId estão em 0 por enquanto. Para vestir
-- uma roupa de catálogo num cosmético (ex.: kimono ou uniforme), basta
-- colar o ID da Shirt/Pants do catálogo do Roblox nesses campos; o
-- CosmeticoService cria a Shirt/Pants no personagem ao equipar.
-- Os visuais foram feitos com peças bem diferentes entre si (cores,
-- formas e silhuetas distintas) para serem reconhecíveis de longe.

local Cosmeticos = {}

Cosmeticos.Lista = {
	-- ------------------------------------------------------------------
	-- Comum (ouro)
	-- ------------------------------------------------------------------
	{
		Id = "faixa_ninja",
		Nome = "Faixa Ninja",
		Descricao = "Faixa azul de ninja, com as pontas balançando atrás da cabeça.",
		Raridade = "Comum",
		PrecoOuro = 150,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Faixa", Tamanho = Vector3.new(1.5, 0.28, 1.35), Cor = Color3.fromRGB(25, 40, 140), Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.5, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PontaEsquerda", Tamanho = Vector3.new(0.25, 0.9, 0.08), Cor = Color3.fromRGB(25, 40, 140), Prende = "Cabeca", Deslocamento = Vector3.new(-0.25, 0.05, 0.7), Rotacao = Vector3.new(15, 0, 12) },
			{ Nome = "PontaDireita", Tamanho = Vector3.new(0.25, 0.9, 0.08), Cor = Color3.fromRGB(25, 40, 140), Prende = "Cabeca", Deslocamento = Vector3.new(0.25, 0.05, 0.7), Rotacao = Vector3.new(15, 0, -12) },
			{ Nome = "PlacaMetal", Tamanho = Vector3.new(0.4, 0.22, 0.08), Cor = Color3.fromRGB(180, 180, 190), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.5, -0.68), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	{
		Id = "oculos_escuros",
		Nome = "Óculos Escuros",
		Descricao = "Óculos pretos estilo anime. Ninguém vê seus olhos, só o seu estilo.",
		Raridade = "Comum",
		PrecoOuro = 120,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "LenteEsquerda", Tamanho = Vector3.new(0.55, 0.35, 0.15), Cor = Color3.fromRGB(15, 15, 15), Prende = "Cabeca", Deslocamento = Vector3.new(-0.32, 0.1, -0.62), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "LenteDireita", Tamanho = Vector3.new(0.55, 0.35, 0.15), Cor = Color3.fromRGB(15, 15, 15), Prende = "Cabeca", Deslocamento = Vector3.new(0.32, 0.1, -0.62), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Ponte", Tamanho = Vector3.new(0.2, 0.1, 0.12), Cor = Color3.fromRGB(15, 15, 15), Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.12, -0.62), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "HasteEsquerda", Tamanho = Vector3.new(0.1, 0.1, 0.7), Cor = Color3.fromRGB(15, 15, 15), Prende = "Cabeca", Deslocamento = Vector3.new(-0.62, 0.15, -0.3), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "HasteDireita", Tamanho = Vector3.new(0.1, 0.1, 0.7), Cor = Color3.fromRGB(15, 15, 15), Prende = "Cabeca", Deslocamento = Vector3.new(0.62, 0.15, -0.3), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	-- ------------------------------------------------------------------
	-- Incomum (ouro)
	-- ------------------------------------------------------------------
	{
		Id = "katana_costas",
		Nome = "Katana nas Costas",
		Descricao = "Uma katana guardada na bainha, carregada nas costas na diagonal.",
		Raridade = "Incomum",
		PrecoOuro = 350,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Bainha", Tamanho = Vector3.new(0.28, 2.2, 0.28), Cor = Color3.fromRGB(20, 20, 25), Prende = "Costas", Deslocamento = Vector3.new(-0.4, 0.2, 0.65), Rotacao = Vector3.new(0, 0, 25) },
			{ Nome = "Cabo", Tamanho = Vector3.new(0.22, 0.6, 0.22), Cor = Color3.fromRGB(120, 70, 30), Prende = "Costas", Deslocamento = Vector3.new(0.25, 1.15, 0.65), Rotacao = Vector3.new(0, 0, 25) },
			{ Nome = "Guarda", Tamanho = Vector3.new(0.5, 0.12, 0.5), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Costas", Deslocamento = Vector3.new(0.05, 0.85, 0.65), Rotacao = Vector3.new(0, 0, 25) },
		},
	},
	{
		Id = "uniforme_escolar",
		Nome = "Uniforme Escolar",
		Descricao = "Blazer azul-marinho com gravata vermelha, direto do anime escolar.",
		Raridade = "Incomum",
		PrecoOuro = 400,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Blazer", Tamanho = Vector3.new(2.1, 2.1, 1.1), Cor = Color3.fromRGB(30, 45, 90), Prende = "Torso", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Gravata", Tamanho = Vector3.new(0.35, 0.9, 0.12), Cor = Color3.fromRGB(200, 40, 40), Prende = "Torso", Deslocamento = Vector3.new(0, 0.45, -0.56), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "BotaoCima", Tamanho = Vector3.new(0.15, 0.15, 0.12), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(0, -0.1, -0.57), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "BotaoBaixo", Tamanho = Vector3.new(0.15, 0.15, 0.12), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(0, -0.55, -0.57), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	-- ------------------------------------------------------------------
	-- Raro (ouro)
	-- ------------------------------------------------------------------
	{
		Id = "chifres_demonio",
		Nome = "Chifres de Demônio",
		Descricao = "Dois chifres vermelhos e curvados. Assusta os inimigos de longe.",
		Raridade = "Raro",
		PrecoOuro = 700,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "ChifreEsquerdo", Tamanho = Vector3.new(0.35, 1.1, 0.35), Cor = Color3.fromRGB(160, 20, 20), Prende = "Cabeca", Deslocamento = Vector3.new(-0.55, 0.9, 0), Rotacao = Vector3.new(0, 0, -30) },
			{ Nome = "ChifreDireito", Tamanho = Vector3.new(0.35, 1.1, 0.35), Cor = Color3.fromRGB(160, 20, 20), Prende = "Cabeca", Deslocamento = Vector3.new(0.55, 0.9, 0), Rotacao = Vector3.new(0, 0, 30) },
		},
	},
	{
		Id = "capa_heroi",
		Nome = "Capa de Herói",
		Descricao = "Capa vermelha gigante que balança ao vento, com broche dourado no peito.",
		Raridade = "Raro",
		PrecoOuro = 800,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Capa", Tamanho = Vector3.new(1.9, 2.6, 0.12), Cor = Color3.fromRGB(200, 30, 30), Prende = "Costas", Deslocamento = Vector3.new(0, -0.4, 0.62), Rotacao = Vector3.new(8, 0, 0) },
			{ Nome = "Broche", Tamanho = Vector3.new(0.4, 0.4, 0.15), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(0.5, 0.85, -0.56), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	{
		Id = "kimono_floral",
		Nome = "Kimono Floral",
		Descricao = "Kimono rosa com flores brancas e faixa vermelha na cintura.",
		Raridade = "Raro",
		PrecoOuro = 900,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Kimono", Tamanho = Vector3.new(2.1, 2.1, 1.1), Cor = Color3.fromRGB(255, 180, 200), Prende = "Torso", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "FaixaCintura", Tamanho = Vector3.new(2.15, 0.35, 1.15), Cor = Color3.fromRGB(180, 30, 60), Prende = "Torso", Deslocamento = Vector3.new(0, -0.5, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Flor", Tamanho = Vector3.new(0.5, 0.5, 0.15), Cor = Color3.fromRGB(255, 255, 255), Prende = "Torso", Deslocamento = Vector3.new(-0.6, 0.6, -0.56), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "FlorCentro", Tamanho = Vector3.new(0.2, 0.2, 0.1), Cor = Color3.fromRGB(255, 210, 60), Prende = "Torso", Deslocamento = Vector3.new(-0.6, 0.6, -0.64), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	-- ------------------------------------------------------------------
	-- Épico (ouro e Robux)
	-- ------------------------------------------------------------------
	{
		Id = "kabuto_samurai",
		Nome = "Kabuto Samurai",
		Descricao = "Elmo de samurai com chifres dourados e crista vermelha no topo.",
		Raridade = "Epico",
		PrecoOuro = 1500,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Elmo", Tamanho = Vector3.new(1.6, 1.0, 1.5), Cor = Color3.fromRGB(140, 140, 150), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.75, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "ChifreEsquerdo", Tamanho = Vector3.new(0.25, 1.0, 0.25), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(-0.7, 1.2, 0), Rotacao = Vector3.new(0, 0, -35) },
			{ Nome = "ChifreDireito", Tamanho = Vector3.new(0.25, 1.0, 0.25), Cor = Color3.fromRGB(220, 180, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0.7, 1.2, 0), Rotacao = Vector3.new(0, 0, 35) },
			{ Nome = "Crista", Tamanho = Vector3.new(0.25, 0.5, 1.2), Cor = Color3.fromRGB(200, 30, 30), Prende = "Cabeca", Deslocamento = Vector3.new(0, 1.3, 0), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	{
		Id = "manto_mago",
		Nome = "Manto de Mago",
		Descricao = "Chapéu pontudo roxo com estrela dourada e manto longo de mago.",
		Raridade = "Epico",
		PrecoOuro = 1600,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "AbaChapeu", Tamanho = Vector3.new(2.0, 0.15, 2.0), Cor = Color3.fromRGB(80, 40, 140), Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.65, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Chapeu", Tamanho = Vector3.new(1.2, 1.4, 1.2), Cor = Color3.fromRGB(110, 60, 180), Prende = "Cabeca", Deslocamento = Vector3.new(0, 1.3, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Estrela", Tamanho = Vector3.new(0.3, 0.3, 0.1), Cor = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Neon, Prende = "Cabeca", Deslocamento = Vector3.new(0, 1.1, -0.62), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Manto", Tamanho = Vector3.new(2.15, 2.2, 1.15), Cor = Color3.fromRGB(110, 60, 180), Prende = "Torso", Deslocamento = Vector3.new(0, -0.1, 0), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	{
		Id = "aura_fogo",
		Nome = "Aura de Fogo",
		Descricao = "Chamas laranja sobem ao seu redor e iluminam tudo por perto.",
		Raridade = "Epico",
		PrecoOuro = nil,
		PrecoRobux = 249,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{
				Nome = "NucleoAura", Tamanho = Vector3.new(0.2, 0.2, 0.2), Cor = Color3.fromRGB(255, 120, 0), Transparencia = 1, Prende = "Raiz", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0),
				Efeitos = {
					{ Tipo = "ParticleEmitter", Cor = Color3.fromRGB(255, 120, 0), Taxa = 40, Tamanho = 0.7, TempoVida = 0.7, Velocidade = 5 },
					{ Tipo = "PointLight", Cor = Color3.fromRGB(255, 120, 0), Alcance = 8, Brilho = 2 },
				},
			},
		},
	},
	{
		Id = "aura_gelo",
		Nome = "Aura de Gelo",
		Descricao = "Flocos de gelo azul-claros flutuam ao seu redor com um brilho frio.",
		Raridade = "Epico",
		PrecoOuro = nil,
		PrecoRobux = 249,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{
				Nome = "NucleoAura", Tamanho = Vector3.new(0.2, 0.2, 0.2), Cor = Color3.fromRGB(120, 200, 255), Transparencia = 1, Prende = "Raiz", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0),
				Efeitos = {
					{ Tipo = "ParticleEmitter", Cor = Color3.fromRGB(120, 200, 255), Taxa = 30, Tamanho = 0.5, TempoVida = 0.9, Velocidade = 3 },
					{ Tipo = "PointLight", Cor = Color3.fromRGB(120, 200, 255), Alcance = 7, Brilho = 1.5 },
				},
			},
		},
	},
	{
		Id = "mascara_oni",
		Nome = "Máscara Oni",
		Descricao = "Máscara vermelha de demônio japonês, com chifres dourados e presas brancas.",
		Raridade = "Epico",
		PrecoOuro = nil,
		PrecoRobux = 299,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Mascara", Tamanho = Vector3.new(1.3, 1.1, 0.5), Cor = Color3.fromRGB(190, 25, 25), Prende = "Cabeca", Deslocamento = Vector3.new(0, 0, -0.55), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "ChifreEsquerdo", Tamanho = Vector3.new(0.25, 0.7, 0.25), Cor = Color3.fromRGB(230, 180, 60), Prende = "Cabeca", Deslocamento = Vector3.new(-0.5, 0.7, -0.5), Rotacao = Vector3.new(0, 0, -20) },
			{ Nome = "ChifreDireito", Tamanho = Vector3.new(0.25, 0.7, 0.25), Cor = Color3.fromRGB(230, 180, 60), Prende = "Cabeca", Deslocamento = Vector3.new(0.5, 0.7, -0.5), Rotacao = Vector3.new(0, 0, 20) },
			{ Nome = "OlhoEsquerdo", Tamanho = Vector3.new(0.25, 0.15, 0.1), Cor = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Neon, Prende = "Cabeca", Deslocamento = Vector3.new(-0.3, 0.25, -0.82), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "OlhoDireito", Tamanho = Vector3.new(0.25, 0.15, 0.1), Cor = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Neon, Prende = "Cabeca", Deslocamento = Vector3.new(0.3, 0.25, -0.82), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PresaEsquerda", Tamanho = Vector3.new(0.15, 0.35, 0.15), Cor = Color3.fromRGB(255, 255, 255), Prende = "Cabeca", Deslocamento = Vector3.new(-0.3, -0.4, -0.8), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PresaDireita", Tamanho = Vector3.new(0.15, 0.35, 0.15), Cor = Color3.fromRGB(255, 255, 255), Prende = "Cabeca", Deslocamento = Vector3.new(0.3, -0.4, -0.8), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	-- ------------------------------------------------------------------
	-- Lendário (ouro e Robux)
	-- ------------------------------------------------------------------
	{
		Id = "armadura_dourada",
		Nome = "Armadura Dourada",
		Descricao = "Peitoral, ombreiras e elmo de ouro puro. Brilha de longe na praça.",
		Raridade = "Lendario",
		PrecoOuro = 3000,
		PrecoRobux = nil,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Peitoral", Tamanho = Vector3.new(2.2, 2.1, 1.2), Cor = Color3.fromRGB(230, 190, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "OmbreiraEsquerda", Tamanho = Vector3.new(0.9, 0.5, 1.1), Cor = Color3.fromRGB(230, 190, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(-1.3, 0.85, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "OmbreiraDireita", Tamanho = Vector3.new(0.9, 0.5, 1.1), Cor = Color3.fromRGB(230, 190, 60), Material = Enum.Material.Metal, Prende = "Torso", Deslocamento = Vector3.new(1.3, 0.85, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "ElmoDourado", Tamanho = Vector3.new(1.5, 1.1, 1.4), Cor = Color3.fromRGB(230, 190, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.7, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "Pluma", Tamanho = Vector3.new(0.2, 0.8, 0.2), Cor = Color3.fromRGB(200, 30, 30), Prende = "Cabeca", Deslocamento = Vector3.new(0, 1.4, 0), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
	{
		Id = "aura_dourada",
		Nome = "Aura Dourada",
		Descricao = "Partículas douradas giram ao seu redor com um brilho forte de tesouro.",
		Raridade = "Lendario",
		PrecoOuro = nil,
		PrecoRobux = 399,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{
				Nome = "NucleoAura", Tamanho = Vector3.new(0.2, 0.2, 0.2), Cor = Color3.fromRGB(255, 210, 60), Transparencia = 1, Prende = "Raiz", Deslocamento = Vector3.new(0, 0, 0), Rotacao = Vector3.new(0, 0, 0),
				Efeitos = {
					{ Tipo = "ParticleEmitter", Cor = Color3.fromRGB(255, 210, 60), Taxa = 50, Tamanho = 0.8, TempoVida = 0.8, Velocidade = 4 },
					{ Tipo = "PointLight", Cor = Color3.fromRGB(255, 210, 60), Alcance = 10, Brilho = 3 },
				},
			},
		},
	},
	{
		Id = "asas_anjo",
		Nome = "Asas de Anjo",
		Descricao = "Asas brancas enormes em duas camadas. A silhueta mais visível do jogo.",
		Raridade = "Lendario",
		PrecoOuro = nil,
		PrecoRobux = 499,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "AsaEsquerda", Tamanho = Vector3.new(0.25, 2.2, 1.4), Cor = Color3.fromRGB(245, 245, 245), Prende = "Costas", Deslocamento = Vector3.new(-1.1, 0.6, 0.7), Rotacao = Vector3.new(0, 0, 25) },
			{ Nome = "AsaDireita", Tamanho = Vector3.new(0.25, 2.2, 1.4), Cor = Color3.fromRGB(245, 245, 245), Prende = "Costas", Deslocamento = Vector3.new(1.1, 0.6, 0.7), Rotacao = Vector3.new(0, 0, -25) },
			{ Nome = "AsaEsquerdaBaixo", Tamanho = Vector3.new(0.2, 1.4, 0.9), Cor = Color3.fromRGB(230, 230, 230), Prende = "Costas", Deslocamento = Vector3.new(-1.5, 0.2, 0.75), Rotacao = Vector3.new(0, 0, 40) },
			{ Nome = "AsaDireitaBaixo", Tamanho = Vector3.new(0.2, 1.4, 0.9), Cor = Color3.fromRGB(230, 230, 230), Prende = "Costas", Deslocamento = Vector3.new(1.5, 0.2, 0.75), Rotacao = Vector3.new(0, 0, -40) },
		},
	},
	-- ------------------------------------------------------------------
	-- Mítico (Robux)
	-- ------------------------------------------------------------------
	{
		Id = "coroa_rei",
		Nome = "Coroa do Rei",
		Descricao = "Coroa de ouro com joias vermelhas e azuis. O cosmético mais raro da loja.",
		Raridade = "Mitico",
		PrecoOuro = nil,
		PrecoRobux = 499,
		ProdutoId = 0,
		Tipo = "Acessorio",
		ShirtId = 0,
		PantsId = 0,
		Partes = {
			{ Nome = "Coroa", Tamanho = Vector3.new(1.3, 0.5, 1.3), Cor = Color3.fromRGB(240, 200, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.75, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PontaEsquerda", Tamanho = Vector3.new(0.25, 0.5, 0.25), Cor = Color3.fromRGB(240, 200, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(-0.45, 1.15, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PontaMeio", Tamanho = Vector3.new(0.25, 0.6, 0.25), Cor = Color3.fromRGB(240, 200, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0, 1.25, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "PontaDireita", Tamanho = Vector3.new(0.25, 0.5, 0.25), Cor = Color3.fromRGB(240, 200, 60), Material = Enum.Material.Metal, Prende = "Cabeca", Deslocamento = Vector3.new(0.45, 1.15, 0), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "JoiaVermelha", Tamanho = Vector3.new(0.3, 0.3, 0.15), Cor = Color3.fromRGB(220, 30, 30), Material = Enum.Material.Neon, Prende = "Cabeca", Deslocamento = Vector3.new(0, 0.75, -0.66), Rotacao = Vector3.new(0, 0, 0) },
			{ Nome = "JoiaAzul", Tamanho = Vector3.new(0.25, 0.25, 0.15), Cor = Color3.fromRGB(40, 80, 220), Material = Enum.Material.Neon, Prende = "Cabeca", Deslocamento = Vector3.new(0.5, 0.75, -0.6), Rotacao = Vector3.new(0, 0, 0) },
		},
	},
}

-- Acesso rápido por Id: Cosmeticos.PorId["capa_heroi"]
Cosmeticos.PorId = {}
for _, cosmetico in ipairs(Cosmeticos.Lista) do
	Cosmeticos.PorId[cosmetico.Id] = cosmetico
end

-- Devolve a tabela do cosmético pelo Id, ou nil se não existir.
function Cosmeticos.Buscar(id)
	if type(id) ~= "string" then
		return nil
	end
	return Cosmeticos.PorId[id]
end

-- Devolve os cosméticos de uma raridade (ex.: "Epico"), na ordem do catálogo.
function Cosmeticos.ObterPorRaridade(nomeRaridade)
	local resultado = {}
	for _, cosmetico in ipairs(Cosmeticos.Lista) do
		if cosmetico.Raridade == nomeRaridade then
			table.insert(resultado, cosmetico)
		end
	end
	return resultado
end

return Cosmeticos
