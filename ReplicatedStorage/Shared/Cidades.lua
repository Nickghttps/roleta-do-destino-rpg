-- Local no Studio: ReplicatedStorage/Shared/Cidades.lua
-- O que faz: define as 7 cidades de Aethelgard — a capital, na praça
-- central, uma cidade em cada bioma, no centro da zona correspondente,
-- e o Porto dos Corsários, a cidade pirata à beira-mar.
-- Cada cidade tem Id, Nome, Descricao, Bioma, PosicaoSpawn (a praça da
-- cidade, de onde o jogador nasce quando a escolhe) e Cor.
-- A escolha da cidade inicial é feita uma vez, antes da Roleta do
-- Destino; ela só define onde o herói começa, nunca o resultado do
-- sorteio (a roleta continua única por conta).

local Cidades = {}

-- Lista das cidades, na ordem em que aparecem na tela de escolha.
-- PosicaoSpawn fica 3 studs acima do chão da praça, para o personagem
-- nascer em pé, sem ficar preso dentro do chão.
Cidades.Lista = {
	{
		Id = "Aethelgard",
		Nome = "Aethelgard",
		Descricao = "A capital do reino, onde fica a Roleta do Destino e o Quadro do Ranking.",
		Bioma = "Praça Central",
		PosicaoSpawn = Vector3.new(0, 3, 0),
		Cor = Color3.fromRGB(200, 170, 60),
	},
	{
		Id = "VilaVerdejante",
		Nome = "Vila Verdejante",
		Descricao = "Uma vila tranquila no meio da Floresta Verde, cercada de árvores e vaga-lumes.",
		Bioma = "Floresta Verde",
		PosicaoSpawn = Vector3.new(0, 3, -200),
		Cor = Color3.fromRGB(34, 139, 34),
	},
	{
		Id = "VilaAreia",
		Nome = "Vila Areia",
		Descricao = "Uma vila de mercadores no coração do Deserto, entre cactos e dunas de areia.",
		Bioma = "Deserto",
		PosicaoSpawn = Vector3.new(250, 3, -100),
		Cor = Color3.fromRGB(215, 185, 125),
	},
	{
		Id = "VilaNeve",
		Nome = "Vila Neve",
		Descricao = "Uma vila gelada na Montanha de Gelo, onde a neve nunca para de cair.",
		Bioma = "Montanha de Gelo",
		PosicaoSpawn = Vector3.new(-250, 3, -100),
		Cor = Color3.fromRGB(170, 220, 240),
	},
	{
		Id = "VilaBruma",
		Nome = "Vila Bruma",
		Descricao = "Uma vila misteriosa no Pântano Sombrio, envolta em névoa e segredos.",
		Bioma = "Pântano Sombrio",
		PosicaoSpawn = Vector3.new(0, 3, 250),
		Cor = Color3.fromRGB(120, 60, 160),
	},
	{
		Id = "VilaBrasa",
		Nome = "Vila Brasa",
		Descricao = "Uma vila de ferreiros aos pés do Vulcão, entre brasas e rios de lava.",
		Bioma = "Vulcão",
		PosicaoSpawn = Vector3.new(250, 3, 200),
		Cor = Color3.fromRGB(255, 100, 0),
	},
	{
		Id = "pirata",
		Nome = "Porto dos Corsários",
		Descricao = "Um porto pirata à beira-mar, com navios, ilhas, palmeiras e tesouros escondidos.",
		Bioma = "Mar",
		PosicaoSpawn = Vector3.new(-275, 3, 225),
		Cor = Color3.fromRGB(30, 60, 140),
	},
}

-- Acesso rápido por Id: Cidades.PorId["VilaVerdejante"]
Cidades.PorId = {}
for _, cidade in ipairs(Cidades.Lista) do
	Cidades.PorId[cidade.Id] = cidade
end

-- Devolve a tabela da cidade pelo Id, ou nil se não existir.
function Cidades.Buscar(id)
	return Cidades.PorId[id]
end

-- Devolve true quando o id é de uma cidade válida.
function Cidades.Existe(id)
	return Cidades.PorId[id] ~= nil
end

return Cidades
