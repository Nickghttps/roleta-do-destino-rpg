-- PasseUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela do Passe de Batalha (20 níveis). Mostra o nível
-- atual, a barra de XP, as recompensas das trilhas grátis e premium de
-- cada nível e os botões Resgatar. Abre pelo botão "🏆 Passe" no canto
-- inferior esquerdo da tela (ou por _G.AbrirPasse()).
-- O Passe Premium está DESATIVADO hoje: o botão de desbloqueio mostra
-- "🚧 Em breve!" até o produto ser configurado (ver
-- hidden_files/notas-monetizacao.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Remotes
-- ---------------------------------------------------------------------------
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)

local function ObterRemote(nome, tempoLimite)
	if not pastaRemotes then
		return nil
	end
	return pastaRemotes:WaitForChild(nome, tempoLimite or 15)
end

local rfObter = ObterRemote("RF_ObterPasse")
local rfResgatar = ObterRemote("RF_ResgatarRecompensaPasse")
local rfComprarPremium = ObterRemote("RF_ComprarPassePremium")

-- Preço sugerido do passe premium (o preço real é o do Creator Dashboard).
local PRECO_PREMIUM_SUGERIDO = 399

-- ---------------------------------------------------------------------------
-- Estado local
-- ---------------------------------------------------------------------------
local EstadoPasse = nil

local function EstaNaLista(lista, nivel)
	for _, valor in ipairs(lista or {}) do
		if valor == nivel then
			return true
		end
	end
	return false
end

-- Pede o estado atual ao servidor. Devolve true quando conseguiu.
local function AtualizarEstado()
	if not rfObter then
		return false
	end
	local ok, resultado = pcall(function()
		return rfObter:InvokeServer()
	end)
	if ok and type(resultado) == "table" and resultado.Sucesso then
		EstadoPasse = resultado
		return true
	end
	return false
end

local function MostrarMensagem(resultado, mensagemPadrao)
	local mensagem = mensagemPadrao
	if type(resultado) == "table" and resultado.Mensagem then
		mensagem = resultado.Mensagem
	end
	if _G.MostrarNotificacao then
		_G.MostrarNotificacao(mensagem)
	end
end

-- ---------------------------------------------------------------------------
-- Interface: botão para abrir + janela do passe
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PasseGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 65
gui.Parent = playerGui

local botaoAbrir = Instance.new("TextButton")
botaoAbrir.Name = "BotaoPasse"
botaoAbrir.AnchorPoint = Vector2.new(0, 1)
botaoAbrir.Position = UDim2.new(0, 16, 1, -16)
botaoAbrir.Size = UDim2.new(0, 170, 0, 44)
botaoAbrir.BackgroundColor3 = Color3.fromRGB(150, 100, 30)
botaoAbrir.Font = Enum.Font.GothamBold
botaoAbrir.TextSize = 16
botaoAbrir.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAbrir.Text = "🏆 Passe de Batalha"
botaoAbrir.Parent = gui

local cantoAbrir = Instance.new("UICorner")
cantoAbrir.CornerRadius = UDim.new(0, 10)
cantoAbrir.Parent = botaoAbrir

local janela = Instance.new("Frame")
janela.Name = "JanelaPasse"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 620, 0, 480)
janela.BackgroundColor3 = Color3.fromRGB(24, 24, 34)
janela.BorderSizePixel = 0
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 14)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, -60, 0, 34)
titulo.Position = UDim2.new(0, 16, 0, 10)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBold
titulo.TextSize = 20
titulo.TextColor3 = Color3.fromRGB(255, 210, 60)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Text = "🏆 Passe de Batalha"
titulo.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.Size = UDim2.new(0, 32, 0, 32)
botaoFechar.Position = UDim2.new(1, -42, 0, 10)
botaoFechar.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
botaoFechar.Font = Enum.Font.GothamBold
botaoFechar.TextSize = 16
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "X"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 8)
cantoFechar.Parent = botaoFechar

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

-- Linha do nível + barra de XP.
local textoNivel = Instance.new("TextLabel")
textoNivel.Name = "TextoNivel"
textoNivel.Size = UDim2.new(0, 120, 0, 24)
textoNivel.Position = UDim2.new(0, 16, 0, 48)
textoNivel.BackgroundTransparency = 1
textoNivel.Font = Enum.Font.GothamBold
textoNivel.TextSize = 16
textoNivel.TextColor3 = Color3.fromRGB(255, 255, 255)
textoNivel.TextXAlignment = Enum.TextXAlignment.Left
textoNivel.Text = "Nível 1"
textoNivel.Parent = janela

local fundoBarra = Instance.new("Frame")
fundoBarra.Name = "FundoBarraXP"
fundoBarra.Size = UDim2.new(0, 260, 0, 18)
fundoBarra.Position = UDim2.new(0, 140, 0, 51)
fundoBarra.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
fundoBarra.BorderSizePixel = 0
fundoBarra.Parent = janela

local cantoBarra = Instance.new("UICorner")
cantoBarra.CornerRadius = UDim.new(0, 9)
cantoBarra.Parent = fundoBarra

local preenchimentoBarra = Instance.new("Frame")
preenchimentoBarra.Name = "PreenchimentoXP"
preenchimentoBarra.Size = UDim2.new(0, 0, 1, 0)
preenchimentoBarra.BackgroundColor3 = Color3.fromRGB(255, 210, 60)
preenchimentoBarra.BorderSizePixel = 0
preenchimentoBarra.Parent = fundoBarra

local cantoPreenchimento = Instance.new("UICorner")
cantoPreenchimento.CornerRadius = UDim.new(0, 9)
cantoPreenchimento.Parent = preenchimentoBarra

local textoXP = Instance.new("TextLabel")
textoXP.Name = "TextoXP"
textoXP.Size = UDim2.new(0, 110, 0, 24)
textoXP.Position = UDim2.new(0, 408, 0, 48)
textoXP.BackgroundTransparency = 1
textoXP.Font = Enum.Font.Gotham
textoXP.TextSize = 13
textoXP.TextColor3 = Color3.fromRGB(200, 200, 200)
textoXP.TextXAlignment = Enum.TextXAlignment.Left
textoXP.Text = "0 / 100 XP"
textoXP.Parent = janela

-- Botão do passe premium.
local botaoPremium = Instance.new("TextButton")
botaoPremium.Name = "BotaoPremium"
botaoPremium.Size = UDim2.new(1, -32, 0, 36)
botaoPremium.Position = UDim2.new(0, 16, 0, 78)
botaoPremium.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
botaoPremium.Font = Enum.Font.GothamBold
botaoPremium.TextSize = 14
botaoPremium.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoPremium.Text = "💎 Desbloquear Premium — " .. tostring(PRECO_PREMIUM_SUGERIDO) .. " Robux"
botaoPremium.Parent = janela

local cantoPremium = Instance.new("UICorner")
cantoPremium.CornerRadius = UDim.new(0, 8)
cantoPremium.Parent = botaoPremium

botaoPremium.MouseButton1Click:Connect(function()
	if not rfComprarPremium then
		return
	end
	local ok, resultado = pcall(function()
		return rfComprarPremium:InvokeServer()
	end)
	if ok then
		MostrarMensagem(resultado, "Passe Premium")
		if type(resultado) == "table" and resultado.Sucesso then
			AtualizarEstado()
			MontarLista()
		end
	end
end)

-- Lista de níveis (rolável).
local rolagem = Instance.new("ScrollingFrame")
rolagem.Name = "ListaNiveis"
rolagem.Size = UDim2.new(1, -32, 1, -134)
rolagem.Position = UDim2.new(0, 16, 0, 122)
rolagem.BackgroundTransparency = 1
rolagem.BorderSizePixel = 0
rolagem.ScrollBarThickness = 6
rolagem.CanvasSize = UDim2.new(0, 0, 0, 0)
rolagem.AutomaticCanvasSize = Enum.AutomaticSize.Y
rolagem.Parent = janela

local lista = Instance.new("UIListLayout")
lista.SortOrder = Enum.SortOrder.LayoutOrder
lista.Padding = UDim.new(0, 8)
lista.Parent = rolagem

-- ---------------------------------------------------------------------------
-- Montagem da lista de níveis
-- ---------------------------------------------------------------------------
local function CriarBotaoResgatar(pai, posicaoX, nivel, premium, disponivel, texto)
	local botao = Instance.new("TextButton")
	botao.Size = UDim2.new(0, 120, 0, 26)
	botao.Position = UDim2.new(0, posicaoX, 0, 34)
	botao.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 13
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.Text = texto
	botao.Parent = pai

	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 7)
	canto.Parent = botao

	if not disponivel then
		botao.BackgroundColor3 = Color3.fromRGB(70, 70, 84)
		botao.TextColor3 = Color3.fromRGB(180, 180, 180)
		return botao
	end

	botao.MouseButton1Click:Connect(function()
		if not rfResgatar then
			return
		end
		local ok, resultado = pcall(function()
			return rfResgatar:InvokeServer(nivel, premium)
		end)
		if ok then
			MostrarMensagem(resultado, "Recompensa resgatada!")
			if type(resultado) == "table" and resultado.Sucesso then
				EstadoPasse = resultado
				MontarLista()
			end
		end
	end)
	return botao
end

-- Monta (ou remonta) as 20 linhas do passe com o estado atual.
function MontarLista()
	for _, filho in ipairs(rolagem:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end

	if not EstadoPasse then
		return
	end

	-- Cabeçalho da barra de XP e do botão premium.
	textoNivel.Text = "Nível " .. tostring(EstadoPasse.Nivel or 1)
	local xpNoNivel = EstadoPasse.XPNoNivel or 0
	local xpParaNivel = EstadoPasse.XPParaNivel or 100
	textoXP.Text = tostring(xpNoNivel) .. " / " .. tostring(xpParaNivel) .. " XP"
	local proporcao = 0
	if xpParaNivel > 0 then
		proporcao = math.min(1, xpNoNivel / xpParaNivel)
	end
	preenchimentoBarra.Size = UDim2.new(proporcao, 0, 1, 0)

	if EstadoPasse.Premium then
		botaoPremium.Text = "👑 Passe Premium ativo — aproveite as recompensas!"
		botaoPremium.BackgroundColor3 = Color3.fromRGB(150, 100, 30)
	else
		botaoPremium.Text = "💎 Desbloquear Premium — " .. tostring(PRECO_PREMIUM_SUGERIDO) .. " Robux"
		botaoPremium.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
	end

	local nivelAtual = EstadoPasse.Nivel or 1
	local temPremium = EstadoPasse.Premium == true

	for _, recompensa in ipairs(EstadoPasse.Recompensas or {}) do
		local nivel = recompensa.Nivel
		local nivelLocal = nivel
		local alcancado = nivel <= nivelAtual
		local gratisResgatada = EstaNaLista(EstadoPasse.ResgatadosGratis, nivel)
		local premiumResgatada = EstaNaLista(EstadoPasse.ResgatadosPremium, nivel)

		local linha = Instance.new("Frame")
		linha.Name = "Nivel_" .. tostring(nivel)
		linha.Size = UDim2.new(1, -6, 0, 66)
		linha.BackgroundColor3 = Color3.fromRGB(38, 38, 52)
		linha.BorderSizePixel = 0
		linha.LayoutOrder = nivel
		linha.Parent = rolagem

		local cantoLinha = Instance.new("UICorner")
		cantoLinha.CornerRadius = UDim.new(0, 10)
		cantoLinha.Parent = linha

		local textoNivelLinha = Instance.new("TextLabel")
		textoNivelLinha.Size = UDim2.new(0, 70, 0, 66)
		textoNivelLinha.Position = UDim2.new(0, 8, 0, 0)
		textoNivelLinha.BackgroundTransparency = 1
		textoNivelLinha.Font = Enum.Font.GothamBold
		textoNivelLinha.TextSize = 15
		textoNivelLinha.TextColor3 = Color3.fromRGB(255, 210, 60)
		textoNivelLinha.Text = "Nível " .. tostring(nivel)
		textoNivelLinha.Parent = linha

		-- Trilha grátis.
		local textoGratis = Instance.new("TextLabel")
		textoGratis.Size = UDim2.new(0, 200, 0, 26)
		textoGratis.Position = UDim2.new(0, 86, 0, 5)
		textoGratis.BackgroundTransparency = 1
		textoGratis.Font = Enum.Font.Gotham
		textoGratis.TextSize = 13
		textoGratis.TextColor3 = Color3.fromRGB(220, 220, 220)
		textoGratis.TextXAlignment = Enum.TextXAlignment.Left
		textoGratis.Text = "🎁 " .. (recompensa.Gratis.Nome or "")
		textoGratis.Parent = linha

		local textoBotaoGratis = "Resgatar"
		local podeResgatarGratis = alcancado and not gratisResgatada
		if gratisResgatada then
			textoBotaoGratis = "✓ Resgatado"
		elseif not alcancado then
			textoBotaoGratis = "🔒 Nível " .. tostring(nivel)
		end
		CriarBotaoResgatar(linha, 86, nivelLocal, false, podeResgatarGratis, textoBotaoGratis)

		-- Trilha premium.
		local textoPremium = Instance.new("TextLabel")
		textoPremium.Size = UDim2.new(0, 200, 0, 26)
		textoPremium.Position = UDim2.new(0, 300, 0, 5)
		textoPremium.BackgroundTransparency = 1
		textoPremium.Font = Enum.Font.Gotham
		textoPremium.TextSize = 13
		textoPremium.TextColor3 = Color3.fromRGB(200, 160, 255)
		textoPremium.TextXAlignment = Enum.TextXAlignment.Left
		textoPremium.Text = "💎 " .. (recompensa.Premium.Nome or "")
		textoPremium.Parent = linha

		local textoBotaoPremium = "Resgatar"
		local podeResgatarPremium = alcancado and temPremium and not premiumResgatada
		if premiumResgatada then
			textoBotaoPremium = "✓ Resgatado"
		elseif not alcancado then
			textoBotaoPremium = "🔒 Nível " .. tostring(nivel)
		elseif not temPremium then
			textoBotaoPremium = "🔒 Premium"
		end
		CriarBotaoResgatar(linha, 300, nivelLocal, true, podeResgatarPremium, textoBotaoPremium)
	end
end

-- ---------------------------------------------------------------------------
-- Abrir e fechar
-- ---------------------------------------------------------------------------
function _G.AbrirPasse()
	if AtualizarEstado() then
		MontarLista()
	end
	janela.Visible = true
end

botaoAbrir.MouseButton1Click:Connect(function()
	_G.AbrirPasse()
end)
