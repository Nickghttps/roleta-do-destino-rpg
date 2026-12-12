-- RouletteUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: tela cheia da Roleta do Destino. Mostra uma roda com 6 segmentos
-- coloridos (um por raridade) que gira ao clicar em "GIRAR O DESTINO", chama
-- RF_RolarRoleta no servidor, desacelera e para no segmento sorteado e depois
-- mostra a tela de resultado (raridade, classe, atributos e Poder) com o
-- botao "COMECAR A AVENTURA". Quem ja rolou ve apenas o resultado salvo,
-- sem nenhum botao de girar de novo. A raridade so pode ser medida uma vez.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Cores das raridades. Tenta ler o modulo compartilhado do servidor; se ele
-- ainda nao existir, usa os valores padrao do contrato.
local CORES_RARIDADE = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}
local ORDEM_RARIDADES = {"Comum", "Incomum", "Raro", "Epico", "Lendario", "Mitico"}

local moduloRaridades = ReplicatedStorage:FindFirstChild("Shared")
if moduloRaridades ~= nil then
	local modulo = moduloRaridades:FindFirstChild("Raridades")
	if modulo ~= nil then
		local ok, tabela = pcall(require, modulo)
		if ok and type(tabela) == "table" then
			-- Aceita tanto {Comum = Color3...} quanto {Comum = {Cor = Color3...}}.
			for _, nome in ipairs(ORDEM_RARIDADES) do
				local valor = tabela[nome]
				if typeof(valor) == "Color3" then
					CORES_RARIDADE[nome] = valor
				elseif type(valor) == "table" and typeof(valor.Cor) == "Color3" then
					CORES_RARIDADE[nome] = valor.Cor
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Interface: tela cheia, roda, ponteiro e painel de resultado.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "RouletteGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.Enabled = false
gui.Parent = playerGui

local fundo = Instance.new("Frame")
fundo.Name = "Fundo"
fundo.Size = UDim2.new(1, 0, 1, 0)
fundo.BackgroundColor3 = Color3.fromRGB(12, 12, 22)
fundo.BorderSizePixel = 0
fundo.Parent = gui

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.AnchorPoint = Vector2.new(0.5, 0)
titulo.Position = UDim2.new(0.5, 0, 0, 28)
titulo.Size = UDim2.new(0, 600, 0, 52)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 36
titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
titulo.Text = "ROLETA DO DESTINO"
titulo.Parent = fundo

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.AnchorPoint = Vector2.new(0.5, 0)
subtitulo.Position = UDim2.new(0.5, 0, 0, 82)
subtitulo.Size = UDim2.new(0, 600, 0, 28)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 17
subtitulo.TextColor3 = Color3.fromRGB(220, 220, 220)
subtitulo.Text = "Sua raridade, sua classe e sua forca serao decididas agora. Uma so vez, para sempre."
subtitulo.TextWrapped = true
subtitulo.Parent = fundo

-- Moldura da roda.
local molduraRoda = Instance.new("Frame")
molduraRoda.Name = "MolduraRoda"
molduraRoda.AnchorPoint = Vector2.new(0.5, 0.5)
molduraRoda.Position = UDim2.new(0.5, 0, 0.5, -10)
molduraRoda.Size = UDim2.new(0, 340, 0, 340)
molduraRoda.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
molduraRoda.BorderSizePixel = 0
molduraRoda.Parent = fundo

local cantoMoldura = Instance.new("UICorner")
cantoMoldura.CornerRadius = UDim.new(0.5, 0)
cantoMoldura.Parent = molduraRoda

-- A roda gira: este frame interno recebe a rotacao do TweenService.
local roda = Instance.new("Frame")
roda.Name = "Roda"
roda.AnchorPoint = Vector2.new(0.5, 0.5)
roda.Position = UDim2.new(0.5, 0, 0.5, 0)
roda.Size = UDim2.new(1, -16, 1, -16)
roda.BackgroundTransparency = 1
roda.ClipsDescendants = true
roda.Parent = molduraRoda

local cantoRoda = Instance.new("UICorner")
cantoRoda.CornerRadius = UDim.new(0.5, 0)
cantoRoda.Parent = roda

-- 6 segmentos: cada um e um rotulo colorido posicionado em circulo.
-- O segmento 1 (Comum) fica no topo; os demais seguem no sentido horario.
local raio = 108
for i, nome in ipairs(ORDEM_RARIDADES) do
	local angulo = (i - 1) * 60
	local radianos = math.rad(angulo - 90)
	local x = 0.5 + (raio / 324) * math.cos(radianos)
	local y = 0.5 + (raio / 324) * math.sin(radianos)
	local segmento = Instance.new("TextLabel")
	segmento.Name = "Segmento_" .. nome
	segmento.AnchorPoint = Vector2.new(0.5, 0.5)
	segmento.Position = UDim2.new(x, 0, y, 0)
	segmento.Size = UDim2.new(0, 108, 0, 44)
	segmento.BackgroundColor3 = CORES_RARIDADE[nome]
	segmento.BackgroundTransparency = 0.1
	segmento.Font = Enum.Font.GothamBold
	segmento.TextSize = 15
	segmento.TextColor3 = Color3.fromRGB(255, 255, 255)
	segmento.Text = string.upper(nome)
	segmento.TextWrapped = true
	segmento.Rotation = angulo
	segmento.Parent = roda
	local cantoSegmento = Instance.new("UICorner")
	cantoSegmento.CornerRadius = UDim.new(0, 10)
	cantoSegmento.Parent = segmento
end

-- Centro da roda.
local centro = Instance.new("Frame")
centro.Name = "Centro"
centro.AnchorPoint = Vector2.new(0.5, 0.5)
centro.Position = UDim2.new(0.5, 0, 0.5, 0)
centro.Size = UDim2.new(0, 96, 0, 96)
centro.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
centro.BorderSizePixel = 0
centro.Parent = molduraRoda

local cantoCentro = Instance.new("UICorner")
cantoCentro.CornerRadius = UDim.new(0.5, 0)
cantoCentro.Parent = centro

local textoCentro = Instance.new("TextLabel")
textoCentro.Name = "TextoCentro"
textoCentro.Size = UDim2.new(1, 0, 1, 0)
textoCentro.BackgroundTransparency = 1
textoCentro.Font = Enum.Font.GothamBlack
textoCentro.TextSize = 18
textoCentro.TextColor3 = Color3.fromRGB(255, 214, 90)
textoCentro.Text = "DESTINO"
textoCentro.Parent = centro

-- Ponteiro no topo da roda (ele nao gira; a roda gira por baixo dele).
local ponteiro = Instance.new("TextLabel")
ponteiro.Name = "Ponteiro"
ponteiro.AnchorPoint = Vector2.new(0.5, 0)
ponteiro.Position = UDim2.new(0.5, 0, 0.5, -196)
ponteiro.Size = UDim2.new(0, 40, 0, 36)
ponteiro.BackgroundTransparency = 1
ponteiro.Font = Enum.Font.GothamBlack
ponteiro.TextSize = 30
ponteiro.TextColor3 = Color3.fromRGB(255, 214, 90)
ponteiro.Text = "▼"
ponteiro.Parent = fundo

local botaoGirar = Instance.new("TextButton")
botaoGirar.Name = "BotaoGirar"
botaoGirar.AnchorPoint = Vector2.new(0.5, 0)
botaoGirar.Position = UDim2.new(0.5, 0, 0.5, 182)
botaoGirar.Size = UDim2.new(0, 300, 0, 60)
botaoGirar.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
botaoGirar.Font = Enum.Font.GothamBlack
botaoGirar.TextSize = 22
botaoGirar.TextColor3 = Color3.fromRGB(40, 20, 0)
botaoGirar.Text = "GIRAR O DESTINO"
botaoGirar.Parent = fundo

local cantoGirar = Instance.new("UICorner")
cantoGirar.CornerRadius = UDim.new(0, 14)
cantoGirar.Parent = botaoGirar

local status = Instance.new("TextLabel")
status.Name = "Status"
status.AnchorPoint = Vector2.new(0.5, 0)
status.Position = UDim2.new(0.5, 0, 0.5, 252)
status.Size = UDim2.new(0, 560, 0, 28)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 16
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.Text = ""
status.Parent = fundo

-- ---------------------------------------------------------------------------
-- Painel de resultado (fica por cima da roda depois do giro).
-- ---------------------------------------------------------------------------
local painelResultado = Instance.new("Frame")
painelResultado.Name = "PainelResultado"
painelResultado.AnchorPoint = Vector2.new(0.5, 0.5)
painelResultado.Position = UDim2.new(0.5, 0, 0.5, 0)
painelResultado.Size = UDim2.new(0, 480, 0, 520)
painelResultado.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
painelResultado.BorderSizePixel = 0
painelResultado.Visible = false
painelResultado.Parent = fundo

local cantoResultado = Instance.new("UICorner")
cantoResultado.CornerRadius = UDim.new(0, 16)
cantoResultado.Parent = painelResultado

local tituloResultado = Instance.new("TextLabel")
tituloResultado.Name = "TituloResultado"
tituloResultado.Size = UDim2.new(1, 0, 0, 36)
tituloResultado.Position = UDim2.new(0, 0, 0, 16)
tituloResultado.BackgroundTransparency = 1
tituloResultado.Font = Enum.Font.GothamBlack
tituloResultado.TextSize = 24
tituloResultado.TextColor3 = Color3.fromRGB(255, 255, 255)
tituloResultado.Text = "SEU DESTINO FOI DECIDIDO!"
tituloResultado.Parent = painelResultado

local textoRaridade = Instance.new("TextLabel")
textoRaridade.Name = "TextoRaridade"
textoRaridade.Size = UDim2.new(1, 0, 0, 44)
textoRaridade.Position = UDim2.new(0, 0, 0, 58)
textoRaridade.BackgroundTransparency = 1
textoRaridade.Font = Enum.Font.GothamBlack
textoRaridade.TextSize = 32
textoRaridade.TextColor3 = CORES_RARIDADE.Comum
textoRaridade.Text = "COMUM"
textoRaridade.Parent = painelResultado

local textoClasse = Instance.new("TextLabel")
textoClasse.Name = "TextoClasse"
textoClasse.Size = UDim2.new(1, 0, 0, 32)
textoClasse.Position = UDim2.new(0, 0, 0, 104)
textoClasse.BackgroundTransparency = 1
textoClasse.Font = Enum.Font.GothamBold
textoClasse.TextSize = 22
textoClasse.TextColor3 = Color3.fromRGB(255, 255, 255)
textoClasse.Text = "Guerreiro"
textoClasse.Parent = painelResultado

local textoAtributos = Instance.new("TextLabel")
textoAtributos.Name = "TextoAtributos"
textoAtributos.Size = UDim2.new(1, -48, 0, 190)
textoAtributos.Position = UDim2.new(0, 24, 0, 146)
textoAtributos.BackgroundTransparency = 1
textoAtributos.Font = Enum.Font.Gotham
textoAtributos.TextSize = 17
textoAtributos.TextColor3 = Color3.fromRGB(230, 230, 230)
textoAtributos.TextWrapped = true
textoAtributos.TextXAlignment = Enum.TextXAlignment.Left
textoAtributos.TextYAlignment = Enum.TextYAlignment.Top
textoAtributos.Text = ""
textoAtributos.Parent = painelResultado

local textoPoder = Instance.new("TextLabel")
textoPoder.Name = "TextoPoder"
textoPoder.Size = UDim2.new(1, 0, 0, 32)
textoPoder.Position = UDim2.new(0, 0, 0, 344)
textoPoder.BackgroundTransparency = 1
textoPoder.Font = Enum.Font.GothamBlack
textoPoder.TextSize = 22
textoPoder.TextColor3 = Color3.fromRGB(255, 214, 90)
textoPoder.Text = "Poder: 0"
textoPoder.Parent = painelResultado

local avisoUnico = Instance.new("TextLabel")
avisoUnico.Name = "AvisoUnico"
avisoUnico.Size = UDim2.new(1, -48, 0, 44)
avisoUnico.Position = UDim2.new(0, 24, 0, 382)
avisoUnico.BackgroundTransparency = 1
avisoUnico.Font = Enum.Font.Gotham
avisoUnico.TextSize = 14
avisoUnico.TextColor3 = Color3.fromRGB(180, 180, 180)
avisoUnico.TextWrapped = true
avisoUnico.Text = "Isso foi decidido uma unica vez e nao pode ser mudado. E o seu destino."
avisoUnico.Parent = painelResultado

local botaoComecar = Instance.new("TextButton")
botaoComecar.Name = "BotaoComecar"
botaoComecar.AnchorPoint = Vector2.new(0.5, 0)
botaoComecar.Position = UDim2.new(0.5, 0, 1, -66)
botaoComecar.Size = UDim2.new(0, 320, 0, 52)
botaoComecar.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
botaoComecar.Font = Enum.Font.GothamBlack
botaoComecar.TextSize = 20
botaoComecar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoComecar.Text = "COMEÇAR A AVENTURA"
botaoComecar.Parent = painelResultado

local cantoComecar = Instance.new("UICorner")
cantoComecar.CornerRadius = UDim.new(0, 12)
cantoComecar.Parent = botaoComecar

-- ---------------------------------------------------------------------------
-- Logica da roleta.
-- ---------------------------------------------------------------------------
local girando = false
local rotacaoAtual = 0

-- Indice da raridade na roda (1 a 6). O segmento i fica centrado no angulo
-- (i - 1) * 60 graus a partir do topo.
local function indiceDaRaridade(raridade)
	for i, nome in ipairs(ORDEM_RARIDADES) do
		if nome == raridade then
			return i
		end
	end
	return 1
end

local function formatarAtributos(atributos)
	if type(atributos) ~= "table" then
		return "Atributos nao disponiveis."
	end
	local linhas = {}
	local function linha(rotulo, valor)
		if valor ~= nil then
			table.insert(linhas, rotulo .. ": " .. tostring(valor))
		end
	end
	linha("Vida", atributos.VidaMax or atributos.Vida)
	linha("Mana", atributos.ManaMax or atributos.Mana)
	linha("Dano", atributos.Dano)
	linha("Defesa", atributos.Defesa)
	linha("Velocidade", atributos.Velocidade)
	linha("Sorte", atributos.Sorte)
	return table.concat(linhas, "\n")
end

local function mostrarResultado(resultado)
	textoRaridade.Text = string.upper(resultado.Raridade or "Comum")
	textoRaridade.TextColor3 = CORES_RARIDADE[resultado.Raridade] or CORES_RARIDADE.Comum
	textoClasse.Text = resultado.Classe or "Guerreiro"
	textoAtributos.Text = formatarAtributos(resultado.Atributos)
	textoPoder.Text = "Poder: " .. tostring(resultado.Poder or 0)
	botaoGirar.Visible = false
	status.Text = ""
	painelResultado.Visible = true
end

botaoComecar.MouseButton1Click:Connect(function()
	gui.Enabled = false
	if _G.MostrarNotificacao ~= nil then
		_G.MostrarNotificacao("Boa aventura! Fale com os NPCs para comecar.")
	end
end)

botaoGirar.MouseButton1Click:Connect(function()
	if girando then
		return
	end
	girando = true
	botaoGirar.Text = "GIRANDO..."
	botaoGirar.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
	status.Text = "O destino esta girando..."

	-- Pede o sorteio ao servidor ANTES de animar, para parar no lugar certo.
	local remote = nil
	if _G.Remotes ~= nil then
		remote = _G.Remotes["RF_RolarRoleta"]
	end
	if remote == nil then
		local pasta = ReplicatedStorage:FindFirstChild("Remotes")
		if pasta ~= nil then
			remote = pasta:FindFirstChild("RF_RolarRoleta")
		end
	end
	if remote == nil then
		status.Text = "Nao foi possivel falar com o servidor. Tente de novo."
		botaoGirar.Text = "GIRAR O DESTINO"
		botaoGirar.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
		girando = false
		return
	end

	local ok, resultado = pcall(function()
		return remote:InvokeServer()
	end)
	if not ok or type(resultado) ~= "table" or resultado.Sucesso ~= true then
		local mensagem = "Nao foi possivel girar a roleta."
		if type(resultado) == "table" and resultado.Mensagem ~= nil then
			mensagem = resultado.Mensagem
		end
		status.Text = mensagem
		botaoGirar.Text = "GIRAR O DESTINO"
		botaoGirar.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
		girando = false
		return
	end

	-- Atualiza os dados locais com o resultado do sorteio.
	if _G.DadosJogador ~= nil then
		_G.DadosJogador.JaRolou = true
		_G.DadosJogador.Raridade = resultado.Raridade
		_G.DadosJogador.Classe = resultado.Classe
		_G.DadosJogador.Atributos = resultado.Atributos
		_G.DadosJogador.Poder = resultado.Poder
	end
	if _G.AtualizarHUD ~= nil then
		pcall(_G.AtualizarHUD, _G.DadosJogador)
	end

	-- Gira varias voltas e para com o segmento sorteado embaixo do ponteiro.
	-- O segmento i esta no angulo (i-1)*60; para traze-lo ao topo, a roda
	-- precisa girar -angulo (o ponteiro fica no topo, angulo 0).
	local indice = indiceDaRaridade(resultado.Raridade)
	local anguloAlvo = -((indice - 1) * 60)
	-- 5 voltas completas + o ajuste ate o segmento certo.
	local destino = rotacaoAtual + (5 * 360) + ((anguloAlvo - (rotacaoAtual % 360)) % 360)
	-- Se o ajuste for zero, da mais uma volta para o giro nao ficar curto.
	if destino - rotacaoAtual < (5 * 360) then
		destino = destino + 360
	end
	local tween = TweenService:Create(roda, TweenInfo.new(4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Rotation = destino})
	tween:Play()
	tween.Completed:Wait()
	rotacaoAtual = destino % 360
	roda.Rotation = rotacaoAtual
	wait(0.4)
	mostrarResultado(resultado)
	girando = false
end)

-- Abre a roleta. Se o jogador ja rolou, mostra so o resultado salvo.
function _G.AbrirRoleta(dados)
	local dadosUsados = dados or _G.DadosJogador
	if dadosUsados ~= nil and dadosUsados.JaRolou == true then
		painelResultado.Visible = false
		gui.Enabled = true
		mostrarResultado(dadosUsados)
	else
		painelResultado.Visible = false
		botaoGirar.Visible = true
		botaoGirar.Text = "GIRAR O DESTINO"
		botaoGirar.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
		status.Text = ""
		gui.Enabled = true
	end
end

-- Se o ClientMain ja pediu os dados antes deste script carregar, abre sozinho.
spawn(function()
	wait(1)
	if _G.DadosJogador ~= nil and _G.DadosJogador.JaRolou == false and gui.Enabled == false then
		_G.AbrirRoleta(_G.DadosJogador)
	end
end)
