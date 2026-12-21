-- Carrega a biblioteca Rayfield
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

-- Serviços do Roblox
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local player = Players.LocalPlayer

-- Configurações do Farm A -> B
local A = Vector3.new(-3743, 18, -6409)
local B = Vector3.new(-3292, 21, 2070)
local DISTANCIA_FORA_ROTA = 150 -- Se estiver mais longe que isso de A e de B, teleporta direto para A

-- Configuração da Área do Auto Drift (Retângulo)
local P1 = Vector3.new(-1390, 10, -632)
local P2 = Vector3.new(-1118, 10, -1134)

local centroX = (P1.X + P2.X) / 2
local centroZ = (P1.Z + P2.Z) / 2
local centroY = 10
local centroCirculo = Vector3.new(centroX, centroY, centroZ)

local largura = math.abs(P1.X - P2.X)
local comprimento = math.abs(P1.Z - P2.Z)
local raioCirculo = (math.min(largura, comprimento) / 2) - 15

-- Configuração do Auto Refuel
local POS_BOMBA_ANTIGA = Vector3.new(-1467, 10, -90)
local POS_BOMBA_NOVA = Vector3.new(-1467, 11, -94)
local RAIO_PROXIMITY_BOMBA = 35
local TEMPO_ESPERA_BOMBA_ANTIGA = 5
local LIMITE_COMBUSTIVEL = 5
local TEMPO_ESPERA_REFUEL = 25
local INTERVALO_CLIQUE_UI = 3 -- Intervalo entre cada etapa da UI (suba para 5 se precisar)
local OFFSET_ESQUERDA_CARRO = 4.5 -- Distância para a esquerda do carro (lado do motorista)
local MAX_TENTATIVAS_SENTAR = 4
local TEMPO_RETORNO_POS_REFUEL = 2.5

-- Recuperacao automatica (anti-travamento)
local NOME_VEICULO = "Jillson_Stallion_Razor_C7"
local SLOT_VEICULO = "1"
local LIMITE_VOID_Y = -150 -- abaixo disso o alvo e considerado caindo no void
local INTERVALO_VIGIA = 1
local TEMPO_MAXIMO_EXCLUSIVO = 150 -- se refuel/voltar ao carro passar disso, libera tudo
local INTERVALO_TENTAR_SENTAR = 10
local INTERVALO_PEDIR_CARRO = 30
local ESPERA_ANTES_DE_PEDIR_CARRO = 8 -- o carro precisa ficar "sumido" por este tempo (segundos) antes de pedir outro (evita spawn duplicado se ele so saiu do streaming; valor meu, nao medido)
local INTERVALO_LOG_REPETIDO = 10
local TEMPO_RAMPA_ACELERACAO = 3.0 -- segundos para ir de 0 ate a velocidade configurada (evita tranco no carro)

local velocidade = 61
local destino = B
local conexaoFarm = nil
local conexaoDrift = nil
local conexaoNoclip = nil

-- Estados de controle
local autoRefuelAtivo = false
local executandoRefuel = false
local threadExclusiva = nil -- thread do refuel / voltar ao carro (guardada para poder cancelar)
local inicioExclusivo = 0
local ultimaTentativaSentar = 0
local ultimoPedidoCarro = 0
local carroRecemSpawnado = false -- true entre o spawn pedido por PEDIR_CARRO e a primeira vez que o player senta nele
local semCarroDesde = nil -- os.clock() de quando o carro sumiu (para o atraso antes de pedir spawn)
local cframeCarroSalvo = nil
local farmDesejadoAtivo = false
local driftDesejadoAtivo = false

-- Log de diagnostico (console do executor). "chave" evita repetir a mesma mensagem toda hora.
local ultimosLogs = {}
local function log(msg, chave)
	if chave then
		local agora = os.clock()
		if ultimosLogs[chave] and (agora - ultimosLogs[chave]) < INTERVALO_LOG_REPETIDO then return end
		ultimosLogs[chave] = agora
	end
	warn("[55'D Hub] " .. msg)
end

-- Funções auxiliares de veículo e personagem
local function getCarro()
	local vehiclesFolder = Workspace:FindFirstChild("Vehicles")
	if not vehiclesFolder then return nil end
	local carro = vehiclesFolder:FindFirstChild(player.Name .. "'s Vehicle_" .. SLOT_VEICULO)
	if not carro then return nil end
	if carro:IsA("Model") then
		local base = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
		if not base or base.Position.Y < LIMITE_VOID_Y then
			return nil
		end
	elseif carro:IsA("BasePart") then
		if carro.Position.Y < LIMITE_VOID_Y then
			return nil
		end
	end
	return carro
end

local function getCFrameCarro(carro)
	if not carro then return nil end
	if carro:IsA("Model") then
		if carro.PrimaryPart then
			return carro.PrimaryPart.CFrame
		end
		local base = carro:FindFirstChildWhichIsA("BasePart")
		if base then return base.CFrame end
	elseif carro:IsA("BasePart") then
		return carro.CFrame
	end
	return nil
end

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

-- Spawnar e ligar o veículo via Remotes capturados
local function PEDIR_CARRO()
	local root = getRoot()
	if not root then
		log("pedir carro: personagem sem HumanoidRootPart", "pedir_sem_root")
		return false
	end

	-- Spawna perto do player (8 studs a frente e levemente acima para nao enterrar no chao)
	local posSpawn = root.Position + (root.CFrame.LookVector * 8) + Vector3.new(0, 2, 0)
	local cfSpawn = CFrame.new(posSpawn, posSpawn + Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z))

	local ok, err = pcall(function()
		local event = ReplicatedStorage.Shared.Net.Instances["Vehicles.Spawn"]
		event:FireServer(NOME_VEICULO, cfSpawn, SLOT_VEICULO)
	end)

	if ok then
		carroRecemSpawnado = true -- FireServer nao confirma nada: so quer dizer que o envio nao deu erro
		log("spawn do carro solicitado (" .. NOME_VEICULO .. ")")
	else
		log("erro ao pedir carro: " .. tostring(err))
	end
	return ok
end

-- ATENCAO: o nome "StartStop" sugere ALTERNAR (liga/desliga). Por isso so e chamado UMA vez por carro recem-spawnado
-- (veja carroRecemSpawnado). Chamar a cada inicio de farm/sentada poderia DESLIGAR um carro que ja estava ligado.
local function ligarCarro(carro)
	carro = carro or getCarro()
	if not carro then return false end

	local ok, resposta = pcall(function()
		return ReplicatedStorage.Remotes.Vehicles.StartStop:InvokeServer(carro, "Normal")
	end)

	if ok then
		log("StartStop acionado (Normal). Resposta do servidor: " .. tostring(resposta))
	else
		log("erro ao ligar carro: " .. tostring(resposta))
	end
	return ok
end

local function estaSentadoNoCarro(carro)
	local hum = getHumanoid()
	if not hum or not hum.SeatPart then return false end
	if not carro then return true end
	return hum.SeatPart:IsDescendantOf(carro)
end

local function getTargetPart()
	local char = player.Character
	if not char then return nil end

	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		local seat = humanoid.SeatPart
		local vehicle = seat.Parent
		if vehicle:IsA("Model") then
			return vehicle.PrimaryPart or vehicle:FindFirstChildWhichIsA("BasePart") or seat
		else
			return seat
		end
	else
		return char:FindFirstChild("HumanoidRootPart")
	end
end

local function posicionarAlvo(alvo, cframeDestino)
	if not alvo then return end
	if alvo.Parent and alvo.Parent:IsA("Model") and alvo.Parent.PrimaryPart then
		alvo.Parent:SetPrimaryPartCFrame(cframeDestino)
	else
		alvo.CFrame = cframeDestino
	end
end

-- Função de Noclip (Apenas para o Player, nunca mexendo no veículo)
local function ativarNoclip()
	if conexaoNoclip then conexaoNoclip:Disconnect() end

	conexaoNoclip = RunService.Stepped:Connect(function()
		local char = player.Character
		if not char then return end

		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end)
end

local function desativarNoclip()
	if conexaoNoclip then
		conexaoNoclip:Disconnect()
		conexaoNoclip = nil
	end
end

-- Funções de controle do Farm e Drift
local function pararFarmLoop()
	desativarNoclip()
	if conexaoFarm then
		conexaoFarm:Disconnect()
		conexaoFarm = nil
	end
end

local function pararDriftLoop()
	desativarNoclip()
	if conexaoDrift then
		conexaoDrift:Disconnect()
		conexaoDrift = nil
	end
end

local function pararFarm()
	farmDesejadoAtivo = false
	pararFarmLoop()
end

local function pararDrift()
	driftDesejadoAtivo = false
	pararDriftLoop()
end

local function solicitarArea(pos)
	if not pos then return end
	pcall(function()
		if typeof(Workspace.RequestStreamAroundAsync) == "function" then
			Workspace:RequestStreamAroundAsync(pos)
		end
	end)
end

local function iniciarFarm()
	farmDesejadoAtivo = true
	driftDesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	ativarNoclip()

	local inicioRampa = os.clock()
	local target = getTargetPart()
	if target then
		local posAtual = target.Position
		if target.Parent and target.Parent:IsA("Model") and target.Parent.PrimaryPart then
			posAtual = target.Parent.PrimaryPart.Position
			target.Parent.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
			target.Parent.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
		else
			target.AssemblyLinearVelocity = Vector3.zero
			target.AssemblyAngularVelocity = Vector3.zero
		end

		local distA = (posAtual - A).Magnitude
		local distB = (posAtual - B).Magnitude

		if distA > DISTANCIA_FORA_ROTA and distB > DISTANCIA_FORA_ROTA then
			posicionarAlvo(target, CFrame.new(A + Vector3.new(0, 3, 0)))
			destino = B
		else
			destino = (distA < distB) and B or A
		end
	else
		destino = B
	end

	conexaoFarm = RunService.Heartbeat:Connect(function(dt)
		if not farmDesejadoAtivo or executandoRefuel then return end
		local target = getTargetPart()
		if not target then return end

		local modeloCarro = nil
		local parteMovimento = target
		if target.Parent and target.Parent:IsA("Model") and target.Parent.PrimaryPart then
			modeloCarro = target.Parent
			parteMovimento = modeloCarro.PrimaryPart
		end

		local posAtual = parteMovimento.Position
		if posAtual.Y < LIMITE_VOID_Y then
			-- Caiu abaixo do mapa: resgata para o ponto A e reinicia rampa suave
			log("alvo abaixo de Y=" .. LIMITE_VOID_Y .. " (void?) - resgatando para o ponto A", "void")
			parteMovimento.AssemblyLinearVelocity = Vector3.zero
			parteMovimento.AssemblyAngularVelocity = Vector3.zero
			local cfResgate = CFrame.new(A + Vector3.new(0, 3, 0))
			if modeloCarro then
				modeloCarro:SetPrimaryPartCFrame(cfResgate)
			else
				parteMovimento.CFrame = cfResgate
			end
			destino = B
			inicioRampa = os.clock()
			task.spawn(solicitarArea, A)
			return
		end

		-- Rampa de aceleracao suave (0 -> velocidade em TEMPO_RAMPA_ACELERACAO)
		local fatorRampa = math.clamp((os.clock() - inicioRampa) / TEMPO_RAMPA_ACELERACAO, 0, 1)
		local velocidadeAtual = velocidade * fatorRampa

		local alvoPlano = Vector3.new(destino.X, posAtual.Y, destino.Z)
		local falta = alvoPlano - posAtual
		local distancia = falta.Magnitude
		local passo = velocidadeAtual * dt

		if distancia <= passo and distancia > 0 then
			local novoCFrame = CFrame.new(destino.X, math.max(posAtual.Y, destino.Y), destino.Z)
			if modeloCarro then
				modeloCarro:SetPrimaryPartCFrame(novoCFrame)
				parteMovimento.AssemblyLinearVelocity = Vector3.zero
				parteMovimento.AssemblyAngularVelocity = Vector3.zero
			else
				parteMovimento.CFrame = novoCFrame
			end
			destino = (destino == B) and A or B
		elseif distancia > 0.01 then
			local direcao = falta.Unit
			local velocidadeVetorial = direcao * velocidadeAtual

			if modeloCarro then
				parteMovimento.AssemblyLinearVelocity = Vector3.new(velocidadeVetorial.X, 0, velocidadeVetorial.Z)
				parteMovimento.AssemblyAngularVelocity = Vector3.zero

				local plano = Vector3.new(direcao.X, 0, direcao.Z)
				if plano.Magnitude > 0.01 then
					parteMovimento.CFrame = CFrame.lookAt(posAtual, posAtual + plano)
				end
			else
				parteMovimento.AssemblyLinearVelocity = velocidadeVetorial
				local plano = Vector3.new(direcao.X, 0, direcao.Z)
				if plano.Magnitude > 0.01 then
					parteMovimento.CFrame = CFrame.lookAt(posAtual, posAtual + plano)
				end
			end
		end
	end)
end

local function iniciarDrift()
	driftDesejadoAtivo = true
	farmDesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	ativarNoclip()

	local angulo = 0

	conexaoDrift = RunService.Heartbeat:Connect(function(dt)
		if not driftDesejadoAtivo or executandoRefuel then return end
		local target = getTargetPart()
		if not target then return end

		local modeloCarro = nil
		local parteMovimento = target
		if target.Parent and target.Parent:IsA("Model") and target.Parent.PrimaryPart then
			modeloCarro = target.Parent
			parteMovimento = modeloCarro.PrimaryPart
		end

		local velocidadeAngular = (velocidade / raioCirculo)
		angulo = angulo + (velocidadeAngular * dt)

		local x = centroCirculo.X + math.cos(angulo) * raioCirculo
		local z = centroCirculo.Z + math.sin(angulo) * raioCirculo
		local novaPosicao = Vector3.new(x, centroY, z)

		local xFuturo = centroCirculo.X + math.cos(angulo + 0.1) * raioCirculo
		local zFuturo = centroCirculo.Z + math.sin(angulo + 0.1) * raioCirculo
		local posFutura = Vector3.new(xFuturo, centroY, zFuturo)

		local novoCFrame = CFrame.new(novaPosicao, posFutura) * CFrame.Angles(0, math.rad(180 + 45), 0)

		if modeloCarro then
			modeloCarro:SetPrimaryPartCFrame(novoCFrame)
			parteMovimento.AssemblyLinearVelocity = Vector3.zero
			parteMovimento.AssemblyAngularVelocity = Vector3.zero
		else
			parteMovimento.CFrame = novoCFrame
			parteMovimento.AssemblyLinearVelocity = Vector3.zero
		end
	end)
end

-- ===== FUNÇÕES DO AUTO REFUEL =====

local function clicarPosicaoTela(x, y)
	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
		task.wait(0.08)
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
end

local function dispararSinaisBotao(botao)
	if not botao then return false end
	local disparou = false
	if typeof(firesignal) == "function" then
		if botao:IsA("GuiButton") then
			pcall(function() firesignal(botao.MouseButton1Down); disparou = true end)
			pcall(function() firesignal(botao.MouseButton1Up); disparou = true end)
			pcall(function() firesignal(botao.MouseButton1Click); disparou = true end)
			pcall(function() firesignal(botao.Activated); disparou = true end)
		end
		for _, desc in ipairs(botao:GetDescendants()) do
			if desc:IsA("GuiButton") then
				pcall(function() firesignal(desc.MouseButton1Down); disparou = true end)
				pcall(function() firesignal(desc.MouseButton1Up); disparou = true end)
				pcall(function() firesignal(desc.MouseButton1Click); disparou = true end)
				pcall(function() firesignal(desc.Activated); disparou = true end)
			end
		end
	end
	return disparou
end

local function clicarElementoUI(uiObj, vezes, usarCliqueFisicoBackup)
	if not uiObj or not uiObj:IsA("GuiObject") then return false end
	local totalCliques = vezes or 2
	local insetTopLeft = GuiService:GetGuiInset()
	local screenGui = uiObj:FindFirstAncestorOfClass("ScreenGui")

	for i = 1, totalCliques do
		local disparouSinal = dispararSinaisBotao(uiObj)

		if (not disparouSinal) or usarCliqueFisicoBackup then
			local pos = uiObj.AbsolutePosition
			local size = uiObj.AbsoluteSize
			local x = pos.X + (size.X * 0.5)
			local y = pos.Y + (size.Y * 0.5)
			if not screenGui or not screenGui.IgnoreGuiInset then
				x = x + insetTopLeft.X
				y = y + insetTopLeft.Y
			end
			clicarPosicaoTela(x, y)
		end

		if i < totalCliques then
			task.wait(0.25)
		end
	end
	return true
end

local function clicarMaximoSlider(sliderFrame)
	if not sliderFrame or not sliderFrame:IsA("GuiObject") then return false end
	local alvo = sliderFrame:FindFirstChild("Hit") or sliderFrame:FindFirstChild("Track") or sliderFrame
	local insetTopLeft = GuiService:GetGuiInset()
	local screenGui = alvo:FindFirstAncestorOfClass("ScreenGui")

	local offsetX = (not screenGui or not screenGui.IgnoreGuiInset) and insetTopLeft.X or 0
	local offsetY = (not screenGui or not screenGui.IgnoreGuiInset) and insetTopLeft.Y or 0

	local inicioX = alvo.AbsolutePosition.X + 4 + offsetX
	local fimX = alvo.AbsolutePosition.X + alvo.AbsoluteSize.X - 2 + offsetX
	local meioY = alvo.AbsolutePosition.Y + (alvo.AbsoluteSize.Y / 2) + offsetY

	pcall(function()
		VirtualInputManager:SendMouseMoveEvent(inicioX, meioY, game)
		VirtualInputManager:SendMouseButtonEvent(inicioX, meioY, 0, true, game, 1)
		task.wait(0.06)
		VirtualInputManager:SendMouseMoveEvent(fimX, meioY, game)
		task.wait(0.08)
		VirtualInputManager:SendMouseButtonEvent(fimX, meioY, 0, false, game, 1)
		task.wait(0.15)
		clicarPosicaoTela(fimX, meioY)
	end)
	return true
end

local function apertarTecla(keyCode)
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		task.wait(0.14)
		VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
	end)
end

local function travarNaBomba(ativar)
	local root = getRoot()
	if not root then return end
	if ativar then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.Anchored = true
	else
		root.Anchored = false
	end
end

local function buscarProximityPromptsBomba()
	local prompts = {}
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			local pos = nil
			local parent = desc.Parent
			if parent and parent:IsA("BasePart") then
				pos = parent.Position
			elseif parent and parent:IsA("Attachment") then
				pos = parent.WorldPosition
			elseif parent and parent:IsA("Model") then
				local base = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart")
				if base then pos = base.Position end
			end

			if pos and (pos - POS_BOMBA_NOVA).Magnitude <= RAIO_PROXIMITY_BOMBA then
				table.insert(prompts, desc)
			end
		end
	end
	return prompts
end

local function acionarProximityBomba()
	local prompts = buscarProximityPromptsBomba()
	local prazo = os.clock() + 1.5
	while #prompts == 0 and os.clock() < prazo do
		task.wait(0.15)
		prompts = buscarProximityPromptsBomba()
	end

	for _, prompt in ipairs(prompts) do
		if prompt and prompt.Parent then
			pcall(function()
				if typeof(fireproximityprompt) == "function" then
					fireproximityprompt(prompt)
				else
					prompt:InputHoldBegin()
					task.wait((prompt.HoldDuration > 0 and math.min(prompt.HoldDuration, 0.5)) or 0.15)
					prompt:InputHoldEnd()
				end
			end)
			task.wait(0.2)
		end
	end
end

local function calcularPosicaoEsquerdaCarro(cfBase, tentativa)
	if not cfBase then return nil end
	local esquerda = -cfBase.RightVector.Unit
	local ajusteLateral = OFFSET_ESQUERDA_CARRO + ((tentativa - 1) * 0.6)
	local ajusteFrente = ((tentativa % 2 == 0) and 0.8 or 0)
	return cfBase.Position + (esquerda * ajusteLateral) + (cfBase.LookVector.Unit * ajusteFrente) + Vector3.new(0, 1.5, 0)
end

local function voltarParaCarro()
	local carro = getCarro()
	local cfAtualCarro = getCFrameCarro(carro) or cframeCarroSalvo
	local rVolta = getRoot()
	local humVolta = getHumanoid()

	if not cfAtualCarro or not rVolta then
		cframeCarroSalvo = nil
		return false
	end

	solicitarArea(cfAtualCarro.Position)
	task.wait(0.35)

	ativarNoclip()
	rVolta.Anchored = false
	rVolta.AssemblyLinearVelocity = Vector3.zero
	rVolta.AssemblyAngularVelocity = Vector3.zero

	local sentou = false
	for tentativa = 1, MAX_TENTATIVAS_SENTAR do
		carro = getCarro() or carro
		cfAtualCarro = getCFrameCarro(carro) or cfAtualCarro
		local posEsquerda = calcularPosicaoEsquerdaCarro(cfAtualCarro, tentativa)

		if posEsquerda and rVolta then
			rVolta.AssemblyLinearVelocity = Vector3.zero
			rVolta.AssemblyAngularVelocity = Vector3.zero
			rVolta.CFrame = CFrame.lookAt(posEsquerda, cfAtualCarro.Position + Vector3.new(0, 1.5, 0))
			task.wait(0.55)
		end

		apertarTecla(Enum.KeyCode.E)
		task.wait(0.75)

		if estaSentadoNoCarro(carro) then
			sentou = true
			break
		end
	end

	-- Fallback direto no assento se o prompt E não engatar após várias tentativas
	if not sentou and carro and humVolta then
		local seat = carro:FindFirstChildWhichIsA("Seat", true) or carro:FindFirstChildWhichIsA("VehicleSeat", true)
		if seat and (seat:IsA("Seat") or seat:IsA("VehicleSeat")) then
			pcall(function()
				seat:Sit(humVolta)
			end)
			task.wait(0.6)
		end
		sentou = estaSentadoNoCarro(carro)
	end

	if sentou then
		rVolta.AssemblyLinearVelocity = Vector3.zero
		rVolta.AssemblyAngularVelocity = Vector3.zero
		local targetPos = getTargetPart()
		if targetPos then
			targetPos.AssemblyLinearVelocity = Vector3.zero
			targetPos.AssemblyAngularVelocity = Vector3.zero
		end
	end

	desativarNoclip()
	cframeCarroSalvo = nil
	return sentou
end

local function executarSequenciaRefuel()
	-- Pausa os loops de movimento. farmDesejadoAtivo/driftDesejadoAtivo continuam como estao; o vigia retoma depois.
	pararFarmLoop()
	pararDriftLoop()

	-- Guarda o CFrame do carro antes de sair dele e garante que ele não seja puxado junto
	local carroAtual = getCarro()
	cframeCarroSalvo = getCFrameCarro(carroAtual)

	-- 1. Sair do carro com calma antes de qualquer teleporte para o posto
	local hum = getHumanoid()
	if hum and hum.SeatPart then
		hum.Sit = false
		hum.Jump = true
		task.wait(0.9)
	end

	-- Garante que o personagem não esteja sentado nem arrastando o veículo
	local root = getRoot()
	if root then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	task.wait(0.35)

	solicitarArea(POS_BOMBA_NOVA)
	task.wait(0.3)

	-- 2. TP suave para a posição antiga, espera 5s e depois TP para a posição nova colada na bomba
	root = getRoot()
	if root then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(POS_BOMBA_ANTIGA + Vector3.new(0, 2, 0))
	end
	solicitarArea(POS_BOMBA_ANTIGA)
	task.wait(TEMPO_ESPERA_BOMBA_ANTIGA)

	root = getRoot()
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(POS_BOMBA_NOVA)
		travarNaBomba(true)
	end
	solicitarArea(POS_BOMBA_NOVA)
	acionarProximityBomba()
	task.wait(INTERVALO_CLIQUE_UI)

	-- 3. Disparar o call da UI do bico
	local okEvento, Event = pcall(function()
		return ReplicatedStorage.Shared.Net.Instances["Fuel.Nozzle"]
	end)
	if okEvento and Event then
		pcall(function()
			firesignal(Event.OnClientEvent, "StartedUsing", "1", "Gasoline")
		end)
	else
		log("refuel: Fuel.Nozzle nao encontrado (seguindo sem esse passo)")
	end
	task.wait(INTERVALO_CLIQUE_UI)

	local playerGui = player:FindFirstChild("PlayerGui")
	if playerGui then
		-- 4. Selecionar Vehicle_Slot_1
		local slot1 = playerGui:FindFirstChild("FuelSlots")
			and playerGui.FuelSlots:FindFirstChild("Panel")
			and playerGui.FuelSlots.Panel:FindFirstChild("Content")
			and playerGui.FuelSlots.Panel.Content:FindFirstChild("Slots")
			and playerGui.FuelSlots.Panel.Content.Slots:FindFirstChild("Vehicle_Slot_1")
		clicarElementoUI(slot1, 2, false)
		task.wait(INTERVALO_CLIQUE_UI)

		-- 5. Selecionar Nitromethane
		local nitro = playerGui:FindFirstChild("FuelPump")
			and playerGui.FuelPump:FindFirstChild("Panel")
			and playerGui.FuelPump.Panel:FindFirstChild("Content")
			and playerGui.FuelPump.Panel.Content:FindFirstChild("Fuels")
			and playerGui.FuelPump.Panel.Content.Fuels:FindFirstChild("Nitromethane")
		clicarElementoUI(nitro, 1, false)
		task.wait(INTERVALO_CLIQUE_UI)

		-- 6. Slider no máximo
		local slider = playerGui:FindFirstChild("FuelPump")
			and playerGui.FuelPump:FindFirstChild("Panel")
			and playerGui.FuelPump.Panel:FindFirstChild("Content")
			and playerGui.FuelPump.Panel.Content:FindFirstChild("AmountSlider")
			and playerGui.FuelPump.Panel.Content.AmountSlider:FindFirstChild("Slider")
		clicarMaximoSlider(slider)
		task.wait(INTERVALO_CLIQUE_UI)

		-- 7. Clicar em StartRefueling e aguardar 25s
		local startBtn = playerGui:FindFirstChild("FuelPump")
			and playerGui.FuelPump:FindFirstChild("Panel")
			and playerGui.FuelPump.Panel:FindFirstChild("Content")
			and playerGui.FuelPump.Panel.Content:FindFirstChild("StartRefueling")
		clicarElementoUI(startBtn, 2, true)
		task.wait(TEMPO_ESPERA_REFUEL)

		-- 8. Fechar FuelPump
		local closePump = playerGui:FindFirstChild("FuelPump")
			and playerGui.FuelPump:FindFirstChild("Panel")
			and (playerGui.FuelPump.Panel:FindFirstChild("Close")
				or (playerGui.FuelPump.Panel:FindFirstChild("Content") and playerGui.FuelPump.Panel.Content:FindFirstChild("Close")))
		clicarElementoUI(closePump, 2, false)
		task.wait(INTERVALO_CLIQUE_UI)

		-- 9. Fechar FuelSlots
		local closeSlots = playerGui:FindFirstChild("FuelSlots")
			and playerGui.FuelSlots:FindFirstChild("Panel")
			and (playerGui.FuelSlots.Panel:FindFirstChild("Close")
				or (playerGui.FuelSlots.Panel:FindFirstChild("Content") and playerGui.FuelSlots.Panel.Content:FindFirstChild("Close")))
		clicarElementoUI(closeSlots, 2, false)
		task.wait(INTERVALO_CLIQUE_UI)
	end

	-- Destrava o personagem antes de voltar para o carro
	travarNaBomba(false)
	task.wait(0.25)

	-- 10. Vai até a posição salva à esquerda do carro e tenta entrar como motorista com verificação
	local sentouNoCarro = voltarParaCarro()
	if not sentouNoCarro then
		log("refuel: nao conseguiu sentar no carro (o vigia tenta de novo)")
	end

	-- Pequena estabilizacao logo apos o reabastecimento antes de retomar movimento pesado
	task.wait(TEMPO_RETORNO_POS_REFUEL)

	-- 11. A retomada do Farm/Drift e feita pelo VIGIA (abaixo), pelo estado desejado do menu.
end

-- ===== EXECUCAO EXCLUSIVA (refuel / voltar ao carro) =====
-- Apenas uma dessas acoes roda por vez, protegida por pcall: se der erro ou travar, o estado e SEMPRE liberado.

local function limparEstadoExclusivo()
	travarNaBomba(false)
	desativarNoclip()
	cframeCarroSalvo = nil
	threadExclusiva = nil
	executandoRefuel = false
end

local function cancelarExclusivo()
	if threadExclusiva then
		pcall(task.cancel, threadExclusiva)
	end
	limparEstadoExclusivo()
end

local function rodarExclusivo(nome, funcao)
	if executandoRefuel then return end
	executandoRefuel = true
	inicioExclusivo = os.clock()
	log(nome .. ": iniciando")

	local thread = task.spawn(function()
		local ok, erro = pcall(funcao)
		if not ok then
			log(nome .. ": ERRO -> " .. tostring(erro))
		end
		limparEstadoExclusivo()
		log(nome .. ": terminou")
	end)
	if executandoRefuel then
		threadExclusiva = thread
	end
end

local function iniciarRefuel()
	rodarExclusivo("refuel", executarSequenciaRefuel)
end

-- Monitoramento continuo do combustivel (mantem ativo mesmo se o carro sumir temporariamente para nao travar em AFK)
task.spawn(function()
	while true do
		task.wait(1)
		if autoRefuelAtivo and not executandoRefuel then
			local ok, precisa = pcall(function()
				local carro = getCarro()
				local fuelObj = carro and carro:FindFirstChild("Fuel")
				return fuelObj ~= nil and typeof(fuelObj.Value) == "number" and fuelObj.Value < LIMITE_COMBUSTIVEL
			end)
			if ok and precisa then
				iniciarRefuel()
			end
		end
	end
end)

-- ===== VIGIA =====
-- Farm/Drift LIGADO no menu e o "estado desejado". O vigia confere a cada segundo e religa sozinho
-- (respawn, erro, falha ao sentar...) em vez de depender de um unico caminho que podia falhar.

local function personagemVivo()
	local hum = getHumanoid()
	return hum ~= nil and hum.Health > 0 and getRoot() ~= nil
end

local function sentadoNoMeuCarro()
	local carro = getCarro()
	local hum = getHumanoid()
	return carro ~= nil and hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(carro)
end

task.spawn(function()
	while true do
		task.wait(INTERVALO_VIGIA)
		local ok, erro = pcall(function()
			if executandoRefuel then
				if (os.clock() - inicioExclusivo) > TEMPO_MAXIMO_EXCLUSIVO then
					log("acao travada por mais de " .. TEMPO_MAXIMO_EXCLUSIVO .. "s - cancelando e liberando o farm")
					cancelarExclusivo()
				end
				return
			end

			local querFarm = farmDesejadoAtivo and not conexaoFarm
			local querDrift = driftDesejadoAtivo and not conexaoDrift
			if not (querFarm or querDrift) then
				semCarroDesde = nil
				return
			end
			if not personagemVivo() then
				semCarroDesde = nil
				return
			end

			if sentadoNoMeuCarro() then
				semCarroDesde = nil
				if carroRecemSpawnado then
					carroRecemSpawnado = false
					task.spawn(ligarCarro, getCarro()) -- sem bloquear: InvokeServer pode demorar
				end
				log("religando " .. (querFarm and "farm" or "drift"))
				if querFarm then
					iniciarFarm()
				else
					iniciarDrift()
				end
				return
			end

			local agora = os.clock()
			if getCarro() then
				semCarroDesde = nil
				if (agora - ultimaTentativaSentar) >= INTERVALO_TENTAR_SENTAR then
					ultimaTentativaSentar = agora
					rodarExclusivo("voltar ao carro", voltarParaCarro)
				end
			else
				semCarroDesde = semCarroDesde or agora
				log("carro nao encontrado (esperado: Workspace.Vehicles['" .. player.Name .. "'s Vehicle_" .. SLOT_VEICULO .. "'])", "semcarro")
				if PEDIR_CARRO
					and (agora - semCarroDesde) >= ESPERA_ANTES_DE_PEDIR_CARRO
					and (agora - ultimoPedidoCarro) >= INTERVALO_PEDIR_CARRO then
					ultimoPedidoCarro = agora
					pcall(PEDIR_CARRO)
				end
			end
		end)
		if not ok then
			log("erro no vigia: " .. tostring(erro))
		end
	end
end)

-- Ao respawnar: cancela qualquer refuel em andamento e para os loops.
-- O estado desejado (toggles do menu) e mantido; o VIGIA religa o Farm/Drift quando o player estiver sentado no carro.
local function lidarComRespawn()
	log("respawn detectado")
	cancelarExclusivo()
	pararFarmLoop()
	pararDriftLoop()
end

player.CharacterAdded:Connect(lidarComRespawn)

-- ===== INTERFACE RAYFIELD =====

local window = Rayfield:CreateWindow({
	name = "55'D Hub",
	subtitle = "Farmer",
	sidebarLayout = true,
})

-- ABA 1: FARMING
local tabFarm = window:CreateTab({ name = "Admin", icon = 4483362458 })

tabFarm:CreateToggle({
	name = "Farm (Carro/Pé)",
	CurrentValue = false,
	Flag = "FarmToggle",
	Callback = function(Value)
		if Value then
			iniciarFarm()
		else
			pararFarm()
		end
	end,
})

tabFarm:CreateSlider({
	name = "Velocidade",
	Range = {10, 200},
	Increment = 1,
	Suffix = " Studs/s",
	CurrentValue = 61,
	Flag = "VelocidadeSlider",
	Callback = function(Value)
		velocidade = Value
	end,
})

tabFarm:CreateToggle({
	name = "Auto Drift (Círculo)",
	CurrentValue = false,
	Flag = "DriftToggle",
	Callback = function(Value)
		if Value then
			iniciarDrift()
		else
			pararDrift()
		end
	end,
})

tabFarm:CreateToggle({
	name = "Auto Refuel (< 5L)",
	CurrentValue = false,
	Flag = "AutoRefuelToggle",
	Callback = function(Value)
		autoRefuelAtivo = Value
	end,
})

-- ABA 2: CRÉDITOS
local tabCreditos = window:CreateTab({ name = "Créditos", icon = 4483362458 })

-- Rayfield Gen 2: CreateSection recebe uma tabela e o texto usa CreateText (name/text).
-- CreateParagraph/Title/Content e da versao antiga (2022) e nao existe na Gen 2.
-- Em pcall para que um erro de UI nunca derrube o resto do script.
local okCreditos, erroCreditos = pcall(function()
	tabCreditos:CreateSection({ name = "Equipe" })

	tabCreditos:CreateText({
		name = "55'D Hub",
		text = "Criado por: Você",
	})

	tabCreditos:CreateText({
		name = "Colaboradores",
		text = "Claude & Grok AI",
	})

	tabCreditos:CreateSection({ name = "Agradecimentos" })

	tabCreditos:CreateText({
		name = "Gemini (Google)",
		text = "Responsável por fazer a grande maioria da estrutura e desenvolvimento do código!",
	})
end)
if not okCreditos then
	log("erro ao montar a aba Creditos: " .. tostring(erroCreditos))
end
