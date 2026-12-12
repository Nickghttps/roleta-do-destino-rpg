-- Local no Studio: ReplicatedStorage/Shared/Classes.lua
-- O que faz: define as 8 classes jogáveis do jogo, com descrição, cores,
-- arma, atributos base, raridade mínima para rolar a classe e as 4
-- habilidades de cada uma (3 normais + ultimate). Também traz a função
-- que lista as classes disponíveis para uma raridade e o cálculo de Poder.

local Raridades = require(script.Parent:WaitForChild("Raridades"))

-- Os números de balanceamento (atributos base e fórmula de Poder) vêm
-- de Balanceamento.lua. Se o módulo não existir, os valores de reserva
-- escritos em cada classe são usados, iguais aos originais.
local Balanceamento = nil
local moduloBalanceamento = script.Parent:FindFirstChild("Balanceamento")
if moduloBalanceamento then
	local ok, resultado = pcall(require, moduloBalanceamento)
	if ok and resultado then
		Balanceamento = resultado
	end
end

-- Devolve os atributos base de uma classe: do Balanceamento, quando
-- existir, ou do valor de reserva passado (o valor original da classe).
local function ObterAtributosBase(nomeClasse, reserva)
	if Balanceamento and Balanceamento.CLASSES and Balanceamento.CLASSES.AtributosBase then
		local base = Balanceamento.CLASSES.AtributosBase[nomeClasse]
		if base then
			return base
		end
	end
	return reserva
end

-- Pesos da fórmula de Poder: do Balanceamento, ou os valores originais
-- (Vida/10 + Dano*3 + Defesa*2 + Velocidade + Sorte*2).
local function ObterFormulaPoder()
	if Balanceamento and Balanceamento.CLASSES and Balanceamento.CLASSES.FormulaPoder then
		return Balanceamento.CLASSES.FormulaPoder
	end
	return { Vida = 0.1, Dano = 3, Defesa = 2, Velocidade = 1, Sorte = 2 }
end

local Classes = {}

-- Tipos de habilidade usados no jogo:
-- "Dano" (dano direto num alvo), "Area" (dano em volta do jogador),
-- "Cura" (recupera vida; o campo Dano guarda a quantidade curada),
-- "Escudo" (proteção temporária), "Movimento" (deslocamento rápido),
-- "Buff" (bônus temporário em si mesmo).
Classes.Lista = {
	Guerreiro = {
		Nome = "Guerreiro",
		Descricao = "Um lutador resistente que esmaga os inimigos com golpes pesados de espada e escudo.",
		Cor = Color3.fromRGB(180, 40, 40),
		CorSecundaria = Color3.fromRGB(120, 120, 120),
		Arma = "Espada de Aço",
		RaridadeMinima = "Comum",
		AtributosBase = ObterAtributosBase("Guerreiro", { Vida = 120, Mana = 40, Dano = 18, Defesa = 12, Velocidade = 10, Sorte = 5 }),
		Habilidades = {
			{ Nome = "Golpe Poderoso", Descricao = "Um golpe forte de espada que causa muito dano.", Dano = 40, CustoMana = 10, Cooldown = 4, Alcance = 8, Tipo = "Dano" },
			{ Nome = "Escudo de Ferro", Descricao = "Levanta o escudo e fica protegido por 5 segundos.", Dano = 0, CustoMana = 15, Cooldown = 12, Alcance = 0, Tipo = "Escudo" },
			{ Nome = "Investida", Descricao = "Avança rápido contra o inimigo e o atinge com o ombro.", Dano = 25, CustoMana = 12, Cooldown = 6, Alcance = 12, Tipo = "Dano" },
			{ Nome = "Fúria Colossal", Descricao = "Ultimate: golpe devastador que atinge todos os inimigos ao redor.", Dano = 100, CustoMana = 50, Cooldown = 30, Alcance = 10, Tipo = "Area" },
		},
	},
	Mago = {
		Nome = "Mago",
		Descricao = "Mestre das artes arcanas, lança magias poderosas de longe, mas tem pouca vida.",
		Cor = Color3.fromRGB(60, 90, 220),
		CorSecundaria = Color3.fromRGB(150, 90, 220),
		Arma = "Cajado Arcano",
		RaridadeMinima = "Comum",
		AtributosBase = ObterAtributosBase("Mago", { Vida = 70, Mana = 120, Dano = 26, Defesa = 5, Velocidade = 9, Sorte = 8 }),
		Habilidades = {
			{ Nome = "Bola de Fogo", Descricao = "Lança uma bola de fogo que explode no alvo.", Dano = 45, CustoMana = 12, Cooldown = 4, Alcance = 30, Tipo = "Dano" },
			{ Nome = "Raio Arcano", Descricao = "Dispara um raio de energia arcana em linha reta.", Dano = 35, CustoMana = 10, Cooldown = 3, Alcance = 25, Tipo = "Dano" },
			{ Nome = "Teleporte", Descricao = "Desaparece e reaparece alguns passos à frente.", Dano = 0, CustoMana = 20, Cooldown = 8, Alcance = 20, Tipo = "Movimento" },
			{ Nome = "Meteoro", Descricao = "Ultimate: invoca um meteoro que cai sobre os inimigos.", Dano = 120, CustoMana = 60, Cooldown = 30, Alcance = 20, Tipo = "Area" },
		},
	},
	Arqueiro = {
		Nome = "Arqueiro",
		Descricao = "Atirador preciso que acerta os inimigos de longe com flechas rápidas e certeiras.",
		Cor = Color3.fromRGB(60, 160, 70),
		CorSecundaria = Color3.fromRGB(140, 100, 50),
		Arma = "Arco Longo",
		RaridadeMinima = "Comum",
		AtributosBase = ObterAtributosBase("Arqueiro", { Vida = 85, Mana = 60, Dano = 22, Defesa = 7, Velocidade = 16, Sorte = 10 }),
		Habilidades = {
			{ Nome = "Flecha Dupla", Descricao = "Atira duas flechas de uma vez no alvo.", Dano = 30, CustoMana = 8, Cooldown = 3, Alcance = 30, Tipo = "Dano" },
			{ Nome = "Chuva de Flechas", Descricao = "Uma chuva de flechas cai sobre os inimigos ao redor.", Dano = 60, CustoMana = 20, Cooldown = 8, Alcance = 25, Tipo = "Area" },
			{ Nome = "Tiro Certeiro", Descricao = "Uma flecha precisa que causa dano crítico.", Dano = 70, CustoMana = 15, Cooldown = 6, Alcance = 40, Tipo = "Dano" },
			{ Nome = "Flecha da Tempestade", Descricao = "Ultimate: flecha carregada com o poder da tempestade.", Dano = 110, CustoMana = 55, Cooldown = 30, Alcance = 35, Tipo = "Area" },
		},
	},
	Assassino = {
		Nome = "Assassino",
		Descricao = "Lutador veloz e silencioso que ataca nas sombras com adagas letais.",
		Cor = Color3.fromRGB(40, 40, 50),
		CorSecundaria = Color3.fromRGB(120, 40, 160),
		Arma = "Adagas Sombrias",
		RaridadeMinima = "Raro",
		AtributosBase = ObterAtributosBase("Assassino", { Vida = 80, Mana = 70, Dano = 28, Defesa = 6, Velocidade = 20, Sorte = 14 }),
		Habilidades = {
			{ Nome = "Ataque Furtivo", Descricao = "Golpe pelas costas que causa dano enorme.", Dano = 55, CustoMana = 10, Cooldown = 4, Alcance = 6, Tipo = "Dano" },
			{ Nome = "Lâminas Sombrias", Descricao = "Gira as adagas e corta todos os inimigos ao redor.", Dano = 40, CustoMana = 14, Cooldown = 5, Alcance = 10, Tipo = "Area" },
			{ Nome = "Evasão", Descricao = "Desvia rápido para frente, escapando dos ataques.", Dano = 0, CustoMana = 10, Cooldown = 10, Alcance = 0, Tipo = "Movimento" },
			{ Nome = "Morte Silenciosa", Descricao = "Ultimate: ataque fatal e silencioso contra um alvo.", Dano = 130, CustoMana = 60, Cooldown = 30, Alcance = 8, Tipo = "Dano" },
		},
	},
	Paladino = {
		Nome = "Paladino",
		Descricao = "Guerreiro sagrado que protege os aliados com luz divina e cura os feridos.",
		Cor = Color3.fromRGB(230, 200, 80),
		CorSecundaria = Color3.fromRGB(240, 240, 240),
		Arma = "Martelo Sagrado",
		RaridadeMinima = "Raro",
		AtributosBase = ObterAtributosBase("Paladino", { Vida = 130, Mana = 80, Dano = 16, Defesa = 14, Velocidade = 8, Sorte = 6 }),
		Habilidades = {
			{ Nome = "Golpe Sagrado", Descricao = "Golpe com o martelo carregado de luz sagrada.", Dano = 35, CustoMana = 10, Cooldown = 4, Alcance = 8, Tipo = "Dano" },
			{ Nome = "Cura Divina", Descricao = "Cura a si mesmo com luz sagrada.", Dano = 60, CustoMana = 20, Cooldown = 10, Alcance = 0, Tipo = "Cura" },
			{ Nome = "Aura Protetora", Descricao = "Cria uma aura de luz que protege o paladino por 5 segundos.", Dano = 0, CustoMana = 25, Cooldown = 15, Alcance = 0, Tipo = "Escudo" },
			{ Nome = "Julgamento Divino", Descricao = "Ultimate: luz divina cai sobre os inimigos ao redor.", Dano = 100, CustoMana = 50, Cooldown = 30, Alcance = 12, Tipo = "Area" },
		},
	},
	Necromante = {
		Nome = "Necromante",
		Descricao = "Mago sombrio que drena a vida dos inimigos e comanda os mortos.",
		Cor = Color3.fromRGB(90, 40, 140),
		CorSecundaria = Color3.fromRGB(40, 180, 90),
		Arma = "Foice da Morte",
		RaridadeMinima = "Epico",
		AtributosBase = ObterAtributosBase("Necromante", { Vida = 75, Mana = 130, Dano = 24, Defesa = 6, Velocidade = 8, Sorte = 9 }),
		Habilidades = {
			{ Nome = "Dreno de Alma", Descricao = "Rouba a vida do inimigo e recupera parte dela.", Dano = 35, CustoMana = 12, Cooldown = 4, Alcance = 25, Tipo = "Dano" },
			{ Nome = "Exército de Ossos", Descricao = "Levanta esqueletos que atacam os inimigos ao redor.", Dano = 50, CustoMana = 30, Cooldown = 12, Alcance = 15, Tipo = "Area" },
			{ Nome = "Maldição", Descricao = "Amaldiçoa o inimigo, causando dano contínuo.", Dano = 20, CustoMana = 15, Cooldown = 8, Alcance = 20, Tipo = "Dano" },
			{ Nome = "Ressurreição Sombria", Descricao = "Ultimate: energia sombria devastadora sobre os inimigos.", Dano = 90, CustoMana = 60, Cooldown = 30, Alcance = 15, Tipo = "Area" },
		},
	},
	Druida = {
		Nome = "Druida",
		Descricao = "Guardião da natureza que usa plantas, animais e cura para vencer as batalhas.",
		Cor = Color3.fromRGB(50, 140, 70),
		CorSecundaria = Color3.fromRGB(160, 110, 60),
		Arma = "Varinha da Natureza",
		RaridadeMinima = "Epico",
		AtributosBase = ObterAtributosBase("Druida", { Vida = 95, Mana = 110, Dano = 18, Defesa = 9, Velocidade = 10, Sorte = 12 }),
		Habilidades = {
			{ Nome = "Espinhos da Natureza", Descricao = "Espinhos brotam do chão e ferem o inimigo.", Dano = 30, CustoMana = 10, Cooldown = 4, Alcance = 12, Tipo = "Dano" },
			{ Nome = "Cura da Floresta", Descricao = "A energia da floresta recupera sua vida.", Dano = 50, CustoMana = 18, Cooldown = 8, Alcance = 0, Tipo = "Cura" },
			{ Nome = "Forma de Urso", Descricao = "Assume a forma de urso e fica muito mais resistente por 8 segundos.", Dano = 0, CustoMana = 25, Cooldown = 15, Alcance = 0, Tipo = "Escudo" },
			{ Nome = "Ira da Natureza", Descricao = "Ultimate: a fúria da floresta atinge todos os inimigos.", Dano = 100, CustoMana = 55, Cooldown = 30, Alcance = 20, Tipo = "Area" },
		},
	},
	Berserker = {
		Nome = "Berserker",
		Descricao = "Guerreiro furioso que gira o machado sem parar e fica mais forte quanto mais luta.",
		Cor = Color3.fromRGB(200, 60, 30),
		CorSecundaria = Color3.fromRGB(60, 60, 60),
		Arma = "Machado de Guerra",
		RaridadeMinima = "Lendario",
		AtributosBase = ObterAtributosBase("Berserker", { Vida = 140, Mana = 30, Dano = 30, Defesa = 8, Velocidade = 12, Sorte = 4 }),
		Habilidades = {
			{ Nome = "Machado Giratório", Descricao = "Gira o machado e atinge todos os inimigos ao redor.", Dano = 45, CustoMana = 12, Cooldown = 5, Alcance = 10, Tipo = "Area" },
			{ Nome = "Fúria Sangrenta", Descricao = "Golpe brutal que recupera vida conforme o dano causado.", Dano = 50, CustoMana = 15, Cooldown = 10, Alcance = 8, Tipo = "Dano" },
			{ Nome = "Salto Esmagador", Descricao = "Salta e esmaga o chão, ferindo os inimigos próximos.", Dano = 60, CustoMana = 18, Cooldown = 7, Alcance = 15, Tipo = "Area" },
			{ Nome = "Berserk Total", Descricao = "Ultimate: entra em fúria total e devasta tudo ao redor.", Dano = 120, CustoMana = 60, Cooldown = 30, Alcance = 12, Tipo = "Area" },
		},
	},
}

-- Lista com os nomes das classes, numa ordem fixa (para sorteios e telas).
Classes.Nomes = {
	"Guerreiro",
	"Mago",
	"Arqueiro",
	"Assassino",
	"Paladino",
	"Necromante",
	"Druida",
	"Berserker",
}

-- Devolve a tabela da classe pelo nome, ou nil se o nome não existir.
function Classes.Buscar(nomeClasse)
	return Classes.Lista[nomeClasse]
end

-- Devolve as classes que podem ser roladas com a raridade informada.
-- Uma classe está disponível quando a ordem da raridade sorteada é maior
-- ou igual à ordem da raridade mínima da classe. Quem rola "Mitico"
-- pode pegar qualquer classe, pois Mitico é a raridade mais alta.
-- Retorna um array com as tabelas das classes disponíveis.
function Classes.ClassesDisponiveis(nomeRaridade)
	local ordemSorteada = Raridades.ObterOrdem(nomeRaridade)
	local disponiveis = {}
	for _, nomeClasse in ipairs(Classes.Nomes) do
		local classe = Classes.Lista[nomeClasse]
		local ordemMinima = Raridades.ObterOrdem(classe.RaridadeMinima)
		if ordemSorteada >= ordemMinima then
			table.insert(disponiveis, classe)
		end
	end
	return disponiveis
end

-- Calcula o Poder de combate a partir dos atributos.
-- Fórmula do contrato: Vida/10 + Dano*3 + Defesa*2 + Velocidade + Sorte*2.
-- Os pesos vivem em Balanceamento.CLASSES.FormulaPoder.
-- O resultado é arredondado para o inteiro mais próximo.
function Classes.CalcularPoder(atributos)
	local vida = atributos.Vida or 0
	local dano = atributos.Dano or 0
	local defesa = atributos.Defesa or 0
	local velocidade = atributos.Velocidade or 0
	local sorte = atributos.Sorte or 0
	local pesos = ObterFormulaPoder()
	local poder = vida * pesos.Vida + dano * pesos.Dano + defesa * pesos.Defesa + velocidade * pesos.Velocidade + sorte * pesos.Sorte
	return math.floor(poder + 0.5)
end

return Classes
