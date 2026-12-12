-- Local no Studio: ServerScriptService/Services/PasseInit.server.lua
-- O que faz: ponto de entrada do Passe de Batalha. Carrega o PasseService
-- e chama Init(). Não edite o Main.server.lua para ligar este serviço:
-- este script separado existe justamente para não mexer nos arquivos
-- do jogo. O passe premium segue DESATIVADO até o ID do produto ser
-- configurado (ver hidden_files/notas-monetizacao.md).

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = ServerScriptService:WaitForChild("Services")

local PasseService = require(Services:WaitForChild("PasseService"))

-- Espera a pasta de remotes que o Main cria (até 60 segundos). Se ela
-- não aparecer, o serviço cria a pasta sozinho no Init.
local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)

PasseService.Init(remotes)

print("[PasseInit] Passe de Batalha iniciado (premium desativado até configurar o ID).")
