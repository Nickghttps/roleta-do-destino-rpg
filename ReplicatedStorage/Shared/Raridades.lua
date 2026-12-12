-- Local no Studio: ReplicatedStorage/Shared/Raridades.lua
-- O que faz: tabela com as 6 raridades do jogo (nome, peso do sorteio,
-- multiplicador de atributos e cores) e a função que sorteia uma raridade
-- seguindo os pesos definidos no contrato do jogo.
--
-- Os números (Peso e Multiplicador) agora vêm de Balanceamento.lua
-- (Balanceamento.ROLETA). As cores ficam aqui, pois são apresentação.
-- Se o Balanceamento não existir, os valores de reserva abaixo são
-- usados, iguais aos originais, para o jogo não quebrar.

local Raridades = {}

-- Cores de cada raridade (apresentação). "CorTexto" é a cor em
-- hexadecimal, para uso em textos da interface.
local CORES = {
	Comum = { Cor = Color3.fromRGB(200, 200, 200), CorTexto = "#C8C8C8" },
	Incomum = { Cor = Color3.fromRGB(80, 200, 80), CorTexto = "#50C850" },
	Raro = { Cor = Color3.fromRGB(80, 140, 255), CorTexto = "#508CFF" },
	Epico = { Cor = Color3.fromRGB(170, 80, 220), CorTexto = "#AA50DC" },
	Lendario = { Cor = Color3.fromRGB(255, 150, 40), CorTexto = "#FF9628" },
	Mitico = { Cor = Color3.fromRGB(255, 60, 120), CorTexto = "#FF3C78" },
}

-- Valores de reserva, usados só se Balanceamento.lua não existir.
-- Iguais aos valores originais deste arquivo.
local ROLETA_RESERVA = {
	{ Nome = "Comum", Peso = 50, Multiplicador = 1.0 },
	{ Nome = "Incomum", Peso = 25, Multiplicador = 1.25 },
	{ Nome = "Raro", Peso = 15, Multiplicador = 1.6 },
	{ Nome = "Epico", Peso = 7, Multiplicador = 2.1 },
	{ Nome = "Lendario", Peso = 2.5, Multiplicador = 2.8 },
	{ Nome = "Mitico", Peso = 0.5, Multiplicador = 4.0 },
}

-- Carrega o Balanceamento com pcall: se o módulo não existir, o jogo
-- continua com os valores de reserva.
local fonteRoleta = ROLETA_RESERVA
local moduloBalanceamento = script.Parent:FindFirstChild("Balanceamento")
if moduloBalanceamento then
	local ok, resultado = pcall(require, moduloBalanceamento)
	if ok and resultado and resultado.ROLETA then
		fonteRoleta = resultado.ROLETA
	end
end

-- Ordem do mais comum para o mais raro. "Ordem" serve para comparar
-- raridades (ex.: saber se uma classe pode ser rolada com certa raridade).
-- "CorTexto" é a cor em hexadecimal, para uso em textos da interface.
Raridades.Lista = {}
for ordem, raridade in ipairs(fonteRoleta) do
	local cores = CORES[raridade.Nome] or { Cor = Color3.fromRGB(200, 200, 200), CorTexto = "#C8C8C8" }
	table.insert(Raridades.Lista, {
		Nome = raridade.Nome,
		Peso = raridade.Peso,
		Multiplicador = raridade.Multiplicador,
		Cor = cores.Cor,
		CorTexto = cores.CorTexto,
		Ordem = ordem,
	})
end

-- Acesso rápido por nome: Raridades.PorNome["Raro"]
Raridades.PorNome = {}
for _, raridade in ipairs(Raridades.Lista) do
	Raridades.PorNome[raridade.Nome] = raridade
end

-- Sorteia uma raridade respeitando os pesos (soma total dos pesos = 100).
-- Retorna a tabela da raridade sorteada (ex.: Raridades.PorNome["Raro"]).
function Raridades.SortearRaridade()
	local pesoTotal = 0
	for _, raridade in ipairs(Raridades.Lista) do
		pesoTotal = pesoTotal + raridade.Peso
	end

	local sorteio = math.random() * pesoTotal
	local acumulado = 0
	for _, raridade in ipairs(Raridades.Lista) do
		acumulado = acumulado + raridade.Peso
		if sorteio <= acumulado then
			return raridade
		end
	end

	-- Segurança: se algo der errado no sorteio, devolve a mais comum.
	return Raridades.Lista[1]
end

-- Devolve a ordem (1 a 6) de uma raridade pelo nome. Útil para comparar
-- raridades, por exemplo em ClassesDisponiveis. Nome inválido devolve 1.
function Raridades.ObterOrdem(nomeRaridade)
	local raridade = Raridades.PorNome[nomeRaridade]
	if raridade then
		return raridade.Ordem
	end
	return 1
end

return Raridades
