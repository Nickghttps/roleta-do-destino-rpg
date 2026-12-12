-- CidadeUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: tela de escolha da cidade inicial. No primeiro login,
-- quando o jogador ainda nao escolheu cidade e ainda nao rolou a
-- Roleta do Destino, mostra 6 cartoes (um por cidade, com nome,
-- descricao, bioma e cor). Ao escolher, salva a escolha no servidor
-- (RF_EscolherCidade), fecha a tela e abre a Roleta do Destino com
-- _G.AbrirRoleta. Quem ja tem cidade ou ja rolou nao ve nada.
--
-- Detalhe importante: a RouletteUI abre a roleta sozinha cerca de 1
-- segundo depois de carregar, quando JaRolou e false. Para a roleta
-- nao aparecer antes da escolha da cidade, esta tela esconde o fundo
-- da RouletteGui ("RouletteGui/Fundo") assim que carrega e so mostra
-- de novo quando a escolha termina (ou quando descobre que nao precisa
-- escolher). Nenhum arquivo da RouletteUI foi editado: o ideal, no
-- futuro, e a RouletteUI nao se abrir sozinha e deixar a abertura
-- para o ClientMain e para esta tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Trava da roleta: esconde o fundo da RouletteGui ate a escolha terminar.
-- ---------------------------------------------------------------------------
local fundoRoletaEscondido = false

local function esconderFundoRoleta()
	local guiRoleta = playerGui:FindFirstChild("RouletteGui")
	if guiRoleta then
		local fundo = guiRoleta:FindFirstChild("Fundo")
		if fundo and fundo:IsA("GuiObject") and fundo.Visible then
			fundo.Visible = false
			fundoRoletaEscondido = true
		end
	end
end

local function mostrarFundoRoleta()
	if not fundoRoletaEscondido then
		return
	end
	local guiRoleta = playerGui:FindFirstChild("RouletteGui")
	if guiRoleta then
		local fundo = guiRoleta:FindFirstChild("Fundo")
		if fundo and fundo:IsA("GuiObject") then
			fundo.Visible = true
		end
	end
	fundoRoletaEscondido = false
end

-- Esconde logo ao carregar e quando a RouletteGui aparecer depois.
esconderFundoRoleta()
playerGui.ChildAdded:Connect(function(filho)
	if filho.Name == "RouletteGui" then
		esconderFundoRoleta()
	end
end)

-- Espera uma funcao global existir (outro script ainda carregando).
local function esperarFuncaoGlobal(nome, tempoLimite)
	local inicio = tick()
	while _G[nome] == nil and (tick() - inicio) < (tempoLimite or 10) do
		wait(0.2)
	end
	return _G[nome] ~= nil
end

-- ---------------------------------------------------------------------------
-- Remotes: espera a pasta e as duas funcoes que esta tela usa.
-- ---------------------------------------------------------------------------
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes == nil then
	-- Sem remotes nao da para escolher a cidade: devolve a roleta.
	mostrarFundoRoleta()
	return
end

local rfPedirDados = pastaRemotes:WaitForChild("RF_PedirDados", 30)
local rfObterCidades = pastaRemotes:WaitForChild("RF_ObterCidades", 30)
local rfEscolherCidade = pastaRemotes:WaitForChild("RF_EscolherCidade", 30)
if rfPedirDados == nil or rfObterCidades == nil or rfEscolherCidade == nil then
	-- O CidadeService ainda nao criou os remotes: devolve a roleta
	-- para o jogador nao ficar travado sem cidade e sem roleta.
	mostrarFundoRoleta()
	if _G.DadosJogador ~= nil and _G.DadosJogador.JaRolou == false then
		if esperarFuncaoGlobal("AbrirRoleta", 10) then
			_G.AbrirRoleta(_G.DadosJogador)
		end
	end
	return
end

-- Pede os dados do jogador e a lista de cidades com a cidade atual.
local dadosOk, dados = pcall(function()
	return rfPedirDados:InvokeServer()
end)
local cidadesOk, respostaCidades = pcall(function()
	return rfObterCidades:InvokeServer()
end)
if not dadosOk or type(dados) ~= "table" or not cidadesOk or type(respostaCidades) ~= "table" then
	-- Falha ao falar com o servidor: devolve a roleta (fluxo antigo).
	mostrarFundoRoleta()
	if type(dados) == "table" and dados.JaRolou == false then
		if esperarFuncaoGlobal("AbrirRoleta", 10) then
			_G.AbrirRoleta(dados)
		end
	end
	return
end

_G.DadosJogador = dados
local cidades = respostaCidades.Cidades or {}
local cidadeAtual = respostaCidades.CidadeAtual

-- Quem ja escolheu a cidade ou ja rolou nao ve esta tela.
if cidadeAtual ~= nil or dados.JaRolou == true then
	mostrarFundoRoleta()
	return
end

-- ---------------------------------------------------------------------------
-- Interface: tela cheia com 6 cartoes, um por cidade.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CidadeGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 110
gui.Enabled = false
gui.Parent = playerGui

local fundo = Instance.new("Frame")
fundo.Name = "Fundo"
fundo.Size = UDim2.new(1, 0, 1, 0)
fundo.BackgroundColor3 = Color3.fromRGB(12, 12, 22)
fundo.BackgroundTransparency = 0.1
fundo.BorderSizePixel = 0
fundo.Parent = gui

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.AnchorPoint = Vector2.new(0.5, 0)
titulo.Position = UDim2.new(0.5, 0, 0, 24)
titulo.Size = UDim2.new(0, 600, 0, 48)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 30
titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
titulo.Text = "ESCOLHA SUA CIDADE INICIAL"
titulo.TextWrapped = true
titulo.Parent = fundo

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.AnchorPoint = Vector2.new(0.5, 0)
subtitulo.Position = UDim2.new(0.5, 0, 0, 76)
subtitulo.Size = UDim2.new(0, 640, 0, 44)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 16
subtitulo.TextColor3 = Color3.fromRGB(220, 220, 220)
subtitulo.Text = "Sua cidade e onde sua jornada comeca. A Roleta do Destino vem logo depois — e o sorteio e o mesmo, nao importa a cidade."
subtitulo.TextWrapped = true
subtitulo.Parent = fundo

local mensagem = Instance.new("TextLabel")
mensagem.Name = "Mensagem"
mensagem.AnchorPoint = Vector2.new(0.5, 1)
mensagem.Position = UDim2.new(0.5, 0, 1, -20)
mensagem.Size = UDim2.new(0, 600, 0, 30)
mensagem.BackgroundTransparency = 1
mensagem.Font = Enum.Font.GothamBold
mensagem.TextSize = 16
mensagem.TextColor3 = Color3.fromRGB(255, 120, 120)
mensagem.Text = ""
mensagem.Parent = fundo

-- Grade de cartoes: quebra de linha automatica conforme a largura
-- da tela, para caber tambem no celular.
local grade = Instance.new("Frame")
grade.Name = "GradeCidades"
grade.AnchorPoint = Vector2.new(0.5, 0)
grade.Position = UDim2.new(0.5, 0, 0, 140)
grade.Size = UDim2.new(0.96, 0, 1, -180)
grade.BackgroundTransparency = 1
grade.Parent = fundo

local layoutGrade = Instance.new("UIGridLayout")
layoutGrade.CellSize = UDim2.new(0, 300, 0, 170)
layoutGrade.CellPadding = UDim2.new(0, 16, 0, 16)
layoutGrade.HorizontalAlignment = Enum.HorizontalAlignment.Center
layoutGrade.VerticalAlignment = Enum.VerticalAlignment.Top
layoutGrade.SortOrder = Enum.SortOrder.LayoutOrder
layoutGrade.Parent = grade

local botoes = {}

-- Cria um cartao por cidade, na ordem da lista do servidor.
for indice, cidade in ipairs(cidades) do
	local cartao = Instance.new("TextButton")
	cartao.Name = "Cartao_" .. tostring(cidade.Id)
	cartao.LayoutOrder = indice
	cartao.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
	cartao.BorderSizePixel = 0
	cartao.Text = ""
	cartao.AutoButtonColor = true
	cartao.Parent = grade

	local cantoCartao = Instance.new("UICorner")
	cantoCartao.CornerRadius = UDim.new(0, 12)
	cantoCartao.Parent = cartao

	-- Faixa colorida no topo do cartao, com a cor da cidade.
	local faixa = Instance.new("Frame")
	faixa.Name = "FaixaCor"
	faixa.Size = UDim2.new(1, 0, 0, 10)
	faixa.BackgroundColor3 = cidade.Cor
	faixa.BorderSizePixel = 0
	faixa.Parent = cartao

	local cantoFaixa = Instance.new("UICorner")
	cantoFaixa.CornerRadius = UDim.new(0, 12)
	cantoFaixa.Parent = faixa

	local nome = Instance.new("TextLabel")
	nome.Name = "Nome"
	nome.Size = UDim2.new(1, -20, 0, 30)
	nome.Position = UDim2.new(0, 10, 0, 18)
	nome.BackgroundTransparency = 1
	nome.Font = Enum.Font.GothamBold
	nome.TextSize = 20
	nome.TextColor3 = Color3.fromRGB(255, 255, 255)
	nome.TextXAlignment = Enum.TextXAlignment.Left
	nome.Text = cidade.Nome
	nome.Parent = cartao

	local bioma = Instance.new("TextLabel")
	bioma.Name = "Bioma"
	bioma.Size = UDim2.new(1, -20, 0, 22)
	bioma.Position = UDim2.new(0, 10, 0, 48)
	bioma.BackgroundTransparency = 1
	bioma.Font = Enum.Font.Gotham
	bioma.TextSize = 15
	bioma.TextColor3 = cidade.Cor
	bioma.TextXAlignment = Enum.TextXAlignment.Left
	bioma.Text = cidade.Bioma
	bioma.Parent = cartao

	local descricao = Instance.new("TextLabel")
	descricao.Name = "Descricao"
	descricao.Size = UDim2.new(1, -20, 0, 88)
	descricao.Position = UDim2.new(0, 10, 0, 72)
	descricao.BackgroundTransparency = 1
	descricao.Font = Enum.Font.Gotham
	descricao.TextSize = 14
	descricao.TextColor3 = Color3.fromRGB(210, 210, 210)
	descricao.TextXAlignment = Enum.TextXAlignment.Left
	descricao.TextYAlignment = Enum.TextYAlignment.Top
	descricao.TextWrapped = true
	descricao.Text = cidade.Descricao
	descricao.Parent = cartao

	table.insert(botoes, cartao)

	cartao.MouseButton1Click:Connect(function()
		-- Trava os botoes para nao enviar a escolha duas vezes.
		for _, botao in ipairs(botoes) do
			botao.Active = false
		end
		mensagem.Text = "Viajando para " .. cidade.Nome .. "..."
		mensagem.TextColor3 = Color3.fromRGB(255, 214, 90)

		local ok, resposta = pcall(function()
			return rfEscolherCidade:InvokeServer(cidade.Id)
		end)
		if ok and type(resposta) == "table" and resposta.Sucesso then
			-- Escolha salva e teleporte feito no servidor: fecha esta
			-- tela, mostra a roleta de novo e abre a Roleta do Destino.
			gui.Enabled = false
			mostrarFundoRoleta()
			if esperarFuncaoGlobal("AbrirRoleta", 10) then
				_G.AbrirRoleta(_G.DadosJogador)
			end
		else
			local textoErro = "Não foi possível escolher a cidade. Tente de novo."
			if ok and type(resposta) == "table" and resposta.Mensagem then
				textoErro = resposta.Mensagem
			end
			mensagem.Text = textoErro
			mensagem.TextColor3 = Color3.fromRGB(255, 120, 120)
			for _, botao in ipairs(botoes) do
				botao.Active = true
			end
		end
	end)
end

-- So mostra a tela agora que tudo esta pronto.
gui.Enabled = true
