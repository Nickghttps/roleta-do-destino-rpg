-- Local no Studio: ServerScriptService/Services/ChestService.lua
-- O que faz: baús de tesouro espalhados por Aethelgard. A cada 5 minutos
-- nasce um baú novo numa posição aleatória das zonas (no máximo 5 baús
-- ativos). O baú é uma parte dourada com ProximityPrompt; quem abrir
-- ganha ouro + 1 item sorteado pelos pesos de raridade do jogo
-- (Raridades.SortearRaridade) e recebe uma notificação. O prompt do baú
-- é conectado aqui no servidor (prompt.Triggered). Baús não abertos
-- somem depois de 10 minutos, para a rotação continuar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Inimigos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))
local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
local Raridades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Raridades"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local ChestService = {}

-- Um baú novo a cada 5 minutos, no máximo 5 baús ativos ao mesmo tempo.
local INTERVALO_SPAWN = 300
local MAXIMO_BAUS_ATIVOS = 5
local TEMPO_EXPIRACAO_BAU = 600 -- 10 minutos sem abrir: o baú some

-- Ouro do baú: sorteado entre 50 e 150.
local OURO_MINIMO_BAU = 50
local OURO_MAXIMO_BAU = 150

local iniciado = false
local remotes = nil

-- Baús ativos no mundo (modelos).
local bausAtivos = {}

-- Adiciona um item ao inventário do jogador (empilha se já tiver).
local function AdicionarItem(player, dados, itemId, quantidade)
	quantidade = quantidade or 1
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + quantidade
			return
		end
	end
	table.insert(dados.Inventario, { Id = itemId, Qtd = quantidade })
end

-- Sorteia 1 item pelos pesos de raridade do jogo: primeiro sorteia a
-- raridade (Raridades.SortearRaridade) e depois um item dela. Se a
-- raridade sorteada não tiver nenhum item, cai para a lista Comum.
local function SortearItemDoBau()
	local raridade = Raridades.SortearRaridade()
	local itens = Itens.ListarPorRaridade(raridade.Nome)
	if #itens == 0 then
		itens = Itens.ListarPorRaridade("Comum")
	end
	if #itens == 0 then
		return nil
	end
	return itens[math.random(1, #itens)]
end

-- Procura um pad "SpawnInimigo_<IdZona>_<n>" de uma zona aleatória e
-- devolve uma posição perto dele (com deslocamento aleatório), para o
-- baú não nascer exatamente em cima do pad de inimigos.
local function PosicaoAleatoriaDeZona()
	local zona = Inimigos.Zonas[math.random(1, #Inimigos.Zonas)]
	local pads = {}
	for _, objeto in ipairs(workspace:GetDescendants()) do
		if objeto:IsA("BasePart") then
			local zonaPad, numero = string.match(objeto.Name, "^SpawnInimigo_(.+)_(%d+)$")
			if zonaPad == zona.Id and numero then
				table.insert(pads, objeto)
			end
		end
	end
	if #pads == 0 then
		-- Sem pads na zona: usa o centro do mundo como reserva.
		return Vector3.new(math.random(-40, 40), 3, math.random(-40, 40))
	end
	local pad = pads[math.random(1, #pads)]
	return pad.Position + Vector3.new(math.random(-15, 15), 2, math.random(-15, 15))
end

-- Remove um baú da lista de ativos (quando é aberto ou expira).
local function RemoverBau(bau)
	for i, ativo in ipairs(bausAtivos) do
		if ativo == bau then
			table.remove(bausAtivos, i)
			break
		end
	end
end

-- O que acontece quando um jogador abre o baú: ouro + 1 item sorteado
-- + notificação. O baú some depois de aberto.
local function AbrirBau(player, bau)
	if not bau.Parent then
		return
	end
	RemoverBau(bau)
	bau:Destroy()

	local ouro = math.random(OURO_MINIMO_BAU, OURO_MAXIMO_BAU)
	local item = SortearItemDoBau()
	local dados = DataService.ObterDados(player)
	dados.Ouro = (dados.Ouro or 0) + ouro
	if item then
		AdicionarItem(player, dados, item.Id, 1)
	end
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)

	local texto = "🎁 Você abriu um baú de tesouro! +" .. ouro .. " ouro"
	if item then
		texto = texto .. " e ganhou: " .. item.Nome .. " (" .. item.Raridade .. ")!"
	else
		texto = texto .. "!"
	end
	if remotes and remotes:FindFirstChild("RE_Notificar") then
		remotes.RE_Notificar:FireClient(player, texto)
	end
end

-- Cria um baú numa posição aleatória das zonas: parte dourada com
-- ProximityPrompt e uma luz dourada, para chamar a atenção de longe.
function ChestService.SpawnBau()
	if #bausAtivos >= MAXIMO_BAUS_ATIVOS then
		return nil
	end
	local posicao = PosicaoAleatoriaDeZona()

	local bau = Instance.new("Model")
	bau.Name = "BauTesouro"

	local parte = Instance.new("Part")
	parte.Name = "Bau"
	parte.Size = Vector3.new(3, 2, 3)
	parte.Position = posicao
	parte.Anchored = true
	parte.Material = Enum.Material.Metal
	parte.Color = Color3.fromRGB(255, 200, 40)
	parte.Parent = bau

	local tampa = Instance.new("Part")
	tampa.Name = "Tampa"
	tampa.Size = Vector3.new(3, 1, 3)
	tampa.Position = posicao + Vector3.new(0, 1.5, 0)
	tampa.Anchored = true
	tampa.Material = Enum.Material.Metal
	tampa.Color = Color3.fromRGB(200, 150, 20)
	tampa.Parent = bau

	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 210, 80)
	luz.Range = 12
	luz.Brightness = 2
	luz.Parent = parte

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir Baú"
	prompt.ObjectText = "Baú de Tesouro"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 8
	prompt.Parent = parte

	-- O prompt é conectado aqui no servidor: quem abrir, ganha.
	prompt.Triggered:Connect(function(player)
		pcall(AbrirBau, player, bau)
	end)

	bau.Parent = workspace
	table.insert(bausAtivos, bau)

	-- Expiração: se ninguém abrir em 10 minutos, o baú some sozinho.
	task.delay(TEMPO_EXPIRACAO_BAU, function()
		if bau.Parent then
			RemoverBau(bau)
			bau:Destroy()
		end
	end)

	return bau
end

-- Inicializa o serviço: guarda os remotes e começa o loop de spawn
-- (um baú novo a cada 5 minutos, até o máximo de 5 ativos).
-- "remotes" é a pasta ReplicatedStorage/Remotes.
function ChestService.Init(pastaRemotes)
	if iniciado then
		return
	end
	iniciado = true
	remotes = pastaRemotes

	task.spawn(function()
		-- Espera o mundo existir antes do primeiro baú.
		task.wait(5)
		while true do
			pcall(ChestService.SpawnBau)
			task.wait(INTERVALO_SPAWN)
		end
	end)

	print("[ChestService] Baús de tesouro iniciados.")
end

return ChestService
