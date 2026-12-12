-- Local no Studio: ServerScriptService/Services/RankingService.lua
-- O que faz: o ranking de Poder de Aethelgard, mostrado no Quadro do
-- Ranking da praça central. Há cem anos o Rei Sombrio Malachar tomou o
-- topo da Torre do Poder; o quadro é o monumento mágico que mostra o
-- Poder de todos os heróis, e o objetivo do jogador é subir nele até
-- derrotar Malachar e se tornar a Lenda Viva.
--
-- Como funciona: o Poder de cada jogador é gravado num OrderedDataStore
-- (a pontuação é o Poder) e os detalhes (nome, classe, raridade) num
-- DataStore comum, por UserId. Se o DataStore falhar (por exemplo, no
-- Studio sem acesso à API), tudo cai para uma tabela em memória e o
-- ranking continua funcionando na sessão. O Poder só é regravado quando
-- muda, para não gastar chamadas do DataStore à toa. O cliente pede o
-- ranking pela RemoteFunction RF_ObterRanking, criada aqui no Init.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))

local RankingService = {}

-- Nomes dos DataStores do ranking (versão v1; mudar só para zerar o ranking).
local NOME_ORDERED_DATASTORE = "RankingPoder_v1"
local NOME_DADOS_DATASTORE = "RankingDados_v1"

-- Quantos jogadores o quadro e a janela mostram, e até onde procuramos
-- a posição de um jogador fora do top 10.
local TAMANHO_TOPO = 10
local TAMANHO_QUADRO = 5
local LIMITE_BUSCA_POSICAO = 200

-- Intervalos de atualização, em segundos.
local INTERVALO_POLLING = 30
local INTERVALO_QUADRO = 60

-- Posição do Quadro do Ranking na praça central (contrato).
local POSICAO_QUADRO = Vector3.new(18, 6, -14)
local TAMANHO_QUADRO_PARTE = Vector3.new(12, 7, 1)

local iniciado = false
local orderedStore = nil
local dadosStore = nil

-- Reserva em memória (usada quando o DataStore falha ou no Studio).
-- Chave: UserId. Valor: {Nome, Classe, Raridade, Poder}.
local Memoria = {}

-- Último Poder gravado por UserId. Evita regravar o mesmo valor no
-- DataStore a cada polling quando nada mudou.
local UltimoPoder = {}

-- TextLabels das 5 linhas do quadro físico, preenchidos ao criar o quadro.
local LinhasQuadro = {}

--------------------------------------------------------------------------------
-- Leitura do Poder e gravação do ranking
--------------------------------------------------------------------------------

-- Lê o Poder atual do jogador via DataService e grava nos dois
-- DataStores (ou na memória, se o DataStore falhou), mas só se o Poder
-- mudou desde a última gravação. Jogadores que ainda não giraram a
-- Roleta do Destino não entram no ranking: sem destino, não há Poder.
-- Devolve true quando gravou algo novo.
function RankingService.AtualizarRanking(player)
	local ok, dados = pcall(DataService.ObterDados, player)
	if not ok or type(dados) ~= "table" then
		return false
	end
	if not dados.JaRolou then
		return false
	end

	local userId = player.UserId
	local poder = dados.Poder or 0
	if UltimoPoder[userId] == poder then
		return false
	end
	UltimoPoder[userId] = poder

	local detalhes = {
		Nome = player.Name,
		Classe = dados.Classe or "Sem classe",
		Raridade = dados.Raridade or "Comum",
		Poder = poder,
	}

	if orderedStore and dadosStore then
		local gravouOrdered = pcall(function()
			orderedStore:SetAsync(tostring(userId), poder)
		end)
		local gravouDados = pcall(function()
			dadosStore:SetAsync("jogador_" .. userId, detalhes)
		end)
		if not gravouOrdered or not gravouDados then
			-- Falha ao gravar: guarda na memória para o ranking da
			-- sessão não perder o jogador.
			Memoria[userId] = detalhes
			warn("[RankingService] Falha ao gravar ranking de " .. player.Name .. ", usando memória.")
		end
	else
		Memoria[userId] = detalhes
	end

	return true
end

--------------------------------------------------------------------------------
-- Consulta do ranking (top + posição do jogador)
--------------------------------------------------------------------------------

-- Busca os detalhes de um jogador no DataStore de dados (com fallback
-- na memória). Se não houver detalhes, devolve um genérico com o Poder
-- que veio do OrderedDataStore, para a linha não sumir do ranking.
local function BuscarDetalhes(userId, poder)
	if dadosStore then
		local ok, detalhes = pcall(function()
			return dadosStore:GetAsync("jogador_" .. userId)
		end)
		if ok and type(detalhes) == "table" then
			return detalhes
		end
	end
	if Memoria[userId] then
		return Memoria[userId]
	end
	return { Nome = "Herói", Classe = "Sem classe", Raridade = "Comum", Poder = poder }
end

-- Devolve o top N do ranking como array de
-- {Posicao, Nome, Poder, Classe, Raridade}, ordenado do maior Poder
-- para o menor. Usa o OrderedDataStore quando ele existe e a memória
-- quando não existe (ou quando a leitura falha).
local function BuscarTop(limite)
	local topo = {}

	if orderedStore then
		local ok, paginas = pcall(function()
			return orderedStore:GetSortedAsync(false, limite)
		end)
		if ok and paginas then
			local paginaOk, pagina = pcall(function()
				return paginas:GetCurrentPage()
			end)
			if paginaOk and type(pagina) == "table" then
				for posicao, entrada in ipairs(pagina) do
					local userId = tonumber(entrada.key)
					local detalhes = BuscarDetalhes(userId, entrada.value)
					table.insert(topo, {
						Posicao = posicao,
						Nome = detalhes.Nome or "Herói",
						Poder = entrada.value,
						Classe = detalhes.Classe or "Sem classe",
						Raridade = detalhes.Raridade or "Comum",
					})
				end
				return topo
			end
		end
		warn("[RankingService] Falha ao ler o top do ranking, usando memória.")
	end

	-- Fallback em memória: ordena os jogadores guardados por Poder.
	local lista = {}
	for _, detalhes in pairs(Memoria) do
		table.insert(lista, detalhes)
	end
	table.sort(lista, function(a, b)
		return (a.Poder or 0) > (b.Poder or 0)
	end)
	for posicao = 1, math.min(limite, #lista) do
		local detalhes = lista[posicao]
		table.insert(topo, {
			Posicao = posicao,
			Nome = detalhes.Nome or "Herói",
			Poder = detalhes.Poder or 0,
			Classe = detalhes.Classe or "Sem classe",
			Raridade = detalhes.Raridade or "Comum",
		})
	end
	return topo
end

-- Devolve a posição (1 = topo) de um jogador no ranking, ou nil quando
-- ele não está no ranking ou está além do limite de busca. No
-- OrderedDataStore não existe consulta direta de posição, então o
-- código varre as páginas em ordem até encontrar o jogador.
local function BuscarPosicao(userId)
	if orderedStore then
		local ok, posicao = pcall(function()
			local paginas = orderedStore:GetSortedAsync(false, 100)
			local contador = 0
			while true do
				for _, entrada in ipairs(paginas:GetCurrentPage()) do
					contador = contador + 1
					if entrada.key == tostring(userId) then
						return contador
					end
					if contador >= LIMITE_BUSCA_POSICAO then
						return nil
					end
				end
				if paginas.IsFinished or contador >= LIMITE_BUSCA_POSICAO then
					return nil
				end
				paginas:AdvanceToNextPageAsync()
			end
		end)
		if ok then
			return posicao
		end
		warn("[RankingService] Falha ao buscar posição no ranking, usando memória.")
	end

	-- Fallback em memória.
	local lista = {}
	for id, detalhes in pairs(Memoria) do
		table.insert(lista, { UserId = id, Poder = detalhes.Poder or 0 })
	end
	table.sort(lista, function(a, b)
		return a.Poder > b.Poder
	end)
	for posicao, entrada in ipairs(lista) do
		if entrada.UserId == userId then
			return posicao
		end
	end
	return nil
end

-- Monta a resposta da RF_ObterRanking para um jogador:
-- {Top = até 10 entradas, MinhaPosicao = número ou nil, MeuPoder = número}.
function RankingService.ObterRanking(player)
	local ok, dados = pcall(DataService.ObterDados, player)
	local meuPoder = 0
	if ok and type(dados) == "table" then
		meuPoder = dados.Poder or 0
	end
	return {
		Top = BuscarTop(TAMANHO_TOPO),
		MinhaPosicao = BuscarPosicao(player.UserId),
		MeuPoder = meuPoder,
	}
end

--------------------------------------------------------------------------------
-- Quadro físico do ranking na praça central
--------------------------------------------------------------------------------

-- Cria a parte "QuadroRanking" na praça (ou reutiliza a que já existe)
-- e coloca nela um SurfaceGui com o título e o top 5. A face da frente
-- fica virada para o centro da praça, onde os jogadores passam.
local function CriarQuadro()
	local quadro = workspace:FindFirstChild("QuadroRanking")
	if not quadro then
		quadro = Instance.new("Part")
		quadro.Name = "QuadroRanking"
		quadro.Size = TAMANHO_QUADRO_PARTE
		quadro.Anchored = true
		quadro.CanCollide = false
		quadro.Material = Enum.Material.Wood
		quadro.Color = Color3.fromRGB(60, 40, 20)
		-- Gira a parte para a face da frente (+Z) apontar para o centro
		-- da praça (0, 6, 0): o ângulo é atan2 da direção até o centro.
		local direcao = Vector3.new(-POSICAO_QUADRO.X, 0, -POSICAO_QUADRO.Z)
		quadro.CFrame = CFrame.new(POSICAO_QUADRO) * CFrame.Angles(0, math.atan2(direcao.X, direcao.Z), 0)
		quadro.Parent = workspace
	end

	local gui = quadro:FindFirstChild("SurfaceGuiRanking")
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "SurfaceGuiRanking"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.CanvasSize = Vector2.new(600, 350)
		gui.Parent = quadro

		local fundo = Instance.new("Frame")
		fundo.Name = "Fundo"
		fundo.Size = UDim2.new(1, 0, 1, 0)
		fundo.BackgroundColor3 = Color3.fromRGB(20, 16, 32)
		fundo.BorderSizePixel = 0
		fundo.Parent = gui

		local titulo = Instance.new("TextLabel")
		titulo.Name = "Titulo"
		titulo.Size = UDim2.new(1, 0, 0, 48)
		titulo.Position = UDim2.new(0, 0, 0, 8)
		titulo.BackgroundTransparency = 1
		titulo.Font = Enum.Font.GothamBlack
		titulo.TextSize = 30
		titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
		titulo.Text = "RANKING DOS MAIS FORTES"
		titulo.Parent = fundo

		local subtitulo = Instance.new("TextLabel")
		subtitulo.Name = "Subtitulo"
		subtitulo.Size = UDim2.new(1, 0, 0, 24)
		subtitulo.Position = UDim2.new(0, 0, 0, 56)
		subtitulo.BackgroundTransparency = 1
		subtitulo.Font = Enum.Font.Gotham
		subtitulo.TextSize = 16
		subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
		subtitulo.Text = "Os heróis mais fortes de Aethelgard"
		subtitulo.Parent = fundo

		for i = 1, TAMANHO_QUADRO do
			local linha = Instance.new("TextLabel")
			linha.Name = "Linha" .. i
			linha.Size = UDim2.new(1, -32, 0, 34)
			linha.Position = UDim2.new(0, 16, 0, 88 + (i - 1) * 38)
			linha.BackgroundTransparency = 1
			linha.Font = Enum.Font.GothamBold
			linha.TextSize = 20
			linha.TextColor3 = Color3.fromRGB(255, 255, 255)
			linha.TextXAlignment = Enum.TextXAlignment.Left
			linha.Text = ""
			linha.Parent = fundo
			LinhasQuadro[i] = linha
		end

		local rodape = Instance.new("TextLabel")
		rodape.Name = "Rodape"
		rodape.Size = UDim2.new(1, 0, 0, 24)
		rodape.Position = UDim2.new(0, 0, 1, -30)
		rodape.BackgroundTransparency = 1
		rodape.Font = Enum.Font.Gotham
		rodape.TextSize = 15
		rodape.TextColor3 = Color3.fromRGB(255, 214, 90)
		rodape.Text = "Derrote Malachar e torne-se a Lenda Viva!"
		rodape.Parent = fundo
	else
		-- O quadro já existia: reaproveita as linhas que já estão lá.
		for i = 1, TAMANHO_QUADRO do
			local fundo = gui:FindFirstChild("Fundo")
			if fundo then
				LinhasQuadro[i] = fundo:FindFirstChild("Linha" .. i)
			end
		end
	end

	return quadro
end

-- Atualiza o texto do quadro físico com o top 5 atual.
local function AtualizarQuadro()
	if #LinhasQuadro == 0 then
		return
	end
	local topo = BuscarTop(TAMANHO_QUADRO)
	for i = 1, TAMANHO_QUADRO do
		local linha = LinhasQuadro[i]
		if linha then
			local entrada = topo[i]
			if entrada then
				linha.Text = entrada.Posicao .. ". " .. entrada.Nome .. "  -  " .. tostring(entrada.Poder) .. " Poder"
			elseif i == 1 then
				linha.Text = "Nenhum herói no ranking ainda."
			else
				linha.Text = ""
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Inicialização
--------------------------------------------------------------------------------

-- Inicializa o serviço: abre os DataStores (com fallback em memória),
-- cria e conecta a RF_ObterRanking, começa o polling de 30 segundos
-- para todos os jogadores online, grava o Poder final na saída do
-- jogador e cria/atualiza o quadro físico da praça a cada 60 segundos.
-- "remotes" é a pasta ReplicatedStorage/Remotes; se não for passada, o
-- serviço procura (ou cria, em último caso) a pasta sozinho.
function RankingService.Init(remotes)
	if iniciado then
		return
	end
	iniciado = true

	if not remotes then
		remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			local ok, pasta = pcall(function()
				return ReplicatedStorage:WaitForChild("Remotes", 10)
			end)
			if ok then
				remotes = pasta
			end
		end
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
	end

	-- Abre os DataStores. Se falhar (Studio sem API), segue em memória.
	local okOrdered, storeOrdered = pcall(function()
		return DataStoreService:GetOrderedDataStore(NOME_ORDERED_DATASTORE)
	end)
	if okOrdered then
		orderedStore = storeOrdered
	else
		warn("[RankingService] OrderedDataStore indisponível, usando memória: " .. tostring(storeOrdered))
	end
	local okDados, storeDados = pcall(function()
		return DataStoreService:GetDataStore(NOME_DADOS_DATASTORE)
	end)
	if okDados then
		dadosStore = storeDados
	else
		warn("[RankingService] DataStore de dados indisponível, usando memória: " .. tostring(storeDados))
	end

	-- RemoteFunction do ranking (cria se ainda não existir).
	local rfObterRanking = remotes:FindFirstChild("RF_ObterRanking")
	if not rfObterRanking then
		rfObterRanking = Instance.new("RemoteFunction")
		rfObterRanking.Name = "RF_ObterRanking"
		rfObterRanking.Parent = remotes
	end
	rfObterRanking.OnServerInvoke = function(player)
		local ok, resultado = pcall(RankingService.ObterRanking, player)
		if ok and type(resultado) == "table" then
			return resultado
		end
		warn("[RankingService] Falha ao montar o ranking para " .. player.Name)
		return { Top = {}, MinhaPosicao = nil, MeuPoder = 0 }
	end

	-- Jogadores que já estão no jogo quando o serviço inicia.
	for _, player in ipairs(Players:GetPlayers()) do
		pcall(RankingService.AtualizarRanking, player)
	end

	-- Polling: atualiza o ranking de todo mundo a cada 30 segundos.
	task.spawn(function()
		while true do
			task.wait(INTERVALO_POLLING)
			for _, player in ipairs(Players:GetPlayers()) do
				pcall(RankingService.AtualizarRanking, player)
			end
		end
	end)

	-- Poder final: grava o ranking quando o jogador sai do jogo.
	Players.PlayerRemoving:Connect(function(player)
		pcall(RankingService.AtualizarRanking, player)
	end)

	-- Quadro físico da praça: cria (ou reutiliza) e atualiza a cada 60 s.
	CriarQuadro()
	pcall(AtualizarQuadro)
	task.spawn(function()
		while true do
			task.wait(INTERVALO_QUADRO)
			pcall(AtualizarQuadro)
		end
	end)

	print("[RankingService] Ranking de Aethelgard iniciado.")
end

return RankingService
