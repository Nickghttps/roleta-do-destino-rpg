-- MusicUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: o botão "🔊 Música" e a janelinha de música do jogo.
-- Mostra o nome da trilha atual, um controle de volume (barra que
-- pode ser arrastada, com botões - e + para o celular) e um botão
-- Mudo. Qualquer mudança é aplicada na hora pelo MusicService
-- (pelas funções globais _G.DefinirVolumeMusica e _G.DefinirMudoMusica)
-- e salva no servidor pelo RF_SalvarConfigMusica, para o volume e o
-- mudo continuarem iguais quando o jogador voltar a jogar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local jogador = Players.LocalPlayer
local mouse = jogador:GetMouse()

-- Espera as funções globais do MusicService aparecerem (ele pode
-- carregar depois deste script). Sem elas, o botão ainda abre a
-- janela, mas volume e mudo não fazem nada até ele carregar.
local function EsperarMusica()
	local tentativas = 0
	while type(_G.DefinirVolumeMusica) ~= "function" and tentativas < 100 do
		task.wait(0.1)
		tentativas = tentativas + 1
	end
	return type(_G.DefinirVolumeMusica) == "function"
end

-- Volume e mudo atuais (espelho do que está no MusicService).
local volumeAtual = 0.5
local mudoAtual = false

local gui = Instance.new("ScreenGui")
gui.Name = "MusicUI"
gui.ResetOnSpawn = false
gui.Parent = jogador:WaitForChild("PlayerGui")

-- Botão que abre a janelinha. Fica no canto superior direito, abaixo
-- do botão de gráficos (que está em y = 68).
local botaoMusica = Instance.new("TextButton")
botaoMusica.Name = "BotaoMusica"
botaoMusica.Text = "🔊 Música"
botaoMusica.Font = Enum.Font.GothamBold
botaoMusica.TextSize = 16
botaoMusica.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoMusica.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
botaoMusica.BorderSizePixel = 0
botaoMusica.AnchorPoint = Vector2.new(1, 0)
botaoMusica.Position = UDim2.new(1, -12, 0, 120)
botaoMusica.Size = UDim2.new(0, 150, 0, 44)
botaoMusica.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 8)
cantoBotao.Parent = botaoMusica

-- Janela de música (começa escondida).
local janela = Instance.new("Frame")
janela.Name = "JanelaMusica"
janela.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
janela.BorderSizePixel = 0
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 320, 0, 230)
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 10)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Text = "🎵 Música"
titulo.Font = Enum.Font.GothamBold
titulo.TextSize = 20
titulo.TextColor3 = Color3.fromRGB(255, 215, 0)
titulo.BackgroundTransparency = 1
titulo.Size = UDim2.new(1, -16, 0, 36)
titulo.Position = UDim2.new(0, 8, 0, 8)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Parent = janela

-- Nome da trilha que está tocando agora.
local textoTrilha = Instance.new("TextLabel")
textoTrilha.Name = "TextoTrilha"
textoTrilha.Text = "Tocando agora: Sem música"
textoTrilha.Font = Enum.Font.Gotham
textoTrilha.TextSize = 14
textoTrilha.TextColor3 = Color3.fromRGB(220, 220, 220)
textoTrilha.BackgroundTransparency = 1
textoTrilha.Size = UDim2.new(1, -32, 0, 22)
textoTrilha.Position = UDim2.new(0, 16, 0, 48)
textoTrilha.TextXAlignment = Enum.TextXAlignment.Left
textoTrilha.TextTruncate = Enum.TextTruncate.AtEnd
textoTrilha.Parent = janela

-- Rótulo do volume.
local textoVolume = Instance.new("TextLabel")
textoVolume.Name = "TextoVolume"
textoVolume.Text = "Volume: 50%"
textoVolume.Font = Enum.Font.GothamBold
textoVolume.TextSize = 14
textoVolume.TextColor3 = Color3.fromRGB(255, 255, 255)
textoVolume.BackgroundTransparency = 1
textoVolume.Size = UDim2.new(1, -32, 0, 22)
textoVolume.Position = UDim2.new(0, 16, 0, 78)
textoVolume.TextXAlignment = Enum.TextXAlignment.Left
textoVolume.Parent = janela

-- Barra do volume: o fundo cinza e o preenchimento dourado mostram o
-- volume atual. Arrastar (ou tocar) na barra muda o volume.
local barraVolume = Instance.new("TextButton")
barraVolume.Name = "BarraVolume"
barraVolume.Text = ""
barraVolume.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
barraVolume.BorderSizePixel = 0
barraVolume.Size = UDim2.new(1, -96, 0, 20)
barraVolume.Position = UDim2.new(0, 64, 0, 106)
barraVolume.AutoButtonColor = false
barraVolume.Parent = janela

local cantoBarra = Instance.new("UICorner")
cantoBarra.CornerRadius = UDim.new(0, 10)
cantoBarra.Parent = barraVolume

local preenchimento = Instance.new("Frame")
preenchimento.Name = "Preenchimento"
preenchimento.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
preenchimento.BorderSizePixel = 0
preenchimento.Size = UDim2.new(0.5, 0, 1, 0)
preenchimento.Parent = barraVolume

local cantoPreenchimento = Instance.new("UICorner")
cantoPreenchimento.CornerRadius = UDim.new(0, 10)
cantoPreenchimento.Parent = preenchimento

-- Botões - e + (ajuda no celular, onde arrastar é mais difícil).
local botaoMenos = Instance.new("TextButton")
botaoMenos.Text = "−"
botaoMenos.Font = Enum.Font.GothamBold
botaoMenos.TextSize = 20
botaoMenos.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoMenos.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
botaoMenos.BorderSizePixel = 0
botaoMenos.Size = UDim2.new(0, 40, 0, 32)
botaoMenos.Position = UDim2.new(0, 16, 0, 100)
botaoMenos.Parent = janela

local cantoMenos = Instance.new("UICorner")
cantoMenos.CornerRadius = UDim.new(0, 8)
cantoMenos.Parent = botaoMenos

local botaoMais = Instance.new("TextButton")
botaoMais.Text = "+"
botaoMais.Font = Enum.Font.GothamBold
botaoMais.TextSize = 20
botaoMais.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoMais.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
botaoMais.BorderSizePixel = 0
botaoMais.Size = UDim2.new(0, 40, 0, 32)
botaoMais.Position = UDim2.new(1, -56, 0, 100)
botaoMais.Parent = janela

local cantoMais = Instance.new("UICorner")
cantoMais.CornerRadius = UDim.new(0, 8)
cantoMais.Parent = botaoMais

-- Botão Mudo / Som.
local botaoMudo = Instance.new("TextButton")
botaoMudo.Name = "BotaoMudo"
botaoMudo.Text = "🔊 Som ligado"
botaoMudo.Font = Enum.Font.GothamBold
botaoMudo.TextSize = 16
botaoMudo.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoMudo.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
botaoMudo.BorderSizePixel = 0
botaoMudo.Size = UDim2.new(0, 200, 0, 40)
botaoMudo.Position = UDim2.new(0, 16, 0, 144)
botaoMudo.Parent = janela

local cantoMudo = Instance.new("UICorner")
cantoMudo.CornerRadius = UDim.new(0, 8)
cantoMudo.Parent = botaoMudo

-- Botão Fechar.
local botaoFechar = Instance.new("TextButton")
botaoFechar.Text = "Fechar"
botaoFechar.Font = Enum.Font.GothamBold
botaoFechar.TextSize = 16
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
botaoFechar.BorderSizePixel = 0
botaoFechar.Size = UDim2.new(0, 120, 0, 40)
botaoFechar.Position = UDim2.new(1, -136, 0, 144)
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 8)
cantoFechar.Parent = botaoFechar

-- Texto de aviso quando ainda não há música configurada.
local textoAviso = Instance.new("TextLabel")
textoAviso.Text = "As trilhas ainda não têm áudio configurado."
textoAviso.Font = Enum.Font.Gotham
textoAviso.TextSize = 12
textoAviso.TextColor3 = Color3.fromRGB(180, 180, 180)
textoAviso.BackgroundTransparency = 1
textoAviso.Size = UDim2.new(1, -32, 0, 18)
textoAviso.Position = UDim2.new(0, 16, 0, 194)
textoAviso.TextXAlignment = Enum.TextXAlignment.Left
textoAviso.Parent = janela

-- Salva a config no servidor (com espera curta, para não mandar um
-- pedido a cada movimento do arrastar).
local salvamentoPendente = false
local function SalvarConfig()
	if salvamentoPendente then
		return
	end
	salvamentoPendente = true
	task.spawn(function()
		task.wait(0.5)
		salvamentoPendente = false
		local pastaRemotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not pastaRemotes then
			return
		end
		local rfSalvar = pastaRemotes:FindFirstChild("RF_SalvarConfigMusica")
		if not rfSalvar then
			return
		end
		pcall(function()
			rfSalvar:InvokeServer({ Volume = volumeAtual, Mudo = mudoAtual })
		end)
	end)
end

-- Atualiza os textos e o preenchimento da barra com o estado atual.
local function AtualizarVisual()
	textoVolume.Text = "Volume: " .. tostring(math.floor(volumeAtual * 100 + 0.5)) .. "%"
	preenchimento.Size = UDim2.new(volumeAtual, 0, 1, 0)
	if mudoAtual then
		botaoMudo.Text = "🔇 Mudo"
		botaoMusica.Text = "🔇 Música"
	else
		botaoMudo.Text = "🔊 Som ligado"
		botaoMusica.Text = "🔊 Música"
	end
	if type(_G.ObterNomeTrilhaAtual) == "function" then
		local ok, nome = pcall(_G.ObterNomeTrilhaAtual)
		if ok and nome then
			textoTrilha.Text = "Tocando agora: " .. tostring(nome)
		end
	end
end

-- Aplica um novo volume: atualiza o visual, avisa o MusicService na
-- hora e salva no servidor.
local function DefinirVolume(novoVolume)
	volumeAtual = math.clamp(novoVolume, 0, 1)
	if type(_G.DefinirVolumeMusica) == "function" then
		_G.DefinirVolumeMusica(volumeAtual)
	end
	AtualizarVisual()
	SalvarConfig()
end

-- Liga/desliga o mudo.
local function DefinirMudo(novoMudo)
	mudoAtual = novoMudo == true
	if type(_G.DefinirMudoMusica) == "function" then
		_G.DefinirMudoMusica(mudoAtual)
	end
	AtualizarVisual()
	SalvarConfig()
end

-- Arrastar na barra: calcula o volume pela posição do mouse/toque.
local arrastando = false
local function VolumePelaPosicao()
	local posicaoBarra = barraVolume.AbsolutePosition
	local larguraBarra = barraVolume.AbsoluteSize.X
	if larguraBarra <= 0 then
		return volumeAtual
	end
	local x = mouse.X - posicaoBarra.X
	return math.clamp(x / larguraBarra, 0, 1)
end

barraVolume.MouseButton1Down:Connect(function()
	arrastando = true
	DefinirVolume(VolumePelaPosicao())
end)
UserInputService.InputEnded:Connect(function(entrada)
	if entrada.UserInputType == Enum.UserInputType.MouseButton1
		or entrada.UserInputType == Enum.UserInputType.Touch then
		arrastando = false
	end
end)
UserInputService.InputChanged:Connect(function(entrada)
	if not arrastando then
		return
	end
	if entrada.UserInputType == Enum.UserInputType.MouseMovement
		or entrada.UserInputType == Enum.UserInputType.Touch then
		DefinirVolume(VolumePelaPosicao())
	end
end)

botaoMenos.MouseButton1Click:Connect(function()
	DefinirVolume(volumeAtual - 0.1)
end)
botaoMais.MouseButton1Click:Connect(function()
	DefinirVolume(volumeAtual + 0.1)
end)
botaoMudo.MouseButton1Click:Connect(function()
	DefinirMudo(not mudoAtual)
end)
botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)
botaoMusica.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		AtualizarVisual()
	end
end)

-- Inicio: espera o MusicService, pega o volume e o mudo salvos dele
-- e atualiza o nome da trilha a cada 1 segundo enquanto a janela
-- estiver aberta.
task.spawn(function()
	if not EsperarMusica() then
		warn("[MusicUI] MusicService não carregou; botões de música desativados.")
		return
	end
	if type(_G.ObterVolumeMusica) == "function" then
		local ok, volume = pcall(_G.ObterVolumeMusica)
		if ok and type(volume) == "number" then
			volumeAtual = math.clamp(volume, 0, 1)
		end
	end
	if type(_G.ObterMudoMusica) == "function" then
		local ok, mudo = pcall(_G.ObterMudoMusica)
		if ok and type(mudo) == "boolean" then
			mudoAtual = mudo
		end
	end
	AtualizarVisual()
	while true do
		task.wait(1)
		if janela.Visible then
			AtualizarVisual()
		end
	end
end)
