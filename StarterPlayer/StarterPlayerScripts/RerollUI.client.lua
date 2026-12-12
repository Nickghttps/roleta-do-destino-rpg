-- RerollUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: botão "🎲 Nova chance" no canto inferior direito da tela,
-- visível só para quem já rolou a Roleta do Destino
-- (_G.DadosJogador.JaRolou == true). Ao clicar, o botão chama
-- RF_SolicitarCompraReroll e mostra a mensagem devolvida pelo servidor.
-- Hoje a venda está DESATIVADA, então a mensagem é sempre
-- "🚧 Em breve! A Nova Chance na Roleta chega em breve."
-- O botão NUNCA rola a roleta e NUNCA chama RF_UsarNovaChance: o reroll
-- só vai existir quando a venda for ativada (ver
-- hidden_files/notas-monetizacao.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Espera os remotes existirem (o servidor cria RF_SolicitarCompraReroll
-- no Init do RerollService).
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
local rfSolicitarCompra = nil
if pastaRemotes then
	rfSolicitarCompra = pastaRemotes:WaitForChild("RF_SolicitarCompraReroll", 15)
end

-- Mensagem mostrada se o remote não estiver disponível.
local MENSAGEM_EM_BREVE = "🚧 Em breve! A Nova Chance na Roleta chega em breve."

-- ---------------------------------------------------------------------------
-- Interface: botão + texto explicativo
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "RerollGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 60
gui.Parent = playerGui

-- Texto explicativo, acima do botão.
local textoExplicacao = Instance.new("TextLabel")
textoExplicacao.Name = "TextoExplicacao"
textoExplicacao.AnchorPoint = Vector2.new(1, 1)
textoExplicacao.Position = UDim2.new(1, -16, 1, -68)
textoExplicacao.Size = UDim2.new(0, 220, 0, 36)
textoExplicacao.BackgroundTransparency = 1
textoExplicacao.Font = Enum.Font.Gotham
textoExplicacao.TextSize = 13
textoExplicacao.TextColor3 = Color3.fromRGB(220, 220, 220)
textoExplicacao.TextStrokeTransparency = 0.6
textoExplicacao.TextWrapped = true
textoExplicacao.TextXAlignment = Enum.TextXAlignment.Right
textoExplicacao.Text = "Em breve você poderá garantir uma nova chance na Roleta do Destino"
textoExplicacao.Visible = false
textoExplicacao.Parent = gui

local botao = Instance.new("TextButton")
botao.Name = "BotaoNovaChance"
botao.AnchorPoint = Vector2.new(1, 1)
botao.Position = UDim2.new(1, -16, 1, -16)
botao.Size = UDim2.new(0, 180, 0, 44)
botao.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
botao.Font = Enum.Font.GothamBold
botao.TextSize = 17
botao.TextColor3 = Color3.fromRGB(255, 255, 255)
botao.Text = "🎲 Nova chance"
botao.Visible = false
botao.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 10)
cantoBotao.Parent = botao

-- ---------------------------------------------------------------------------
-- Visibilidade: só aparece para quem já rolou a roleta
-- ---------------------------------------------------------------------------
local function AtualizarVisibilidade()
	local dados = _G.DadosJogador
	local mostrar = dados ~= nil and dados.JaRolou == true
	botao.Visible = mostrar
	textoExplicacao.Visible = mostrar
end

-- Atualiza quando os dados chegam do servidor (RE_AtualizarDados).
task.spawn(function()
	local eventoAtualizar = nil
	if pastaRemotes then
		eventoAtualizar = pastaRemotes:WaitForChild("RE_AtualizarDados", 15)
	end
	if eventoAtualizar then
		eventoAtualizar.OnClientEvent:Connect(function()
			AtualizarVisibilidade()
		end)
	end
end)

-- Verifica de tempos em tempos até o jogador já ter rolado; depois para.
task.spawn(function()
	while true do
		AtualizarVisibilidade()
		if botao.Visible then
			break
		end
		task.wait(1)
	end
end)

-- ---------------------------------------------------------------------------
-- Clique: pede a compra ao servidor e mostra a resposta
-- ---------------------------------------------------------------------------
botao.MouseButton1Click:Connect(function()
	local mensagem = MENSAGEM_EM_BREVE
	if rfSolicitarCompra then
		local ok, resultado = pcall(function()
			return rfSolicitarCompra:InvokeServer()
		end)
		if ok and type(resultado) == "table" and resultado.Mensagem then
			mensagem = resultado.Mensagem
		end
	end
	if _G.MostrarNotificacao then
		_G.MostrarNotificacao(mensagem)
	end
end)
