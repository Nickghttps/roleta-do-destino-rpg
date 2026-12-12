-- Local no Studio: ServerScriptService/Services/ConfigGraficosInit.server.lua
-- O que faz: liga o ConfigGraficosService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o ConfigGraficosService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando com o nível padrão ("Alto").

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o
-- ConfigGraficosService cria uma pasta de reserva no próprio Init.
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
local ok, ConfigGraficosService = pcall(function()
	return require(services:WaitForChild("ConfigGraficosService"))
end)
if not ok or not ConfigGraficosService then
	warn("[ConfigGraficosInit] Não foi possível carregar o ConfigGraficosService: " .. tostring(ConfigGraficosService))
	return
end

local initOk, initErro = pcall(ConfigGraficosService.Init, remotes)
if not initOk then
	warn("[ConfigGraficosInit] Falha ao iniciar o ConfigGraficosService: " .. tostring(initErro))
end
