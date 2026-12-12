-- ConfigMobileUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: a janela "📱 Configurações de Celular", aberta por um botão
-- "📱 Celular" que só aparece em dispositivos touch (no PC o script não
-- mostra nada). Controles:
--   - tamanho dos botões (slider 0.8–1.5)
--   - sensibilidade da câmera (slider 0.5–2.0)
--   - escala da interface (slider 0.8–1.3)
--   - qualidade gráfica do celular (Baixo/Médio/Alto/Ultra)
-- Tudo aplica em tempo real (via _G.AplicarConfigMobile, do
-- MobileControls.client.lua) e é salvo no servidor pela
-- RF_SalvarConfigMobile. A configuração de celular é SEPARADA da de PC:
-- mudar aqui não afeta a configuração de gráficos do PC.
--
-- Autocontido: se o servidor ou o MobileControls ainda não estiverem
-- prontos, a janela avisa no status e não quebra o jogo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Só existe em dispositivo touch sem teclado (mesma detecção do
-- MobileControls). No PC o script para aqui e o botão não aparece.
local ehMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
if not ehMobile then
	return
end

-- Níveis de qualidade. "Medio" é o valor salvo (sem acento); a UI
-- mostra "Médio".
local NIVEIS = {
	{ Valor = "Baixo", Nome = "Baixo" },
	{ Valor = "Medio", Nome = "Médio" },
	{ Valor = "Alto", Nome = "Alto" },
	{ Valor = "Ultra", Nome = "Ultra" },
}

local COR_SELECIONADO = Color3.fromRGB(255, 180, 0)
local COR_NORMAL = Color3.fromRGB(35, 35, 50)
local TEXTO_SELECIONADO = Color3.fromRGB(40, 20, 0)
local TEXTO_NORMAL = Color3.fromRGB(255, 255, 255)

-- Configuração atual (começa nos padrões; é substituída pela salva).
local config = {
	TamanhoBotoes = 1.0,
	SensibilidadeCamera = 1.0,
	EscalaInterface = 1.0,
	QualidadeGrafica = "Medio",
}

-- ---------------------------------------------------------------------------
-- Remotes.
-- ---------------------------------------------------------------------------
local function ObterRemote(nome, tempoLimite)
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if pasta == nil then
		pasta = ReplicatedStorage:WaitForChild("Remotes", tempoLimite or 10)
	end
	if pasta == nil then
		return nil
	end
	local remote = pasta:FindFirstChild(nome)
	if remote == nil then
		remote = pasta:WaitForChild(nome, tempoLimite or 10)
	end
	return remote
end

-- ---------------------------------------------------------------------------
-- Interface: botão no canto e janela.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ConfigMobileGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 55
gui.Parent = playerGui

-- Fica abaixo do botão "⚙️ Gráficos" (que termina em y=112) e abaixo
-- dos botões de fruta (que terminam em y=240), para não se sobrepor.
local botaoCelular = Instance.new("TextButton")
botaoCelular.Name = "BotaoCelular"
botaoCelular.AnchorPoint = Vector2.new(1, 0)
botaoCelular.Position = UDim2.new(1, -12, 0, 252)
botaoCelular.Size = UDim2.new(0, 150, 0, 44)
botaoCelular.BackgroundColor3 = Color3.fromRGB(60, 140, 90)
botaoCelular.Font = Enum.Font.GothamBlack
botaoCelular.TextSize = 18
botaoCelular.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoCelular.Text = "📱 Celular"
botaoCelular.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 12)
cantoBotao.Parent = botaoCelular

local janela = Instance.new("Frame")
janela.Name = "JanelaCelular"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 440, 0, 560)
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
titulo.Text = "📱 CONFIGURAÇÕES DE CELULAR"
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
subtitulo.Text = "Ajustes só para o celular. Não mudam nada no PC."
subtitulo.Parent = janela

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -32, 0, 24)
status.Position = UDim2.new(0, 16, 1, -84)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 14
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = ""
status.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(0.5, 0)
botaoFechar.Position = UDim2.new(0.5, 0, 1, -56)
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
-- Slider (trilho + bolinha arrastável, funciona com dedo e com mouse).
-- ---------------------------------------------------------------------------
local function CriarSlider(pai, posicaoY, rotulo, minimo, maximo, valorInicial)
	local grupo = Instance.new("Frame")
	grupo.Name = "Slider" .. rotulo
	grupo.Size = UDim2.new(1, -24, 0, 64)
	grupo.Position = UDim2.new(0, 12, 0, posicaoY)
	grupo.BackgroundTransparency = 1
	grupo.BorderSizePixel = 0
	grupo.Parent = pai

	local textoRotulo = Instance.new("TextLabel")
	textoRotulo.Name = "Rotulo"
	textoRotulo.Size = UDim2.new(1, -70, 0, 24)
	textoRotulo.Position = UDim2.new(0, 0, 0, 0)
	textoRotulo.BackgroundTransparency = 1
	textoRotulo.Font = Enum.Font.GothamBold
	textoRotulo.TextSize = 15
	textoRotulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	textoRotulo.TextXAlignment = Enum.TextXAlignment.Left
	textoRotulo.Text = rotulo
	textoRotulo.Parent = grupo

	local textoValor = Instance.new("TextLabel")
	textoValor.Name = "Valor"
	textoValor.Size = UDim2.new(0, 70, 0, 24)
	textoValor.Position = UDim2.new(1, -70, 0, 0)
	textoValor.BackgroundTransparency = 1
	textoValor.Font = Enum.Font.GothamBold
	textoValor.TextSize = 15
	textoValor.TextColor3 = Color3.fromRGB(255, 214, 90)
	textoValor.TextXAlignment = Enum.TextXAlignment.Right
	textoValor.Text = ""
	textoValor.Parent = grupo

	local trilho = Instance.new("Frame")
	trilho.Name = "Trilho"
	trilho.Size = UDim2.new(1, 0, 0, 10)
	trilho.Position = UDim2.new(0, 0, 0, 40)
	trilho.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	trilho.BorderSizePixel = 0
	trilho.Parent = grupo

	local cantoTrilho = Instance.new("UICorner")
	cantoTrilho.CornerRadius = UDim.new(0, 5)
	cantoTrilho.Parent = trilho

	local preenchimento = Instance.new("Frame")
	preenchimento.Name = "Preenchimento"
	preenchimento.Size = UDim2.new(0, 0, 1, 0)
	preenchimento.BackgroundColor3 = Color3.fromRGB(60, 140, 90)
	preenchimento.BorderSizePixel = 0
	preenchimento.Parent = trilho

	local cantoPreenchimento = Instance.new("UICorner")
	cantoPreenchimento.CornerRadius = UDim.new(0, 5)
	cantoPreenchimento.Parent = preenchimento

	local bolinha = Instance.new("TextButton")
	bolinha.Name = "Bolinha"
	bolinha.AnchorPoint = Vector2.new(0.5, 0.5)
	bolinha.Size = UDim2.new(0, 26, 0, 26)
	bolinha.Position = UDim2.new(0, 0, 0.5, 0)
	bolinha.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bolinha.Text = ""
	bolinha.Parent = trilho

	local cantoBolinha = Instance.new("UICorner")
	cantoBolinha.CornerRadius = UDim.new(1, 0)
	cantoBolinha.Parent = bolinha

	local valorAtual = valorInicial
	local aoMudar = nil
	local arrastando = false

	local function AtualizarVisual()
		local fracao = (valorAtual - minimo) / (maximo - minimo)
		if fracao < 0 then
			fracao = 0
		end
		if fracao > 1 then
			fracao = 1
		end
		preenchimento.Size = UDim2.new(fracao, 0, 1, 0)
		bolinha.Position = UDim2.new(fracao, 0, 0.5, 0)
		textoValor.Text = string.format("%.1fx", valorAtual)
	end

	local function DefinirPelaPosicao(xTela)
		local largura = trilho.AbsoluteSize.X
		if largura <= 0 then
			return
		end
		local fracao = (xTela - trilho.AbsolutePosition.X) / largura
		if fracao < 0 then
			fracao = 0
		end
		if fracao > 1 then
			fracao = 1
		end
		valorAtual = minimo + fracao * (maximo - minimo)
		valorAtual = math.floor(valorAtual * 10 + 0.5) / 10
		AtualizarVisual()
		if aoMudar ~= nil then
			aoMudar(valorAtual)
		end
	end

	trilho.InputBegan:Connect(function(entrada)
		if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
			arrastando = true
			DefinirPelaPosicao(entrada.Position.X)
		end
	end)

	bolinha.InputBegan:Connect(function(entrada)
		if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
			arrastando = true
			DefinirPelaPosicao(entrada.Position.X)
		end
	end)

	UserInputService.InputChanged:Connect(function(entrada)
		if not arrastando then
			return
		end
		if entrada.UserInputType == Enum.UserInputType.MouseMovement or entrada.UserInputType == Enum.UserInputType.Touch then
			DefinirPelaPosicao(entrada.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(entrada)
		if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
			arrastando = false
		end
	end)

	AtualizarVisual()

	return {
		Definir = function(valor)
			if type(valor) ~= "number" then
				return
			end
			if valor < minimo then
				valor = minimo
			end
			if valor > maximo then
				valor = maximo
			end
			valorAtual = math.floor(valor * 10 + 0.5) / 10
			AtualizarVisual()
		end,
		Obter = function()
			return valorAtual
		end,
		Conectar = function(funcao)
			aoMudar = funcao
		end,
	}
end

-- ---------------------------------------------------------------------------
-- Lógica: aplicar em tempo real + salvar (com espera curta entre um
-- ajuste e outro, para não mandar um save a cada milímetro do slider).
-- ---------------------------------------------------------------------------
local versaoSalvar = 0

local function AplicarAoVivo()
	if type(_G.AplicarConfigMobile) == "function" then
		pcall(_G.AplicarConfigMobile, config)
		return
	end
	-- O MobileControls ainda não carregou: espera ele aparecer e aplica.
	task.spawn(function()
		local tentativas = 0
		while type(_G.AplicarConfigMobile) ~= "function" and tentativas < 50 do
			task.wait(0.2)
			tentativas = tentativas + 1
		end
		if type(_G.AplicarConfigMobile) == "function" then
			pcall(_G.AplicarConfigMobile, config)
		end
	end)
end

local function AgendarSalvar()
	versaoSalvar = versaoSalvar + 1
	local minhaVersao = versaoSalvar
	status.Text = "Aplicando..."
	task.delay(0.6, function()
		-- Se o jogador mexeu de novo nesse meio tempo, este save fica
		-- para trás: o save mais novo é o que vale.
		if minhaVersao ~= versaoSalvar then
			return
		end
		local remote = ObterRemote("RF_SalvarConfigMobile", 5)
		if remote == nil then
			status.Text = "Aplicado só nesta sessão (servidor indisponível)."
			return
		end
		local ok, resultado = pcall(function()
			return remote:InvokeServer(config)
		end)
		if ok and type(resultado) == "table" and resultado.Sucesso then
			status.Text = "✓ Salvo! Vale nas próximas entradas."
		elseif ok and type(resultado) == "table" and resultado.Mensagem ~= nil then
			status.Text = resultado.Mensagem
		else
			status.Text = "Aplicado só nesta sessão (não foi possível salvar)."
		end
	end)
end

local function AoMudarConfig()
	AplicarAoVivo()
	AgendarSalvar()
end

-- ---------------------------------------------------------------------------
-- Controles da janela.
-- ---------------------------------------------------------------------------
local sliderBotoes = CriarSlider(janela, 96, "Tamanho dos botões", 0.8, 1.5, config.TamanhoBotoes)
sliderBotoes.Conectar(function(valor)
	config.TamanhoBotoes = valor
	AoMudarConfig()
end)

local sliderCamera = CriarSlider(janela, 176, "Sensibilidade da câmera", 0.5, 2.0, config.SensibilidadeCamera)
sliderCamera.Conectar(function(valor)
	config.SensibilidadeCamera = valor
	AoMudarConfig()
end)

local sliderInterface = CriarSlider(janela, 256, "Escala da interface", 0.8, 1.3, config.EscalaInterface)
sliderInterface.Conectar(function(valor)
	config.EscalaInterface = valor
	AoMudarConfig()
end)

local rotuloGraficos = Instance.new("TextLabel")
rotuloGraficos.Name = "RotuloGraficos"
rotuloGraficos.Size = UDim2.new(1, -24, 0, 24)
rotuloGraficos.Position = UDim2.new(0, 12, 0, 336)
rotuloGraficos.BackgroundTransparency = 1
rotuloGraficos.Font = Enum.Font.GothamBold
rotuloGraficos.TextSize = 15
rotuloGraficos.TextColor3 = Color3.fromRGB(255, 255, 255)
rotuloGraficos.TextXAlignment = Enum.TextXAlignment.Left
rotuloGraficos.Text = "Qualidade gráfica do celular"
rotuloGraficos.Parent = janela

local botoesNivel = {}
local function AtualizarDestaqueNivel()
	for valor, botao in pairs(botoesNivel) do
		local selecionado = (valor == config.QualidadeGrafica)
		if selecionado then
			botao.BackgroundColor3 = COR_SELECIONADO
			botao.TextColor3 = TEXTO_SELECIONADO
		else
			botao.BackgroundColor3 = COR_NORMAL
			botao.TextColor3 = TEXTO_NORMAL
		end
	end
end

for indice, nivel in ipairs(NIVEIS) do
	local botao = Instance.new("TextButton")
	botao.Name = "Nivel" .. nivel.Valor
	botao.Size = UDim2.new(0, 96, 0, 44)
	botao.Position = UDim2.new(0, 12 + (indice - 1) * 104, 0, 366)
	botao.BackgroundColor3 = COR_NORMAL
	botao.BorderSizePixel = 0
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 16
	botao.TextColor3 = TEXTO_NORMAL
	botao.Text = nivel.Nome
	botao.Parent = janela
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 10)
	canto.Parent = botao
	local valorNivel = nivel.Valor
	botao.MouseButton1Click:Connect(function()
		config.QualidadeGrafica = valorNivel
		AtualizarDestaqueNivel()
		AoMudarConfig()
	end)
	botoesNivel[nivel.Valor] = botao
end

local avisoGraficos = Instance.new("TextLabel")
avisoGraficos.Name = "AvisoGraficos"
avisoGraficos.Size = UDim2.new(1, -24, 0, 36)
avisoGraficos.Position = UDim2.new(0, 12, 0, 420)
avisoGraficos.BackgroundTransparency = 1
avisoGraficos.Font = Enum.Font.Gotham
avisoGraficos.TextSize = 13
avisoGraficos.TextColor3 = Color3.fromRGB(200, 200, 200)
avisoGraficos.TextWrapped = true
avisoGraficos.TextXAlignment = Enum.TextXAlignment.Left
avisoGraficos.Text = "Nível mais baixo deixa o jogo mais leve no celular. Esta qualidade é só do celular — a do PC não muda."
avisoGraficos.Parent = janela

-- Sincroniza os controles com a configuração atual (ao abrir a janela,
-- os sliders e o nível voltam para os valores salvos).
local function SincronizarControles()
	sliderBotoes.Definir(config.TamanhoBotoes)
	sliderCamera.Definir(config.SensibilidadeCamera)
	sliderInterface.Definir(config.EscalaInterface)
	AtualizarDestaqueNivel()
end

botaoCelular.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		SincronizarControles()
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

-- ---------------------------------------------------------------------------
-- Carrega a configuração salva ao entrar.
-- ---------------------------------------------------------------------------
task.spawn(function()
	-- Se o MobileControls já leu a config, usa ela primeiro (resposta
	-- imediata); depois confirma com o servidor.
	if type(_G.ConfigMobile) == "table" then
		for campo, valor in pairs(_G.ConfigMobile) do
			config[campo] = valor
		end
		SincronizarControles()
	end
	local remote = ObterRemote("RF_ObterConfigMobile", 10)
	if remote == nil then
		status.Text = "Não foi possível carregar a configuração salva."
		return
	end
	local ok, salva = pcall(function()
		return remote:InvokeServer()
	end)
	if ok and type(salva) == "table" then
		for campo, valor in pairs(salva) do
			config[campo] = valor
		end
		SincronizarControles()
	end
end)
