-- Local no Studio: ServerScriptService/Services/ConfigMobileInit.server.lua
-- O que faz: liga o ConfigMobileService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o ConfigMobileService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando com a configuração padrão de
-- celular (botões 1.0x, câmera 1.0x, interface 1.0x, gráficos Médio).

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o
-- ConfigMobileService cria uma pasta de reserva no próprio Init.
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
local ok, ConfigMobileService = pcall(function()
	return require(services:WaitForChild("ConfigMobileService"))
end)
if not ok or not ConfigMobileService then
	warn("[ConfigMobileInit] Não foi possível carregar o ConfigMobileService: " .. tostring(ConfigMobileService))
	return
end

local initOk, initErro = pcall(ConfigMobileService.Init, remotes)
if not initOk then
	warn("[ConfigMobileInit] Falha ao iniciar o ConfigMobileService: " .. tostring(initErro))
end
