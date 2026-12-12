-- Local no Studio: ServerScriptService/Services/FrutaInit.server.lua
-- O que faz: liga o FrutaService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o FrutaService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando, e as frutas ficam indisponíveis.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o FrutaService
-- cria uma pasta de reserva no próprio Init, em último caso.
local remotes = nil
local tentativas = 0
while not remotes and tentativas < 300 do
	remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		task.wait(0.1)
		tentativas = tentativas + 1
	end
end

local services = ServerScriptService:WaitForChild("Services")
local ok, FrutaService = pcall(function()
	return require(services:WaitForChild("FrutaService"))
end)
if not ok or not FrutaService then
	warn("[FrutaInit] Não foi possível carregar o FrutaService: " .. tostring(FrutaService))
	return
end

local initOk, initErro = pcall(FrutaService.Init, remotes)
if not initOk then
	warn("[FrutaInit] Falha ao iniciar o FrutaService: " .. tostring(initErro))
end
