-- MobileControls.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: os controles de toque do jogo no celular. Só age em
-- dispositivos touch (celular/tablet sem teclado): no PC o script não
-- mostra os botões nem aplica o perfil mobile, e a configuração de PC
-- continua separada.
--
-- No celular, o script faz quatro coisas:
--   (a) mostra uma barra de controles de toque no canto inferior
--       direito: botão grande de ATAQUE, 4 botões de habilidade (1-4,
--       iguais às teclas do PC) e botão de habilidade de fruta (tecla 5,
--       só aparece se o RE_UsarPoderFruta existir). O tamanho dos botões
--       segue a config (TamanhoBotoes).
--   (b) aplica a escala de interface: coloca um UIScale chamado
--       "EscalaMobile" em cada ScreenGui do PlayerGui (as que já
--       existem e as que forem criadas depois) com a EscalaInterface
--       configurada. Guis que já têm um UIScale próprio não são
--       alteradas, para não brigar com outros scripts.
--   (c) sensibilidade da câmera: arrastar o dedo fora dos botões gira
--       a câmera com o multiplicador configurado. É um ajuste leve e
--       protegido por pcall; se falhar, a câmera padrão continua
--       funcionando (o Roblox já gira a câmera ao arrastar no touch).
--   (d) qualidade gráfica própria do celular: chama
--       _G.AplicarGraficos(QualidadeGrafica) se a função existir (ela
--       vem do ConfigGraficos.client.lua), com pcall.
--
-- A configuração é lida do servidor pela RF_ObterConfigMobile e fica
-- em _G.ConfigMobile. A janela de configurações (ConfigMobileUI)
-- aplica mudanças em tempo real chamando _G.AplicarConfigMobile(config).
-- Expõe também _G.EhDispositivoTouch para outros scripts saberem se o
-- jogador está no celular.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Detecção do dispositivo.
-- ---------------------------------------------------------------------------
-- TouchEnabled diz se o aparelho tem tela de toque; KeyboardEnabled diz
-- se tem teclado físico. Celular/tablet típico: toque sim, teclado não.
-- PC com tela touch (ou emulador com teclado): tem teclado, então é
-- tratado como PC e não recebe os controles mobile.
local temToque = UserInputService.TouchEnabled
local temTeclado = UserInputService.KeyboardEnabled
local ehMobile = temToque and not temTeclado

_G.EhDispositivoTouch = ehMobile

-- Configuração padrão (igual à do servidor; é substituída pela salva
-- quando o servidor responder).
local config = {
	TamanhoBotoes = 1.0,
	SensibilidadeCamera = 1.0,
	EscalaInterface = 1.0,
	QualidadeGrafica = "Medio",
}
_G.ConfigMobile = config

-- Limites iguais aos do servidor, para validar o que chega dele.
local LIMITES = {
	TamanhoBotoes = { Minimo = 0.8, Maximo = 1.5 },
	SensibilidadeCamera = { Minimo = 0.5, Maximo = 2.0 },
	EscalaInterface = { Minimo = 0.8, Maximo = 1.3 },
}
local NIVEIS_VALIDOS = {
	Baixo = true,
	Medio = true,
	Alto = true,
	Ultra = true,
}

local function Limitar(valor, minimo, maximo, padrao)
	if type(valor) ~= "number" then
		return padrao
	end
	if valor < minimo then
		return minimo
	end
	if valor > maximo then
		return maximo
	end
	return valor
end

-- Mescla uma tabela recebida na configuração atual, validando cada campo.
local function MesclarConfig(nova)
	if type(nova) ~= "table" then
		return
	end
	for campo, limite in pairs(LIMITES) do
		config[campo] = Limitar(nova[campo], limite.Minimo, limite.Maximo, config[campo])
	end
	if type(nova.QualidadeGrafica) == "string" and NIVEIS_VALIDOS[nova.QualidadeGrafica] then
		config.QualidadeGrafica = nova.QualidadeGrafica
	end
end

-- Se não for touch (PC), para por aqui: nada de botões nem perfil
-- mobile. A detecção e a config padrão continuam expostas em _G.
if not ehMobile then
	return
end

-- ---------------------------------------------------------------------------
-- Remotes.
-- ---------------------------------------------------------------------------
local pastaRemotes = ReplicatedStorage:FindFirstChild("Remotes")
if pastaRemotes == nil then
	pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 15)
end

local function ObterRemote(nome, tempoLimite)
	if pastaRemotes == nil then
		return nil
	end
	local remote = pastaRemotes:FindFirstChild(nome)
	if remote == nil then
		remote = pastaRemotes:WaitForChild(nome, tempoLimite or 10)
	end
	return remote
end

-- Lê a configuração salva no servidor. Se o servidor não responder,
-- fica nos padrões.
task.spawn(function()
	local remote = ObterRemote("RF_ObterConfigMobile", 10)
	if remote == nil then
		return
	end
	local ok, salva = pcall(function()
		return remote:InvokeServer()
	end)
	if ok and type(salva) == "table" then
		MesclarConfig(salva)
		_G.AplicarConfigMobile(config)
	end
end)

-- ---------------------------------------------------------------------------
-- Barra de controles de toque (canto inferior direito).
-- ---------------------------------------------------------------------------
-- Fica acima do botão da mochila da HUD (64 px no canto inferior
-- direito), para não cobrir ele, e ao lado do painel de habilidades da
-- HUD (que fica centralizado embaixo).
local gui = Instance.new("ScreenGui")
gui.Name = "MobileControlsGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.Parent = playerGui

local barra = Instance.new("Frame")
barra.Name = "BarraToque"
barra.AnchorPoint = Vector2.new(1, 1)
barra.Position = UDim2.new(1, -12, 1, -92)
barra.BackgroundTransparency = 1
barra.BorderSizePixel = 0
barra.Parent = gui

-- Tamanhos base (multiplicados por TamanhoBotoes).
local TAMANHO_ATAQUE = 88
local TAMANHO_HABILIDADE = 56
local ESPACO = 8

local botoesHabilidade = {}
local botaoAtaque = nil
local botaoFruta = nil

local function CriarBotao(nome, texto, cor)
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.BackgroundColor3 = cor
	botao.BackgroundTransparency = 0.1
	botao.BorderSizePixel = 0
	botao.Font = Enum.Font.GothamBold
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.TextWrapped = true
	botao.Text = texto
	botao.Parent = barra
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 14)
	canto.Parent = botao
	return botao
end

-- Reposiciona e redimensiona todos os botões da barra conforme o
-- tamanho configurado. Layout (da esquerda para a direita): 4 botões
-- de habilidade embaixo, botão de ATAQUE grande à direita e botão de
-- fruta em cima do ATAQUE.
local function AplicarTamanhoBotoes()
	local s = config.TamanhoBotoes
	local ataque = TAMANHO_ATAQUE * s
	local hab = TAMANHO_HABILIDADE * s
	local gap = ESPACO * s
	local largura = 4 * hab + 4 * gap + ataque
	local altura = hab + gap + ataque
	barra.Size = UDim2.new(0, largura, 0, altura)
	if botaoAtaque ~= nil then
		botaoAtaque.Size = UDim2.new(0, ataque, 0, ataque)
		botaoAtaque.Position = UDim2.new(0, largura - ataque, 0, altura - ataque)
		botaoAtaque.TextSize = math.floor(20 * s)
	end
	for i = 1, 4 do
		local botao = botoesHabilidade[i]
		if botao ~= nil then
			botao.Size = UDim2.new(0, hab, 0, hab)
			botao.Position = UDim2.new(0, (i - 1) * (hab + gap), 0, altura - hab)
			botao.TextSize = math.floor(13 * s)
		end
	end
	if botaoFruta ~= nil then
		botaoFruta.Size = UDim2.new(0, hab, 0, hab)
		botaoFruta.Position = UDim2.new(0, largura - ataque, 0, 0)
		botaoFruta.TextSize = math.floor(13 * s)
	end
end

-- ---------------------------------------------------------------------------
-- Ações dos botões.
-- ---------------------------------------------------------------------------
-- Ataque básico: ativa a ferramenta (arma) equipada. O ataque básico
-- do jogo é o Tool.Activated da arma de classe (ver CombatService), por
-- isso o botão equipa a primeira arma da mochila se nenhuma estiver
-- equipada e depois ativa ela.
local function Atacar()
	local personagem = jogador.Character
	if personagem == nil then
		return
	end
	local ferramenta = personagem:FindFirstChildOfClass("Tool")
	if ferramenta == nil then
		local mochila = jogador:FindFirstChild("Backpack")
		if mochila ~= nil then
			ferramenta = mochila:FindFirstChildOfClass("Tool")
			if ferramenta ~= nil then
				local humanoide = personagem:FindFirstChildOfClass("Humanoid")
				if humanoide ~= nil then
					pcall(function()
						humanoide:EquipTool(ferramenta)
					end)
					ferramenta = personagem:FindFirstChildOfClass("Tool")
				end
			end
		end
	end
	if ferramenta ~= nil then
		pcall(function()
			ferramenta:Activate()
		end)
	end
end

-- Habilidade 1-4: igual às teclas do PC. Usa a função global do
-- ClientMain quando ela já existe; se ainda não carregou, dispara o
-- RemoteEvent direto.
local function UsarHabilidade(numero)
	if type(_G.UsarHabilidade) == "function" then
		_G.UsarHabilidade(numero)
		return
	end
	if pastaRemotes ~= nil then
		local evento = pastaRemotes:FindFirstChild("RE_UsarHabilidade")
		if evento ~= nil then
			evento:FireServer(numero)
		end
	end
end

-- Poder da fruta (tecla 5): dispara o RE_UsarPoderFruta, se existir.
local function UsarPoderFruta()
	if pastaRemotes ~= nil then
		local evento = pastaRemotes:FindFirstChild("RE_UsarPoderFruta")
		if evento ~= nil then
			evento:FireServer()
		end
	end
end

botaoAtaque = CriarBotao("BotaoAtaque", "⚔️\nATACAR", Color3.fromRGB(190, 60, 50))
botaoAtaque.MouseButton1Click:Connect(Atacar)

for i = 1, 4 do
	local botao = CriarBotao("Habilidade" .. tostring(i), tostring(i) .. "\nHab. " .. tostring(i), Color3.fromRGB(35, 35, 55))
	botao.MouseButton1Click:Connect(function()
		UsarHabilidade(i)
	end)
	botoesHabilidade[i] = botao
end

-- O botão de fruta só é criado se o RE_UsarPoderFruta existir (o
-- FrutaService cria ele no servidor). Espera um pouco, porque o
-- servidor pode ainda estar subindo.
task.spawn(function()
	local evento = ObterRemote("RE_UsarPoderFruta", 5)
	if evento == nil then
		return
	end
	botaoFruta = CriarBotao("BotaoFruta", "🍇\nPODER", Color3.fromRGB(120, 60, 160))
	botaoFruta.MouseButton1Click:Connect(UsarPoderFruta)
	AplicarTamanhoBotoes()
end)

AplicarTamanhoBotoes()

-- ---------------------------------------------------------------------------
-- Escala da interface (UIScale em cada ScreenGui do PlayerGui).
-- ---------------------------------------------------------------------------
local function AplicarEscalaEmGui(guiAlvo)
	if not guiAlvo:IsA("ScreenGui") then
		return
	end
	-- A própria barra de toque não entra na escala: o tamanho dela já
	-- é controlado por TamanhoBotoes.
	if guiAlvo == gui then
		return
	end
	-- Se a gui já tem um UIScale próprio, não briga com ele.
	if guiAlvo:FindFirstChildOfClass("UIScale") ~= nil then
		local escalaExistente = guiAlvo:FindFirstChild("EscalaMobile")
		if escalaExistente ~= nil then
			escalaExistente.Scale = config.EscalaInterface
		end
		return
	end
	local escala = Instance.new("UIScale")
	escala.Name = "EscalaMobile"
	escala.Scale = config.EscalaInterface
	escala.Parent = guiAlvo
end

local function AplicarEscalaEmTodas()
	for _, filho in ipairs(playerGui:GetChildren()) do
		AplicarEscalaEmGui(filho)
	end
end

AplicarEscalaEmTodas()
playerGui.DescendantAdded:Connect(function(objeto)
	if objeto:IsA("ScreenGui") then
		AplicarEscalaEmGui(objeto)
	end
end)

-- ---------------------------------------------------------------------------
-- Sensibilidade da câmera (arrastar o dedo fora dos botões).
-- ---------------------------------------------------------------------------
-- Só acompanha toques que o jogo não processou em GUI (jogoProcessou
-- é true quando o toque começou em cima de um botão ou de outra
-- interface): assim o arrastar não gira a câmera quando o jogador está
-- apertando um botão. O Roblox já gira a câmera ao arrastar no touch,
-- então este ajuste é leve e soma a ele; tudo dentro de pcall para a
-- câmera padrão nunca quebrar por causa daqui.
local toqueCamera = nil
local ultimaPosicao = nil

local function GirarCamera(deltaX, deltaY)
	pcall(function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local personagem = jogador.Character
		if personagem == nil then
			return
		end
		local raiz = personagem:FindFirstChild("HumanoidRootPart")
		if raiz == nil then
			return
		end
		local sens = config.SensibilidadeCamera
		local giroHorizontal = -deltaX * 0.004 * sens
		local giroVertical = -deltaY * 0.004 * sens
		local centro = raiz.Position
		local deslocamento = camera.CFrame.Position - centro
		if deslocamento.Magnitude < 1 then
			return
		end
		local rotacao = CFrame.Angles(0, giroHorizontal, 0) * CFrame.Angles(giroVertical, 0, 0)
		local novoDeslocamento = rotacao * deslocamento
		-- Não deixa a câmera virar de cabeça para baixo: trava a
		-- inclinação em 80 graus para cima ou para baixo.
		local inclinacao = novoDeslocamento.Y / novoDeslocamento.Magnitude
		if inclinacao > 0.98 or inclinacao < -0.98 then
			return
		end
		camera.CFrame = CFrame.new(centro + novoDeslocamento, centro)
	end)
end

UserInputService.TouchStarted:Connect(function(entrada, jogoProcessou)
	if jogoProcessou then
		return
	end
	if toqueCamera ~= nil then
		return
	end
	toqueCamera = entrada
	ultimaPosicao = entrada.Position
end)

UserInputService.TouchMoved:Connect(function(entrada, jogoProcessou)
	if toqueCamera ~= entrada or ultimaPosicao == nil then
		return
	end
	local delta = entrada.Position - ultimaPosicao
	ultimaPosicao = entrada.Position
	GirarCamera(delta.X, delta.Y)
end)

UserInputService.TouchEnded:Connect(function(entrada, jogoProcessou)
	if toqueCamera == entrada then
		toqueCamera = nil
		ultimaPosicao = nil
	end
end)

-- ---------------------------------------------------------------------------
-- Qualidade gráfica própria do celular.
-- ---------------------------------------------------------------------------
-- Espera a função do ConfigGraficos.client.lua aparecer (ele carrega em
-- paralelo) e aplica o nível salvo para o celular. Se a função não
-- existir, não faz nada: o jogo segue com a qualidade padrão.
task.spawn(function()
	local tentativas = 0
	while type(_G.AplicarGraficos) ~= "function" and tentativas < 50 do
		task.wait(0.2)
		tentativas = tentativas + 1
	end
	if type(_G.AplicarGraficos) == "function" then
		pcall(_G.AplicarGraficos, config.QualidadeGrafica)
	end
end)

-- ---------------------------------------------------------------------------
-- Aplicação em tempo real (usada pela janela de configurações).
-- ---------------------------------------------------------------------------
-- Recebe uma tabela de config (parcial ou completa), valida, e aplica
-- tudo na hora: tamanho dos botões, escala da interface e gráficos.
function _G.AplicarConfigMobile(novaConfig)
	MesclarConfig(novaConfig)
	AplicarTamanhoBotoes()
	AplicarEscalaEmTodas()
	if type(_G.AplicarGraficos) == "function" then
		pcall(_G.AplicarGraficos, config.QualidadeGrafica)
	end
end
