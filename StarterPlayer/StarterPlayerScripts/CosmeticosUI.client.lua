-- CosmeticosUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela da loja de cosméticos da Yuki, a Estilista. Mostra
-- os 16 cosméticos em grade, com nome, raridade com cor, preço em ouro
-- e/ou Robux, e os botões Comprar (ouro), Comprar com Robux e
-- Equipar/Desequipar. Abre ao acionar o ProximityPrompt da Yuki
-- (atributo Tipo = "Cosmeticos"); este script conecta os prompts
-- sozinho, varrendo o workspace e ouvindo novos prompts.
-- As cores de raridade são lidas de Shared/Raridades.lua (com pcall);
-- se o módulo não existir, usa os padrões do jogo.
-- OBSERVAÇÃO: o ClientMain também conecta todos os prompts e, como não
-- conhece o tipo "Cosmeticos", mostra a caixa de diálogo genérica dele.
-- Para a loja não abrir por trás do diálogo, este script esconde a
-- caixa de diálogo logo depois de abrir a loja (só o visual; o
-- ClientMain não foi editado). Quando o ClientMain ganhar um ramo
-- "Cosmeticos", este esconderijo pode ser removido.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Catálogo e cores de raridade
-- ---------------------------------------------------------------------------
local pastaShared = ReplicatedStorage:WaitForChild("Shared", 30)
local Cosmeticos = require(pastaShared:WaitForChild("Cosmeticos"))

-- Cores de raridade: tenta ler de Shared/Raridades.lua; se falhar, usa
-- os padrões do jogo (Comum cinza, Incomum verde, Raro azul, Épico
-- roxo, Lendário laranja, Mítico rosa).
local CoresRaridade = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}
pcall(function()
	local Raridades = require(pastaShared:WaitForChild("Raridades"))
	for _, raridade in ipairs(Raridades.Lista) do
		if raridade.Nome and raridade.Cor then
			CoresRaridade[raridade.Nome] = raridade.Cor
		end
	end
end)

local function CorDaRaridade(nomeRaridade)
	return CoresRaridade[nomeRaridade] or Color3.fromRGB(200, 200, 200)
end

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

local rfObter = ObterRemote("RF_ObterCosmeticos")
local rfComprar = ObterRemote("RF_ComprarCosmetico")
local rfComprarRobux = ObterRemote("RF_ComprarCosmeticoRobux")
local rfEquipar = ObterRemote("RF_EquiparCosmetico")
local rfDesequipar = ObterRemote("RF_DesequiparCosmetico")
local rfTestar = ObterRemote("RF_TestarCosmetico")

-- Ordem das raridades (para a aba Vitrine mostrar só Épico ou maior).
local OrdemRaridade = {
	Comum = 1,
	Incomum = 2,
	Raro = 3,
	Epico = 4,
	Lendario = 5,
	Mitico = 6,
}

-- ---------------------------------------------------------------------------
-- Estado local (o que o jogador possui e tem equipado + loja rotativa)
-- ---------------------------------------------------------------------------
local Possuidos = {}
local Equipados = {}
local Destaques = {}
local TempoRestanteDestaque = 0
local PrecosOuro = {}
local AbaAtual = "Loja"

local function EstaNaLista(lista, id)
	for _, valor in ipairs(lista) do
		if valor == id then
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
		Possuidos = resultado.Possuidos or {}
		Equipados = resultado.Equipados or {}
		Destaques = resultado.Destaques or {}
		TempoRestanteDestaque = resultado.TempoRestanteDestaque or 0
		PrecosOuro = resultado.PrecosOuro or {}
		return true
	end
	return false
end

-- Formata segundos como HH:MM:SS (para o timer dos destaques).
local function FormatarTempo(segundos)
	segundos = math.max(0, math.floor(segundos))
	local horas = math.floor(segundos / 3600)
	local minutos = math.floor((segundos % 3600) / 60)
	local resto = segundos % 60
	local textoHoras = tostring(horas)
	if horas < 10 then
		textoHoras = "0" .. textoHoras
	end
	local textoMinutos = tostring(minutos)
	if minutos < 10 then
		textoMinutos = "0" .. textoMinutos
	end
	local textoSegundos = tostring(resto)
	if resto < 10 then
		textoSegundos = "0" .. textoSegundos
	end
	return textoHoras .. ":" .. textoMinutos .. ":" .. textoSegundos
end

-- ---------------------------------------------------------------------------
-- Interface: janela da loja
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CosmeticosGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 70
gui.Parent = playerGui

local janela = Instance.new("Frame")
janela.Name = "JanelaLoja"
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
titulo.Size = UDim2.new(1, -120, 0, 34)
titulo.Position = UDim2.new(0, 16, 0, 10)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBold
titulo.TextSize = 20
titulo.TextColor3 = Color3.fromRGB(255, 150, 220)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Text = "Loja de Cosméticos — Yuki"
titulo.Parent = janela

local textoOuro = Instance.new("TextLabel")
textoOuro.Name = "TextoOuro"
textoOuro.Size = UDim2.new(0, 150, 0, 26)
textoOuro.Position = UDim2.new(1, -170, 0, 14)
textoOuro.BackgroundTransparency = 1
textoOuro.Font = Enum.Font.GothamBold
textoOuro.TextSize = 15
textoOuro.TextColor3 = Color3.fromRGB(255, 214, 90)
textoOuro.TextXAlignment = Enum.TextXAlignment.Right
textoOuro.Text = "🪙 0 ouro"
textoOuro.Parent = janela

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

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.Size = UDim2.new(1, -32, 0, 20)
subtitulo.Position = UDim2.new(0, 16, 0, 44)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 13
subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
subtitulo.TextXAlignment = Enum.TextXAlignment.Left
subtitulo.Text = "Cosméticos estilo anime — compre com ouro ou Robux e equipe para usar."
subtitulo.Parent = janela

-- Abas: Loja (todos) e Vitrine (só Épico ou maior).
local botaoAbaLoja = Instance.new("TextButton")
botaoAbaLoja.Name = "AbaLoja"
botaoAbaLoja.Size = UDim2.new(0, 120, 0, 30)
botaoAbaLoja.Position = UDim2.new(0, 16, 0, 68)
botaoAbaLoja.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
botaoAbaLoja.Font = Enum.Font.GothamBold
botaoAbaLoja.TextSize = 14
botaoAbaLoja.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAbaLoja.Text = "🛍️ Loja"
botaoAbaLoja.Parent = janela

local cantoAbaLoja = Instance.new("UICorner")
cantoAbaLoja.CornerRadius = UDim.new(0, 8)
cantoAbaLoja.Parent = botaoAbaLoja

local botaoAbaVitrine = Instance.new("TextButton")
botaoAbaVitrine.Name = "AbaVitrine"
botaoAbaVitrine.Size = UDim2.new(0, 120, 0, 30)
botaoAbaVitrine.Position = UDim2.new(0, 144, 0, 68)
botaoAbaVitrine.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
botaoAbaVitrine.Font = Enum.Font.GothamBold
botaoAbaVitrine.TextSize = 14
botaoAbaVitrine.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAbaVitrine.Text = "✨ Vitrine"
botaoAbaVitrine.Parent = janela

local cantoAbaVitrine = Instance.new("UICorner")
cantoAbaVitrine.CornerRadius = UDim.new(0, 8)
cantoAbaVitrine.Parent = botaoAbaVitrine

-- Timer da loja rotativa: quanto falta para os destaques trocarem.
local textoTimer = Instance.new("TextLabel")
textoTimer.Name = "TextoTimer"
textoTimer.Size = UDim2.new(0, 240, 0, 30)
textoTimer.Position = UDim2.new(1, -256, 0, 68)
textoTimer.BackgroundTransparency = 1
textoTimer.Font = Enum.Font.GothamBold
textoTimer.TextSize = 13
textoTimer.TextColor3 = Color3.fromRGB(255, 210, 60)
textoTimer.TextXAlignment = Enum.TextXAlignment.Right
textoTimer.Text = "⏰ Destaques mudam em --:--:--"
textoTimer.Parent = janela

local rolagem = Instance.new("ScrollingFrame")
rolagem.Name = "Grade"
rolagem.Size = UDim2.new(1, -32, 1, -116)
rolagem.Position = UDim2.new(0, 16, 0, 104)
rolagem.BackgroundTransparency = 1
rolagem.BorderSizePixel = 0
rolagem.ScrollBarThickness = 6
rolagem.CanvasSize = UDim2.new(0, 0, 0, 0)
rolagem.AutomaticCanvasSize = Enum.AutomaticSize.Y
rolagem.Parent = janela

local grade = Instance.new("UIGridLayout")
grade.CellSize = UDim2.new(0, 180, 0, 265)
grade.CellPadding = UDim2.new(0, 10, 0, 10)
grade.SortOrder = Enum.SortOrder.LayoutOrder
grade.Parent = rolagem

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

-- Atualiza o rótulo de ouro no cabeçalho da loja.
local function AtualizarOuro()
	local dados = _G.DadosJogador
	local ouro = 0
	if dados and type(dados.Ouro) == "number" then
		ouro = dados.Ouro
	end
	textoOuro.Text = "🪙 " .. tostring(ouro) .. " ouro"
end

-- Mostra a mensagem do servidor na notificação do jogo.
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
-- Cartões da grade (um por cosmético)
-- ---------------------------------------------------------------------------
local function CriarBotao(pai, texto, cor, posicaoY, altura)
	local botao = Instance.new("TextButton")
	botao.Size = UDim2.new(1, -16, 0, altura or 30)
	botao.Position = UDim2.new(0, 8, 0, posicaoY)
	botao.BackgroundColor3 = cor
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 13
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.Text = texto
	botao.Parent = pai

	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 7)
	canto.Parent = botao

	return botao
end

-- Monta (ou remonta) a grade com o estado atual de posse/equipado.
-- Na aba "Loja" mostra os 16 cosméticos; na aba "Vitrine" mostra só
-- os de raridade Épico ou maior, com os preços. Os em destaque ganham
-- o selo "⏰ TEMPO LIMITADO" e o preço em ouro com 10% de desconto.
local function MontarGrade()
	for _, filho in ipairs(rolagem:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end

	local ordem = 0
	for _, cosmetico in ipairs(Cosmeticos.Lista) do
		-- Aba Vitrine: só Épico, Lendário e Mítico.
		if AbaAtual == "Vitrine" and (OrdemRaridade[cosmetico.Raridade] or 1) < 4 then
			-- Pula este cosmético.
		else
			ordem = ordem + 1
			local idCosmetico = cosmetico.Id
			local nomeCosmetico = cosmetico.Nome
			local possui = EstaNaLista(Possuidos, idCosmetico)
			local equipado = EstaNaLista(Equipados, idCosmetico)
			local emDestaque = EstaNaLista(Destaques, idCosmetico)

			local cartao = Instance.new("Frame")
			cartao.Name = "Cartao_" .. idCosmetico
			cartao.BackgroundColor3 = Color3.fromRGB(38, 38, 52)
			cartao.BorderSizePixel = 0
			cartao.LayoutOrder = ordem
			cartao.Parent = rolagem

			local cantoCartao = Instance.new("UICorner")
			cantoCartao.CornerRadius = UDim.new(0, 10)
			cantoCartao.Parent = cartao

			-- Borda colorida com a cor da raridade.
			local borda = Instance.new("UIStroke")
			borda.Color = CorDaRaridade(cosmetico.Raridade)
			borda.Thickness = 2
			borda.Parent = cartao

			local nome = Instance.new("TextLabel")
			nome.Size = UDim2.new(1, -16, 0, 22)
			nome.Position = UDim2.new(0, 8, 0, 8)
			nome.BackgroundTransparency = 1
			nome.Font = Enum.Font.GothamBold
			nome.TextSize = 15
			nome.TextColor3 = Color3.fromRGB(255, 255, 255)
			nome.TextXAlignment = Enum.TextXAlignment.Left
			nome.Text = nomeCosmetico
			nome.Parent = cartao

			local raridade = Instance.new("TextLabel")
			raridade.Size = UDim2.new(1, -16, 0, 18)
			raridade.Position = UDim2.new(0, 8, 0, 30)
			raridade.BackgroundTransparency = 1
			raridade.Font = Enum.Font.GothamBold
			raridade.TextSize = 13
			raridade.TextColor3 = CorDaRaridade(cosmetico.Raridade)
			raridade.TextXAlignment = Enum.TextXAlignment.Left
			raridade.Text = cosmetico.Raridade
			raridade.Parent = cartao

			-- Selo da loja rotativa (só nos em destaque).
			local posicaoDescricao = 50
			local posicaoPreco = 114
			if emDestaque then
				local selo = Instance.new("TextLabel")
				selo.Size = UDim2.new(1, -16, 0, 18)
				selo.Position = UDim2.new(0, 8, 0, 48)
				selo.BackgroundTransparency = 1
				selo.Font = Enum.Font.GothamBold
				selo.TextSize = 12
				selo.TextColor3 = Color3.fromRGB(255, 210, 60)
				selo.TextXAlignment = Enum.TextXAlignment.Left
				selo.Text = "⏰ TEMPO LIMITADO • -10% no ouro"
				selo.Parent = cartao
				posicaoDescricao = 68
				posicaoPreco = 128
			end

			local descricao = Instance.new("TextLabel")
			descricao.Size = UDim2.new(1, -16, 0, 56)
			descricao.Position = UDim2.new(0, 8, 0, posicaoDescricao)
			descricao.BackgroundTransparency = 1
			descricao.Font = Enum.Font.Gotham
			descricao.TextSize = 12
			descricao.TextColor3 = Color3.fromRGB(210, 210, 210)
			descricao.TextWrapped = true
			descricao.TextXAlignment = Enum.TextXAlignment.Left
			descricao.TextYAlignment = Enum.TextYAlignment.Top
			descricao.Text = cosmetico.Descricao
			descricao.Parent = cartao

			-- Preço em ouro (com desconto, se em destaque) e/ou Robux.
			local textoPreco = ""
			if cosmetico.PrecoOuro then
				local precoOuro = PrecosOuro[idCosmetico] or cosmetico.PrecoOuro
				textoPreco = "🪙 " .. tostring(precoOuro) .. " ouro"
				if emDestaque then
					textoPreco = textoPreco .. " ⏰ -10%"
				end
			end
			if cosmetico.PrecoRobux then
				if textoPreco ~= "" then
					textoPreco = textoPreco .. "  •  "
				end
				textoPreco = textoPreco .. "💎 " .. tostring(cosmetico.PrecoRobux) .. " Robux"
			end
			local preco = Instance.new("TextLabel")
			preco.Size = UDim2.new(1, -16, 0, 20)
			preco.Position = UDim2.new(0, 8, 0, posicaoPreco)
			preco.BackgroundTransparency = 1
			preco.Font = Enum.Font.GothamBold
			preco.TextSize = 13
			preco.TextColor3 = Color3.fromRGB(255, 214, 90)
			preco.TextXAlignment = Enum.TextXAlignment.Left
			preco.Text = textoPreco
			preco.Parent = cartao

			if possui then
				-- Já possui: botão Equipar ou Desequipar.
				local textoBotao = "Equipar"
				local corBotao = Color3.fromRGB(60, 160, 90)
				if equipado then
					textoBotao = "Desequipar"
					corBotao = Color3.fromRGB(180, 80, 60)
				end
				local botaoEquipar = CriarBotao(cartao, textoBotao, corBotao, 152, 32)
				botaoEquipar.MouseButton1Click:Connect(function()
					local remote = nil
					if equipado then
						remote = rfDesequipar
					else
						remote = rfEquipar
					end
					if not remote then
						return
					end
					local ok, resultado = pcall(function()
						return remote:InvokeServer(idCosmetico)
					end)
					if ok then
						MostrarMensagem(resultado, nomeCosmetico)
						if type(resultado) == "table" and resultado.Sucesso then
							Possuidos = resultado.Possuidos or Possuidos
							Equipados = resultado.Equipados or Equipados
							MontarGrade()
						end
					end
				end)

				local selo = Instance.new("TextLabel")
				selo.Size = UDim2.new(1, -16, 0, 20)
				selo.Position = UDim2.new(0, 8, 0, 192)
				selo.BackgroundTransparency = 1
				selo.Font = Enum.Font.Gotham
				selo.TextSize = 12
				selo.TextColor3 = Color3.fromRGB(140, 220, 140)
				selo.TextXAlignment = Enum.TextXAlignment.Left
				if equipado then
					selo.Text = "✓ Equipado"
				else
					selo.Text = "✓ Você possui"
				end
				selo.Parent = cartao
			else
				-- Ainda não possui: botões de compra + Testar.
				local posicaoY = 152
				if cosmetico.PrecoOuro and rfComprar then
					local precoOuro = PrecosOuro[idCosmetico] or cosmetico.PrecoOuro
					local botaoOuro = CriarBotao(cartao, "Comprar: " .. tostring(precoOuro) .. " ouro", Color3.fromRGB(200, 150, 40), posicaoY, 30)
					botaoOuro.MouseButton1Click:Connect(function()
						local ok, resultado = pcall(function()
							return rfComprar:InvokeServer(idCosmetico)
						end)
						if ok then
							MostrarMensagem(resultado, nomeCosmetico)
							if type(resultado) == "table" and resultado.Sucesso then
								Possuidos = resultado.Possuidos or Possuidos
								Equipados = resultado.Equipados or Equipados
								AtualizarOuro()
								MontarGrade()
							end
						end
					end)
					posicaoY = posicaoY + 34
				end
				if cosmetico.PrecoRobux and rfComprarRobux then
					local botaoRobux = CriarBotao(cartao, "Comprar: " .. tostring(cosmetico.PrecoRobux) .. " Robux", Color3.fromRGB(90, 60, 160), posicaoY, 30)
					botaoRobux.MouseButton1Click:Connect(function()
						local ok, resultado = pcall(function()
							return rfComprarRobux:InvokeServer(idCosmetico)
						end)
						if ok then
							MostrarMensagem(resultado, nomeCosmetico)
						end
					end)
					posicaoY = posicaoY + 34
				end
				-- Prévia: testa o cosmético por 30 segundos antes de comprar.
				if rfTestar then
					local botaoTestar = CriarBotao(cartao, "👀 Testar por 30s", Color3.fromRGB(60, 120, 180), posicaoY, 30)
					botaoTestar.MouseButton1Click:Connect(function()
						local ok, resultado = pcall(function()
							return rfTestar:InvokeServer(idCosmetico)
						end)
						if ok then
							MostrarMensagem(resultado, nomeCosmetico)
						end
					end)
				end
			end
		end
	end
end

-- Troca a aba da loja e remonta a grade.
local function TrocarAba(novaAba)
	AbaAtual = novaAba
	if AbaAtual == "Vitrine" then
		botaoAbaLoja.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
		botaoAbaVitrine.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
		subtitulo.Text = "✨ Os cosméticos mais raros do jogo — Épico, Lendário e Mítico."
	else
		botaoAbaLoja.BackgroundColor3 = Color3.fromRGB(90, 60, 160)
		botaoAbaVitrine.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
		subtitulo.Text = "Cosméticos estilo anime — compre com ouro ou Robux e equipe para usar."
	end
	MontarGrade()
end

botaoAbaLoja.MouseButton1Click:Connect(function()
	TrocarAba("Loja")
end)

botaoAbaVitrine.MouseButton1Click:Connect(function()
	TrocarAba("Vitrine")
end)

-- Atualiza o timer dos destaques a cada segundo, enquanto a loja está aberta.
task.spawn(function()
	while true do
		task.wait(1)
		if janela.Visible then
			TempoRestanteDestaque = TempoRestanteDestaque - 1
			if TempoRestanteDestaque <= 0 then
				-- A vitrine trocou: busca os novos destaques no servidor.
				AtualizarEstado()
				MontarGrade()
			else
				textoTimer.Text = "⏰ Destaques mudam em " .. FormatarTempo(TempoRestanteDestaque)
			end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Abrir e fechar a loja
-- ---------------------------------------------------------------------------
function _G.AbrirLojaCosmeticos()
	AtualizarEstado()
	AtualizarOuro()
	textoTimer.Text = "⏰ Destaques mudam em " .. FormatarTempo(TempoRestanteDestaque)
	MontarGrade()
	janela.Visible = true
end

-- Atualiza o ouro no cabeçalho quando os dados chegam do servidor.
task.spawn(function()
	if not pastaRemotes then
		return
	end
	local eventoAtualizar = pastaRemotes:WaitForChild("RE_AtualizarDados", 15)
	if eventoAtualizar then
		eventoAtualizar.OnClientEvent:Connect(function()
			if janela.Visible then
				AtualizarOuro()
			end
		end)
	end
end)

-- ---------------------------------------------------------------------------
-- Conecta os prompts da Yuki (Tipo = "Cosmeticos")
-- ---------------------------------------------------------------------------
local function EsconderDialogoGenerico()
	-- O ClientMain mostra a caixa de diálogo genérica dele para prompts
	-- de tipo desconhecido. Esconde ela para a loja abrir limpa.
	task.delay(0.05, function()
		local dialogoGui = playerGui:FindFirstChild("DialogoGui")
		if dialogoGui then
			local caixa = dialogoGui:FindFirstChild("CaixaDialogo")
			if caixa then
				caixa.Visible = false
			end
		end
	end)
end

local function ConectarPrompt(prompt)
	if prompt == nil or not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("Tipo") ~= "Cosmeticos" then
		return
	end
	if prompt:GetAttribute("CosmeticosUIConectado") then
		return
	end
	prompt:SetAttribute("CosmeticosUIConectado", true)

	prompt.Triggered:Connect(function(jogadorQueAcionou)
		if jogadorQueAcionou ~= jogador then
			return
		end
		_G.AbrirLojaCosmeticos()
		EsconderDialogoGenerico()
	end)
end

for _, objeto in ipairs(workspace:GetDescendants()) do
	if objeto:IsA("ProximityPrompt") then
		ConectarPrompt(objeto)
	end
end
workspace.DescendantAdded:Connect(function(objeto)
	if objeto:IsA("ProximityPrompt") then
		ConectarPrompt(objeto)
	end
end)
