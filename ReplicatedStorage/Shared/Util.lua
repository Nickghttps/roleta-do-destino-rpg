-- Local no Studio: ReplicatedStorage/Shared/Util.lua
-- O que faz: funções utilitárias usadas por todos os módulos do jogo
-- (arredondamento, formatação de números em pt-BR, limites, sorteio
-- com peso, distância entre pontos e cópia profunda de tabelas).

local Util = {}

-- Arredonda um número para a quantidade de casas decimais pedida.
-- Ex.: Arredondar(3.14159, 2) devolve 3.14. Sem o 2o argumento, vira inteiro.
function Util.Arredondar(numero, casasDecimais)
	casasDecimais = casasDecimais or 0
	local fator = 10 ^ casasDecimais
	return math.floor(numero * fator + 0.5) / fator
end

-- Formata um número no padrão brasileiro, com ponto separando os milhares.
-- Ex.: FormatarNumero(1500) devolve "1.500"; 1234567 devolve "1.234.567".
function Util.FormatarNumero(numero)
	numero = math.floor(numero)
	local negativo = numero < 0
	if negativo then
		numero = -numero
	end
	local texto = tostring(numero)
	local resultado = ""
	while #texto > 3 do
		resultado = "." .. string.sub(texto, -3) .. resultado
		texto = string.sub(texto, 1, #texto - 3)
	end
	resultado = texto .. resultado
	if negativo then
		resultado = "-" .. resultado
	end
	return resultado
end

-- Limita um valor entre um mínimo e um máximo.
-- Ex.: Clamp(150, 0, 100) devolve 100; Clamp(-5, 0, 100) devolve 0.
function Util.Clamp(valor, minimo, maximo)
	if valor < minimo then
		return minimo
	elseif valor > maximo then
		return maximo
	end
	return valor
end

-- Sorteia um item de uma lista onde cada item tem o campo "Peso".
-- Itens com peso maior têm mais chance de sair. Devolve o item sorteado
-- (a tabela inteira) ou nil se a lista estiver vazia ou sem pesos.
-- Ex.: SortearComPeso({{Nome = "A", Peso = 70}, {Nome = "B", Peso = 30}})
function Util.SortearComPeso(lista)
	if not lista or #lista == 0 then
		return nil
	end
	local pesoTotal = 0
	for _, item in ipairs(lista) do
		pesoTotal = pesoTotal + (item.Peso or 0)
	end
	if pesoTotal <= 0 then
		return nil
	end
	local sorteio = math.random() * pesoTotal
	local acumulado = 0
	for _, item in ipairs(lista) do
		acumulado = acumulado + (item.Peso or 0)
		if sorteio <= acumulado then
			return item
		end
	end
	return lista[#lista]
end

-- Distância em studs entre dois Vector3 (posições no mundo).
function Util.Distancia(posicaoA, posicaoB)
	return (posicaoA - posicaoB).Magnitude
end

-- Copia uma tabela por completo, incluindo tabelas dentro dela, para que
-- mexer na cópia não altere a original. Usado para os dados padrão.
function Util.CopiarTabela(tabelaOriginal)
	if type(tabelaOriginal) ~= "table" then
		return tabelaOriginal
	end
	local copia = {}
	for chave, valor in pairs(tabelaOriginal) do
		copia[chave] = Util.CopiarTabela(valor)
	end
	return copia
end

return Util
