-- FrutaUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela das Frutas do Poder. Mostra o poder atual (nome,
-- conceito, habilidade ativa e cooldown), a lista de frutas possuídas
-- com botão Usar (RF_UsarFruta) e o estoque do Mercador de Frutas com
-- botão Comprar (RF_ComprarFruta). O botão de habilidade (tecla 5)
-- dispara a habilidade ativa do poder atual (RE_UsarPoderFruta).
-- Abre pelo prompt do Mercador de Frutas (atributo Tipo="Frutas") e
-- pelo botão "🍇 Poder" na tela. Função global: _G.AbrirFrutas().
--
-- NOTA: o ClientMain também conecta todos os ProximityPrompts e trata
-- Tipo desconhecido como diálogo genérico, então ao falar com o
-- Mercador aparece também a janelinha de diálogo dele. Para tirar isso
-- no futuro, basta adicionar um ramo Tipo == "Frutas" no ClientMain
-- (ver hidden_files/notas-frutas.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Espera os remotes (o FrutaService cria eles no Init do servidor).
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rfObterFrutas = remotes:WaitForChild("RF_ObterFrutas")
local rfUsarFruta = remotes:WaitForChild("RF_UsarFruta")
local rfObterMercador = remotes:WaitForChild("RF_ObterMercador")
local rfComprarFruta = remotes:WaitForChild("RF_ComprarFruta")
local reUsarPoder = remotes:WaitForChild("RE_UsarPoderFruta")

local CORES_RARIDADE = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}

-- Estado local: dados das frutas e o cooldown da habilidade (em segundos).
local dadosFrutas = nil
local estoqueMercador = {}
local cooldownRestante = 0
local janelaAberta = false

local function corDaRaridade(raridade)
	return CORES_RARIDADE[raridade] or Color3.fromRGB(200, 200, 200)
end

local function avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		_G.MostrarNotificacao(texto)
	end
end

local function chamarFuncao(remote, ...)
	local ok, resultado = pcall(function(...)
		return remote:InvokeServer(...)
	end, ...)
	if not ok then
		return nil
	end
	return resultado
end

-- ---------------------------------------------------------------------------
-- Interface
-- ---------------------------------------------------------------------------

local tela = Instance.new("ScreenGui")
tela.Name = "FrutaUI"
tela.ResetOnSpawn = false
tela.Parent = playerGui

-- Botão fixo na tela para abrir a janela de frutas.
local botaoPoder = Instance.new("TextButton")
botaoPoder.Name = "BotaoPoder"
botaoPoder.Size = UDim2.new(0, 110, 0, 40)
botaoPoder.Position = UDim2.new(1, -130, 0, 150)
botaoPoder.BackgroundColor3 = Color3.fromRGB(120, 60, 160)
botaoPoder.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoPoder.Text = "🍇 Poder"
botaoPoder.Font = Enum.Font.SourceSansBold
botaoPoder.TextSize = 18
botaoPoder.Parent = tela

-- Botão da habilidade da fruta (tecla 5), embaixo do botão de poder.
local botaoHabilidade = Instance.new("TextButton")
botaoHabilidade.Name = "BotaoHabilidade"
botaoHabilidade.Size = UDim2.new(0, 110, 0, 40)
botaoHabilidade.Position = UDim2.new(1, -130, 0, 200)
botaoHabilidade.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
botaoHabilidade.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoHabilidade.Text = "Usar Poder (5)"
botaoHabilidade.Font = Enum.Font.SourceSansBold
botaoHabilidade.TextSize = 16
botaoHabilidade.Parent = tela

-- Janela principal (começa escondida).
local janela = Instance.new("Frame")
janela.Name = "JanelaFrutas"
janela.Size = UDim2.new(0, 420, 0, 480)
janela.Position = UDim2.new(0.5, -210, 0.5, -240)
janela.BackgroundColor3 = Color3.fromRGB(30, 25, 45)
janela.BorderSizePixel = 2
janela.BorderColor3 = Color3.fromRGB(120, 60, 160)
janela.Visible = false
janela.Parent = tela

local titulo = Instance.new("TextLabel")
titulo.Size = UDim2.new(1, 0, 0, 40)
titulo.BackgroundColor3 = Color3.fromRGB(120, 60, 160)
titulo.TextColor3 = Color3.fromRGB(255, 255, 255)
titulo.Text = "🍇 Frutas do Poder"
titulo.Font = Enum.Font.SourceSansBold
titulo.TextSize = 20
titulo.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Size = UDim2.new(0, 36, 0, 36)
botaoFechar.Position = UDim2.new(1, -38, 0, 2)
botaoFechar.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "X"
botaoFechar.Font = Enum.Font.SourceSansBold
botaoFechar.TextSize = 18
botaoFechar.Parent = janela

-- Painel do poder atual.
local painelPoder = Instance.new("Frame")
painelPoder.Size = UDim2.new(1, -20, 0, 110)
painelPoder.Position = UDim2.new(0, 10, 0, 50)
painelPoder.BackgroundColor3 = Color3.fromRGB(45, 38, 65)
painelPoder.BorderSizePixel = 0
painelPoder.Parent = janela

local textoPoder = Instance.new("TextLabel")
textoPoder.Size = UDim2.new(1, -16, 1, -8)
textoPoder.Position = UDim2.new(0, 8, 0, 4)
textoPoder.BackgroundTransparency = 1
textoPoder.TextColor3 = Color3.fromRGB(255, 255, 255)
textoPoder.TextXAlignment = Enum.TextXAlignment.Left
textoPoder.TextYAlignment = Enum.TextYAlignment.Top
textoPoder.TextWrapped = true
textoPoder.Font = Enum.Font.SourceSans
textoPoder.TextSize = 15
textoPoder.Text = "Você ainda não tem nenhum poder de fruta."
textoPoder.Parent = painelPoder

-- Lista de frutas possuídas (com rolagem).
local listaFrutas = Instance.new("ScrollingFrame")
listaFrutas.Name = "ListaFrutas"
listaFrutas.Size = UDim2.new(1, -20, 0, 130)
listaFrutas.Position = UDim2.new(0, 10, 0, 170)
listaFrutas.BackgroundColor3 = Color3.fromRGB(45, 38, 65)
listaFrutas.BorderSizePixel = 0
listaFrutas.ScrollBarThickness = 6
listaFrutas.CanvasSize = UDim2.new(0, 0, 0, 0)
listaFrutas.Parent = janela

local tituloLista = Instance.new("TextLabel")
tituloLista.Size = UDim2.new(1, -20, 0, 20)
tituloLista.Position = UDim2.new(0, 10, 0, 300)
tituloLista.BackgroundTransparency = 1
tituloLista.TextColor3 = Color3.fromRGB(255, 220, 120)
tituloLista.TextXAlignment = Enum.TextXAlignment.Left
tituloLista.Text = "Mercador de Frutas — estoque de hoje:"
tituloLista.Font = Enum.Font.SourceSansBold
tituloLista.TextSize = 15
tituloLista.Parent = janela

-- Lista do estoque do Mercador (com rolagem).
local listaMercador = Instance.new("ScrollingFrame")
listaMercador.Name = "ListaMercador"
listaMercador.Size = UDim2.new(1, -20, 0, 140)
listaMercador.Position = UDim2.new(0, 10, 0, 322)
listaMercador.BackgroundColor3 = Color3.fromRGB(45, 38, 65)
listaMercador.BorderSizePixel = 0
listaMercador.ScrollBarThickness = 6
listaMercador.CanvasSize = UDim2.new(0, 0, 0, 0)
listaMercador.Parent = janela

-- ---------------------------------------------------------------------------
-- Preenchimento da janela
-- ---------------------------------------------------------------------------

local function limparFilhos(pai)
	for _, filho in ipairs(pai:GetChildren()) do
		if filho:IsA("TextButton") or filho:IsA("TextLabel") then
			filho:Destroy()
		end
	end
end

local function atualizarPoderAtual()
	if not dadosFrutas then
		return
	end
	local poder = dadosFrutas.PoderAtual
	if not poder then
		textoPoder.Text = "Você ainda não tem nenhum poder de fruta.\nComa uma fruta da lista abaixo para ganhar um poder!"
		botaoHabilidade.Text = "Usar Poder (5)"
		return
	end
	local hab = poder.HabilidadeAtiva
	local textoCooldown = ""
	if cooldownRestante > 0 then
		textoCooldown = "\nRecarregando: " .. tostring(cooldownRestante) .. "s"
	end
	textoPoder.Text = "Poder atual: " .. poder.Nome .. " (" .. poder.Raridade .. ")"
		.. "\nConceito: poder de " .. poder.Conceito
		.. "\nHabilidade: " .. hab.Nome .. " — " .. hab.Descricao
		.. "\nDano: " .. tostring(hab.Dano) .. "  |  Cooldown: " .. tostring(hab.Cooldown) .. "s  |  Alcance: " .. tostring(hab.Alcance)
		.. "\nPassivo: " .. poder.Passivo.Nome .. " — " .. poder.Passivo.Efeito
		.. textoCooldown
	if cooldownRestante > 0 then
		botaoHabilidade.Text = "Recarregando (" .. tostring(cooldownRestante) .. "s)"
	else
		botaoHabilidade.Text = hab.Nome .. " (5)"
	end
end

local function atualizarListaFrutas()
	limparFilhos(listaFrutas)
	if not dadosFrutas or #dadosFrutas.FrutasPossuidas == 0 then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, -10, 0, 30)
		vazio.Position = UDim2.new(0, 5, 0, 5)
		vazio.BackgroundTransparency = 1
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.TextXAlignment = Enum.TextXAlignment.Left
		vazio.Text = "Nenhuma fruta guardada. Derrote monstros do mar ou compre no Mercador!"
		vazio.TextWrapped = true
		vazio.Font = Enum.Font.SourceSans
		vazio.TextSize = 14
		vazio.Parent = listaFrutas
		listaFrutas.CanvasSize = UDim2.new(0, 0, 0, 40)
		return
	end
	local y = 5
	for _, fruta in ipairs(dadosFrutas.FrutasPossuidas) do
		local linha = Instance.new("TextLabel")
		linha.Size = UDim2.new(1, -90, 0, 30)
		linha.Position = UDim2.new(0, 5, 0, y)
		linha.BackgroundTransparency = 1
		linha.TextColor3 = corDaRaridade(fruta.Raridade)
		linha.TextXAlignment = Enum.TextXAlignment.Left
		linha.Text = fruta.Nome .. " (" .. fruta.Raridade .. ") x" .. tostring(fruta.Qtd)
		linha.Font = Enum.Font.SourceSansBold
		linha.TextSize = 15
		linha.Parent = listaFrutas

		local botaoUsar = Instance.new("TextButton")
		botaoUsar.Size = UDim2.new(0, 75, 0, 28)
		botaoUsar.Position = UDim2.new(1, -80, 0, y + 1)
		botaoUsar.BackgroundColor3 = Color3.fromRGB(120, 60, 160)
		botaoUsar.TextColor3 = Color3.fromRGB(255, 255, 255)
		botaoUsar.Text = "Usar"
		botaoUsar.Font = Enum.Font.SourceSansBold
		botaoUsar.TextSize = 15
		botaoUsar.Parent = listaFrutas
		local frutaId = fruta.Id
		botaoUsar.MouseButton1Click:Connect(function()
			local resultado = chamarFuncao(rfUsarFruta, frutaId)
			if resultado and resultado.Mensagem then
				avisar(resultado.Mensagem)
			end
			atualizarDados()
		end)
		y = y + 35
	end
	listaFrutas.CanvasSize = UDim2.new(0, 0, 0, y)
end

local function atualizarListaMercador()
	limparFilhos(listaMercador)
	if #estoqueMercador == 0 then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, -10, 0, 30)
		vazio.Position = UDim2.new(0, 5, 0, 5)
		vazio.BackgroundTransparency = 1
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.TextXAlignment = Enum.TextXAlignment.Left
		vazio.Text = "O Mercador está sem estoque no momento."
		vazio.Font = Enum.Font.SourceSans
		vazio.TextSize = 14
		vazio.Parent = listaMercador
		listaMercador.CanvasSize = UDim2.new(0, 0, 0, 40)
		return
	end
	local y = 5
	for _, fruta in ipairs(estoqueMercador) do
		local linha = Instance.new("TextLabel")
		linha.Size = UDim2.new(1, -110, 0, 30)
		linha.Position = UDim2.new(0, 5, 0, y)
		linha.BackgroundTransparency = 1
		linha.TextColor3 = corDaRaridade(fruta.Raridade)
		linha.TextXAlignment = Enum.TextXAlignment.Left
		linha.Text = fruta.Nome .. " (" .. fruta.Raridade .. ") — " .. tostring(fruta.Preco) .. " ouro"
		linha.Font = Enum.Font.SourceSansBold
		linha.TextSize = 15
		linha.Parent = listaMercador

		local botaoComprar = Instance.new("TextButton")
		botaoComprar.Size = UDim2.new(0, 95, 0, 28)
		botaoComprar.Position = UDim2.new(1, -100, 0, y + 1)
		botaoComprar.BackgroundColor3 = Color3.fromRGB(200, 170, 60)
		botaoComprar.TextColor3 = Color3.fromRGB(40, 30, 10)
		botaoComprar.Text = "Comprar"
		botaoComprar.Font = Enum.Font.SourceSansBold
		botaoComprar.TextSize = 15
		botaoComprar.Parent = listaMercador
		local frutaId = fruta.Id
		botaoComprar.MouseButton1Click:Connect(function()
			local resultado = chamarFuncao(rfComprarFruta, frutaId)
			if resultado and resultado.Mensagem then
				avisar(resultado.Mensagem)
			end
			atualizarDados()
		end)
		y = y + 35
	end
	listaMercador.CanvasSize = UDim2.new(0, 0, 0, y)
end

-- Pede os dados das frutas e o estoque do Mercador ao servidor e
-- redesenha a janela. Chamada ao abrir a janela e após usar/comprar.
function atualizarDados()
	local resultado = chamarFuncao(rfObterFrutas)
	if resultado and type(resultado) == "table" then
		dadosFrutas = resultado
	end
	local estoque = chamarFuncao(rfObterMercador)
	if estoque and type(estoque) == "table" then
		estoqueMercador = estoque
	end
	atualizarPoderAtual()
	atualizarListaFrutas()
	atualizarListaMercador()
end

-- ---------------------------------------------------------------------------
-- Abrir / fechar
-- ---------------------------------------------------------------------------

function _G.AbrirFrutas()
	atualizarDados()
	janela.Visible = true
	janelaAberta = true
end

local function fecharJanela()
	janela.Visible = false
	janelaAberta = false
end

botaoFechar.MouseButton1Click:Connect(fecharJanela)
botaoPoder.MouseButton1Click:Connect(function()
	if janelaAberta then
		fecharJanela()
	else
		_G.AbrirFrutas()
	end
end)

-- ---------------------------------------------------------------------------
-- Usar o poder (tecla 5 ou botão na tela)
-- ---------------------------------------------------------------------------

local function usarPoder()
	if not dadosFrutas or not dadosFrutas.PoderAtual then
		avisar("Você não tem nenhum poder de fruta. Coma uma fruta primeiro!")
		return
	end
	if cooldownRestante > 0 then
		avisar("Seu poder ainda está recarregando (" .. tostring(cooldownRestante) .. "s).")
		return
	end
	reUsarPoder:FireServer()
	local hab = dadosFrutas.PoderAtual.HabilidadeAtiva
	cooldownRestante = hab.Cooldown
	atualizarPoderAtual()
	-- Contagem do cooldown no cliente (só visual; o servidor tem o dele).
	task.spawn(function()
		while cooldownRestante > 0 do
			task.wait(1)
			cooldownRestante = cooldownRestante - 1
			atualizarPoderAtual()
		end
	end)
end

botaoHabilidade.MouseButton1Click:Connect(usarPoder)

UserInputService.InputBegan:Connect(function(entrada, jogoProcessou)
	if jogoProcessou then
		return
	end
	if entrada.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if entrada.KeyCode == Enum.KeyCode.Five then
		usarPoder()
	end
end)

-- ---------------------------------------------------------------------------
-- Prompt do Mercador de Frutas (atributo Tipo="Frutas")
-- ---------------------------------------------------------------------------

local function conectarPrompt(prompt)
	if prompt == nil or not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("Tipo") ~= "Frutas" then
		return
	end
	if prompt:GetAttribute("FrutaUIConectado") then
		return
	end
	prompt:SetAttribute("FrutaUIConectado", true)
	prompt.Triggered:Connect(function(jogadorQueAcionou)
		if jogadorQueAcionou ~= jogador then
			return
		end
		_G.AbrirFrutas()
	end)
end

for _, objeto in ipairs(workspace:GetDescendants()) do
	if objeto:IsA("ProximityPrompt") then
		conectarPrompt(objeto)
	end
end
workspace.DescendantAdded:Connect(function(objeto)
	if objeto:IsA("ProximityPrompt") then
		conectarPrompt(objeto)
	end
end)

-- Carrega os dados das frutas ao entrar, para o botão de habilidade
-- mostrar o nome certo mesmo antes de abrir a janela.
task.spawn(function()
	task.wait(2)
	atualizarDados()
end)
