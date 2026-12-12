-- Local no Studio: ServerScriptService/Services/RouletteService.lua
-- O que faz: o sorteio da Roleta do Destino. Sorteia a raridade por peso,
-- sorteia uma classe disponível para aquela raridade, gera os atributos
-- com variação de +-10% e o multiplicador da raridade, calcula o Poder,
-- marca que o jogador já rolou, salva e aplica o visual da classe
-- (cores do corpo e a arma da classe). Só pode rolar uma vez por jogador.
-- Quando a raridade sorteada é Épico, Lendário ou Mítico, dispara um
-- anúncio para todo o servidor (RE_AnuncioSorteioRaro), para todos
-- comemorarem o sorteio raro.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Raridades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Raridades"))
local Classes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local RouletteService = {}

-- Remotes guardados no Init (para o anúncio de sorteio raro).
local Remotes = nil

-- Raridades que merecem anúncio para todo o servidor quando sorteadas.
local RARIDADES_COM_ANUNCIO = {
	Epico = true,
	Lendario = true,
	Mitico = true,
}

-- Sorteia um valor base com variação de +-10% e aplica o multiplicador
-- da raridade. O resultado é arredondado para inteiro.
local function SortearAtributo(valorBase, multiplicador)
	local variacao = 0.9 + math.random() * 0.2
	return Util.Arredondar(valorBase * variacao * multiplicador)
end

-- Remove as armas de classe antigas do jogador (da mochila e do personagem).
local function RemoverArmasAntigas(player)
	for _, localizacao in ipairs({ player.Backpack, player.Character }) do
		if localizacao then
			for _, item in ipairs(localizacao:GetChildren()) do
				if item:IsA("Tool") and CollectionService:HasTag(item, "ArmaDeClasse") then
					item:Destroy()
				end
			end
		end
	end
end

-- Aplica o visual da classe ao personagem: cores do corpo e a arma da
-- classe (uma Tool simples com Handle e nome). A Tool recebe a tag
-- "ArmaDeClasse" para o CombatService ligar o ataque nela.
-- Chamada no sorteio e de novo no login de quem já rolou.
function RouletteService.AplicarVisualClasse(player, dados)
	local classe = Classes.Buscar(dados.Classe)
	if not classe then
		return false
	end

	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")

	-- Cores do corpo: cor principal no tronco/cabeça, cor secundária no resto.
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if not bodyColors then
		bodyColors = Instance.new("BodyColors")
		bodyColors.Parent = character
	end
	bodyColors.HeadColor3 = classe.Cor
	bodyColors.TorsoColor3 = classe.Cor
	bodyColors.LeftArmColor3 = classe.CorSecundaria
	bodyColors.RightArmColor3 = classe.CorSecundaria
	bodyColors.LeftLegColor3 = classe.CorSecundaria
	bodyColors.RightLegColor3 = classe.CorSecundaria

	-- Sincroniza a vida do Humanoid com os atributos do jogador.
	humanoid.MaxHealth = math.max(1, dados.Atributos.VidaMax)
	if humanoid.Health > humanoid.MaxHealth then
		humanoid.Health = humanoid.MaxHealth
	end

	-- Arma da classe: Tool simples com Handle. O ataque básico é do
	-- CombatService, que escuta o clique nesta Tool.
	RemoverArmasAntigas(player)
	local tool = Instance.new("Tool")
	tool.Name = classe.Arma
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("Classe", classe.Nome)
	CollectionService:AddTag(tool, "ArmaDeClasse")

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 2, 0.3)
	handle.Color = classe.Cor
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Parent = tool

	tool.Parent = player.Backpack
	return true
end

-- Sorteia um destino novo (raridade, classe, atributos e Poder) SEM
-- checar se o jogador já rolou e SEM gravar nada. É a lógica pura do
-- sorteio, reutilizável: o sorteio normal chama esta função por dentro,
-- e um futuro reroll (ver PodeRolarNovamente) vai chamar a mesma função
-- em vez de duplicar o sorteio.
-- "semente" é opcional: se informada, reinicia o gerador aleatório com
-- ela antes de sortear (útil para testes); sem ela, usa o aleatório normal.
-- Devolve {Raridade, Classe, Atributos, Poder} ou nil + mensagem de erro.
function RouletteService.SortearDestinoPuro(semente)
	if semente ~= nil then
		math.randomseed(semente)
	end

	-- 1. Sorteia a raridade pelos pesos.
	local raridade = Raridades.SortearRaridade()

	-- 2. Sorteia uma classe entre as disponíveis para essa raridade.
	local disponiveis = Classes.ClassesDisponiveis(raridade.Nome)
	if #disponiveis == 0 then
		return nil, "Nenhuma classe disponível para essa raridade."
	end
	local classe = disponiveis[math.random(1, #disponiveis)]

	-- 3. Atributos base com variação de +-10%, vezes o multiplicador.
	local base = classe.AtributosBase
	local atributos = {
		Vida = SortearAtributo(base.Vida, raridade.Multiplicador),
		Mana = SortearAtributo(base.Mana, raridade.Multiplicador),
		Dano = SortearAtributo(base.Dano, raridade.Multiplicador),
		Defesa = SortearAtributo(base.Defesa, raridade.Multiplicador),
		Velocidade = SortearAtributo(base.Velocidade, raridade.Multiplicador),
		Sorte = SortearAtributo(base.Sorte, raridade.Multiplicador),
	}
	atributos.VidaMax = atributos.Vida
	atributos.ManaMax = atributos.Mana

	-- 4. Poder do destino sorteado.
	local poder = Classes.CalcularPoder(atributos)

	return {
		Raridade = raridade.Nome,
		Classe = classe.Nome,
		Atributos = atributos,
		Poder = poder,
	}
end

-- Trava do futuro reroll. Hoje sempre devolve false: o destino só pode
-- ser rolado uma única vez, como manda a história do jogo (a deusa
-- Fortuna gira a roleta uma só vez para cada herói).
-- PLANO DO REROLL (ainda NÃO ativo — ver hidden_files/notas-reroll-futuro.md):
-- quando existir uma forma de ganhar rerolls (item raro, quest especial
-- ou prestígio), esta função passa a devolver dados.RerollsDisponiveis > 0
-- e o SortearDestino passa a consumir 1 reroll em vez de bloquear.
-- Até lá, nenhum caminho do jogo permite rolar duas vezes.
function RouletteService.PodeRolarNovamente(dados)
	return false
end

-- Faz o sorteio da Roleta do Destino para o jogador. Só funciona uma vez:
-- se dados.JaRolou já for true, devolve um erro e não muda nada.
-- Em caso de sucesso devolve {Sucesso = true, Raridade, Classe, Atributos, Poder}.
function RouletteService.SortearDestino(player, dados)
	dados = dados or DataService.ObterDados(player)

	if dados.JaRolou then
		return { Sucesso = false, Erro = "Você já rolou a Roleta do Destino!" }
	end

	-- O sorteio em si é feito pela função pura; aqui só fica a trava de
	-- uso único e a gravação do destino no jogador.
	local destino, erroSorteio = RouletteService.SortearDestinoPuro()
	if not destino then
		return { Sucesso = false, Erro = erroSorteio }
	end

	dados.Raridade = destino.Raridade
	dados.Classe = destino.Classe
	dados.Atributos = destino.Atributos
	-- Guarda os atributos base separados: é a partir deles que os bônus
	-- de equipamento e de poção são recalculados, sem acumular.
	dados.AtributosBase = Util.CopiarTabela(destino.Atributos)
	dados.Poder = destino.Poder
	dados.JaRolou = true

	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)
	RouletteService.AplicarVisualClasse(player, dados)

	-- Anúncio de sorteio raro: quando a raridade é Épico, Lendário ou
	-- Mítico, todo o servidor fica sabendo. O cliente mostra a
	-- celebração em AnuncioSorteio.client.lua. O anúncio é só festa:
	-- se ele falhar, o sorteio continua valendo.
	if RARIDADES_COM_ANUNCIO[destino.Raridade] and Remotes then
		local anuncio = Remotes:FindFirstChild("RE_AnuncioSorteioRaro")
		if anuncio then
			pcall(function()
				anuncio:FireAllClients(player.Name, destino.Raridade, destino.Classe)
			end)
		end
	end

	return {
		Sucesso = true,
		Raridade = destino.Raridade,
		Classe = destino.Classe,
		Atributos = destino.Atributos,
		Poder = destino.Poder,
	}
end

-- Inicializa o serviço: conecta o RF_RolarRoleta ao sorteio e cria o
-- RE_AnuncioSorteioRaro (anúncio de sorteio raro para todo o servidor).
-- O Main chama esta função e passa a pasta de remotes.
function RouletteService.Init(remotes)
	Remotes = remotes

	if not remotes:FindFirstChild("RE_AnuncioSorteioRaro") then
		local anuncio = Instance.new("RemoteEvent")
		anuncio.Name = "RE_AnuncioSorteioRaro"
		anuncio.Parent = remotes
	end

	local rfRolarRoleta = remotes:WaitForChild("RF_RolarRoleta")
	rfRolarRoleta.OnServerInvoke = function(player)
		local dados = DataService.ObterDados(player)
		return RouletteService.SortearDestino(player, dados)
	end
end

return RouletteService
