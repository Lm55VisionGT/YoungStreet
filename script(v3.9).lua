-- Carrega a biblioteca Rayfield
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

-- Serviços do Roblox
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local player = Players.LocalPlayer

-- Configurações do Farm A -> B
local A = Vector3.new(-3938, 21, -3144)
local B = Vector3.new(-9884, 21, -6172)
local DISTANCIA_FORA_ROTA = 60 -- mais longe que isso da linha A-B: teleporta para A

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
local POS_BOMBA_ANTIGA = Vector3.new(-3846, 21, -3186) -- um pouco afastada da bomba (streaming + margem)
local POS_BOMBA_NOVA = Vector3.new(-3848, 22, -3183) -- colada na bomba
local NUMERO_BOMBA = "7" -- id da bomba enviado em "Fuel.Nozzle" (muda junto com o posto)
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
-- Conducao suave (V1, V2 e Milhas). Valores meus, ainda nao calibrados no jogo.
local ACELERACAO = 130 -- studs/s^2 (0 -> 397 em ~3s)
local DESACELERACAO = 180 -- studs/s^2 (397 -> 0 em ~2.2s, ~440 studs)
local VEL_MINIMA_CHEGADA = 8 -- studs/s no finalzinho antes da ponta
local DISTANCIA_CHEGADA = 4 -- studs: considera que chegou na ponta
local TEMPO_GIRO_180 = 1.6 -- segundos para virar 180 graus parado
local ANGULO_MINIMO_GIRO = math.rad(20) -- acima disso (e devagar) faz o giro suave em vez de virar na hora
local VELOCIDADE_MILHAS_PADRAO = 397 -- medido pelo usuario: ~1 milha a cada 0.75s

-- Auto Delivery (Food Delivery). Nomes dos remotes vem das capturas do Cobalt do usuario.
local DELIVERY_JOB = "Food Delivery"
local DELIVERY_ESPERA_ENTREGA = 15 -- s entre coletar e entregar (jogo exige 20, medido pelo usuario; +1 de margem)
local DELIVERY_ESPERA_COLETA = 15 -- s entre entregar e poder coletar de novo (jogo exige 20; +1 de margem)
local DELIVERY_ESPERA_ITEM = 2 -- s extras esperando o item aparecer na mochila depois do sinal de destino
local DELIVERY_ESPERA_DESTINO = 8 -- s esperando o destino quando ja esta com o pedido
local DELIVERY_TEMPO_RESPOSTA = 4 -- s esperando o jogo responder depois de acionar o prompt
local DELIVERY_TENTATIVAS = 6
local DELIVERY_INTERVALO_JOB = 30 -- minimo entre dois pedidos de entrar no job
local DELIVERY_RAIO_PROMPT = 20 -- studs: procura o ProximityPrompt em volta do ponto
local DELIVERY_ALTURA = 3 -- studs acima do ponto ao teleportar
local DELIVERY_ESPERA_STREAMING = 1.5 -- s para o mapa carregar depois do teleporte

-- Farm V2 (aereo). NENHUM destes valores foi calibrado no jogo: ajuste conforme o teste.
local V2_ALTURA_PADRAO = 10 -- studs entre o centro do carro e o chao (o slider "Altura V2" muda isso em jogo)
local V2_FOLGA_POUSO = 3 -- mesma folga que o script ja usava ao colocar o carro no ponto A
local V2_VEL_VERTICAL_MAX = 25 -- studs/s: limite de subida/descida
local V2_GANHO_ALTURA = 4 -- ganho proporcional do controle de altura (1/s)
local V2_RAIO_RAYCAST = 400 -- quantos studs para baixo procurar o chao
local V2_TETO_Y = 200 -- Y absoluto maximo (rede de seguranca contra subir sem parar); chute meu

-- Deteccao de travamento / carro quebrado (valores meus, nao medidos)
local TEMPO_SEM_PROGRESSO = 12 -- segundos com o farm ligado e o carro sem sair do lugar (a rampa de 3s ja esta incluida)
local PROGRESSO_MINIMO = 0.25 -- fracao da distancia esperada que ainda conta como "andou"
local JANELA_TRAVAMENTOS = 180 -- 2 travamentos dentro disso = carro provavelmente quebrado
local JANELA_RESGATES = 90 -- RESGATES_PARA_ESCALAR quedas no void dentro disso = escalar
local RESGATES_PARA_ESCALAR = 3
local INTERVALO_ESCALADA = 90 -- minimo entre duas tentativas de trocar o carro
-- DESCONHECIDO: remote/funcao do jogo que guarda/remove o carro atual. Se existir, coloque aqui uma function() ... end
local DESCARTAR_CARRO = nil

-- Versao (aparece no console, no arquivo de log e na aba Creditos). Mude AQUI a cada alteracao do script.
local VERSAO = "v3.9"

-- Caixa-preta e arquivo de log
local GRAVADOR_JANELA = 180 -- segundos de historico guardados em memoria
local GRAVADOR_LINHAS_CONSOLE = 60 -- quantas linhas do historico vao para o console em cada despejo (o arquivo recebe tudo)
local INTERVALO_DESPEJO = 30 -- minimo entre dois despejos
local ARQUIVO_LOG = "gtplus-hub_log.txt" -- precisa de appendfile no executor; sem ele, so console
local ARQUIVO_MAX_LINHAS = 3000 -- limite por sessao, para o arquivo nao crescer sem fim

local velocidade = 61
local destino = B
local conexaoFarm = nil
local conexaoDrift = nil
local conexaoNoclip = nil

-- Estados de controle
local autoRefuelAtivo = false
local antiAfkAtivo = false
local conexaoAntiAfk = nil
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
local farmV2DesejadoAtivo = false
local conexaoFarmV2 = nil
local alturaV2 = V2_ALTURA_PADRAO
local modoMilhas = false -- V1 rodando na velocidade de milhas (Auto Miles)
local velocidadeMilhas = VELOCIDADE_MILHAS_PADRAO
local rota = { vel = 0, giro = nil } -- velocidade atual e giro em andamento (compartilhado por V1 e V2)
local delivery = {
	desejado = false, id = 0, estado = "parado",
	pickup = nil, entrega = nil, -- { ponto = Instance?, pos = Vector3 }
	recebidos = { pickup = 0, entrega = 0 },
	limpos = { pickup = 0, entrega = 0 },
	horaColeta = nil, horaEntrega = nil, entregas = 0, ultimoJob = -math.huge,
	item = nil, usaItem = false, -- item do pedido na mochila (usaItem = o jogo ja mostrou que usa a mochila)
}
local ultimoYAlvoV2 = nil -- ultimo Y alvo conhecido (usado se o raycast nao achar chao)
local resgatesRecentes = {}
local travamentosRecentes = {}
local ultimaEscalada = -math.huge
local progresso = { pos = nil, t = 0, ultimoAndar = 0, conexao = nil }

-- ===== LOG, ARQUIVO E CAIXA-PRETA =====
-- Tudo que o script avisa vai para: console (warn), arquivo (se o executor tiver appendfile) e caixa-preta.
-- A caixa-preta guarda os ultimos GRAVADOR_JANELA segundos (1 amostra por segundo + eventos) e e despejada
-- quando algo da errado, para mostrar COMO o problema comecou e nao so o final.

local caixaPreta = {}
local linhasNoArquivo = 0
local ultimoDespejo = -math.huge

local function escreverArquivo(texto)
	if typeof(appendfile) ~= "function" then return end
	if linhasNoArquivo >= ARQUIVO_MAX_LINHAS then return end
	linhasNoArquivo += 1
	if linhasNoArquivo == ARQUIVO_MAX_LINHAS then
		texto = texto .. "\n(limite de linhas da sessao atingido - o arquivo para aqui)"
	end
	pcall(appendfile, ARQUIVO_LOG, texto .. "\n")
end

-- Pura: guarda a linha e descarta o que ficou mais velho que "janela" segundos
local function guardarNaCaixaPreta(buffer, t, linha, janela)
	table.insert(buffer, { t = t, linha = linha })
	while #buffer > 0 and (t - buffer[1].t) > janela do
		table.remove(buffer, 1)
	end
end

local function fmtNum(valor, formato)
	return valor ~= nil and string.format(formato, valor) or "?"
end

-- Pura: transforma uma amostra em uma linha de texto (campo ausente vira "?")
local function formatarAmostra(a)
	local pos = a.pos and string.format("(%.0f,%.0f,%.0f)", a.pos.X, a.pos.Y, a.pos.Z) or "(sem-carro)"
	return string.format("%s AMOSTRA modo=%s refuel=%s sentado=%s carro=%s pos=%s vel=%s slider=%s dest=%s comb=%s hp=%s mem=%s altV2=%s",
		a.hora, a.modo, tostring(a.refuel), tostring(a.sentado), tostring(a.carro), pos,
		fmtNum(a.vel, "%.1f"), tostring(a.slider), tostring(a.destino), fmtNum(a.combustivel, "%.1f"),
		fmtNum(a.vida, "%.0f"), fmtNum(a.memoria, "%.0fMB"), tostring(a.altura))
end

-- Log de diagnostico. "chave" evita repetir a mesma mensagem toda hora.
local ultimosLogs = {}
local function log(msg, chave)
	if chave then
		local agora = os.clock()
		if ultimosLogs[chave] and (agora - ultimosLogs[chave]) < INTERVALO_LOG_REPETIDO then return end
		ultimosLogs[chave] = agora
	end
	warn("[GT+ Hub " .. VERSAO .. "] " .. msg)
	local hora = os.date("%H:%M:%S")
	escreverArquivo(hora .. " " .. msg)
	guardarNaCaixaPreta(caixaPreta, os.clock(), hora .. " EVENTO " .. msg, GRAVADOR_JANELA)
end

-- Imprime o historico guardado (console: so o final; arquivo: tudo). Limitado por INTERVALO_DESPEJO.
local function despejarCaixaPreta(motivo)
	local agora = os.clock()
	if (agora - ultimoDespejo) < INTERVALO_DESPEJO then return end
	ultimoDespejo = agora

	local total = #caixaPreta
	local primeiroNoConsole = math.max(1, total - GRAVADOR_LINHAS_CONSOLE + 1)
	local prefixo = "[GT+ Hub " .. VERSAO .. "] "
	local cabecalho = string.format("CAIXA-PRETA (%s): %d registros dos ultimos %ds",
		motivo, total, GRAVADOR_JANELA)

	warn(prefixo .. cabecalho)
	escreverArquivo(os.date("%H:%M:%S") .. " " .. cabecalho)
	for i = 1, total do
		local linha = caixaPreta[i].linha
		if i >= primeiroNoConsole then
			warn(prefixo .. "BB " .. linha)
		end
		escreverArquivo("BB " .. linha)
	end
	warn(prefixo .. "CAIXA-PRETA: fim")
	escreverArquivo("CAIXA-PRETA: fim")
end

escreverArquivo("===== sessao " .. VERSAO .. " iniciada em " .. os.date("%Y-%m-%d %H:%M:%S") .. " =====")
log("iniciado. Gravador: " .. ((typeof(appendfile) == "function") and ("arquivo '" .. ARQUIVO_LOG .. "' ativo") or "appendfile indisponivel (so console)"))
-- ===== FIM CAIXA-PRETA =====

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

-- Retorna o modelo do MEU carro se o player estiver sentado nele (nao filtra void: precisa funcionar no resgate)
local function getCarroDoPlayerSentado()
	local hum = getHumanoid()
	local seat = hum and hum.SeatPart
	if not seat then return nil end
	return seat:FindFirstAncestor(player.Name .. "'s Vehicle_" .. SLOT_VEICULO)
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

local function pararFarmV2Loop()
	desativarNoclip()
	if conexaoFarmV2 then
		conexaoFarmV2:Disconnect()
		conexaoFarmV2 = nil
	end
end

local function pararFarmV2()
	farmV2DesejadoAtivo = false
	pararFarmV2Loop()
end

local function pararDelivery()
	if not delivery.desejado then return end
	delivery.desejado = false
	delivery.id += 1 -- a thread antiga percebe e sai
	delivery.estado = "parado"
end

local function solicitarArea(pos)
	if not pos then return end
	pcall(function()
		if typeof(Workspace.RequestStreamAroundAsync) == "function" then
			Workspace:RequestStreamAroundAsync(pos)
		end
	end)
end

-- ===== DIAGNOSTICO E ESCALADA (carro quebrado / caindo no void) =====

local function getCarroBruto()
	local pasta = Workspace:FindFirstChild("Vehicles")
	return pasta and pasta:FindFirstChild(player.Name .. "'s Vehicle_" .. SLOT_VEICULO) or nil
end

-- Despeja no console o estado do carro. Nao interpreta nada: serve para eu ver o que mudou quando algo quebra.
local function diagnosticarCarro(carro)
	carro = carro or getCarroBruto()
	if not carro then
		log("diagnostico: nao ha modelo do carro em Workspace.Vehicles")
		return
	end

	local parte = nil
	if carro:IsA("Model") then
		parte = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
	elseif carro:IsA("BasePart") then
		parte = carro
	end

	local totalPartes, partesComWheel = 0, 0
	for _, d in ipairs(carro:GetDescendants()) do
		if d:IsA("BasePart") then
			totalPartes += 1
			if string.find(string.lower(d.Name), "wheel", 1, true) then
				partesComWheel += 1
			end
		end
	end

	local pos = parte and parte.Position or Vector3.zero
	log(string.format("diagnostico: carro=%s primaryPart=%s ancorada=%s partes=%d partes_com_'wheel'_no_nome=%d pos=(%.0f, %.0f, %.0f)",
		carro.Name, tostring(carro:IsA("Model") and carro.PrimaryPart and carro.PrimaryPart.Name or "nenhuma"),
		tostring(parte and parte.Anchored), totalPartes, partesComWheel, pos.X, pos.Y, pos.Z))

	local atributos = {}
	for chave, valor in pairs(carro:GetAttributes()) do
		if #atributos < 25 then
			table.insert(atributos, chave .. "=" .. tostring(valor))
		end
	end
	log("diagnostico: atributos do carro: " .. (#atributos > 0 and table.concat(atributos, ", ") or "(nenhum)"))

	local filhos = {}
	for _, filho in ipairs(carro:GetChildren()) do
		if #filhos < 30 then
			table.insert(filhos, filho.Name .. ":" .. filho.ClassName)
		end
	end
	log("diagnostico: filhos diretos do carro: " .. table.concat(filhos, ", "))
end

-- Ultimo recurso quando o carro parece quebrado: diagnostico + tenta trocar por um carro novo.
-- NAO VERIFICADO: se o servidor substitui o carro antigo quando Vehicles.Spawn e chamado com um carro ja existente.
local function escalarCarroQuebrado(motivo)
	local agora = os.clock()
	if (agora - ultimaEscalada) < INTERVALO_ESCALADA then return end
	ultimaEscalada = agora

	log("carro possivelmente quebrado (" .. motivo .. ") - diagnostico e tentativa de trocar por um novo")
	despejarCaixaPreta("carro quebrado: " .. motivo)
	task.spawn(function()
		diagnosticarCarro(getCarroDoPlayerSentado() or getCarroBruto())
		if DESCARTAR_CARRO then
			pcall(DESCARTAR_CARRO)
			task.wait(2)
		end
		PEDIR_CARRO()
	end)
end

-- Chamado a cada resgate do void (V1 e V2). Registra onde caiu e escala se for repetitivo.
local function registrarResgate(pos, modo)
	local agora = os.clock()
	local recentes = {}
	for _, t in ipairs(resgatesRecentes) do
		if (agora - t) <= JANELA_RESGATES then
			table.insert(recentes, t)
		end
	end
	table.insert(recentes, agora)
	resgatesRecentes = recentes

	log(string.format("Farm %s: abaixo de Y=%d (void?) em X=%.0f Z=%.0f - resgatando para o ponto A (%d na janela de %ds)",
		modo, LIMITE_VOID_Y, pos.X, pos.Z, #recentes, JANELA_RESGATES), "resgate")
	despejarCaixaPreta("queda no void")

	if #recentes >= RESGATES_PARA_ESCALAR then
		escalarCarroQuebrado("quedas repetidas no void")
	end
end

-- ===== DECISAO DE INICIO/RETOMADA DA ROTA (funcoes puras, sem Roblox) =====
local function distanciaHorizontal(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Distancia horizontal de um ponto ao SEGMENTO A-B (nao so as pontas)
local function distanciaAoSegmentoHorizontal(p, a, b)
	local abx, abz = b.X - a.X, b.Z - a.Z
	local apx, apz = p.X - a.X, p.Z - a.Z
	local comprimento2 = abx * abx + abz * abz
	local t = 0
	if comprimento2 > 0 then
		t = math.clamp((apx * abx + apz * abz) / comprimento2, 0, 1)
	end
	local fx, fz = abx * t - apx, abz * t - apz
	return math.sqrt(fx * fx + fz * fz)
end

-- Retorna (foraDaRota, destino).
--  * fora da rota (mais longe que DISTANCIA_FORA_ROTA do segmento A-B): teleporta para A e vai para B
--  * perto de uma ponta: vai para a outra ponta (igual ao comportamento antigo)
--  * no meio da rota: CONTINUA de onde esta, rumo ao destino que ja estava em andamento (sem teleporte)
local function decidirInicioRota(pos, destinoAtual)
	if distanciaAoSegmentoHorizontal(pos, A, B) > DISTANCIA_FORA_ROTA then
		return true, B
	end
	local distA = distanciaHorizontal(pos, A)
	local distB = distanciaHorizontal(pos, B)
	if distA <= DISTANCIA_FORA_ROTA or distB <= DISTANCIA_FORA_ROTA then
		return false, (distA < distB) and B or A
	end
	return false, destinoAtual
end

-- ===== CONDUCAO SUAVE (V1, V2 e Milhas) =====

-- Pura: segue a LINHA origem->destino, acelera, e freia antes da ponta.
-- Retorna: velocidade, direcaoX, direcaoZ, chegou
local function planejarPasso(px, pz, ox, oz, dx, dz, velAtual, velMax, dt)
	local lx, lz = dx - ox, dz - oz
	local comprimento = math.sqrt(lx * lx + lz * lz)
	local ux, uz = lx / comprimento, lz / comprimento
	local percorrido = (px - ox) * ux + (pz - oz) * uz
	local restante = comprimento - percorrido
	if restante <= DISTANCIA_CHEGADA then
		return 0, ux, uz, true
	end

	local limiteFreio = math.sqrt(2 * DESACELERACAO * (restante - DISTANCIA_CHEGADA))
	local alvo = math.min(velMax, math.max(VEL_MINIMA_CHEGADA, limiteFreio))
	local vel
	if alvo > velAtual then
		vel = math.min(alvo, velAtual + ACELERACAO * dt)
	else
		vel = math.max(alvo, velAtual - DESACELERACAO * 1.5 * dt)
	end

	-- Mira um ponto NA LINHA um pouco a frente: se o carro saiu um pouco, volta para a linha em vez de cortar em diagonal
	local frente = math.clamp(percorrido + math.max(40, vel * 0.5), 0, comprimento)
	local mx, mz = ox + ux * frente - px, oz + uz * frente - pz
	local m = math.sqrt(mx * mx + mz * mz)
	if m < 0.001 then
		return vel, ux, uz, false
	end
	return vel, mx / m, mz / m, false
end

-- Pura: angulo (radianos, com sinal) em torno de Y para girar a direcao "de" ate "para"
local function anguloYaw(deX, deZ, paraX, paraZ)
	return math.atan2(deZ * paraX - deX * paraZ, deX * paraX + deZ * paraZ)
end

local function reiniciarRota()
	rota.vel = 0
	rota.giro = nil
end

-- CFrame no ponto A ja apontando para B (evita o carro nascer virado para o lado errado)
local function cframeInicioRota(altura)
	local origem = A + Vector3.new(0, altura, 0)
	return CFrame.lookAt(origem, Vector3.new(B.X, origem.Y, B.Z))
end

-- Zera a velocidade de TODAS as pecas do modelo (inclusive rodas)
local function zerarVelocidades(modelo)
	for _, d in ipairs(modelo:GetDescendants()) do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

-- Um frame de direcao. "modelo" pode ser nil (so a peca). "vy" = velocidade vertical (0 no chao).
local function conduzir(modelo, parte, velMax, vy, dt)
	-- Giro em andamento: parado, gira o modelo INTEIRO (PivotTo) para as rodas acompanharem
	local giro = rota.giro
	if giro then
		giro.t += dt
		local f = math.clamp(giro.t / giro.duracao, 0, 1)
		f = f * f * (3 - 2 * f) -- comeca e termina devagar
		local cf = CFrame.new(giro.posicao) * CFrame.Angles(0, giro.angulo * f, 0) * giro.rotacao
		if modelo then
			modelo:PivotTo(cf)
		else
			parte.CFrame = cf
		end
		parte.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
		parte.AssemblyAngularVelocity = Vector3.zero
		if giro.t >= giro.duracao then
			rota.giro = nil
		end
		return
	end

	local pos = parte.Position
	local origem = (destino == B) and A or B
	local vel, dirX, dirZ, chegou = planejarPasso(pos.X, pos.Z, origem.X, origem.Z, destino.X, destino.Z, rota.vel, velMax, dt)

	if chegou then
		rota.vel = 0
		parte.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
		parte.AssemblyAngularVelocity = Vector3.zero
		destino = origem -- volta pela mesma linha (o giro suave comeca no proximo frame)
		return
	end

	local olhar = parte.CFrame.LookVector
	local angulo = anguloYaw(olhar.X, olhar.Z, dirX, dirZ)
	if math.abs(angulo) > ANGULO_MINIMO_GIRO and rota.vel <= 20 then
		rota.vel = 0
		if modelo then zerarVelocidades(modelo) end
		local pivo = modelo and modelo:GetPivot() or parte.CFrame
		rota.giro = {
			t = 0,
			duracao = math.max(0.3, math.abs(angulo) / math.pi * TEMPO_GIRO_180),
			angulo = angulo,
			posicao = pivo.Position,
			rotacao = pivo.Rotation,
		}
		return
	end

	rota.vel = vel
	parte.AssemblyLinearVelocity = Vector3.new(dirX * vel, vy, dirZ * vel)
	parte.AssemblyAngularVelocity = Vector3.zero
	parte.CFrame = CFrame.lookAt(pos, pos + Vector3.new(dirX, 0, dirZ))
end

local function iniciarFarm()
	pararDelivery()
	farmDesejadoAtivo = true
	driftDesejadoAtivo = false
	farmV2DesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()
	ativarNoclip()

	reiniciarRota()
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

		local foraDaRota, novoDestino = decidirInicioRota(posAtual, destino)
		if foraDaRota then
			log("Farm V1: fora da rota - posicionando no ponto A")
			posicionarAlvo(target, cframeInicioRota(3))
		else
			log("Farm V1: retomando de onde o carro esta (sem teleporte)")
		end
		destino = novoDestino
	else
		destino = B
	end

	conexaoFarm = RunService.Heartbeat:Connect(function(dt)
		if not farmDesejadoAtivo or executandoRefuel then return end
		local target = getTargetPart()
		if not target then
			log("Farm V1: sem alvo para mover (personagem/carro indisponivel)", "v1_sem_alvo")
			return
		end

		local modeloCarro = nil
		local parteMovimento = target
		if target.Parent and target.Parent:IsA("Model") and target.Parent.PrimaryPart then
			modeloCarro = target.Parent
			parteMovimento = modeloCarro.PrimaryPart
		end

		local posAtual = parteMovimento.Position
		if posAtual.Y < LIMITE_VOID_Y then
			-- Caiu abaixo do mapa: resgata para o ponto A e reinicia rampa suave
			registrarResgate(posAtual, "V1")
			parteMovimento.AssemblyLinearVelocity = Vector3.zero
			parteMovimento.AssemblyAngularVelocity = Vector3.zero
			local cfResgate = cframeInicioRota(3)
			if modeloCarro then
				modeloCarro:SetPrimaryPartCFrame(cfResgate)
			else
				parteMovimento.CFrame = cfResgate
			end
			destino = B
			reiniciarRota()
			task.spawn(solicitarArea, A)
			return
		end

		local velMax = modoMilhas and velocidadeMilhas or velocidade
		conduzir(modeloCarro, parteMovimento, velMax, 0, dt)
	end)
end

local function iniciarDrift()
	pararDelivery()
	driftDesejadoAtivo = true
	farmDesejadoAtivo = false
	farmV2DesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()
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

-- ===== FARM V2 (AEREO) =====
-- Mesma rota A <-> B do V1, mas com o carro SUSPENSO "alturaV2" studs acima do chao (segue o relevo por raycast).
-- Medido pelo usuario: no ar nao soma milhas, e o drive to earn paga igual na mesma faixa de velocidade.

-- Controle de altura (funcao pura). Devolve a velocidade vertical a aplicar neste frame.
-- O termo gravidade * dt cancela a queda que a fisica aplica logo depois de setarmos a velocidade.
local function velocidadeVerticalV2(yAlvo, yAtual, dt, gravidade)
	local erro = yAlvo - yAtual
	return math.clamp(erro * V2_GANHO_ALTURA, -V2_VEL_VERTICAL_MAX, V2_VEL_VERTICAL_MAX) + gravidade * dt
end

local function novoParamsChao()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	pcall(function() params.RespectCanCollide = true end) -- ignora pecas sem colisao (gatilhos invisiveis)
	return params
end

-- Pousa o carro no chao (usado antes do refuel, senao ele cai sozinho quando o loop para)
local function pousarCarroV2()
	local carro = getCarroDoPlayerSentado() or getCarro()
	if not carro then return end
	local parte = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
	if not parte then return end

	local params = novoParamsChao()
	params.FilterDescendantsInstances = { carro, player.Character }
	local acerto = Workspace:Raycast(parte.Position, Vector3.new(0, -V2_RAIO_RAYCAST, 0), params)
	if not acerto then
		log("Farm V2: sem chao abaixo do carro para pousar (seguindo mesmo assim)", "v2_pouso")
		return
	end

	local cf = parte.CFrame
	local rotacao = cf - cf.Position
	posicionarAlvo(parte, CFrame.new(parte.Position.X, acerto.Position.Y + V2_FOLGA_POUSO, parte.Position.Z) * rotacao)
	parte.AssemblyLinearVelocity = Vector3.zero
	parte.AssemblyAngularVelocity = Vector3.zero
	task.wait(0.6)
end

local function iniciarFarmV2()
	pararDelivery()
	farmV2DesejadoAtivo = true
	farmDesejadoAtivo = false
	driftDesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()

	local carro = getCarroDoPlayerSentado()
	if not carro then
		log("Farm V2: precisa estar sentado no carro (o vigia liga quando sentar)", "v2_sem_carro")
		return
	end
	local parte = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
	if not parte then return end

	ativarNoclip()
	ultimoYAlvoV2 = nil
	parte.AssemblyLinearVelocity = Vector3.zero
	parte.AssemblyAngularVelocity = Vector3.zero

	local foraDaRota, novoDestino = decidirInicioRota(parte.Position, destino)
	if foraDaRota then
		log("Farm V2: fora da rota - posicionando no ponto A")
		posicionarAlvo(parte, cframeInicioRota(V2_FOLGA_POUSO))
	else
		log("Farm V2: retomando de onde o carro esta (sem teleporte)")
	end
	destino = novoDestino

	reiniciarRota()
	local paramsChao = novoParamsChao()

	conexaoFarmV2 = RunService.Heartbeat:Connect(function(dt)
		if not farmV2DesejadoAtivo or executandoRefuel then return end

		local carroAtual = getCarroDoPlayerSentado()
		if not carroAtual then
			-- Saiu ou foi ejetado do carro: solta o loop; o vigia senta de novo e religa
			pararFarmV2Loop()
			return
		end
		local parteMov = carroAtual.PrimaryPart or carroAtual:FindFirstChildWhichIsA("BasePart")
		if not parteMov then
			log("Farm V2: o carro esta sem PrimaryPart/BasePart direto - nada para mover", "v2_sem_parte")
			return
		end

		local pos = parteMov.Position
		if pos.Y < LIMITE_VOID_Y then
			registrarResgate(pos, "V2")
			parteMov.AssemblyLinearVelocity = Vector3.zero
			parteMov.AssemblyAngularVelocity = Vector3.zero
			posicionarAlvo(parteMov, cframeInicioRota(V2_FOLGA_POUSO))
			destino = B
			reiniciarRota()
			task.spawn(solicitarArea, A)
			return
		end

		-- Altura alvo = chao embaixo do carro + alturaV2 (sem chao: segura a ultima altura conhecida)
		paramsChao.FilterDescendantsInstances = { carroAtual, player.Character }
		local acerto = Workspace:Raycast(pos, Vector3.new(0, -V2_RAIO_RAYCAST, 0), paramsChao)
		local yAlvo
		if acerto then
			yAlvo = acerto.Position.Y + alturaV2
		else
			yAlvo = ultimoYAlvoV2 or pos.Y
			log("Farm V2: sem chao abaixo do carro - mantendo a ultima altura", "v2_sem_chao")
		end
		if yAlvo > V2_TETO_Y then
			yAlvo = V2_TETO_Y
			log("Farm V2: altura alvo passou do teto (Y=" .. V2_TETO_Y .. ")", "v2_teto")
		end
		ultimoYAlvoV2 = yAlvo

		local vy = velocidadeVerticalV2(yAlvo, pos.Y, dt, Workspace.Gravity)
		conduzir(carroAtual, parteMov, velocidade, vy, dt)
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

-- Freia o carro em linha reta ate parar. Sair de um carro em movimento faz o jogo tratar como acidente (ragdoll).
local function frearCarro()
	local carro = getCarroDoPlayerSentado()
	if not carro then return end
	local parte = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
	if not parte then return end

	local prazo = os.clock() + 8
	while os.clock() < prazo do
		local dt = RunService.Heartbeat:Wait()
		local v = parte.AssemblyLinearVelocity
		local horizontal = Vector3.new(v.X, 0, v.Z)
		local modulo = horizontal.Magnitude
		if modulo <= 1 then break end
		local novo = math.max(0, modulo - DESACELERACAO * dt)
		local vy = farmV2DesejadoAtivo and Workspace.Gravity * dt or v.Y -- no ar segura a altura
		parte.AssemblyLinearVelocity = horizontal.Unit * novo + Vector3.new(0, vy, 0)
		parte.AssemblyAngularVelocity = Vector3.zero
	end
	zerarVelocidades(carro)
	reiniciarRota()
	task.wait(0.6) -- garante que o servidor ja viu o carro parado
end

-- ===== DELIVERY: NUCLEO (sem Roblox: tudo que mexe no jogo entra por "ops") =====

local function aoReceberPonto(d, tipo, ponto, acao, pos)
	if acao == "Set" then
		if pos == nil then return end
		d[tipo] = { ponto = ponto, pos = pos }
		d.recebidos[tipo] += 1
	else
		d[tipo] = nil
		d.limpos[tipo] += 1
	end
end

-- Espera ate "condicao" ser verdadeira, o prazo acabar ou o delivery ser desligado
local function esperarAte(d, id, ops, prazo, condicao)
	local fim = ops.agora() + prazo
	while d.id == id do
		if condicao() then return true end
		if ops.agora() >= fim then return false end
		ops.esperar(0.25)
	end
	return false
end

-- Primeiro item que existe "depois" e nao existia "antes"
local function itemNovo(antes, depois)
	local conhecido = {}
	for _, item in ipairs(antes) do conhecido[item] = true end
	for _, item in ipairs(depois) do
		if not conhecido[item] then return item end
	end
	return nil
end

local function coletarPedido(d, id, ops)
	local alvo = d.pickup

	-- Trava 1: cooldown do jogo entre uma entrega e a proxima coleta
	local restante = d.horaEntrega and (DELIVERY_ESPERA_COLETA - (ops.agora() - d.horaEntrega)) or 0
	if restante > 0 then
		d.estado = "aguardando_cooldown_coleta"
		ops.log(string.format("delivery: esperando %.0fs para poder coletar de novo", restante))
		esperarAte(d, id, ops, restante, function() return false end)
	end
	if d.id ~= id or not ops.pronto() or d.pickup ~= alvo then return end

	d.estado = "indo_pickup"
	ops.log("delivery: indo para a coleta")
	ops.viajar(alvo.pos)
	if d.id ~= id then return end

	d.estado = "coletando"
	local itensAntes = ops.itens()
	local destinoJaExistia = d.entrega ~= nil
	local antes = d.recebidos.entrega
	local item = nil
	local function apareceuItem()
		item = item or itemNovo(itensAntes, ops.itens())
		return item ~= nil
	end

	for tentativa = 1, DELIVERY_TENTATIVAS do
		if d.id ~= id or not ops.pronto() then return end
		ops.acionar(alvo, tentativa)
		esperarAte(d, id, ops, DELIVERY_TEMPO_RESPOSTA, function()
			return apareceuItem() or d.recebidos.entrega > antes
		end)
		-- Chegou o destino mas o item ainda nao: da um tempinho para a mochila atualizar
		if not apareceuItem() and d.recebidos.entrega > antes then
			esperarAte(d, id, ops, DELIVERY_ESPERA_ITEM, apareceuItem)
		end
		if d.id ~= id then return end

		if item then d.usaItem = true end
		local sinalDestino = d.recebidos.entrega > antes or (destinoJaExistia and d.entrega ~= nil)
		-- Trava 2: se o jogo usa a mochila, so vale com o item; senao vale o sinal de destino
		if item or (sinalDestino and not d.usaItem) then
			d.item = item
			d.horaColeta = ops.agora()
			if d.pickup == alvo then d.pickup = nil end
			ops.log("delivery: pedido coletado (tentativa " .. tentativa .. ", item na mochila: " .. (item and tostring(item) or "nao detectado") .. ")")
			return
		end
	end
	ops.log("delivery: coleta nao confirmada - pedindo o job de novo")
	d.pickup, d.entrega, d.item = nil, nil, nil
	ops.entrarNoJob()
end

local function entregarPedido(d, id, ops)
	if not d.entrega then
		d.estado = "aguardando_destino"
		local veio = esperarAte(d, id, ops, DELIVERY_ESPERA_DESTINO, function() return d.entrega ~= nil end)
		if not veio then
			if d.id == id then
				ops.log("delivery: destino nao chegou - voltando para a coleta")
				d.horaColeta, d.item = nil, nil
			end
			return
		end
	end

	d.estado = "aguardando_cooldown"
	local restante = DELIVERY_ESPERA_ENTREGA - (ops.agora() - d.horaColeta)
	if restante > 0 then
		esperarAte(d, id, ops, restante, function() return false end)
	end
	if d.id ~= id or not ops.pronto() or not d.entrega or not d.horaColeta then return end

	if d.item and not ops.temItem(d.item) then
		ops.log("delivery: o item sumiu da mochila - nao vou entregar de maos vazias")
		d.horaColeta, d.item, d.entrega = nil, nil, nil
		d.horaEntrega = ops.agora() -- por seguranca respeita o cooldown antes de coletar
		return
	end

	local alvo = d.entrega
	local item = d.item
	d.estado = "indo_entrega"
	ops.log("delivery: indo entregar")
	ops.viajar(alvo.pos)
	if d.id ~= id then return end

	d.estado = "entregando"
	local pickupAntes, limpoAntes = d.recebidos.pickup, d.limpos.entrega
	for tentativa = 1, DELIVERY_TENTATIVAS do
		if d.id ~= id or not ops.pronto() then return end
		ops.acionar(alvo, tentativa)
		local ok = esperarAte(d, id, ops, DELIVERY_TEMPO_RESPOSTA, function()
			return d.recebidos.pickup > pickupAntes or d.limpos.entrega > limpoAntes
				or (item ~= nil and not ops.temItem(item))
		end)
		if d.id ~= id then return end
		if ok then
			d.entregas += 1
			d.horaEntrega = ops.agora()
			d.horaColeta, d.item = nil, nil
			if d.entrega == alvo then d.entrega = nil end
			ops.log("delivery: entrega #" .. d.entregas .. " confirmada")
			return
		end
	end
	ops.log("delivery: entrega nao confirmada - reiniciando o job")
	d.pickup, d.entrega, d.horaColeta, d.item = nil, nil, nil, nil
	d.horaEntrega = ops.agora()
	ops.entrarNoJob()
end

local function cicloDelivery(d, id, ops)
	while d.id == id do
		if not ops.pronto() then
			d.estado = "pausado"
			ops.esperar(1)
		elseif d.horaColeta then
			entregarPedido(d, id, ops)
		elseif d.pickup then
			coletarPedido(d, id, ops)
		else
			d.estado = "aguardando_pickup"
			ops.entrarNoJob() -- tem o proprio intervalo minimo
			ops.esperar(1)
		end
		ops.esperar(0.1)
	end
end
-- ===== DELIVERY: FIM DO NUCLEO =====

local function posicaoDe(obj)
	if typeof(obj) ~= "Instance" then return nil end
	if obj:IsA("Attachment") then return obj.WorldPosition end
	if obj:IsA("BasePart") then return obj.Position end
	if obj:IsA("Model") then return obj:GetPivot().Position end
	local parte = obj:FindFirstChildWhichIsA("BasePart", true)
	return parte and parte.Position or nil
end

-- 1o dentro do proprio ponto que o jogo mandou; 2o o prompt mais proximo da posicao
local function acharPromptDelivery(alvo)
	if typeof(alvo.ponto) == "Instance" and alvo.ponto.Parent then
		for _, d in ipairs(alvo.ponto:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then return d end
		end
	end
	local melhor, melhorDist = nil, DELIVERY_RAIO_PROMPT
	for _, parte in ipairs(Workspace:GetPartBoundsInRadius(alvo.pos, DELIVERY_RAIO_PROMPT)) do
		for _, d in ipairs(parte:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				local pos = posicaoDe(d.Parent)
				if pos and (pos - alvo.pos).Magnitude <= melhorDist then
					melhor, melhorDist = d, (pos - alvo.pos).Magnitude
				end
			end
		end
	end
	return melhor
end

local function teleportarPersonagem(pos)
	local hum = getHumanoid()
	if hum and hum.Sit then
		hum.Sit = false
		hum.Jump = true
		task.wait(0.4)
	end
	local root = getRoot()
	if not root then return end
	root.CFrame = CFrame.new(pos + Vector3.new(0, DELIVERY_ALTURA, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true -- nao cai enquanto o mapa carrega
	task.wait(DELIVERY_ESPERA_STREAMING)
	root.Anchored = false
end

local function viajarDelivery(pos)
	solicitarArea(pos)
	teleportarPersonagem(pos)
end

-- Itens do jogador: Backpack + Tool equipada no personagem
local function listarItens()
	local lista = {}
	local mochila = player:FindFirstChildOfClass("Backpack")
	if mochila then
		for _, item in ipairs(mochila:GetChildren()) do
			table.insert(lista, item)
		end
	end
	local char = player.Character
	if char then
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Tool") then table.insert(lista, item) end
		end
	end
	return lista
end

local function temItem(item)
	return item.Parent ~= nil and (item.Parent == player:FindFirstChildOfClass("Backpack") or item.Parent == player.Character)
end

-- Alterna 3 formas de acionar o prompt
local function acionarDelivery(alvo, tentativa)
	local prompt = acharPromptDelivery(alvo)
	if not prompt then
		log("delivery: nenhum ProximityPrompt perto do ponto (tentando tecla E)", "delivery_sem_prompt")
	end
	local segurar = (prompt and prompt.HoldDuration or 0.5) + 0.2
	local metodo = (tentativa - 1) % 3
	if metodo == 0 and prompt and typeof(fireproximityprompt) == "function" then
		pcall(fireproximityprompt, prompt)
		task.wait(segurar)
	elseif metodo == 1 and prompt then
		pcall(function() prompt:InputHoldBegin() end)
		task.wait(segurar)
		pcall(function() prompt:InputHoldEnd() end)
	else
		pcall(function() VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game) end)
		task.wait(segurar)
		pcall(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game) end)
	end
end

local function entrarNoJobDelivery()
	local agora = os.clock()
	if (agora - delivery.ultimoJob) < DELIVERY_INTERVALO_JOB then return end
	delivery.ultimoJob = agora
	local time_ = player.Team and player.Team.Name or "?"
	log("delivery: entrando no job '" .. DELIVERY_JOB .. "' (time atual: " .. time_ .. ")")
	local ok, erro = pcall(function()
		ReplicatedStorage.Shared.Net.Instances["Jobs.SwitchTeam"]:FireServer(DELIVERY_JOB)
	end)
	if not ok then log("delivery: erro no SwitchTeam: " .. tostring(erro)) end
end

-- Escuta os sinais desde o carregamento (o pickup pode chegar antes de ligar o toggle)
for tipo, nome in pairs({ pickup = "Jobs.SetPickup", entrega = "Jobs.SetDestination" }) do
	task.spawn(function()
		local ok, erro = pcall(function()
			local pasta = ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Net", 10):WaitForChild("Instances", 10)
			pasta:WaitForChild(nome, 10).OnClientEvent:Connect(function(ponto, acao, pos)
				if typeof(pos) ~= "Vector3" then pos = posicaoDe(ponto) end
				log(string.format("delivery: recebido %s acao=%s pos=%s", tipo, tostring(acao), tostring(pos)))
				aoReceberPonto(delivery, tipo, ponto, acao, pos)
			end)
		end)
		if not ok then log("delivery: nao consegui ouvir " .. nome .. ": " .. tostring(erro)) end
	end)
end

local opsDelivery = {
	agora = os.clock,
	esperar = function(segundos) task.wait(segundos) end,
	log = function(msg) log(msg) end,
	pronto = function()
		local hum = getHumanoid()
		return not executandoRefuel and hum ~= nil and hum.Health > 0 and getRoot() ~= nil
	end,
	entrarNoJob = entrarNoJobDelivery,
	viajar = viajarDelivery,
	acionar = acionarDelivery,
	itens = listarItens,
	temItem = temItem,
}

local function iniciarDelivery()
	farmDesejadoAtivo = false
	driftDesejadoAtivo = false
	farmV2DesejadoAtivo = false
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()

	delivery.desejado = true
	delivery.id += 1
	delivery.entrega, delivery.horaColeta, delivery.item = nil, nil, nil
	delivery.ultimoJob = -math.huge
	local id = delivery.id
	log("delivery: ligado")

	task.spawn(function()
		frearCarro() -- se estava farmando, para antes de sair teleportando
		while delivery.id == id do
			local ok, erro = pcall(cicloDelivery, delivery, id, opsDelivery)
			if not ok then
				log("delivery: ERRO -> " .. tostring(erro))
				despejarCaixaPreta("erro no delivery")
				local root = getRoot()
				if root then root.Anchored = false end
				task.wait(5)
			end
		end
	end)
end

local function executarSequenciaRefuel()
	-- Pausa os loops de movimento. farmDesejadoAtivo/driftDesejadoAtivo continuam como estao; o vigia retoma depois.
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()

	frearCarro()

	-- No V2 o carro esta no ar: pousa antes de sair dele (senao cai sozinho quando o loop para)
	if farmV2DesejadoAtivo then
		pousarCarroV2()
	end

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
			firesignal(Event.OnClientEvent, "StartedUsing", NUMERO_BOMBA, "Gasoline")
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
		despejarCaixaPreta("falha ao sentar apos refuel")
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
		if autoRefuelAtivo and not executandoRefuel and not delivery.desejado then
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

-- ===== DETECTOR DE TRAVAMENTO =====
-- Farm ligado (loop conectado, sem refuel) mas o carro nao sai do lugar por TEMPO_SEM_PROGRESSO segundos.

-- Pura: atualiza "estado" com a amostra e devolve true quando ficou TEMPO_SEM_PROGRESSO sem andar.
local function amostrarProgresso(estado, pos, agora, vel)
	if not estado.pos then
		estado.pos, estado.t, estado.ultimoAndar = pos, agora, agora
		return false
	end
	local dt = agora - estado.t
	local andou = distanciaHorizontal(pos, estado.pos)
	if andou >= math.max(2, vel * dt * PROGRESSO_MINIMO) then
		estado.ultimoAndar = agora
	end
	estado.pos, estado.t = pos, agora
	return (agora - estado.ultimoAndar) >= TEMPO_SEM_PROGRESSO
end

local function parteDoFarmAtual()
	if conexaoFarmV2 then
		local carro = getCarroDoPlayerSentado()
		return carro and (carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")) or nil
	end
	return getTargetPart()
end

local function tratarTravamento(parte)
	local agora = os.clock()
	local recentes = {}
	for _, t in ipairs(travamentosRecentes) do
		if (agora - t) <= JANELA_TRAVAMENTOS then
			table.insert(recentes, t)
		end
	end
	table.insert(recentes, agora)
	travamentosRecentes = recentes

	log(string.format("travamento #%d: farm ligado mas o carro nao sai do lugar ha %ds (Y=%.0f)",
		#recentes, TEMPO_SEM_PROGRESSO, parte.Position.Y))
	despejarCaixaPreta("travamento")

	if #recentes >= 2 then
		escalarCarroQuebrado("travamentos repetidos")
		return
	end

	-- Nivel 1: diagnostico, reposiciona no ponto A e reinicia o loop
	task.spawn(function()
		diagnosticarCarro(getCarroDoPlayerSentado() or getCarroBruto())
	end)
	parte.AssemblyLinearVelocity = Vector3.zero
	parte.AssemblyAngularVelocity = Vector3.zero
	posicionarAlvo(parte, cframeInicioRota(3))
	destino = B
	task.spawn(solicitarArea, A)
	if conexaoFarmV2 then
		pararFarmV2Loop()
		iniciarFarmV2()
	else
		pararFarmLoop()
		iniciarFarm()
	end
end

local function verificarProgresso()
	local conexaoAtual = conexaoFarm or conexaoFarmV2
	if not conexaoAtual then
		progresso.pos = nil
		progresso.conexao = nil
		return
	end
	if progresso.conexao ~= conexaoAtual then
		progresso.conexao = conexaoAtual
		progresso.pos = nil -- loop novo: recomeca a contagem
	end

	local parte = parteDoFarmAtual()
	if not parte then return end

	local velModo = (conexaoFarm and modoMilhas) and velocidadeMilhas or velocidade
	if amostrarProgresso(progresso, parte.Position, os.clock(), velModo) then
		progresso.pos = nil
		tratarTravamento(parte)
	end
end

-- ===== GRAVADOR (amostra por segundo para a caixa-preta) =====
local ultimaAmostra = { pos = nil, t = nil }

local function descreverModo()
	if delivery.desejado then return "Delivery:" .. delivery.estado end
	if farmDesejadoAtivo then
		local nome = modoMilhas and "Milhas" or "V1"
		return conexaoFarm and nome or (nome .. "(sem-loop)")
	end
	if farmV2DesejadoAtivo then return conexaoFarmV2 and "V2" or "V2(sem-loop)" end
	if driftDesejadoAtivo then return conexaoDrift and "Drift" or "Drift(sem-loop)" end
	return "off"
end

local function gravarAmostra()
	local agora = os.clock()
	local carro = getCarroBruto()
	local parte = nil
	if carro then
		if carro:IsA("Model") then
			parte = carro.PrimaryPart or carro:FindFirstChildWhichIsA("BasePart")
		elseif carro:IsA("BasePart") then
			parte = carro
		end
	end
	local pos = parte and parte.Position or nil

	-- Velocidade MEDIDA (horizontal), nao a comandada: mostra se o carro realmente andou
	local velMedida = nil
	if pos and ultimaAmostra.pos and ultimaAmostra.t then
		local dt = agora - ultimaAmostra.t
		if dt > 0 then
			velMedida = distanciaHorizontal(pos, ultimaAmostra.pos) / dt
		end
	end
	ultimaAmostra.pos, ultimaAmostra.t = pos, agora

	local combustivel = nil
	pcall(function()
		local fuelObj = carro and carro:FindFirstChild("Fuel")
		if fuelObj and typeof(fuelObj.Value) == "number" then
			combustivel = fuelObj.Value
		end
	end)

	local memoria = nil
	pcall(function()
		memoria = game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)

	local hum = getHumanoid()
	local linha = formatarAmostra({
		hora = os.date("%H:%M:%S"),
		modo = descreverModo(),
		refuel = executandoRefuel,
		sentado = getCarroDoPlayerSentado() ~= nil,
		carro = carro ~= nil,
		pos = pos,
		vel = velMedida,
		slider = (farmDesejadoAtivo and modoMilhas) and velocidadeMilhas or velocidade,
		destino = (destino == A) and "A" or "B",
		combustivel = combustivel,
		vida = hum and hum.Health or nil,
		memoria = memoria,
		altura = alturaV2,
	})
	guardarNaCaixaPreta(caixaPreta, agora, linha, GRAVADOR_JANELA)
end

task.spawn(function()
	while true do
		task.wait(INTERVALO_VIGIA)

		local okGravador, erroGravador = pcall(gravarAmostra)
		if not okGravador then
			log("erro no gravador: " .. tostring(erroGravador), "erro_gravador")
		end

		local ok, erro = pcall(function()
			if executandoRefuel then
				progresso.pos = nil -- depois do refuel a contagem recomeca
				if (os.clock() - inicioExclusivo) > TEMPO_MAXIMO_EXCLUSIVO then
					log("acao travada por mais de " .. TEMPO_MAXIMO_EXCLUSIVO .. "s - cancelando e liberando o farm")
					despejarCaixaPreta("acao exclusiva travada")
					cancelarExclusivo()
				end
				return
			end

			verificarProgresso()

			local querFarm = farmDesejadoAtivo and not conexaoFarm
			local querDrift = driftDesejadoAtivo and not conexaoDrift
			local querFarmV2 = farmV2DesejadoAtivo and not conexaoFarmV2
			if not (querFarm or querDrift or querFarmV2) then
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
				log("religando " .. (querFarm and "farm V1" or (querFarmV2 and "farm V2" or "drift")))
				if querFarm then
					iniciarFarm()
				elseif querFarmV2 then
					iniciarFarmV2()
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
	despejarCaixaPreta("respawn")
	cancelarExclusivo()
	pararFarmLoop()
	pararDriftLoop()
	pararFarmV2Loop()
	if delivery.desejado then
		delivery.entrega, delivery.horaColeta, delivery.item = nil, nil, nil -- o pedido carregado se perde
	end
end

player.CharacterAdded:Connect(lidarComRespawn)

-- ===== ANTI-AFK =====
local function ativarAntiAfk()
	if conexaoAntiAfk then return end
	antiAfkAtivo = true
	conexaoAntiAfk = player.Idled:Connect(function()
		if not antiAfkAtivo then return end
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
		log("Anti-AFK: ociosidade detectada, clique virtual enviado", "anti_afk")
	end)
	log("Anti-AFK: ativado")
end

local function desativarAntiAfk()
	antiAfkAtivo = false
	if conexaoAntiAfk then
		conexaoAntiAfk:Disconnect()
		conexaoAntiAfk = nil
	end
	log("Anti-AFK: desativado")
end

local function escolherJob(job)
	local ok, err = pcall(function()
		local Event = ReplicatedStorage.Shared.Net.Instances["Jobs.Choose"]
		Event:FireServer(job)
	end)
	if ok then
		log("Job alterado para: " .. tostring(job))
	else
		log("erro ao alterar job para " .. tostring(job) .. ": " .. tostring(err))
	end
end

-- ===== WORLD TELEPORTS =====
local LOCAIS_TELEPORTE = {
	{ nome = "Spawn", pos = Vector3.new(-2406, 19, -208) },
	{ nome = "Gas Station", pos = Vector3.new(-1469, 10, -145) },
	{ nome = "House Dealer", pos = Vector3.new(514, 14, 120) },
	{ nome = "Gun Shop", pos = Vector3.new(2384, 13, 65) },
	{ nome = "Police", pos = Vector3.new(-2871, 22, 191) },
	{ nome = "Residential", pos = Vector3.new(-3312, 21, 1413) },
	{ nome = "Mountain", pos = Vector3.new(-6074, 19, -1661) },
	{ nome = "Drag Strip", pos = Vector3.new(-3841, 21, -3144) },
}

local function teleportarParaLocal(nome, pos)
	solicitarArea(pos)
	local target = getTargetPart()
	if not target then
		log("World TP: sem alvo para teleportar para " .. tostring(nome))
		return
	end
	local cf = CFrame.new(pos + Vector3.new(0, 3, 0))
	if target.Parent and target.Parent:IsA("Model") and target.Parent.PrimaryPart then
		target.Parent:SetPrimaryPartCFrame(cf)
		zerarVelocidades(target.Parent)
	else
		target.CFrame = cf
		target.AssemblyLinearVelocity = Vector3.zero
		target.AssemblyAngularVelocity = Vector3.zero
	end
	log("World TP: teleportado para " .. tostring(nome))
end

-- ===== STATS (CASH E LEVEL) =====
local function obterLeaderstats()
	return player:FindFirstChild("leaderstats") or player:FindFirstChild("Leaderstats")
end

local function parsearNumeroStat(raw)
	if typeof(raw) == "number" then
		return raw
	end
	if typeof(raw) == "string" then
		local limpo = string.gsub(raw, "[^%d%-%.]", "")
		return tonumber(limpo)
	end
	return nil
end

local function obterValorStat(nome)
	local ls = obterLeaderstats()
	if not ls then return nil end
	local obj = ls:FindFirstChild(nome)
	if not obj then
		for _, child in ipairs(ls:GetChildren()) do
			if string.lower(child.Name) == string.lower(nome) then
				obj = child
				break
			end
		end
	end
	if not obj then return nil end

	local ok, val = pcall(function()
		return obj.Value
	end)
	if not ok then return nil end
	return parsearNumeroStat(val)
end

local function formatarMoeda(valor)
	local sinal = valor < 0 and "-" or ""
	local absVal = math.abs(math.floor(valor))
	local formatado = tostring(absVal)
	while true do
		local novo, trocas = string.gsub(formatado, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatado = novo
		if trocas == 0 then break end
	end
	return sinal .. "$" .. formatado
end

local function criarStatCard(tab, titulo, valorInicial)
	local ok, elem = pcall(function()
		if typeof(tab.CreateStat) == "function" then
			return tab:CreateStat({
				name = titulo,
				value = valorInicial,
			})
		elseif typeof(tab.CreateLabel) == "function" then
			return tab:CreateLabel({
				name = titulo,
				text = valorInicial,
			})
		elseif typeof(tab.CreateText) == "function" then
			return tab:CreateText({
				name = titulo,
				text = valorInicial,
			})
		end
	end)
	if ok and elem then
		return elem
	end
	return nil
end

local function atualizarStatCard(elem, titulo, textoValor, textoSub)
	if not elem then return end
	pcall(function()
		if typeof(elem.Set) == "function" then
			elem:Set({
				name = titulo,
				value = textoValor,
				change = textoSub or "",
			})
		elseif typeof(elem.Update) == "function" then
			elem:Update({
				name = titulo,
				value = textoValor,
				change = textoSub or "",
			})
		elseif typeof(elem.SetText) == "function" then
			elem:SetText(textoValor)
		end
	end)
	pcall(function()
		if typeof(elem.Set) == "function" then
			elem:Set(textoValor)
		end
	end)
	pcall(function()
		if elem.CurrentValue ~= nil then
			elem.CurrentValue = textoValor
		end
	end)
	pcall(function()
		if typeof(elem.SetName) == "function" then
			elem:SetName(titulo .. ": " .. textoValor)
		end
	end)
end

-- ===== INTERFACE RAYFIELD =====

local window = Rayfield:CreateWindow({
	name = "GT+ Hub",
	subtitle = "Rayfield Gen 2",
	sidebarLayout = true,
})

-- TAB 1: AUTO FARM
local tabFarm = window:CreateTab({ name = "Auto Farm", icon = 4483362458 })

-- Os modos exclusivos desligam os toggles visuais dos outros sem disparar callback
local toggleFarmV1, toggleFarmV2, toggleDrift, toggleMilhas, toggleDelivery
local function desligarToggleUI(handle)
	if not handle then return end
	pcall(function() handle:Set(false, true) end)
end

tabFarm:CreateSection({ name = "Farm" })

toggleFarmV1 = tabFarm:CreateToggle({
	name = "Auto Farm V1",
	CurrentValue = false,
	Flag = "FarmToggle",
	Callback = function(Value)
		if Value then
			desligarToggleUI(toggleFarmV2)
			desligarToggleUI(toggleDrift)
			desligarToggleUI(toggleMilhas)
			desligarToggleUI(toggleDelivery)
			modoMilhas = false
			iniciarFarm()
		else
			pararFarm()
		end
	end,
})

toggleMilhas = tabFarm:CreateToggle({
	name = "Auto Miles",
	CurrentValue = false,
	Flag = "MilhasToggle",
	Callback = function(Value)
		if Value then
			desligarToggleUI(toggleFarmV1)
			desligarToggleUI(toggleFarmV2)
			desligarToggleUI(toggleDrift)
			desligarToggleUI(toggleDelivery)
			modoMilhas = true
			iniciarFarm()
		elseif modoMilhas then
			pararFarm()
		end
	end,
})

toggleFarmV2 = tabFarm:CreateToggle({
	name = "Auto Farm V2",
	CurrentValue = false,
	Flag = "FarmV2Toggle",
	Callback = function(Value)
		if Value then
			desligarToggleUI(toggleFarmV1)
			desligarToggleUI(toggleDrift)
			desligarToggleUI(toggleMilhas)
			desligarToggleUI(toggleDelivery)
			iniciarFarmV2()
		else
			pararFarmV2()
		end
	end,
})

toggleDrift = tabFarm:CreateToggle({
	name = "Auto Drift",
	CurrentValue = false,
	Flag = "DriftToggle",
	Callback = function(Value)
		if Value then
			desligarToggleUI(toggleFarmV1)
			desligarToggleUI(toggleFarmV2)
			desligarToggleUI(toggleMilhas)
			desligarToggleUI(toggleDelivery)
			iniciarDrift()
		else
			pararDrift()
		end
	end,
})

tabFarm:CreateSection({ name = "Sliders" })

tabFarm:CreateSlider({
	name = "Speed",
	Range = {10, 500},
	Increment = 1,
	Suffix = " Studs/s",
	CurrentValue = 61,
	Flag = "VelocidadeSlider",
	Callback = function(Value)
		velocidade = Value
	end,
})

tabFarm:CreateSlider({
	name = "Miles Speed",
	Range = {100, 500},
	Increment = 1,
	Suffix = " Studs/s",
	CurrentValue = VELOCIDADE_MILHAS_PADRAO,
	Flag = "VelocidadeMilhasSlider",
	Callback = function(Value)
		velocidadeMilhas = Value
	end,
})

tabFarm:CreateSlider({
	name = "V2 Height",
	Range = {4, 50},
	Increment = 1,
	Suffix = " studs",
	CurrentValue = V2_ALTURA_PADRAO,
	Flag = "AlturaV2Slider",
	Callback = function(Value)
		alturaV2 = Value
	end,
})

-- TAB 2: JOBS
local tabJobs = window:CreateTab({ name = "Jobs", icon = 4483362458 })

tabJobs:CreateSection({ name = "Farm" })

toggleDelivery = tabJobs:CreateToggle({
	name = "Auto Delivery",
	CurrentValue = false,
	Flag = "DeliveryToggle",
	Callback = function(Value)
		if Value then
			desligarToggleUI(toggleFarmV1)
			desligarToggleUI(toggleFarmV2)
			desligarToggleUI(toggleDrift)
			desligarToggleUI(toggleMilhas)
			iniciarDelivery()
		else
			pararDelivery()
		end
	end,
})

tabJobs:CreateSection({ name = "Jobs" })

tabJobs:CreateButton({
	name = "Be a Police",
	Callback = function()
		escolherJob("Police")
	end,
})

tabJobs:CreateButton({
	name = "Be a Unemployed",
	Callback = function()
		escolherJob("Unemployed")
	end,
})

tabJobs:CreateButton({
	name = "Be a Criminal",
	Callback = function()
		escolherJob("Criminal")
	end,
})

-- TAB 3: MISC
local tabMisc = window:CreateTab({ name = "Misc", icon = 4483362458 })

tabMisc:CreateSection({ name = "Utilities" })

tabMisc:CreateToggle({
	name = "Auto Refuel",
	CurrentValue = false,
	Flag = "AutoRefuelToggle",
	Callback = function(Value)
		autoRefuelAtivo = Value
	end,
})

tabMisc:CreateToggle({
	name = "Anti-AFK",
	CurrentValue = false,
	Flag = "AntiAfkToggle",
	Callback = function(Value)
		if Value then
			ativarAntiAfk()
		else
			desativarAntiAfk()
		end
	end,
})

tabMisc:CreateSection({ name = "Stats" })

local statCashGanho = criarStatCard(tabMisc, "Cash Earned", "$0")
local statLevelAtual = criarStatCard(tabMisc, "Level", "0")

local cashInicial = nil
local levelInicial = nil
local sinaisStatsConectados = {}

local function sincronizarStats()
	local cashAtual = obterValorStat("Cash")
	local levelAtual = obterValorStat("Level")

	if cashAtual ~= nil and cashInicial == nil then
		cashInicial = cashAtual
		log("Stats: Cash inicial capturado = " .. tostring(cashInicial), "stat_init_cash")
	end
	if levelAtual ~= nil and levelInicial == nil then
		levelInicial = levelAtual
		log("Stats: Level inicial capturado = " .. tostring(levelInicial), "stat_init_level")
	end

	if statCashGanho then
		if cashAtual ~= nil and cashInicial ~= nil then
			local ganho = cashAtual - cashInicial
			atualizarStatCard(statCashGanho, "Cash Earned", formatarMoeda(ganho))
		else
			atualizarStatCard(statCashGanho, "Cash Earned", "$0")
		end
	end

	if statLevelAtual then
		if levelAtual ~= nil then
			local textoLevel = tostring(math.floor(levelAtual))
			if levelInicial ~= nil and levelAtual > levelInicial then
				textoLevel = textoLevel .. " (+" .. tostring(math.floor(levelAtual - levelInicial)) .. ")"
			end
			atualizarStatCard(statLevelAtual, "Level", textoLevel)
		else
			atualizarStatCard(statLevelAtual, "Level", "0")
		end
	end
end

local function conectarSinaisLeaderstats()
	for _, conn in ipairs(sinaisStatsConectados) do
		pcall(function() conn:Disconnect() end)
	end
	sinaisStatsConectados = {}

	local ls = obterLeaderstats()
	if not ls then return end

	table.insert(sinaisStatsConectados, ls.ChildAdded:Connect(function()
		task.defer(sincronizarStats)
	end))

	for _, nomeStat in ipairs({ "Cash", "Level" }) do
		local obj = ls:FindFirstChild(nomeStat)
		if not obj then
			for _, child in ipairs(ls:GetChildren()) do
				if string.lower(child.Name) == string.lower(nomeStat) then
					obj = child
					break
				end
			end
		end
		if obj then
			table.insert(sinaisStatsConectados, obj:GetPropertyChangedSignal("Value"):Connect(function()
				sincronizarStats()
			end))
		end
	end
end

task.spawn(function()
	while true do
		conectarSinaisLeaderstats()
		sincronizarStats()
		task.wait(1)
	end
end)

-- TAB 4: WORLD
local tabWorld = window:CreateTab({ name = "World", icon = 4483362458 })

tabWorld:CreateSection({ name = "Teleport" })

local nomesLocais = {}
local mapaLocais = {}
for _, loc in ipairs(LOCAIS_TELEPORTE) do
	table.insert(nomesLocais, loc.nome)
	mapaLocais[loc.nome] = loc.pos
end

local localSelecionado = nomesLocais[1]
local dropdownCriado = false

local okDropdown = pcall(function()
	if typeof(tabWorld.CreateDropdown) == "function" then
		tabWorld:CreateDropdown({
			name = "Location",
			Options = nomesLocais,
			CurrentOption = { nomesLocais[1] },
			MultipleOptions = false,
			Flag = "WorldTeleportDropdown",
			Callback = function(Option)
				local escolha = (typeof(Option) == "table") and Option[1] or Option
				if escolha and mapaLocais[escolha] then
					localSelecionado = escolha
				end
			end,
		})
		dropdownCriado = true
	end
end)

if okDropdown and dropdownCriado then
	tabWorld:CreateButton({
		name = "Teleport",
		Callback = function()
			local pos = mapaLocais[localSelecionado]
			if pos then
				teleportarParaLocal(localSelecionado, pos)
			end
		end,
	})
end

for _, loc in ipairs(LOCAIS_TELEPORTE) do
	local nomeLoc = loc.nome
	local posLoc = loc.pos
	tabWorld:CreateButton({
		name = nomeLoc,
		Callback = function()
			teleportarParaLocal(nomeLoc, posLoc)
		end,
	})
end

-- TAB 5: CREDITS
local tabCreditos = window:CreateTab({ name = "Credits", icon = 4483362458 })

-- Rayfield Gen 2: CreateSection recebe uma tabela e o texto usa CreateText (name/text).
-- CreateParagraph/Title/Content e da versao antiga (2022) e nao existe na Gen 2.
-- Em pcall para que um erro de UI nunca derrube o resto do script.
local okCreditos, erroCreditos = pcall(function()
	tabCreditos:CreateSection({ name = "About" })

	tabCreditos:CreateText({
		name = "GT+ Hub",
		text = "Version: " .. VERSAO,
	})

	tabCreditos:CreateSection({ name = "Team" })

	tabCreditos:CreateText({
		name = "Created by",
		text = "You",
	})

	tabCreditos:CreateText({
		name = "Contributors",
		text = "Claude & Grok AI",
	})

	tabCreditos:CreateSection({ name = "Special Thanks" })

	tabCreditos:CreateText({
		name = "Gemini (Google)",
		text = "For helping structure and develop the codebase.",
	})
end)
if not okCreditos then
	log("erro ao montar a aba Credits: " .. tostring(erroCreditos))
end
