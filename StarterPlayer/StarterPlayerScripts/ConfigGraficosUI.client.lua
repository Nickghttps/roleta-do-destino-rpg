-- ConfigGraficosUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: o botão "⚙️ Gráficos" no canto da tela e a janela de
-- configurações de gráficos, com os 4 níveis (Baixo, Médio, Alto e
-- Ultra). Cada nível mostra o que muda no jogo; o nível atual fica
-- destacado em dourado. O botão Aplicar usa _G.AplicarGraficos (do
-- ConfigGraficos.client.lua) para mudar na hora e salva a escolha no
-- servidor pela RF_SalvarConfigGraficos, para valer nas próximas
-- entradas. Autocontido: se o servidor ou o script de gráficos não
-- estiverem prontos, a janela avisa e não quebra o jogo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Níveis na ordem da janela. "Medio" é o valor salvo (sem acento); o
-- texto da UI mostra "Médio".
local NIVEIS = {
	{
		Valor = "Baixo",
		Nome = "Baixo",
		Descricao = "Para PC/celular fraco: sem sombras e sem partículas pesadas.",
	},
	{
		Valor = "Medio",
		Nome = "Médio",
		Descricao = "Sem sombras, com partículas e efeitos. Bom equilíbrio.",
	},
	{
		Valor = "Alto",
		Nome = "Alto",
		Descricao = "Sombras, partículas e efeitos ligados. Qualidade alta. (Padrão)",
	},
	{
		Valor = "Ultra",
		Nome = "Ultra",
		Descricao = "Tudo ligado com qualidade máxima. Só para PC/celular forte.",
	},
}

local COR_SELECIONADO = Color3.fromRGB(255, 180, 0)
local COR_NORMAL = Color3.fromRGB(35, 35, 50)
local TEXTO_SELECIONADO = Color3.fromRGB(40, 20, 0)
local TEXTO_NORMAL = Color3.fromRGB(255, 255, 255)

local nivelSelecionado = "Alto"
local nivelSalvo = "Alto"

-- ---------------------------------------------------------------------------
-- Interface: botão no canto e janela de configurações.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "GraficosGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

-- Fica abaixo do botão "🏆 Ranking" (que ocupa o topo direito), para
-- os dois não se sobreporem.
local botaoGraficos = Instance.new("TextButton")
botaoGraficos.Name = "BotaoGraficos"
botaoGraficos.AnchorPoint = Vector2.new(1, 0)
botaoGraficos.Position = UDim2.new(1, -12, 0, 68)
botaoGraficos.Size = UDim2.new(0, 150, 0, 44)
botaoGraficos.BackgroundColor3 = Color3.fromRGB(90, 140, 200)
botaoGraficos.Font = Enum.Font.GothamBlack
botaoGraficos.TextSize = 18
botaoGraficos.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoGraficos.Text = "⚙️ Gráficos"
botaoGraficos.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 12)
cantoBotao.Parent = botaoGraficos

local janela = Instance.new("Frame")
janela.Name = "JanelaGraficos"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 460, 0, 500)
janela.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
janela.BorderSizePixel = 0
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 16)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, 0, 0, 36)
titulo.Position = UDim2.new(0, 0, 0, 14)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
titulo.Text = "CONFIGURAÇÕES DE GRÁFICOS"
titulo.Parent = janela

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.Size = UDim2.new(1, -32, 0, 40)
subtitulo.Position = UDim2.new(0, 16, 0, 50)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 14
subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
subtitulo.TextWrapped = true
subtitulo.Text = "Escolha a qualidade dos gráficos. Níveis mais baixos deixam o jogo mais leve no PC ou no celular."
subtitulo.Parent = janela

local lista = Instance.new("Frame")
lista.Name = "ListaNiveis"
lista.Size = UDim2.new(1, -24, 0, 280)
lista.Position = UDim2.new(0, 12, 0, 96)
lista.BackgroundTransparency = 1
lista.BorderSizePixel = 0
lista.Parent = janela

local layoutLista = Instance.new("UIListLayout")
layoutLista.Padding = UDim.new(0, 8)
layoutLista.SortOrder = Enum.SortOrder.LayoutOrder
layoutLista.Parent = lista

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -32, 0, 24)
status.Position = UDim2.new(0, 16, 1, -84)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 14
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "Nível atual: Alto"
status.Parent = janela

local botaoAplicar = Instance.new("TextButton")
botaoAplicar.Name = "BotaoAplicar"
botaoAplicar.Position = UDim2.new(0, 16, 1, -56)
botaoAplicar.Size = UDim2.new(0, 200, 0, 44)
botaoAplicar.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
botaoAplicar.Font = Enum.Font.GothamBlack
botaoAplicar.TextSize = 17
botaoAplicar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAplicar.Text = "Aplicar"
botaoAplicar.Parent = janela

local cantoAplicar = Instance.new("UICorner")
cantoAplicar.CornerRadius = UDim.new(0, 10)
cantoAplicar.Parent = botaoAplicar

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -16, 1, -56)
botaoFechar.Size = UDim2.new(0, 200, 0, 44)
botaoFechar.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
botaoFechar.Font = Enum.Font.GothamBlack
botaoFechar.TextSize = 17
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "Fechar"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 10)
cantoFechar.Parent = botaoFechar

-- ---------------------------------------------------------------------------
-- Lógica da janela.
-- ---------------------------------------------------------------------------
local botoesNivel = {}

-- Procura a RF_SalvarConfigGraficos na pasta de remotes.
local function ObterRemoteSalvar()
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if pasta == nil then
		pasta = ReplicatedStorage:WaitForChild("Remotes", 10)
	end
	if pasta == nil then
		return nil
	end
	return pasta:FindFirstChild("RF_SalvarConfigGraficos")
end

-- Pinta os botões: o nível selecionado fica dourado, os outros escuros.
-- O texto acompanha (escuro sobre o dourado, claro sobre o escuro).
local function AtualizarDestaque()
	for valor, botao in pairs(botoesNivel) do
		local selecionado = (valor == nivelSelecionado)
		if selecionado then
			botao.BackgroundColor3 = COR_SELECIONADO
			botao.TextColor3 = TEXTO_SELECIONADO
		else
			botao.BackgroundColor3 = COR_NORMAL
			botao.TextColor3 = TEXTO_NORMAL
		end
		local nome = botao:FindFirstChild("Nome")
		if nome then
			if selecionado then
				nome.TextColor3 = TEXTO_SELECIONADO
			else
				nome.TextColor3 = TEXTO_NORMAL
			end
		end
		local descricao = botao:FindFirstChild("Descricao")
		if descricao then
			if selecionado then
				descricao.TextColor3 = Color3.fromRGB(70, 45, 0)
			else
				descricao.TextColor3 = Color3.fromRGB(200, 200, 200)
			end
		end
	end
end

-- Lê o nível aplicado no momento (via _G, do ConfigGraficos.client.lua)
-- e marca ele como selecionado ao abrir a janela.
local function SincronizarNivelAtual()
	if type(_G.ObterNivelGraficos) == "function" then
		local ok, nivel = pcall(_G.ObterNivelGraficos)
		if ok and type(nivel) == "string" then
			nivelSelecionado = nivel
			nivelSalvo = nivel
		end
	end
	AtualizarDestaque()
	status.Text = "Nível atual: " .. nivelSelecionado
end

-- Cria um botão de nível: nome em negrito e a descrição do que muda.
local function CriarBotaoNivel(opcao, ordem)
	local botao = Instance.new("TextButton")
	botao.Name = "Nivel" .. opcao.Valor
	botao.Size = UDim2.new(1, -6, 0, 62)
	botao.BackgroundColor3 = COR_NORMAL
	botao.BorderSizePixel = 0
	botao.Text = ""
	botao.LayoutOrder = ordem
	botao.Parent = lista

	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 10)
	canto.Parent = botao

	local nome = Instance.new("TextLabel")
	nome.Name = "Nome"
	nome.Size = UDim2.new(1, -16, 0, 24)
	nome.Position = UDim2.new(0, 8, 0, 4)
	nome.BackgroundTransparency = 1
	nome.Font = Enum.Font.GothamBlack
	nome.TextSize = 17
	nome.TextColor3 = Color3.fromRGB(255, 255, 255)
	nome.TextXAlignment = Enum.TextXAlignment.Left
	nome.Text = opcao.Nome
	nome.Parent = botao

	local descricao = Instance.new("TextLabel")
	descricao.Name = "Descricao"
	descricao.Size = UDim2.new(1, -16, 0, 30)
	descricao.Position = UDim2.new(0, 8, 0, 28)
	descricao.BackgroundTransparency = 1
	descricao.Font = Enum.Font.Gotham
	descricao.TextSize = 13
	descricao.TextColor3 = Color3.fromRGB(200, 200, 200)
	descricao.TextXAlignment = Enum.TextXAlignment.Left
	descricao.TextWrapped = true
	descricao.Text = opcao.Descricao
	descricao.Parent = botao

	botao.MouseButton1Click:Connect(function()
		nivelSelecionado = opcao.Valor
		AtualizarDestaque()
		status.Text = "Nível selecionado: " .. opcao.Nome .. " (toque em Aplicar)"
	end)

	botoesNivel[opcao.Valor] = botao
end

for indice, opcao in ipairs(NIVEIS) do
	CriarBotaoNivel(opcao, indice)
end

botaoGraficos.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		SincronizarNivelAtual()
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

-- Aplica o nível selecionado na hora e salva no servidor, para valer
-- nas próximas entradas.
botaoAplicar.MouseButton1Click:Connect(function()
	if type(_G.AplicarGraficos) == "function" then
		pcall(_G.AplicarGraficos, nivelSelecionado)
	else
		status.Text = "O script de gráficos ainda não carregou. Tente de novo."
		return
	end

	local remote = ObterRemoteSalvar()
	if remote == nil then
		status.Text = "Aplicado só nesta sessão (servidor indisponível)."
		return
	end

	local ok, resultado = pcall(function()
		return remote:InvokeServer(nivelSelecionado)
	end)
	if ok and type(resultado) == "table" and resultado.Sucesso then
		nivelSalvo = nivelSelecionado
		status.Text = "Nível atual: " .. nivelSelecionado .. " (salvo!)"
	else
		status.Text = "Aplicado só nesta sessão (não foi possível salvar)."
	end
end)
