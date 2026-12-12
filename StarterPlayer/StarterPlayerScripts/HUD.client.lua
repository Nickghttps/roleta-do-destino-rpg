-- HUD.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: a HUD permanente do jogador. Mostra barras de Vida (vermelha) e
-- Mana (azul), barra de XP, nivel, ouro e um selo com classe + raridade (na
-- cor da raridade). Inclui 4 botoes grandes de habilidade (1-4) na parte
-- inferior da tela para jogar no celular, e um botao de inventario (mochila).
-- Atualiza com os dados recebidos de _G.AtualizarHUD(dados).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Cores das raridades (mesmo padrao do contrato; tenta ler o modulo Shared).
local CORES_RARIDADE = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}
local moduloRaridades = ReplicatedStorage:FindFirstChild("Shared")
if moduloRaridades ~= nil then
	local modulo = moduloRaridades:FindFirstChild("Raridades")
	if modulo ~= nil then
		local ok, tabela = pcall(require, modulo)
		if ok and type(tabela) == "table" then
			for nome, cor in pairs(CORES_RARIDADE) do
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

-- Nomes das habilidades por classe, para os botoes 1-4. Tenta ler o modulo
-- Shared/Classes; se nao existir, usa nomes genericos por classe.
local HABILIDADES_POR_CLASSE = {
	Guerreiro = {"Golpe Pesado", "Escudo de Ferro", "Grito de Guerra", "Fúria"},
	Mago = {"Bola de Fogo", "Raio Arcano", "Escudo Mágico", "Explosão"},
	Arqueiro = {"Flecha Dupla", "Chuva de Flechas", "Tiro Certeiro", "Flecha Venenosa"},
	Assassino = {"Golpe Furtivo", "Adaga Sombria", "Fumaça", "Execução"},
	Paladino = {"Luz Sagrada", "Bênção", "Julgamento", "Aura Protetora"},
	Necromante = {"Invocar Esqueleto", "Dreno de Vida", "Maldição", "Exército Morto"},
	Druida = {"Espinhos", "Cura da Natureza", "Forma de Lobo", "Tempestade"},
	Berserker = {"Machadada Brutal", "Fúria Selvagem", "Sangue Quente", "Devastação"},
}
local moduloClasses = nil
if moduloRaridades ~= nil then
	moduloClasses = moduloRaridades:FindFirstChild("Classes")
end
if moduloClasses ~= nil then
	local ok, tabela = pcall(require, moduloClasses)
	if ok and type(tabela) == "table" then
		for classe, lista in pairs(HABILIDADES_POR_CLASSE) do
			local dadosClasse = tabela[classe]
			if type(dadosClasse) == "table" then
				local habilidades = dadosClasse.Habilidades or dadosClasse.Skills
				if type(habilidades) == "table" and #habilidades >= 1 then
					local nomes = {}
					for i = 1, 4 do
						local h = habilidades[i]
						if type(h) == "table" then
							nomes[i] = h.Nome or h.Name or ("Habilidade " .. tostring(i))
						elseif type(h) == "string" then
							nomes[i] = h
						else
							nomes[i] = lista[i]
						end
					end
					HABILIDADES_POR_CLASSE[classe] = nomes
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Interface da HUD.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "HUDGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.Parent = playerGui

-- Painel superior esquerdo: nivel, vida e mana.
local painelStatus = Instance.new("Frame")
painelStatus.Name = "PainelStatus"
painelStatus.Position = UDim2.new(0, 12, 0, 12)
painelStatus.Size = UDim2.new(0, 250, 0, 104)
painelStatus.BackgroundColor3 = Color3.fromRGB(15, 15, 24)
painelStatus.BackgroundTransparency = 0.25
painelStatus.BorderSizePixel = 0
painelStatus.Parent = gui

local cantoStatus = Instance.new("UICorner")
cantoStatus.CornerRadius = UDim.new(0, 10)
cantoStatus.Parent = painelStatus

local textoNivel = Instance.new("TextLabel")
textoNivel.Name = "TextoNivel"
textoNivel.Size = UDim2.new(1, -16, 0, 24)
textoNivel.Position = UDim2.new(0, 8, 0, 6)
textoNivel.BackgroundTransparency = 1
textoNivel.Font = Enum.Font.GothamBold
textoNivel.TextSize = 16
textoNivel.TextColor3 = Color3.fromRGB(255, 255, 255)
textoNivel.TextXAlignment = Enum.TextXAlignment.Left
textoNivel.Text = "Nível 1"
textoNivel.Parent = painelStatus

local function criarBarra(nome, posicaoY, corFundo, corPreenchimento)
	local fundoBarra = Instance.new("Frame")
	fundoBarra.Name = nome .. "Fundo"
	fundoBarra.Size = UDim2.new(1, -16, 0, 18)
	fundoBarra.Position = UDim2.new(0, 8, 0, posicaoY)
	fundoBarra.BackgroundColor3 = corFundo
	fundoBarra.BorderSizePixel = 0
	fundoBarra.Parent = painelStatus
	local cantoFundo = Instance.new("UICorner")
	cantoFundo.CornerRadius = UDim.new(0, 9)
	cantoFundo.Parent = fundoBarra
	local preenchimento = Instance.new("Frame")
	preenchimento.Name = nome .. "Preenchimento"
	preenchimento.Size = UDim2.new(1, 0, 1, 0)
	preenchimento.BackgroundColor3 = corPreenchimento
	preenchimento.BorderSizePixel = 0
	preenchimento.Parent = fundoBarra
	local cantoPreenchimento = Instance.new("UICorner")
	cantoPreenchimento.CornerRadius = UDim.new(0, 9)
	cantoPreenchimento.Parent = preenchimento
	local texto = Instance.new("TextLabel")
	texto.Name = nome .. "Texto"
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundTransparency = 1
	texto.Font = Enum.Font.GothamBold
	texto.TextSize = 12
	texto.TextColor3 = Color3.fromRGB(255, 255, 255)
	texto.Text = ""
	texto.Parent = fundoBarra
	return preenchimento, texto
end

local preenchimentoVida, textoVida = criarBarra("Vida", 34, Color3.fromRGB(60, 15, 15), Color3.fromRGB(220, 50, 50))
local preenchimentoMana, textoMana = criarBarra("Mana", 58, Color3.fromRGB(15, 30, 70), Color3.fromRGB(60, 130, 255))

-- Barra de XP (fina, embaixo da mana).
local fundoXP = Instance.new("Frame")
fundoXP.Name = "XPFundo"
fundoXP.Size = UDim2.new(1, -16, 0, 10)
fundoXP.Position = UDim2.new(0, 8, 0, 84)
fundoXP.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
fundoXP.BorderSizePixel = 0
fundoXP.Parent = painelStatus
local cantoXP = Instance.new("UICorner")
cantoXP.CornerRadius = UDim.new(0, 5)
cantoXP.Parent = fundoXP

local preenchimentoXP = Instance.new("Frame")
preenchimentoXP.Name = "XPPreenchimento"
preenchimentoXP.Size = UDim2.new(0, 0, 1, 0)
preenchimentoXP.BackgroundColor3 = Color3.fromRGB(160, 90, 255)
preenchimentoXP.BorderSizePixel = 0
preenchimentoXP.Parent = fundoXP
local cantoPreenchimentoXP = Instance.new("UICorner")
cantoPreenchimentoXP.CornerRadius = UDim.new(0, 5)
cantoPreenchimentoXP.Parent = preenchimentoXP

-- Painel superior direito: ouro e selo de classe + raridade.
local painelDireito = Instance.new("Frame")
painelDireito.Name = "PainelDireito"
painelDireito.AnchorPoint = Vector2.new(1, 0)
painelDireito.Position = UDim2.new(1, -12, 0, 12)
painelDireito.Size = UDim2.new(0, 220, 0, 84)
painelDireito.BackgroundColor3 = Color3.fromRGB(15, 15, 24)
painelDireito.BackgroundTransparency = 0.25
painelDireito.BorderSizePixel = 0
painelDireito.Parent = gui

local cantoDireito = Instance.new("UICorner")
cantoDireito.CornerRadius = UDim.new(0, 10)
cantoDireito.Parent = painelDireito

local textoOuro = Instance.new("TextLabel")
textoOuro.Name = "TextoOuro"
textoOuro.Size = UDim2.new(1, -16, 0, 28)
textoOuro.Position = UDim2.new(0, 8, 0, 6)
textoOuro.BackgroundTransparency = 1
textoOuro.Font = Enum.Font.GothamBold
textoOuro.TextSize = 18
textoOuro.TextColor3 = Color3.fromRGB(255, 214, 90)
textoOuro.TextXAlignment = Enum.TextXAlignment.Left
textoOuro.Text = "🪙 0 ouro"
textoOuro.Parent = painelDireito

local seloClasse = Instance.new("TextLabel")
seloClasse.Name = "SeloClasse"
seloClasse.Size = UDim2.new(1, -16, 0, 24)
seloClasse.Position = UDim2.new(0, 8, 0, 36)
seloClasse.BackgroundColor3 = CORES_RARIDADE.Comum
seloClasse.Font = Enum.Font.GothamBold
seloClasse.TextSize = 15
seloClasse.TextColor3 = Color3.fromRGB(255, 255, 255)
seloClasse.Text = "Guerreiro"
seloClasse.Parent = painelDireito

local cantoSelo = Instance.new("UICorner")
cantoSelo.CornerRadius = UDim.new(0, 8)
cantoSelo.Parent = seloClasse

local textoRaridade = Instance.new("TextLabel")
textoRaridade.Name = "TextoRaridade"
textoRaridade.Size = UDim2.new(1, -16, 0, 18)
textoRaridade.Position = UDim2.new(0, 8, 0, 62)
textoRaridade.BackgroundTransparency = 1
textoRaridade.Font = Enum.Font.Gotham
textoRaridade.TextSize = 13
textoRaridade.TextColor3 = CORES_RARIDADE.Comum
textoRaridade.TextXAlignment = Enum.TextXAlignment.Left
textoRaridade.Text = "Comum"
textoRaridade.Parent = painelDireito

-- ---------------------------------------------------------------------------
-- Botoes de habilidade (1-4) na parte inferior, grandes para o celular.
-- ---------------------------------------------------------------------------
local painelHabilidades = Instance.new("Frame")
painelHabilidades.Name = "PainelHabilidades"
painelHabilidades.AnchorPoint = Vector2.new(0.5, 1)
painelHabilidades.Position = UDim2.new(0.5, 0, 1, -16)
painelHabilidades.Size = UDim2.new(0, 320, 0, 76)
painelHabilidades.BackgroundTransparency = 1
painelHabilidades.Parent = gui

local botoesHabilidade = {}
for i = 1, 4 do
	local botao = Instance.new("TextButton")
	botao.Name = "Habilidade" .. tostring(i)
	botao.Size = UDim2.new(0, 72, 0, 72)
	botao.Position = UDim2.new(0, (i - 1) * 80, 0, 0)
	botao.BackgroundColor3 = Color3.fromRGB(35, 35, 55)
	botao.BackgroundTransparency = 0.15
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 13
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.TextWrapped = true
	botao.Text = tostring(i) .. "\nHabilidade " .. tostring(i)
	botao.Parent = painelHabilidades
	local cantoBotao = Instance.new("UICorner")
	cantoBotao.CornerRadius = UDim.new(0, 12)
	cantoBotao.Parent = botao
	botoesHabilidade[i] = botao
	botao.MouseButton1Click:Connect(function()
		if _G.UsarHabilidade ~= nil then
			_G.UsarHabilidade(i)
		end
	end)
end

-- Botao da mochila (inventario), no canto inferior direito.
local botaoMochila = Instance.new("TextButton")
botaoMochila.Name = "BotaoMochila"
botaoMochila.AnchorPoint = Vector2.new(1, 1)
botaoMochila.Position = UDim2.new(1, -16, 1, -16)
botaoMochila.Size = UDim2.new(0, 64, 0, 64)
botaoMochila.BackgroundColor3 = Color3.fromRGB(35, 35, 55)
botaoMochila.BackgroundTransparency = 0.15
botaoMochila.Font = Enum.Font.GothamBold
botaoMochila.TextSize = 26
botaoMochila.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoMochila.Text = "🎒"
botaoMochila.Parent = gui

local cantoMochila = Instance.new("UICorner")
cantoMochila.CornerRadius = UDim.new(0, 14)
cantoMochila.Parent = botaoMochila

botaoMochila.MouseButton1Click:Connect(function()
	if _G.EsperarFuncaoGlobal ~= nil then
		if _G.EsperarFuncaoGlobal("AbrirInventario", 3) then
			_G.AbrirInventario()
		end
	elseif _G.AbrirInventario ~= nil then
		_G.AbrirInventario()
	end
end)

-- ---------------------------------------------------------------------------
-- Atualizacao da HUD com os dados do jogador.
-- ---------------------------------------------------------------------------
local function fracao(atual, maximo)
	if maximo == nil or maximo <= 0 then
		return 0
	end
	local valor = (atual or 0) / maximo
	if valor < 0 then
		valor = 0
	end
	if valor > 1 then
		valor = 1
	end
	return valor
end

-- XP necessario para o proximo nivel: 100 * nivel (mesma regra usada pelo
-- servidor como referencia; a barra e so visual, o servidor e a autoridade).
local function xpParaProximoNivel(nivel)
	return 100 * (nivel or 1)
end

function _G.AtualizarHUD(dados)
	if type(dados) ~= "table" then
		return
	end
	local atributos = dados.Atributos or {}
	local vida = atributos.Vida or 0
	local vidaMax = atributos.VidaMax or 100
	local mana = atributos.Mana or 0
	local manaMax = atributos.ManaMax or 50
	preenchimentoVida.Size = UDim2.new(fracao(vida, vidaMax), 0, 1, 0)
	textoVida.Text = tostring(math.floor(vida)) .. " / " .. tostring(math.floor(vidaMax))
	preenchimentoMana.Size = UDim2.new(fracao(mana, manaMax), 0, 1, 0)
	textoMana.Text = tostring(math.floor(mana)) .. " / " .. tostring(math.floor(manaMax))
	local nivel = dados.Nivel or 1
	textoNivel.Text = "Nível " .. tostring(nivel) .. "  •  Poder " .. tostring(dados.Poder or 0)
	local xpNecessario = xpParaProximoNivel(nivel)
	preenchimentoXP.Size = UDim2.new(fracao(dados.XP or 0, xpNecessario), 0, 1, 0)
	textoOuro.Text = "🪙 " .. tostring(dados.Ouro or 0) .. " ouro"
	local classe = dados.Classe or "Guerreiro"
	local raridade = dados.Raridade or "Comum"
	seloClasse.Text = classe
	seloClasse.BackgroundColor3 = CORES_RARIDADE[raridade] or CORES_RARIDADE.Comum
	textoRaridade.Text = raridade
	textoRaridade.TextColor3 = CORES_RARIDADE[raridade] or CORES_RARIDADE.Comum
	-- Nomes das habilidades nos botoes, conforme a classe atual.
	local nomes = HABILIDADES_POR_CLASSE[classe] or HABILIDADES_POR_CLASSE.Guerreiro
	for i = 1, 4 do
		botoesHabilidade[i].Text = tostring(i) .. "\n" .. (nomes[i] or ("Habilidade " .. tostring(i)))
	end
end

-- Primeira pintura com os dados que ja existirem.
if _G.DadosJogador ~= nil then
	_G.AtualizarHUD(_G.DadosJogador)
end
