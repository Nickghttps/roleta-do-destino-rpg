-- Local no Studio: ServerScriptService/Services/RerollInit.server.lua
-- O que faz: ponto de entrada dos serviços de monetização. Carrega o
-- RerollService e o CosmeticoService e chama Init() de ambos.
-- O RerollService é iniciado PRIMEIRO, para o ProcessReceipt central já
-- existir antes de os cosméticos registrarem os produtos Robux deles.
-- NÃO edite o Main.server.lua para ligar estes serviços: este script
-- separado existe justamente para não mexer nos arquivos do jogo.
-- A venda por Robux segue DESATIVADA até os IDs dos produtos serem
-- configurados (ver hidden_files/notas-monetizacao.md).

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = ServerScriptService:WaitForChild("Services")

local RerollService = require(Services:WaitForChild("RerollService"))
local CosmeticoService = require(Services:WaitForChild("CosmeticoService"))

-- Espera a pasta de remotes que o Main cria (até 60 segundos). Se ela
-- não aparecer, os serviços criam a pasta sozinhos no Init.
local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)

RerollService.Init(remotes)
CosmeticoService.Init(remotes)

print("[RerollInit] Serviços de monetização iniciados (venda por Robux desativada até configurar os IDs).")
