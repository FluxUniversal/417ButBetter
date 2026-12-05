Players = game:GetService("Players")
RunService = game:GetService("RunService")
ReplicatedStorage = game:GetService("ReplicatedStorage")
StatsService = game:GetService("Stats")
UserInputService = game:GetService("UserInputService")
TweenService = game:GetService("TweenService")
Lighting = game:GetService("Lighting")
HttpService = game:GetService("HttpService")
Debris = game:GetService("Debris")
Camera = workspace.CurrentCamera
SwordAPI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SwordAPI")
player = Players.LocalPlayer
NONE = Enum.KeyCode.None

local SPOOFER_CODE = [==[
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TARGET_DEVICE = "PC"
task.spawn(function()
	local cgm = ReplicatedStorage:WaitForChild("ClientGameModules", 30)
	if not cgm then return end
	local mod = cgm:WaitForChild("DeviceListener", 30)
	if not mod then return end
	local ok, DL = pcall(require, mod)
	if not ok or not DL then return end
	if DL.RegisterDeviceChanged then
		local OriginalRegister = DL.RegisterDeviceChanged
		DL.RegisterDeviceChanged = function(self, deviceTable, ...)
			if type(deviceTable) == "table" then
				for k, v in pairs(deviceTable) do
					if type(v) == "string" then
						local l = v:lower()
						if l == "mobile" or l == "phone" or l == "tablet" or l == "android" or l == "ios" then
							deviceTable[k] = TARGET_DEVICE
						end
					elseif typeof(v) == "EnumItem" then
						if v == Enum.Platform.Android or v == Enum.Platform.IOS then
							deviceTable[k] = Enum.Platform.Windows
						end
					end
				end
			elseif type(deviceTable) == "string" then
				local l = deviceTable:lower()
				if l == "mobile" or l == "phone" or l == "tablet" or l == "android" or l == "ios" then
					deviceTable = TARGET_DEVICE
				end
			end
			return OriginalRegister(self, deviceTable, ...)
		end
	end
	pcall(function() DL.Device = TARGET_DEVICE end)
	pcall(function()
		if type(DL.Device) == "table" then
			for k, v in pairs(DL.Device) do
				if type(v) == "string" then
					local l = v:lower()
					if l == "mobile" or l == "phone" or l == "android" or l == "ios" then
						DL.Device[k] = TARGET_DEVICE
					end
				end
			end
		end
	end)
	task.wait(1)
	pcall(function() DL:RegisterDeviceChanged(DL.Device) end)
	task.wait(2)
	pcall(function() DL:RegisterDeviceChanged(DL.Device) end)
	task.wait(3)
	pcall(function() DL:RegisterDeviceChanged(DL.Device) end)
end)
local oldIndex
local mt = getrawmetatable(game)
if mt then
	oldIndex = mt.__index
	local wasReadonly = type(isreadonly) == "function" and isreadonly(mt)
	local fakePlatform = function() return Enum.Platform.Windows end
	pcall(setreadonly, mt, false)
	mt.__index = newcclosure(function(self, key)
		if self ~= UserInputService then
			return oldIndex(self, key)
		end
		if key == "GetPlatform" then return fakePlatform end
		if key == "KeyboardEnabled" or key == "MouseEnabled" then return true end
		if key == "PreferredInput" then return Enum.PreferredInput.KeyboardAndMouse end
		if key == "TouchEnabled" or key == "TouchScreenEnabled" or key == "AccelerometerEnabled" or key == "GyroscopeEnabled" or key == "GamepadEnabled" or key == "VREnabled" then
			return false
		end
		return oldIndex(self, key)
	end)
	pcall(setreadonly, mt, wasReadonly ~= false)
end
]==]

local realBalls = {}
local ballEntry = setmetatable({}, { __mode = "k" })
local trackedFolders = setmetatable({}, { __mode = "k" })

local HookBallForTrigger

local function registerBall(ball)
	if ballEntry[ball] then return end
	local entry = { ball = ball, bID = ball:GetDebugId() }
	ballEntry[ball] = entry
	realBalls[#realBalls + 1] = entry
	if HookBallForTrigger then HookBallForTrigger(ball) end
end

local function unregisterBall(ball)
	local entry = ballEntry[ball]
	if not entry then return end
	ballEntry[ball] = nil
	local i = table.find(realBalls, entry)
	if i then table.remove(realBalls, i) end
end

local function hookBallFolder(folder)
	if not folder or trackedFolders[folder] then return end
	trackedFolders[folder] = true
	for _, child in ipairs(folder:GetChildren()) do
		if child:GetAttribute("realBall") then registerBall(child) end
	end
	folder.ChildAdded:Connect(function(child)
		if child:GetAttribute("realBall") then registerBall(child) end
		child:GetAttributeChangedSignal("realBall"):Connect(function()
			if child:GetAttribute("realBall") then
				registerBall(child)
			else
				unregisterBall(child)
			end
		end)
	end)
	folder.ChildRemoved:Connect(unregisterBall)
end

do
	local b = workspace:FindFirstChild("Balls")
	if b then hookBallFolder(b) end
	local t = workspace:FindFirstChild("TrainingBalls")
	if t then hookBallFolder(t) end
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "Balls" or child.Name == "TrainingBalls" then hookBallFolder(child) end
	end)
end

local ballPositions = setmetatable({}, {__mode = "k"})
local ballPositionTime = setmetatable({}, {__mode = "k"})
do
	local net = ReplicatedStorage:FindFirstChild("Packages")
		and ReplicatedStorage.Packages:FindFirstChild("_Index")
		and ReplicatedStorage.Packages._Index:FindFirstChild("sleitnick_net@0.1.0")
		and ReplicatedStorage.Packages._Index["sleitnick_net@0.1.0"]:FindFirstChild("net")
	if net then
		for _, child in ipairs(net:GetChildren()) do
			if child:IsA("UnreliableRemoteEvent") then
				child.OnClientEvent:Connect(function(ball, pos)
					if ball and pos and typeof(pos) == "Vector3" and ball:GetAttribute("realBall") == true then
						ballPositions[ball] = pos
						ballPositionTime[ball] = tick()
						if not ballEntry[ball] then registerBall(ball) end
					end
				end)
			end
		end
	end
end

local function getBallPosition(ball)
	local cached = ballPositions[ball]
	if cached then
		if tick() - (ballPositionTime[ball] or 0) < 0.1 then
			return cached
		end
	end
	local ok, pos = pcall(function() return ball.Position end)
	return (ok and pos) or cached or Vector3.zero
end

local FLAG = "ds_rejoin.flag"
local function hasFS()
	return type(isfile) == "function" and type(writefile) == "function" and type(delfile) == "function"
end
local function flagExists()
	if not hasFS() then return false end
	local ok, res = pcall(isfile, FLAG)
	return ok and res == true
end
local function flagSet()
	if not hasFS() then return end
	pcall(writefile, FLAG, "1")
end
local function flagClear()
	if not hasFS() then return end
	pcall(delfile, FLAG)
end
local function findAutoExecFolder()
	for _, path in ipairs({ "autoexec", "AutoExec", "AUTOEXEC", "Autoexec", "scripts/autoexec", "scripts/AutoExec", "workspace/autoexec" }) do
		local ok, isDir = pcall(isfolder, path)
		if ok and isDir then return path end
	end
	return nil
end
local function getQueueTeleport()
	if type(queueonteleport) == "function" then return queueonteleport end
	if type(queue_on_teleport) == "function" then return queue_on_teleport end
	if type(syn) == "table" and type(syn.queue_on_teleport) == "function" then return syn.queue_on_teleport end
	if type(fluxus) == "table" and type(fluxus.queue_on_teleport) == "function" then return fluxus.queue_on_teleport end
	return nil
end
local function RunSpoofer()
	if flagExists() then
		flagClear()
		local folder = findAutoExecFolder()
		if folder then
			pcall(writefile, folder .. "/device_spoofer.lua", SPOOFER_CODE)
		end
		loadstring(SPOOFER_CODE)()
		return
	end
	flagSet()
	local folder = findAutoExecFolder()
	if not folder then
		pcall(function()
			makefolder("autoexec")
			if isfolder("autoexec") then folder = "autoexec" end
		end)
	end
	if folder then
		pcall(writefile, folder .. "/device_spoofer.lua", SPOOFER_CODE)
	end
	local queueFn = getQueueTeleport()
	if queueFn then
		local postTeleport = [[
if delfile then pcall(delfile, "ds_rejoin.flag") end
loadstring([==[ ]] .. SPOOFER_CODE .. [[ ]==])()
]]
		pcall(queueFn, postTeleport)
	end
	local TeleportService = game:GetService("TeleportService")
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
	end)
	if not ok then
		task.delay(3, function()
			pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
		end)
	end
end

local PlayerCosmeticsCleanup = {}
local function SaveOriginalMeshes(char)
	local rightLeg = char:FindFirstChild("RightLeg") or char:FindFirstChild("Right Leg")
	if not rightLeg then return end
	if not PlayerCosmeticsCleanup[char] then PlayerCosmeticsCleanup[char] = {} end
	if not PlayerCosmeticsCleanup[char].rightLegChildren then
		PlayerCosmeticsCleanup[char].rightLegChildren = {}
		for _, child in ipairs(rightLeg:GetChildren()) do
			if child:IsA("SpecialMesh") then
				table.insert(PlayerCosmeticsCleanup[char].rightLegChildren, {
					MeshId = child.MeshId,
					TextureId = child.TextureId,
					Scale = child.Scale
				})
			end
		end
	end
end
local function ApplyKorbloxMesh(char)
	local rightLeg = char:FindFirstChild("RightLeg") or char:FindFirstChild("Right Leg")
	if not rightLeg then return end
	for _, child in ipairs(rightLeg:GetChildren()) do
		if child:IsA("SpecialMesh") then child:Destroy() end
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshId = "rbxassetid://101851696"
	mesh.TextureId = "rbxassetid://115727863"
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = rightLeg
end
local function RestoreOriginalMeshes(char)
	local rightLeg = char:FindFirstChild("RightLeg") or char:FindFirstChild("Right Leg")
	if not rightLeg then return end
	for _, child in ipairs(rightLeg:GetChildren()) do
		if child:IsA("SpecialMesh") then child:Destroy() end
	end
	if PlayerCosmeticsCleanup[char] and PlayerCosmeticsCleanup[char].rightLegChildren then
		for _, data in ipairs(PlayerCosmeticsCleanup[char].rightLegChildren) do
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshId = data.MeshId
			mesh.TextureId = data.TextureId
			mesh.Scale = data.Scale
			mesh.Parent = rightLeg
		end
	end
end
local function ApplyHeadlessMesh(char)
	local head = char:FindFirstChild("Head")
	if not head then return end
	head.Transparency = 1
	for _, child in ipairs(head:GetChildren()) do
		if child:IsA("Decal") then child.Transparency = 1 end
	end
end
local function RestoreHead(char)
	local head = char:FindFirstChild("Head")
	if not head then return end
	head.Transparency = 0
	for _, child in ipairs(head:GetChildren()) do
		if child:IsA("Decal") then child.Transparency = 0 end
	end
end

local cfg = {
	parry = true, spamParry = false, spam = false, trigger = false,
    cps = 60, accuracy = 95, autoAccuracy = false, spamThreshold = 1.0,
	animfix = false, showStats = false, immortality = false, curveType = 'straight',
	curveEscalate = true, curveJitter = true, curveSmooth = true, curveRampMax = 32, curveMul = 1,
	curveOnAutoParry = true,
	showBindWindow = false, showSpamUI = false, showTriggerUI = false,
	showImmortalUI = false, showCurveUI = false, showFpsUI = false,
	saveButtonPositions = false, buttonPositions = {},
	unlock_all = false,
	last_equipped_sword = "",
	last_equipped_explosion = "",
	favorite_swords = {},
	favorite_explosions = {},
	deleted_swords = {},
	deleted_explosions = {},
}
cfg.imm = { angle = 70, height = 15, depth = -8, radius = 6, hook = true, lite = false, ui = false }
cfg.optim = { destroyParticles = false, unlimitedKBPS = false, headless = false, korblox = false, noRender = false }
cfg.ability = { cooldown_protection = false }

local function UpdateKorbloxHeadless(char)
	if not char then return end
	SaveOriginalMeshes(char)
	if cfg.optim.korblox then ApplyKorbloxMesh(char) else RestoreOriginalMeshes(char) end
	if cfg.optim.headless then ApplyHeadlessMesh(char) else RestoreHead(char) end
end
local ApplyCfgToWorld

if player.Character then UpdateKorbloxHeadless(player.Character) end
player.CharacterAdded:Connect(function(newChar)
	task.delay(0.6, function() UpdateKorbloxHeadless(newChar) end)
	newChar.Destroying:Connect(function()
		PlayerCosmeticsCleanup[newChar] = nil
	end)
	task.defer(function() ApplyCfgToWorld() end)
end)
task.spawn(function()
	while task.wait(1.5) do
		local char = player.Character
		if not char then continue end
		if not (cfg.optim.korblox or cfg.optim.headless) then continue end
		local needsUpdate = false
		if cfg.optim.korblox then
			local rl = char:FindFirstChild("RightLeg") or char:FindFirstChild("Right Leg")
			if rl then
				local m = rl:FindFirstChildOfClass("SpecialMesh")
				if not m or m.MeshId ~= "rbxassetid://101851696" then needsUpdate = true end
			end
		end
		if not needsUpdate and cfg.optim.headless then
			local head = char:FindFirstChild("Head")
			if head and head.Transparency < 1 then needsUpdate = true end
		end
		if needsUpdate then UpdateKorbloxHeadless(char) end
	end
end)

local DEFAULT_POSITIONS = {
	MainFrame = UDim2.new(0.5, -160, 0.15, 0),
	TBFrame = UDim2.new(0.5, 5, 0.15, 0),
	ImmFrame = UDim2.new(0.5, 5, 0.25, 0),
	statsFrame = UDim2.new(0.5, 165, 0.15, 0),
	fpsFrame = UDim2.new(0.5, 165, 0.20, 0),
	CurveMainFrame = UDim2.new(0.5, -75, 0.35, 0),
	KeybindMainFrame = UDim2.new(0.5, -110, 0.45, 0),
}
local frameResetters = {}

local CONFIG_FILE = "417_config_file.json"
local function SaveConfig()
	if not writefile then return end
	if not cfg.saveButtonPositions then return end
	pcall(function()
		local data = {
			cfg = {
				parry = cfg.parry, spamParry = cfg.spamParry, trigger = cfg.trigger,
				cps = cfg.cps, accuracy = cfg.accuracy, autoAccuracy = cfg.autoAccuracy,
				spamThreshold = cfg.spamThreshold, animfix = cfg.animfix,
				showStats = cfg.showStats,
                curveType = cfg.curveType, showBindWindow = cfg.showBindWindow,
				curveEscalate = cfg.curveEscalate,
				curveJitter = cfg.curveJitter, curveSmooth = cfg.curveSmooth,
				curveRampMax = cfg.curveRampMax,
				curveMul = cfg.curveMul,
				curveOnAutoParry = cfg.curveOnAutoParry,
				curveOnAutoParry = cfg.curveOnAutoParry,
				showSpamUI = cfg.showSpamUI, showTriggerUI = cfg.showTriggerUI,
				showImmortalUI = cfg.showImmortalUI, showCurveUI = cfg.showCurveUI,
				showFpsUI = cfg.showFpsUI, saveButtonPositions = cfg.saveButtonPositions,
				unlock_all = cfg.unlock_all,
				last_equipped_sword = cfg.last_equipped_sword,
				last_equipped_explosion = cfg.last_equipped_explosion,
			},
			imm = cfg.imm, optim = cfg.optim, ability = cfg.ability,
			buttonPositions = cfg.buttonPositions or {},
			favorite_swords = cfg.favorite_swords,
			favorite_explosions = cfg.favorite_explosions,
			deleted_swords = cfg.deleted_swords,
			deleted_explosions = cfg.deleted_explosions,
			keybind = _G._417_savedKeybind or "P",
			binds = _G._417_savedBinds or { spam = "P", trigger = "T", curve = {} }
		}
		writefile(CONFIG_FILE, HttpService:JSONEncode(data))
	end)
end
local function LoadConfig()
	if not (isfile and readfile) then return end
	if not isfile(CONFIG_FILE) then return end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
	if not ok or type(data) ~= "table" then return end
	if type(data.binds) == "table" then _G._417_savedBinds = data.binds end
	if type(data.keybind) == "string" then _G._417_savedKeybind = data.keybind end
	local saveWasOn = type(data.cfg) == "table" and data.cfg.saveButtonPositions == true
	if not saveWasOn then
		return
	end
	if type(data.buttonPositions) == "table" then cfg.buttonPositions = data.buttonPositions end
	if type(data.cfg) == "table" then
		for k, v in pairs(data.cfg) do if cfg[k] ~= nil then cfg[k] = v end end
		if cfg.accuracy and cfg.accuracy <= 10 then cfg.accuracy = 75 end
		cfg.curvePower = nil
	end
	if type(data.imm) == "table" then
		for k, v in pairs(data.imm) do if cfg.imm[k] ~= nil then cfg.imm[k] = v end end
	end
	if type(data.optim) == "table" then
		for k, v in pairs(data.optim) do if cfg.optim[k] ~= nil then cfg.optim[k] = v end end
	end
	if type(data.ability) == "table" then
		for k, v in pairs(data.ability) do if cfg.ability[k] ~= nil then cfg.ability[k] = v end end
	end
	if type(data.favorite_swords) == "table" then cfg.favorite_swords = data.favorite_swords end
	if type(data.favorite_explosions) == "table" then cfg.favorite_explosions = data.favorite_explosions end
	if type(data.deleted_swords) == "table" then cfg.deleted_swords = data.deleted_swords end
	if type(data.deleted_explosions) == "table" then cfg.deleted_explosions = data.deleted_explosions end
end
LoadConfig()
cfg.immortality = false

local optimConnections = { destroyParticles = nil, charAdded = nil, unlimitedKBPS = nil, noRender = nil }
local optimState = { destroyParticles = false, unlimitedKBPS = false, noRender = false }
local function cleanEnvironment()
	pcall(function()
		for _, v in ipairs(Lighting:GetChildren()) do
			if v:IsA("Clouds") then v.Parent = nil end
		end
	end)
	pcall(function()
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			terrain.WaterTransparency = 1; terrain.WaterReflectance = 0
			terrain.WaterWaveSize = 0; terrain.WaterWaveSpeed = 0
			for _, v in ipairs(terrain:GetDescendants()) do
				if v:IsA("Texture") or v:IsA("Decal") then v.Transparency = 1 end
			end
		end
	end)
end
local EFFECT_SET = {
	ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true,
	Sparkles = true, Explosion = true, Highlight = true, SurfaceAppearance = true,
}
local function shouldDestroyEffect(inst)
	return inst ~= nil and EFFECT_SET[inst.ClassName] == true and inst.Parent ~= nil
end

local killQueue = {}
local killHead, killTail = 1, 0
local function killEffect(inst)
	killTail += 1
	killQueue[killTail] = inst
end
task.spawn(function()
	while true do
		if killHead <= killTail then
			local budget = 220
			while killHead <= killTail and budget > 0 do
				local inst = killQueue[killHead]
				killQueue[killHead] = nil
				killHead += 1
				budget -= 1
				if inst and inst.Parent then
					pcall(function() inst.Enabled = false; inst:Destroy() end)
				end
			end
			if killHead > killTail then killHead, killTail = 1, 0 end
		else
			task.wait()
		end
	end
end)

local function sweepContainer(container)
	if not container then return end
	local list = container:GetDescendants()
	for i = 1, #list, 400 do
		local stop = math.min(i + 399, #list)
		for j = i, stop do
			local d = list[j]
			if shouldDestroyEffect(d) then killEffect(d) end
		end
		task.wait()
	end
end
local function processDestroyParticles()
	sweepContainer(workspace)
	sweepContainer(Camera)
end
local function startDestroyParticles()
	if optimState.destroyParticles then return end
	optimState.destroyParticles = true
	cleanEnvironment(); processDestroyParticles()
    optimConnections.destroyParticles = game.DescendantAdded:Connect(function(instance)
		local cn = instance.ClassName
		if EFFECT_SET[cn] then
			if instance.Parent then killEffect(instance) end
		elseif cn == "Clouds" then
			killEffect(instance)
		end
	end)
	optimConnections.charAdded = player.CharacterAdded:Connect(function()
		task.wait(0.5); cleanEnvironment(); processDestroyParticles()
	end)
end
local function stopDestroyParticles()
	if not optimState.destroyParticles then return end
	optimState.destroyParticles = false
	if optimConnections.destroyParticles then optimConnections.destroyParticles:Disconnect(); optimConnections.destroyParticles = nil end
	if optimConnections.charAdded then optimConnections.charAdded:Disconnect(); optimConnections.charAdded = nil end
end
local function startUnlimitedKBPS()
	if optimState.unlimitedKBPS then return end
	optimState.unlimitedKBPS = true
	optimConnections.unlimitedKBPS = RunService.PreSimulation:Connect(function()
		pcall(function() game:GetService("NetworkClient"):SetOutgoingKBPSLimit(math.huge) end)
	end)
end
local function stopUnlimitedKBPS()
	if not optimState.unlimitedKBPS then return end
	optimState.unlimitedKBPS = false
	if optimConnections.unlimitedKBPS then optimConnections.unlimitedKBPS:Disconnect(); optimConnections.unlimitedKBPS = nil end
end

local function startNoRender()
	if optimState.noRender then return end
	optimState.noRender = true
	pcall(function() player.PlayerScripts.EffectScripts.ClientFX.Disabled = true end)
	local runtime = workspace:FindFirstChild("Runtime")
	if runtime then
		optimConnections.noRender = runtime.ChildAdded:Connect(function(child)
			if optimState.noRender then
				pcall(function() game:GetService("Debris"):AddItem(child, 0) end)
			end
		end)
	end
end
local function stopNoRender()
	if not optimState.noRender then return end
	optimState.noRender = false
	pcall(function() player.PlayerScripts.EffectScripts.ClientFX.Disabled = false end)
	if optimConnections.noRender then optimConnections.noRender:Disconnect(); optimConnections.noRender = nil end
end
local function ApplyOptim(key, value)
	if key == "destroyParticles" then
		if value then startDestroyParticles() else stopDestroyParticles() end
	elseif key == "unlimitedKBPS" then
		if value then startUnlimitedKBPS() else stopUnlimitedKBPS() end
	elseif key == "noRender" then
		if value then startNoRender() else stopNoRender() end
	elseif key == "headless" or key == "korblox" then
		if player.Character then UpdateKorbloxHeadless(player.Character) end
	end
end
for k, v in pairs(cfg.optim) do if v then ApplyOptim(k, v) end end

local parryCooldownState = {
	failed_at = 0,
	duration = 2,
	last_parrying = nil,
	conn = nil,
}
local function HookParryCooldownTracker(char)
	if not char then return end
	if parryCooldownState.conn then
		parryCooldownState.conn:Disconnect()
		parryCooldownState.conn = nil
	end
	parryCooldownState.last_parrying = char:GetAttribute("Parrying")
	parryCooldownState.failed_at = 0
	parryCooldownState.conn = char:GetAttributeChangedSignal("Parrying"):Connect(function()
		local v = char:GetAttribute("Parrying")
		if parryCooldownState.last_parrying == true and v == false then
			parryCooldownState.failed_at = tick()
		elseif v == nil or v == true then
			parryCooldownState.failed_at = 0
		end
		parryCooldownState.last_parrying = v
	end)
end
if player.Character then HookParryCooldownTracker(player.Character) end
player.CharacterAdded:Connect(function(char)
	pcall(HookParryCooldownTracker, char)
end)

parried_balls = {}
triggered_balls = {}
retry_at = {}
attempts = {}
spamActive = false
autospamActive = false
lastSpamTime = 0
parries = 0

skinChangerEnabled = false
skinChangerModel = ""

local parry_decay_at = {}
local function bump_parries()
	parries += 1
	table.insert(parry_decay_at, tick() + 0.5)
end
task.spawn(function()
	while true do
		local now = tick()
		local i = 1
		while i <= #parry_decay_at do
			if now >= parry_decay_at[i] then
				table.remove(parry_decay_at, i)
				if parries > 0 then parries -= 1 end
			else
				i += 1
			end
		end
		task.wait(0.1)
	end
end)

local aliveStateCache = { value = false, time = 0 }
local function is_player_alive_and_in_alive()
	local now = tick()
	if now - aliveStateCache.time < 0.016 then
		return aliveStateCache.value
	end
	aliveStateCache.time = now
	local char = player.Character
	if not char then aliveStateCache.value = false; return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then aliveStateCache.value = false; return false end
	if player:GetAttribute("LobbyTraining") then aliveStateCache.value = true; return true end
	local aliveFolder = workspace:FindFirstChild("Alive")
	if not aliveFolder or not aliveFolder:FindFirstChild(player.Name) then
		aliveStateCache.value = false
		return false
	end
	aliveStateCache.value = true
	return true
end

ballStats = { current = 0, peak = 0 }
statsFrame, currentLabel = nil, nil
local function GetBallSpeed()
	local maxSpeed = 0
	local function checkContainer(c)
		if not c then return end
		for _, v in pairs(c:GetChildren()) do
			if v:GetAttribute("realBall") then
				local z = v:FindFirstChild("zoomies")
				if z and z.VectorVelocity.Magnitude > maxSpeed then maxSpeed = z.VectorVelocity.Magnitude end
				local va = v:GetAttribute("Velocity")
				if typeof(va) == "Vector3" and va.Magnitude > maxSpeed then maxSpeed = va.Magnitude end
			end
		end
	end
	checkContainer(workspace:FindFirstChild("Balls"))
	checkContainer(workspace:FindFirstChild("TrainingBalls"))
	return maxSpeed
end
local function UpdateBallStats()
	local speed = GetBallSpeed()
	local d = math.floor(speed * 10 + 0.5) / 10
	ballStats.current = d
	if speed > ballStats.peak then ballStats.peak = math.floor(speed * 10 + 0.5) / 10 end
	if statsFrame and statsFrame.Visible and currentLabel then
		currentLabel.Text = string.format("⚡ %.1f | 📈 %.1f", ballStats.current, ballStats.peak)
	end
end
task.spawn(function()
	local lastId = nil
	while true do
		if cfg.showStats then
			local balls = workspace:FindFirstChild("Balls")
			if balls then
				local newId = nil
				for _, v in pairs(balls:GetChildren()) do
					if v:GetAttribute("realBall") then newId = v:GetDebugId(); break end
				end
				if newId and newId ~= lastId then ballStats.peak = 0; lastId = newId end
			end
		end
		task.wait(0.2)
	end
end)
local lastStatsUpdate = 0
RunService.RenderStepped:Connect(function()
	if cfg.showStats and statsFrame and statsFrame.Visible then
		local now = tick()
		if now - lastStatsUpdate >= 0.066 then
			lastStatsUpdate = now
			UpdateBallStats()
		end
	end
end)

cachedPing = 100
local lastPingUpdate = 0
local function GetPing()
	local now = tick()
	if now - lastPingUpdate >= 0.25 then
		lastPingUpdate = now
		local ok, res = pcall(function()
			return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		if ok and res then cachedPing = res end
	end
	return cachedPing
end

AchaoticBallState = {}
local HIST_MAX = 5
local function newBallState()
	return {
		lerp_radians = 0, last_warping = 0, curving = tick(),
		accel = Vector3.zero, curveScore = 0, confirm = 0, confirmT = 0,
		histN = 0,
		histT = table.create(HIST_MAX), histP = table.create(HIST_MAX), histV = table.create(HIST_MAX),
	}
end

local function getAchaoticBallState(ball)
	local bID = ball:GetDebugId()
	if not AchaoticBallState[bID] then
		AchaoticBallState[bID] = newBallState()
		ball:GetAttributeChangedSignal("target"):Connect(function()
			parried_balls[bID] = nil
			retry_at[bID] = nil
			attempts[bID] = nil
			local st = AchaoticBallState[bID]
			if st then
				st.lerp_radians = 0
				st.curving = tick()
				st.accel = Vector3.zero
				st.curveScore = 0
				st.confirm = 0
				st.confirmT = 0
				st.histN = 0
				st.lastVel = nil
				st.prevVel = nil
				st.predicted = nil
				st.predictedOrigin = nil
				st.predictedVel = nil
				st.missDist = nil
			end
		end)
		ball.Destroying:Connect(function()
			AchaoticBallState[bID] = nil
			parried_balls[bID] = nil
			triggered_balls[bID] = nil
			retry_at[bID] = nil
			attempts[bID] = nil
			ballPositions[ball] = nil
			ballPositionTime[ball] = nil
		end)
	end
	return AchaoticBallState[bID]
end
local function clearAchaoticBallState(bID) AchaoticBallState[bID] = nil end

local function histAt(st, k)
	return st.histT[k + 1], st.histV[k + 1]
end

local function TrackBall(ball, bID, pos, vel, latency)
	local st = getAchaoticBallState(ball)
	local now = tick()

	local lastPos = st.histP[1]
	if lastPos and (pos - lastPos).Magnitude > 60 then
		st.histN = 0
		st.accel = Vector3.zero
		st.confirm = 0
	end

	for i = math.min(st.histN, HIST_MAX - 1), 1, -1 do
		st.histT[i + 1] = st.histT[i]
		st.histP[i + 1] = st.histP[i]
		st.histV[i + 1] = st.histV[i]
	end
	st.histT[1] = now
	st.histP[1] = pos
	st.histV[1] = vel
	if st.histN < HIST_MAX then st.histN += 1 end

	local acc, samples = Vector3.zero, 0
	for k = 0, st.histN - 2 do
		local tn, vn = histAt(st, k)
		local to, vo = histAt(st, k + 1)
		local d = tn - to
		if d > 0.004 and d < 0.25 then
			acc += (vn - vo) / d
			samples += 1
		end
	end
	if samples > 0 then acc /= samples end
	local lerpA = samples >= 3 and 0.55 or (samples >= 2 and 0.35 or 0.2)
	st.accel = st.accel:Lerp(acc, lerpA)

	st.predictedOrigin = pos
	st.predicted = pos + vel * latency + 0.5 * st.accel * latency * latency
	st.predictedVel = vel + st.accel * latency
	st.prevVel = st.lastVel
	st.lastVel = vel

	local cp = player.Character and (player.Character:FindFirstChild("HumanoidRootPart") or player.Character.PrimaryPart)
	if cp then
		local a = cp.Position - st.predicted
		local b = st.predictedVel
		local bb = b:Dot(b)
		local tt = 0
		if bb > 0.01 then tt = math.max(a:Dot(b) / bb, 0) end
		st.missDist = (a - b * tt).Magnitude
	end
	return st
end

local function GetCurveFactor(ball, bID, velocity, speed, playerPos, hitRadius)
	if not velocity or speed < 6 then return 0 end
	local st = AchaoticBallState[bID]
	if not st or not st.predicted or not st.predictedOrigin or not st.accel then
		return 0
	end

	local vUnit = velocity.Unit

	local tangential = vUnit * st.accel:Dot(vUnit)
	local normal = st.accel - tangential
	local curvature = normal.Magnitude / math.max(speed, 0.1)

	local origin = st.predictedOrigin
	local flightTime = (st.predicted - origin).Magnitude / math.max(speed, 0.1)
	local straightPred = origin + velocity * flightTime
	local devFromStraight = (st.predicted - straightPred).Magnitude / math.max(hitRadius, 1)

	local angularRate = 0
	if st.prevVel and st.prevVel.Magnitude > 0.1 then
		angularRate = (velocity.Unit - st.prevVel.Unit).Magnitude
	end

	local raw = 0
	if st.histN >= 2 then
		raw = curvature * 0.9
			+ devFromStraight * 0.5
			+ angularRate * 0.6
	end

	st.curveScore = st.curveScore * 0.72 + raw * 0.28
	if st.curveScore > 0.08 then
		st.curving = tick()
		st.last_warping = tick()
	end

	return math.min(st.curveScore, 0.8)
end

local Achaotic_SwordAPI = SwordAPI
pcall(function()
	local old = (getthreadidentity and getthreadidentity()) or 2
	if setthreadidentity then pcall(setthreadidentity, 2) end
	Achaotic_SwordAPI = require(ReplicatedStorage.Shared.SwordAPI)
	if setthreadidentity then pcall(setthreadidentity, old) end
end)
local Achaotic_SwordInstances
pcall(function()
	local old = (getthreadidentity and getthreadidentity()) or 2
	if setthreadidentity then pcall(setthreadidentity, 2) end
	Achaotic_SwordInstances = require(ReplicatedStorage.Shared.ReplicatedInstances.Swords)
	if setthreadidentity then pcall(setthreadidentity, old) end
end)
local AnimationController
pcall(function()
	local old = (getthreadidentity and getthreadidentity()) or 2
	if setthreadidentity then pcall(setthreadidentity, 2) end
	AnimationController = require(ReplicatedStorage.Controllers.AnimationController)
	if setthreadidentity then pcall(setthreadidentity, old) end
end)
local ReplionDATA
pcall(function()
	local old = (getthreadidentity and getthreadidentity()) or 2
	if setthreadidentity then pcall(setthreadidentity, 2) end
	local Replion = require(ReplicatedStorage.Packages.Replion)
	ReplionDATA = Replion.Client:WaitReplion("Data")
	if setthreadidentity then pcall(setthreadidentity, old) end
end)
AnimationFixService = { Cache = {} }
local function GetParryCD()
	return 0
end
local function StopAnimation(animationtrack)
	local StopFadeTime = animationtrack:GetAttribute("StopFadeTime")
	animationtrack:Stop(StopFadeTime)
end
local function PlayGrabAnimation(animationtrack)
	local timesParried = ReplionDATA and ReplionDATA:Get("timesParried") or 0
	local IsVaild = (timesParried and timesParried >= 0 and timesParried <= 4) and true or false
	local PlayFadeTime = IsVaild and 0.05 or animationtrack:GetAttribute("PlayFadeTime")
	local PlayWeight = IsVaild and 1 or animationtrack:GetAttribute("PlayWeight")
	local PlaySpeed = IsVaild and (timesParried / 5 + 1) or animationtrack:GetAttribute("PlaySpeed")
	animationtrack:Play(PlayFadeTime, PlayWeight, PlaySpeed)
end
local function GetParryAnimation(swordName)
	local character = player.Character
	if not character then return nil end
	local cacheKey = swordName or ""
	if AnimationFixService.Cache[cacheKey] then
		return AnimationFixService.Cache[cacheKey]
	end
	local animationType = "Default"
	local swordType = "Single"
	if swordName and swordName ~= "" and Achaotic_SwordInstances then
		local ok, swordData = pcall(function() return Achaotic_SwordInstances:GetSword(swordName) end)
		if ok and swordData and type(swordData) == "table" then
			animationType = swordData.AnimationType or animationType
			swordType = swordData.SwordType or swordType
		end
	end
	local animation
	if Achaotic_SwordAPI and type(Achaotic_SwordAPI.GetAnimations) == "function" then
		local ok, animations = pcall(function()
			return Achaotic_SwordAPI:GetAnimations(character, {"Parry", "GrabParry"}, animationType, swordType)
		end)
		if ok and type(animations) == "table" then
			for _, anim in pairs(animations) do
				if typeof(anim) == "Instance" then
					animation = anim
					break
				end
			end
		end
	end
	if not animation then
		local defaultCollection = SwordAPI.Collection.Default
		animation = defaultCollection and (defaultCollection:FindFirstChild("GrabParry") or defaultCollection:FindFirstChild("Grab"))
	end
	AnimationFixService.Cache[cacheKey] = animation
	return animation
end
ParryLocked = false
ParryCooldownActive = false
ParryProcessing = false
ParryM1Stop = false
isInLobby = nil
local function PlayParry_Animation()
	if not cfg.animfix then return end
	if isInLobby then
		local ok, inLobby = pcall(isInLobby)
		if ok and inLobby then return end
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:FindFirstChild("Animator")
	if not animator then return end
	local currentSword = nil
	if skinChangerEnabled and skinChangerModel ~= "" then
		currentSword = skinChangerModel
	else
		local character = player.Character
		if not character then return end
		currentSword = character:GetAttribute("CurrentlyEquippedSword")
	end
	local animation = GetParryAnimation(currentSword)
	if not animation then
		animation = SwordAPI.Collection.Default:FindFirstChild("GrabParry")
		if not animation then return end
	end
	if AnimationController then
		for _, track in pairs(AnimationController:GetPlayingAnimationTracks(animator)) do
			if track:GetAttribute("SuccessParry") then
				pcall(StopAnimation, track)
			end
		end
		local ok, GrabParry = pcall(function()
			return AnimationController:LoadAnimation(animator, animation, true)
		end)
		if ok and GrabParry then
			PlayGrabAnimation(GrabParry)
		end
	else
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action4
		track:Play(0, 1, 1)
	end
end
local function SpamParry_Animation()
	if not cfg.animfix then return end
	if isInLobby then
		local ok, inLobby = pcall(isInLobby)
		if ok and inLobby then return end
	end
	if ParryProcessing or ParryCooldownActive or ParryM1Stop then
		return
	end
	ParryProcessing = true
	ParryCooldownActive = true
	PlayParry_Animation()
	local ParryCD = GetParryCD()
	task.delay(ParryCD, function()
		ParryCooldownActive = false
		task.wait(math.max(0.1, 0.3 - ParryCD))
		if not ParryLocked then
			ParryProcessing = false
		end
	end)
end
DebugFlags = require(ReplicatedStorage.Shared.DebugFlags)
local isInLobbyCache = { value = false, time = 0 }
isInLobby = function()
	local now = tick()
	if now - isInLobbyCache.time < 0.02 then
		return isInLobbyCache.value
	end
	isInLobbyCache.time = now
	local il = false
	local C = player.Character
	if not C then isInLobbyCache.value = false; return false end
	if C:GetAttribute("Stunned") then il = true end
	local LT = player:GetAttribute("LobbyTraining") and (C.Parent == workspace.Dead and true or false)
	if C.Parent ~= workspace.Alive and not (DebugFlags.LobbyParry or (player:GetAttribute("LobbyParry") or LT)) then il = true end
	local qi = player.Upgrades and player.Upgrades["Qi-Charge"]
	if C:GetAttribute("DoNotParry")
		or (C:GetAttribute("ChargingAdrenaline") and qi and qi.Value < 2) then
		il = true
	end
	if player:GetAttribute("LobbyParry") and player:GetAttribute("InLobbyParryCooldown") then il = true end
	isInLobbyCache.value = il
	return il
end
local curveRamp = 0
local curveLastBump = 0
local curveLast = { yaw = 0, pitch = 0, roll = 0, set = false }
local dotCache = { t = 0, target = nil }
local curveBurst = { t = 0, last = 0, prev = nil }

local function CurvePower()
	local base = 12.0 * (cfg.curveMul or 1)
	if cfg.curveEscalate then
		base = base * (1 + math.min(curveRamp, cfg.curveRampMax or 32) * 0.18)
	end
	return base
end

local function ResetCurveLast()
	curveLast.yaw, curveLast.pitch, curveLast.roll, curveLast.set = 0, 0, 0, false
	curveBurst.t, curveBurst.prev, curveBurst.last = 0, nil, 0
end

local function BumpCurveRamp()
	curveRamp = math.min(curveRamp + 1, cfg.curveRampMax or 16)
	curveLastBump = tick()
end

task.spawn(function()
	while true do
		task.wait(0.12)
		if curveRamp > 0 and (tick() - curveLastBump) > 0.55 then
			curveRamp = math.max(curveRamp - 1, 0)
		end
	end
end)

local function angLerp(from, to, a)
	local d = (to - from + 180) % 360 - 180
	return from + d * a
end

local curveCallCount = 0

local function RotateCFrame(base, pitch, yaw, roll)
	local rot = CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
	return CFrame.lookAt(base.Position, base.Position + rot * base.LookVector, rot * base.UpVector)
end

local function ApplyCurveToCFrame(base, mul)
	local t = cfg.curveType
	if not t or t == 'straight' then return base end

	mul = mul or 1

	local now = tick()
	if now - curveBurst.last > 0.45 then
		curveBurst.t = 0
		curveBurst.prev = now
	end
	curveBurst.t = math.min(curveBurst.t + (now - (curveBurst.prev or now)), 3)
	curveBurst.last = now
	curveBurst.prev = now
	local bt = curveBurst.t

	local power = CurvePower() * mul
	local yaw, pitch, roll = 0, 0, 0

	if t == 'dot' then
		if now - dotCache.t > 0.08 then
			dotCache.t = now
			local char = player.Character
			local cp = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
			local alive = cp and workspace:FindFirstChild("Alive")
			local nearest, bestD = nil, math.huge
			if alive then
				for _, e in ipairs(alive:GetChildren()) do
					if e ~= char then
						local hrp = e:FindFirstChild("HumanoidRootPart")
						if hrp then
							local d = (cp.Position - hrp.Position).Magnitude
							if d < bestD then bestD = d; nearest = hrp end
						end
					end
				end
			end
			dotCache.target = nearest
		end
		local hrp = dotCache.target
		if not hrp or not hrp.Parent then return base end
		local swing = math.sin(bt * 9) * 2.5
		local target = hrp.Position + Vector3.new(0, 1.5 + swing, 0)
		local rel = base:ToObjectSpace(CFrame.lookAt(base.Position, target))
		local rx, ry, rz = rel:ToEulerAnglesXYZ()
		yaw   = math.deg(ry) * 1.6 + math.sin(bt * 14) * 12
		pitch = math.deg(rx) * 1.6 + math.cos(bt * 11) * 9
		roll  = math.deg(rz) * 0.6

	elseif t == 'left' then
		yaw   = 92 + (bt * 190) % 115
		pitch = -8 + math.sin(bt * 9) * 16
		roll  = -170 + math.sin(bt * 6) * 25

	elseif t == 'right' then
		yaw   = -92 - (bt * 190) % 115
		pitch = -8 + math.sin(bt * 9) * 16
		roll  = 170 - math.sin(bt * 6) * 25

	elseif t == 'up' then
		pitch = 66 + (bt * 170) % 48
		yaw   = math.sin(bt * 8) * 34
		roll  = math.cos(bt * 7) * 35

	elseif t == 'down' then
		pitch = -66 - (bt * 170) % 48
		yaw   = math.sin(bt * 8) * 34
		roll  = -math.cos(bt * 7) * 35

	elseif t == 'backwards' then
		yaw   = 178 + (bt * 210) % 160
		pitch = math.sin(bt * 7) * 26
		roll  = (bt * 400) % 360

	elseif t == 'spin' then
		roll  = (bt * 700) % 360
		yaw   = (bt * 350) % 360
		pitch = math.sin(bt * 10) * 40

	elseif t == 'helix' then
		yaw   = (bt * 430) % 360
		pitch = (bt * 215) % 360
		roll  = (bt * 560) % 360

	elseif t == 'random' then
		local s = math.floor(bt * 6) * 1664525 + 1013904223
		yaw   = ((s * 22695477) % 721) - 360
		pitch = ((s * 6364136) % 361) - 180
		roll  = ((s * 1664525) % 721) - 360

	elseif t == 'chaos' then
		yaw   = math.random(-360, 360)
		pitch = math.random(-180, 180)
		roll  = math.random(-360, 360)
	end

	local scale = power / 12
	yaw   = yaw   * scale
	pitch = pitch * scale
	roll  = roll  * scale

	if cfg.curveJitter and t ~= 'dot' then
		local j = scale * 9
		yaw   = yaw   + math.noise(now * 6, 0.3) * j
		pitch = pitch + math.noise(now * 7, 7.7) * j
	end

	if cfg.curveSmooth and curveLast.set and t ~= 'dot' and t ~= 'chaos' then
		yaw   = angLerp(curveLast.yaw,   yaw,   0.55)
		pitch = angLerp(curveLast.pitch, pitch, 0.55)
		roll  = angLerp(curveLast.roll,  roll,  0.55)
	end
	curveLast.yaw, curveLast.pitch, curveLast.roll, curveLast.set = yaw, pitch, roll, true

	return RotateCFrame(base, pitch, yaw, roll)
end

PRY = require(ReplicatedStorage:FindFirstChild('PRY', true))
Constants = getupvalue(PRY, 3)
Convert = getupvalue(PRY, 4)
Hash1 = getupvalue(PRY, 8)
Hash2 = Constants[Constants[1]]
HotSigBytes = {}
HotSigLen = 0
do
	local sig = Convert(Hash2, 'TIME')
	HotSigLen = #sig
	for i = 1, HotSigLen do
		HotSigBytes[i] = string.byte(sig, i)
	end
end

TokenBuf = table.create(24)
tokenCache = { time = -1, token = "" }

local function FastTokenize()
	local t100 = math.floor(workspace:GetServerTimeNow() * 100)
	if t100 == tokenCache.time then
		return tokenCache.token
	end
	tokenCache.time = t100
	local T = tostring(t100)
	local n = #T
	local sig = HotSigBytes
	local sigLen = HotSigLen
	local buf = TokenBuf
	for i = 1, n do
		buf[i] = string.char(bit32.bxor((string.byte(T, i) + i) % 256, sig[(i - 1) % sigLen + 1]))
	end
	local tok = table.concat(buf, "", 1, n)
	tokenCache.token = tok
	return tok
end

local payloadCache = {
	screen = {},
	aim = { 0, 0 },
	cf = nil,
	lastRefresh = 0,
	lastScreenRefresh = 0,
	lastAliveCount = 0,
}

local payloadNames = setmetatable({}, { __mode = "k" })
local function payloadName(inst)
	local n = payloadNames[inst]
	if not n then
		n = inst.Name
		payloadNames[inst] = n
	end
	return n
end

local SCREEN_REFRESH_RATE = 0.10

local function RefreshScreen()
	local now = os.clock()
	if now - payloadCache.lastScreenRefresh < SCREEN_REFRESH_RATE then return end
	payloadCache.lastScreenRefresh = now
	local alive = workspace:FindFirstChild("Alive")
	if not alive then
		if payloadCache.lastAliveCount ~= 0 then
			table.clear(payloadCache.screen)
			payloadCache.lastAliveCount = 0
		end
		return
	end
	local lc = player.Character
	local children = alive:GetChildren()
	local count = #children
	table.clear(payloadCache.screen)
	payloadCache.lastAliveCount = count
	for i = 1, count do
		local v = children[i]
		if v ~= lc then
			local hrp = v:FindFirstChild("HumanoidRootPart")
			if hrp then
				local sp, on = Camera:WorldToScreenPoint(hrp.Position)
				if on then payloadCache.screen[payloadName(v)] = sp end
			end
		end
	end
end

local function RefreshPayload()
	local now = os.clock()
	if now - payloadCache.lastRefresh < 0.008 then return end
	payloadCache.lastRefresh = now
	payloadCache.cf = Camera.CFrame
	local vp = Camera.ViewportSize
	payloadCache.aim[1] = vp.X / 2
	payloadCache.aim[2] = vp.Y / 2
	RefreshScreen()
end

RunService.PreSimulation:Connect(function()
	if cfg.parry or cfg.spamParry or cfg.trigger then
		RefreshPayload()
	end
end)
ParryRemote = nil
local OriginalParryRemoteFireServerFunc = nil
local fireServerRef, fireServerOrig, fireServerHooked = nil, nil, false

local function unhookFireServer()
	if not fireServerHooked then return end
	fireServerHooked = false
	if type(restorefunction) == "function" and fireServerOrig then
		if pcall(restorefunction, fireServerOrig) then return end
	end
	if fireServerRef and fireServerOrig then
		pcall(hookfunction, fireServerRef, fireServerOrig)
	end
end

local fireServerHook = (newcclosure or function(f) return f end)(function(self, ...)
	if ParryRemote or (checkcaller and checkcaller()) then
		return fireServerOrig(self, ...)
	end
	if select("#", ...) == 8 then
		local a5 = select(5, ...)
		if typeof(a5) == "CFrame" then
			ParryRemote = self
			task.defer(unhookFireServer)
		end
	end
	return fireServerOrig(self, ...)
end)

pcall(function()
	local probe = Instance.new("RemoteEvent")
	fireServerRef = probe.FireServer
	probe:Destroy()
	fireServerOrig = hookfunction(fireServerRef, fireServerHook)
	fireServerHooked = true
end)

OriginalParryRemoteFireServerFunc = fireServerOrig or function(self, ...)
	return self:FireServer(...)
end

task.spawn(function()
	for _ = 1, 40 do
		if ParryRemote then return end
		task.wait(0.5)
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then return end
	for _, r in ipairs(remotes:GetChildren()) do
		local n = r.Name:lower()
		if r:IsA("RemoteEvent") and n:find("parry") and not n:find("success") then
			ParryRemote = r
			unhookFireServer()
			return
		end
	end
end)

local hasBallCache = { value = false, time = 0 }
local function hasBallInWorkspace()
	local now = tick()
	if now - hasBallCache.time < 0.1 then
		return hasBallCache.value
	end
	hasBallCache.time = now
	hasBallCache.value = #realBalls > 0
	return hasBallCache.value
end

local EMPTY_SCREEN = {}

local function SendParry(mcf, force, curveScale)
	if not ParryRemote then return false end
	if not force and isInLobby() and not hasBallInWorkspace() then return false end
	if not mcf then
		if force then
			payloadCache.lastRefresh = 0
			payloadCache.lastScreenRefresh = 0
		end
		RefreshPayload()
		local base = payloadCache.cf or Camera.CFrame
		if not force and cfg.curveOnAutoParry and cfg.curveType and cfg.curveType ~= 'straight' then
			mcf = ApplyCurveToCFrame(base, curveScale)
			BumpCurveRamp()
		else
			mcf = base
		end
	end
	local tok = FastTokenize()
	local screenArg = next(payloadCache.screen) and payloadCache.screen or EMPTY_SCREEN
	local ok = pcall(
		OriginalParryRemoteFireServerFunc,
		ParryRemote, Hash1, Hash2, tok, 0.025, mcf, screenArg, payloadCache.aim, false
	)
	if parries <= 7 then
		bump_parries()
	end
	return ok
end

parryQueue = {}
lastParryTime = 0
MIN_PARRY_INTERVAL = 0.01
local function EnqueueParry(ball, urgency, curveScale)
	for _, item in ipairs(parryQueue) do if item.ball == ball then return end end
	local item = { ball = ball, t = tick(), u = urgency or 0, c = curveScale or 1 }
	local idx = #parryQueue + 1
	for i, other in ipairs(parryQueue) do
		if (other.u or 0) > item.u then idx = i; break end
	end
	table.insert(parryQueue, idx, item)
end

local function TryCooldownProtection()
	if not cfg.ability.cooldown_protection then return false end
	if spamActive or autospamActive or cfg.trigger then return false end
	local fa = parryCooldownState.failed_at
	if fa == 0 then return false end
	if tick() - fa >= parryCooldownState.duration then
		parryCooldownState.failed_at = 0
		return false
	end
	local ok = pcall(function()
		ReplicatedStorage.Remotes.AbilityButtonPress:Fire()
	end)
	parryCooldownState.failed_at = 0
	return ok
end
task.spawn(function()
	while true do
		if cfg.ability.cooldown_protection and ParryRemote
			and not spamActive and not autospamActive and not cfg.trigger then
			TryCooldownProtection()
		end
		task.wait(0.05)
	end
end)

local function ProcessAutoParry(ball, bID, ctx)
	if autospamActive then return end
	if ball:GetAttribute("target") ~= player.Name then return end

	if parried_balls[bID] then
		local ra = retry_at[bID]
		if not ra or tick() < ra then return end
		if (attempts[bID] or 0) >= 3 then return end
		parried_balls[bID] = nil
	end

	local cp = ctx.cp
	local z = ball:FindFirstChild("zoomies")
	if not z then return end

	local aero = ball:FindFirstChild("AeroDynamicSlashVFX")
	if aero then
		pcall(Debris.AddItem, Debris, aero, 0)
		local st = getAchaoticBallState(ball)
		st.AerodynamicTime = tick()
	end

	local tornado = ctx.tornado
	if tornado then
		local st = AchaoticBallState[bID]
		if st and st.AerodynamicTime then
			local tt = tornado:GetAttribute("TornadoTime") or 0
			if tick() - st.AerodynamicTime < tt * 0.5 + 0.15 then return end
		end
	end

	local vel = z.VectorVelocity
	local attrVel = ball:GetAttribute("Velocity")
	if typeof(attrVel) == "Vector3" and attrVel.Magnitude > vel.Magnitude then vel = attrVel end
	local spd = vel.Magnitude
	if spd < 1 then return end

	local rawPos = getBallPosition(ball)
	local rawTo = cp.Position - rawPos
	local rawDist = rawTo.Magnitude
	if rawDist < 0.01 then return end
	local rawClosing = vel:Dot(rawTo / rawDist)
	if rawClosing < 0.5 then return end

	local flight = rawDist / math.max(rawClosing, 0.1)
	local latency = ctx.latency

	local st = TrackBall(ball, bID, rawPos, vel, math.min(latency, flight))
	if st.histN < 2 then return end

	local ppos = st.predicted or rawPos
	local pvel = st.predictedVel or vel
	local toMe = cp.Position - ppos
	local predDist = toMe.Magnitude
	if predDist < 0.01 then return end
	local dirUnit = toMe / predDist
	local predClosing = pvel:Dot(dirUnit)

	local hum = cp.Parent and cp.Parent:FindFirstChildOfClass("Humanoid")
	local hitRadius = math.clamp(
		(hum and math.max(hum.HipHeight, 2) or 2.5) + 1.5 + spd * 0.006,
		3.5, 9
	)

	if st.accel then
		local aAlong = st.accel:Dot(dirUnit)
		if aAlong > 0 then
			predClosing = predClosing + aAlong * math.min(latency, flight) * 0.5
		end
	end

	if st.missDist and st.missDist > hitRadius + 8 then return end

	if predDist <= hitRadius * 1.2 then
		if predClosing > -2 or predDist < hitRadius then
			parried_balls[bID] = true
			EnqueueParry(ball, 1000, 0.35)
		end
		return
	end

	if predClosing < 0.5 then
		if rawDist <= hitRadius * 1.4 and rawClosing > 0.5 then
			parried_balls[bID] = true
			EnqueueParry(ball, 900, 0.3)
		end
		return
	end

	local tti = predDist / predClosing

	local curve = GetCurveFactor(ball, bID, vel, spd, cp.Position, hitRadius)

	local direct = math.clamp(predClosing / math.max(spd, 0.1), 0, 1)

	local window = ctx.window * (1.3 - direct * 0.5)
	local need = 0.014 + math.min(latency, 0.2) * 0.06
	if curve > 0.22 then need = need * 1.6 end

	if tti <= window * 1.25 then
		st.confirmT = (st.confirmT or 0) + ctx.dt
	else
		st.confirmT = math.max((st.confirmT or 0) - ctx.dt * 1.6, 0)
	end

	local emergency = tti <= latency * 1.5 + 0.01

	if emergency then
		parried_balls[bID] = true
		EnqueueParry(ball, 1 / math.max(tti, 0.001), math.clamp(tti / 0.10, 0.25, 0.5))
	elseif tti <= window and st.confirmT >= need then
		parried_balls[bID] = true
		EnqueueParry(ball, 1 / math.max(tti, 0.001), math.clamp(tti / 0.14, 0.35, 1))
	end
end

nearestTargetCache = { char = nil, target = nil, dist = math.huge, time = 0 }
local function GetNearestAliveTarget()
	local now = tick()
	local lp = player.Character
	if lp ~= nearestTargetCache.char or now - nearestTargetCache.time >= 0.08 then
		nearestTargetCache.char = lp
		nearestTargetCache.time = now
		if not lp or not lp.PrimaryPart then
			nearestTargetCache.target = nil
			nearestTargetCache.dist = math.huge
		else
			local aliveFolder = workspace:FindFirstChild("Alive")
			local cp, cd = nil, math.huge
			if aliveFolder then
				for _, e in ipairs(aliveFolder:GetChildren()) do
					if e ~= lp and e.PrimaryPart then
						local d = (lp.PrimaryPart.Position - e.PrimaryPart.Position).Magnitude
						if d < cd then cd = d; cp = e end
					end
				end
			end
			nearestTargetCache.target = cp
			nearestTargetCache.dist = cd
		end
	end
	return nearestTargetCache.target, nearestTargetCache.dist
end

local SPAM_DIVS = { 5.4, 5.0, 4.6, 4.2 }
local SPAM_MIN  = { 12,  14,  16,  18 }
local SPAM_MAX  = { 60,  70,  85,  100 }

local function spamReach(pingMs, closing)
	local i = 1
	if pingMs >= 220 then i = 4
	elseif pingMs >= 140 then i = 3
	elseif pingMs >= 80 then i = 2 end
	return math.clamp(closing / SPAM_DIVS[i] + pingMs * 0.025, SPAM_MIN[i], SPAM_MAX[i])
end

local function BallSpamUrgency(ball, cp, nearestDist, pingMs)
	local z = ball:FindFirstChild("zoomies")
	if not z then return 0 end
	local vel = z.VectorVelocity
	local pos = getBallPosition(ball)
	local toMe = cp.Position - pos
	local dist = toMe.Magnitude
	if dist < 0.01 then return 0 end
	local closing = vel:Dot(toMe / dist)
	if closing < 1 then return 0 end

	local reach = spamReach(pingMs, closing) * (cfg.spamThreshold or 1.0)
	if dist > reach then return 0 end

	local urgency = 1 - dist / reach
	if nearestDist > reach * 1.8 then urgency *= 0.6 end
	if parries <= 1 then urgency *= 0.5 end
	return urgency
end
local PARRY_MAX_PER_FRAME = 3
local PARRY_MAX_TTL = 0.25

local function FireTriggerInstant(ball)
	if not cfg.trigger then return end
	if not ParryRemote then return end
	if spamActive then return end
	if ball.Parent == nil then return end
	if ball:GetAttribute("target") ~= player.Name then return end
	local bID = ball:GetDebugId()
	if triggered_balls[bID] then return end
	triggered_balls[bID] = true
	if cfg.animfix then PlayParry_Animation() end
	local ok = SendParry(nil, true)
	if not ok then
		triggered_balls[bID] = nil
	end
end

HookBallForTrigger = function(ball)
	local entry = ballEntry[ball]
	if not entry or entry.triggerHooked then return end
	entry.triggerHooked = true
	local bID = entry.bID
	ball:GetAttributeChangedSignal("target"):Connect(function()
		if ball:GetAttribute("target") == player.Name then
			FireTriggerInstant(ball)
		else
			triggered_balls[bID] = nil
		end
	end)
	ball.Destroying:Connect(function()
		triggered_balls[bID] = nil
	end)
	if ball:GetAttribute("target") == player.Name then
		FireTriggerInstant(ball)
	end
end

for i = 1, #realBalls do
	local entry = realBalls[i]
	if entry and entry.ball then
		pcall(HookBallForTrigger, entry.ball)
	end
end

local function ProcessTriggerBot(ball)
	if not cfg.trigger then return end
	if spamActive then return end
	FireTriggerInstant(ball)
end

spamUrgency = 0
spamReleaseAt = 0

local spamDeadline = 0
local spamSmoothed = 0
local SPAM_MAX_BURST = 20
local SPAM_EMPTY_SCREEN = {}

local function spamInterval()
	local cps = cfg.cps or 100
	local base = cps > 0 and (1 / cps) or 0.016
	local ping = cachedPing or 100
	local pingS = math.clamp(ping / 1000, 0, 0.5)
	local compensated = math.max(base - pingS * 0.015, base * 0.55)
	if not spamActive then
		local urgency = math.clamp(spamUrgency or 0, 0, 1)
		compensated = compensated / math.max(0.3 + 0.7 * urgency, 0.3)
	end
	return math.clamp(compensated, 0.004, 1.0)
end

RunService.PreSimulation:Connect(function(dt)
	if autospamActive and not cfg.spamParry then autospamActive = false end
	if not ((spamActive or autospamActive) and ParryRemote) then
		spamDeadline = 0
		return
	end
	if not is_player_alive_and_in_alive() then
		spamDeadline = 0
		return
	end
	if cfg.animfix then SpamParry_Animation() end

	local now = os.clock()
	local remote = ParryRemote
	local fireFn = OriginalParryRemoteFireServerFunc
	if not remote or not fireFn then return end

	if spamDeadline == 0 then
		spamDeadline = now
		spamSmoothed = spamInterval()
	else
		local target = spamInterval()
		spamSmoothed = spamSmoothed + (target - spamSmoothed) * 0.2
	end

	local backlog = now - spamDeadline
	if backlog < 0 then return end

	local shots = math.floor(backlog / spamSmoothed) + 1
	if shots >= SPAM_MAX_BURST then
		shots = SPAM_MAX_BURST
		spamDeadline = now
	else
		spamDeadline += shots * spamSmoothed
	end

	RefreshPayload()
	local baseCF = payloadCache.cf or Camera.CFrame
	local mcf = baseCF
	if cfg.curveOnAutoParry and cfg.curveType and cfg.curveType ~= 'straight' then
		mcf = ApplyCurveToCFrame(baseCF)
		BumpCurveRamp()
	end

	local tok = FastTokenize()
	local sc = payloadCache.screen
	local screenArg = (sc and next(sc)) and sc or SPAM_EMPTY_SCREEN
	local aim = payloadCache.aim
	if not (aim and aim[1]) then
		local vp = Camera.ViewportSize
		aim = { vp.X / 2, vp.Y / 2 }
	end

	for _ = 1, shots do
		pcall(fireFn, remote, Hash1, Hash2, tok, 0.025, mcf, screenArg, aim, false)
		if parries <= 7 then bump_parries() end
	end
end)

RunService.PreSimulation:Connect(function(dt)
	if not ParryRemote or spamActive then return end
	local n = #realBalls
	if n == 0 then
		if autospamActive then autospamActive = false end
		return
	end
	local wantParry, wantTrigger, wantSpam = cfg.parry, cfg.trigger, cfg.spamParry
	if not (wantParry or wantTrigger or wantSpam) then
		if autospamActive then autospamActive = false end
		return
	end

	local char = player.Character
	local cp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)

	if wantSpam then
		local best = 0
		if cp then
			local pingMs = GetPing()
			local nearest, nearestDist = GetNearestAliveTarget()
			if nearest then
				for i = 1, n do
					local ball = realBalls[i].ball
					if ball.Parent then
						local u = BallSpamUrgency(ball, cp, nearestDist, pingMs)
						if u > best then best = u end
					end
				end
			end
		end
		if best > 0 then
			spamUrgency = best
			spamReleaseAt = tick() + 0.3
		elseif autospamActive and tick() < spamReleaseAt then
			spamUrgency *= 0.85
		else
			spamUrgency = 0
		end
		autospamActive = spamUrgency > 0
	else
		autospamActive = false
		spamUrgency = 0
	end

	if cp and (wantParry or wantTrigger) then
		local rp = GetPing()
		local av = cfg.accuracy
		if cfg.autoAccuracy then
			av = math.clamp(av - math.clamp((rp - 60) * 0.35, -25, 35), 0, 100)
		end
		local runtime = workspace:FindFirstChild("Runtime")
		local ctx = {
			cp = cp,
			ping = rp,
			dt = dt,
		    latency = math.clamp(rp / 1800 + 0.03, 0.02, 0.45),
		    window = math.clamp((0.52 + rp / 1800) * (1.65 - av / 100), 0.08, 1.6),
			tornado = runtime and runtime:FindFirstChild("Tornado"),
		}
		for i = 1, n do
			local entry = realBalls[i]
			if entry.ball.Parent then
				if wantTrigger then
					ProcessTriggerBot(entry.ball)
				elseif wantParry then
					ProcessAutoParry(entry.ball, entry.bID, ctx)
				end
			end
		end
	end

	local now = tick()
	local fired = 0
	while fired < PARRY_MAX_PER_FRAME and #parryQueue > 0 do
		local item = parryQueue[1]
		if not item then break end
		table.remove(parryQueue, 1)
		local ball = item.ball
		local bID = ball and ball:GetDebugId()
		local valid = ball and ball.Parent
			and (now - item.t) < PARRY_MAX_TTL
			and ball:GetAttribute("target") == player.Name
		if not valid then
			if bID then parried_balls[bID] = nil end
		else
			if cfg.animfix then PlayParry_Animation() end
			if bID then
				attempts[bID] = (attempts[bID] or 0) + 1
				retry_at[bID] = now + 0.16 + item.c * 0.12
			end
			local ok = SendParry(nil, false, item.c)
			if not ok and bID then parried_balls[bID] = nil end
			lastParryTime = now
			fired += 1
		end
	end
end)

ReplicatedStorage.Remotes.ParrySuccess.OnClientEvent:Connect(function()
	if not cfg.animfix then return end
	ParryProcessing = false
	ParryCooldownActive = false
	task.spawn(function()
		ParryLocked = true
		task.wait(0.3)
		ParryLocked = false
	end)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:FindFirstChild("Animator")
	if not animator then return end
	if AnimationController then
		for _, track in pairs(AnimationController:GetPlayingAnimationTracks(animator)) do
			if track:GetAttribute("GrabParry") then
				pcall(StopAnimation, track)
			end
		end
	end
end)

pcall(function()
	local m1StopRemote = ReplicatedStorage.Remotes:FindFirstChild("M1Stop")
	if m1StopRemote then
		m1StopRemote.Event:Connect(function(value)
			ParryM1Stop = value
		end)
	end
end)

desyncData = { CFrame = nil, Velocity = nil }
local imm = {
	hrp = nil, head = nil, headOffset = 3,
	realCF = nil, fakeCF = nil, headCF = nil,
	hooked = false, prevIndex = nil, fallback = oldIndex,
	t = 0, lastT = 0, frame = 0,
	applied = false, flagDone = false,
	errors = 0, slow = false, perfT = 0,
}
local immRay = RaycastParams.new()
immRay.FilterType = Enum.RaycastFilterType.Exclude
immRay.IgnoreWater = true

local function rawGet(inst, key)
	local f = imm.fallback
	if f then return f(inst, key) end
	return inst[key]
end

local function immClear()
	imm.hrp, imm.head = nil, nil
	imm.realCF, imm.fakeCF, imm.headCF = nil, nil, nil
	imm.applied = false
	imm.t, imm.lastT, imm.frame, imm.slow = 0, 0, 0, false
	desyncData.CFrame = nil
end

local function immRestore()
	local hrp = imm.hrp
	if imm.applied and hrp and hrp.Parent and imm.realCF then
		local vel = hrp.AssemblyLinearVelocity
		local angVel = hrp.AssemblyAngularVelocity
		pcall(function() hrp.CFrame = imm.realCF end)
		pcall(function()
			hrp.AssemblyLinearVelocity = vel
			hrp.AssemblyAngularVelocity = angVel
		end)
	end
	imm.applied = false
	imm.realCF, imm.fakeCF, imm.headCF = nil, nil, nil
	desyncData.CFrame = nil
end

local function immHookFn(self, key)
	if self == imm.hrp then
		if key == "CFrame" then
			local r = imm.realCF
			if r then return r end
		end
	elseif self == imm.head then
		if key == "CFrame" then
			local h = imm.headCF
			if h then return h end
		end
	end
	local f = imm.fallback
	if not f then return nil end
	return f(self, key)
end
local immHook = (newcclosure or function(f) return f end)(immHookFn)

local function SetImmortalityHook(on)
	on = on and cfg.immortality and cfg.imm.hook == true
	if on then
		if imm.hooked then return end
		local mt = getrawmetatable(game)
		if not mt then return end
		if mt.__index == immHook then
			imm.hooked = true
			return
		end
		local old
		local ok = pcall(function()
			old = hookmetamethod(game, "__index", immHook)
		end)
		if not ok or type(old) ~= "function" then
			if type(old) == "function" then pcall(hookmetamethod, game, "__index", old) end
			return
		end
		imm.prevIndex = old
		imm.fallback = old
		imm.hooked = true
	elseif imm.hooked then
		imm.hooked = false
		local prev = imm.prevIndex
		imm.prevIndex = nil
		if prev then
			imm.fallback = prev
			local restored = type(restorefunction) == "function" and pcall(restorefunction, prev)
			if not restored then pcall(hookmetamethod, game, "__index", prev) end
		else
			imm.fallback = oldIndex
		end
	end
end

RunService.RenderStepped:Connect(function()
	if imm.hrp then immRestore() end
end)

RunService.Heartbeat:Connect(function(dt)
	if not cfg.immortality then
		if imm.hrp then
			immRestore()
			immClear()
			if imm.flagDone then
				imm.flagDone = false
				if type(setfflag) == "function" then pcall(setfflag, "S2PhysicsSenderRate", "20") end
			end
		end
		return
	end

	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hum or hum.Health <= 0 then return end
	if hrp.Anchored or hum.Sit or isInLobby() then
		if imm.applied then immRestore() end
		return
	end

	local radius = math.clamp(cfg.imm.radius or 0, 0, 30)
	local mid = ((cfg.imm.height or 0) + (cfg.imm.depth or 0)) * 0.5
	local amp = ((cfg.imm.height or 0) - (cfg.imm.depth or 0)) * 0.5
	if radius < 0.05 and math.abs(mid) < 0.05 and math.abs(amp) < 0.05 then
		if imm.applied then immRestore() end
		return
	end

	imm.hrp = hrp
	imm.head = char:FindFirstChild("Head")
	imm.headOffset = hrp.Size.Y / 2 + 0.5

	if not imm.flagDone then
		imm.flagDone = true
		if type(setfflag) == "function" then pcall(setfflag, "S2PhysicsSenderRate", "30") end
	end

	dt = math.clamp(dt, 0.001, 0.1)
	imm.slow = dt > 0.028
	imm.frame = (imm.frame + 1) % 2
	if (cfg.imm.lite or imm.slow) and imm.frame ~= 0 then return end

	local realCF = rawGet(hrp, "CFrame")
	if typeof(realCF) ~= "CFrame" then return end

	imm.realCF = realCF
	desyncData.CFrame = realCF
	imm.headCF = realCF + Vector3.new(0, imm.headOffset, 0)

	imm.t = (imm.t + dt) % 3600
	local ang = imm.t * math.pi * 2 * (cfg.imm.angle or 0) / 5
	local yo = mid + math.sin(imm.t * 6) * amp

	local baseX = realCF.Position.X + math.cos(ang) * radius
	local baseZ = realCF.Position.Z + math.sin(ang) * radius
	local finalY = realCF.Position.Y + yo
	local snapped = false

	if cfg.imm.ground ~= false then
		immRay.FilterDescendantsInstances = { char }
		local origin = Vector3.new(baseX, realCF.Position.Y + hrp.Size.Y * 0.5 + 4, baseZ)
		local hit = workspace:Raycast(origin, Vector3.new(0, -(hrp.Size.Y + 30), 0), immRay)
		if hit then
			local floorY = hit.Position.Y + hrp.Size.Y * 0.5 + 0.05
			finalY = floorY + math.max(yo, 0)
			snapped = true
		end
	end

	imm.fakeCF = CFrame.new(baseX, finalY, baseZ) * (realCF - realCF.Position)

	local vel = hrp.AssemblyLinearVelocity
	local angVel = hrp.AssemblyAngularVelocity
	if snapped and math.abs(realCF.Position.Y - finalY) < 2 and vel.Y < 6 then
		vel = Vector3.new(vel.X, 0, vel.Z)
	end

	imm.applied = false
	if pcall(function() hrp.CFrame = imm.fakeCF end) then
		pcall(function()
			hrp.AssemblyLinearVelocity = vel
			hrp.AssemblyAngularVelocity = angVel
		end)
		imm.applied = true
		imm.errors = 0
	else
		imm.errors += 1
		if imm.errors >= 5 then
			imm.errors = 0
			cfg.immortality = false
			pcall(SetImmortalityHook, false)
			immRestore()
			immClear()
		end
	end
end)

if cfg.immortality then SetImmortalityHook(true) end

ScreenGui = Instance.new("ScreenGui")
coreGui = game:FindFirstChild("CoreGui")
if coreGui then
	pcall(function() ScreenGui.Parent = coreGui end)
end
if not ScreenGui.Parent then
	ScreenGui.Parent = player:WaitForChild("PlayerGui")
end
ScreenGui.ResetOnSpawn = false
local function MakeDraggable(frame, onDrag, id)
	local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
	local targetPos = nil
	local conn = nil

	local function step(dt)
		if not targetPos then
			if conn then conn:Disconnect(); conn = nil end
			return
		end
		local c = frame.Position
		local a = math.clamp(dt * 25, 0, 1)
		local nx = c.X.Offset + (targetPos.X.Offset - c.X.Offset) * a
		local ny = c.Y.Offset + (targetPos.Y.Offset - c.Y.Offset) * a
		local settledX = math.abs(nx - targetPos.X.Offset) < 0.5
		local settledY = math.abs(ny - targetPos.Y.Offset) < 0.5
		if settledX then nx = targetPos.X.Offset end
		if settledY then ny = targetPos.Y.Offset end
		frame.Position = UDim2.new(targetPos.X.Scale, nx, targetPos.Y.Scale, ny)
		if onDrag then onDrag(frame.Position) end
		if settledX and settledY then targetPos = nil end
	end

	function ensureDragConn()
		if conn then return end
		conn = RunService.RenderStepped:Connect(step)
	end
	frame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true; dragStart = input.Position; startPos = frame.Position; targetPos = startPos
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if id and cfg.saveButtonPositions then
						cfg.buttonPositions[id] = {
							X = { S = frame.Position.X.Scale, O = frame.Position.X.Offset },
							Y = { S = frame.Position.Y.Scale, O = frame.Position.Y.Offset }
						}
					end
				end
			end)
		end
	end)
	frame.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local d = input.Position - dragStart
			targetPos = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			ensureDragConn()
		end
	end)
	if id then
		local s = cfg.buttonPositions[id]
		if s then
			frame.Position = UDim2.new(s.X.S, s.X.O, s.Y.S, s.Y.O)
			targetPos = frame.Position
			ensureDragConn()
		end
		frameResetters[id] = function()
			local p = DEFAULT_POSITIONS[id]
			if p then
				frame.Position = p
				targetPos = p
				ensureDragConn()
				if onDrag then onDrag(p) end
			end
		end
	end
end
ORANGE = Color3.fromRGB(255, 140, 0)
DARK_GREY = Color3.fromRGB(30, 30, 30)
WHITE = Color3.fromRGB(255, 255, 255)
GREY_TXT = Color3.fromRGB(130, 130, 130)
local function CreateStyledButton(parent, text)
	local Btn = Instance.new("TextButton", parent)
	Btn.Size = UDim2.new(1, -20, 1, -20)
	Btn.Position = UDim2.new(0, 10, 0, 10)
	Btn.BackgroundColor3 = DARK_GREY; Btn.Text = ""; Btn.AutoButtonColor = false
	Instance.new("UICorner", Btn).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", Btn)
	st.Color = ORANGE; st.Transparency = 0.5; st.Thickness = 1
	local l = Instance.new("TextLabel", Btn)
	l.Size = UDim2.new(1, -20, 1, 0); l.Position = UDim2.new(0, 10, 0, 0)
	l.BackgroundTransparency = 1; l.Text = text; l.TextColor3 = ORANGE
	l.Font = Enum.Font.GothamBold; l.TextSize = 14; l.TextXAlignment = Enum.TextXAlignment.Center
	Btn.MouseEnter:Connect(function()
		if st.Transparency ~= 0 then TweenService:Create(st, TweenInfo.new(0.25), {Transparency = 0.1}):Play() end
	end)
	Btn.MouseLeave:Connect(function()
		if st.Transparency ~= 0 then TweenService:Create(st, TweenInfo.new(0.25), {Transparency = 0.5}):Play() end
	end)
	return Btn, l, st
end
local function SetButtonActive(active, btn, label, stroke)
	if active then
		TweenService:Create(btn, TweenInfo.new(0.3), {BackgroundColor3 = ORANGE}):Play()
		TweenService:Create(label, TweenInfo.new(0.3), {TextColor3 = WHITE}):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), {Transparency = 0}):Play()
	else
		TweenService:Create(btn, TweenInfo.new(0.3), {BackgroundColor3 = DARK_GREY}):Play()
		TweenService:Create(label, TweenInfo.new(0.3), {TextColor3 = ORANGE}):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), {Transparency = 0.5}):Play()
	end
end
local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size = UDim2.new(0, 130, 0, 60); MainFrame.Position = DEFAULT_POSITIONS.MainFrame
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); MainFrame.BackgroundTransparency = 0.25
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", MainFrame).Color = ORANGE
MakeDraggable(MainFrame, nil, "MainFrame")
local StatusBtn, StatusLabel, StatusStroke = CreateStyledButton(MainFrame, "SPAM")
local TBFrame = Instance.new("Frame", ScreenGui)
TBFrame.Size = UDim2.new(0, 130, 0, 60); TBFrame.Position = DEFAULT_POSITIONS.TBFrame
TBFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); TBFrame.BackgroundTransparency = 0.25
Instance.new("UICorner", TBFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", TBFrame).Color = ORANGE
MakeDraggable(TBFrame, nil, "TBFrame"); TBFrame.Visible = false
local TBBtn, TBLabel, TBStroke = CreateStyledButton(TBFrame, "TRIGGER")
local ImmFrame = Instance.new("Frame", ScreenGui)
ImmFrame.Size = UDim2.new(0, 130, 0, 60); ImmFrame.Position = DEFAULT_POSITIONS.ImmFrame
ImmFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); ImmFrame.BackgroundTransparency = 0.25
Instance.new("UICorner", ImmFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", ImmFrame).Color = ORANGE
MakeDraggable(ImmFrame, nil, "ImmFrame"); ImmFrame.Visible = false
local ImmBtn, ImmLabel, ImmStroke = CreateStyledButton(ImmFrame, "IMMORTAL")
statsFrame = Instance.new("Frame", ScreenGui)
statsFrame.Size = UDim2.new(0, 160, 0, 40); statsFrame.Position = DEFAULT_POSITIONS.statsFrame
statsFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); statsFrame.BackgroundTransparency = 0.25
Instance.new("UICorner", statsFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", statsFrame).Color = ORANGE
MakeDraggable(statsFrame, nil, "statsFrame"); statsFrame.Visible = false
currentLabel = Instance.new("TextLabel", statsFrame)
currentLabel.Size = UDim2.new(1, -10, 1, -10); currentLabel.Position = UDim2.new(0, 5, 0, 5)
currentLabel.BackgroundTransparency = 1; currentLabel.Text = "⚡ 0.0 | 📈 0.0"
currentLabel.TextColor3 = Color3.fromRGB(255, 200, 100); currentLabel.Font = Enum.Font.GothamBold
currentLabel.TextSize = 12
local fpsFrame = Instance.new("Frame", ScreenGui)
fpsFrame.Size = UDim2.new(0, 150, 0, 26); fpsFrame.Position = DEFAULT_POSITIONS.fpsFrame
fpsFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); fpsFrame.BackgroundTransparency = 0.25
Instance.new("UICorner", fpsFrame).CornerRadius = UDim.new(0, 8)
Instance.new("UIStroke", fpsFrame).Color = ORANGE
MakeDraggable(fpsFrame, nil, "fpsFrame"); fpsFrame.Visible = false
local fpsLabel = Instance.new("TextLabel", fpsFrame)
fpsLabel.Size = UDim2.new(1, -10, 1, -6); fpsLabel.Position = UDim2.new(0, 5, 0, 3)
fpsLabel.BackgroundTransparency = 1; fpsLabel.Text = "FPS: 0 | PING: 0 ms"
fpsLabel.TextColor3 = Color3.fromRGB(255, 200, 100); fpsLabel.Font = Enum.Font.GothamBold
fpsLabel.TextSize = 11; fpsLabel.TextXAlignment = Enum.TextXAlignment.Center
local smoothedFps = 120
RunService.RenderStepped:Connect(function(dt)
	if not fpsFrame.Visible then return end
	if dt > 0 then smoothedFps = smoothedFps + (1 / dt - smoothedFps) * 0.2 end
	fpsLabel.Text = string.format("FPS: %d | PING: %d ms", math.floor(smoothedFps + 0.5), math.floor(GetPing() + 0.5))
end)

CurveMainFrame, CurveDropdown, CurveMainBtn = nil, nil, nil
isCurveOpen = false
CurveSelected = cfg.curveType or 'straight'
CurveBtnStyles = {}
CURVE_LIST = {"straight","dot","backwards","up","down","left","right","spin","helix","chaos","random"}
local function UpdateCurveUI()
	if not CurveMainBtn then return end
	CurveMainBtn.Text = "CURVE: " .. string.upper(CurveSelected)
	if CurveDropdown then
		for name, style in pairs(CurveBtnStyles) do
			local active = (name == CurveSelected)
			if active then
				TweenService:Create(style.label, TweenInfo.new(0.4), {TextColor3 = WHITE}):Play()
				TweenService:Create(style.stroke, TweenInfo.new(0.4), {Transparency = 0}):Play()
				TweenService:Create(style.iconStroke, TweenInfo.new(0.4), {Color = WHITE, Transparency = 0}):Play()
				TweenService:Create(style.dot, TweenInfo.new(0.3), {BackgroundColor3 = Color3.fromRGB(0, 220, 90)}):Play()
			else
				TweenService:Create(style.label, TweenInfo.new(0.4), {TextColor3 = ORANGE}):Play()
				TweenService:Create(style.stroke, TweenInfo.new(0.4), {Transparency = 0.6}):Play()
				TweenService:Create(style.iconStroke, TweenInfo.new(0.4), {Color = ORANGE, Transparency = 0.4}):Play()
				TweenService:Create(style.dot, TweenInfo.new(0.3), {BackgroundColor3 = Color3.fromRGB(70, 70, 70)}):Play()
			end
		end
	end
end
local function CreateCurveUI()
	CurveMainFrame = Instance.new("Frame", ScreenGui)
	CurveMainFrame.Size = UDim2.new(0, 150, 0, 45); CurveMainFrame.Position = DEFAULT_POSITIONS.CurveMainFrame
	CurveMainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); CurveMainFrame.BackgroundTransparency = 0.1
	Instance.new("UICorner", CurveMainFrame).CornerRadius = UDim.new(0, 10)
	Instance.new("UIStroke", CurveMainFrame).Color = ORANGE
	CurveMainFrame.Visible = false
	CurveMainBtn = Instance.new("TextButton", CurveMainFrame)
	CurveMainBtn.Size = UDim2.new(1, -10, 1, -10); CurveMainBtn.Position = UDim2.new(0, 5, 0, 5)
	CurveMainBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	CurveMainBtn.Text = "CURVE: " .. string.upper(CurveSelected)
	CurveMainBtn.TextColor3 = ORANGE; CurveMainBtn.Font = Enum.Font.GothamBold; CurveMainBtn.TextSize = 13
	Instance.new("UICorner", CurveMainBtn).CornerRadius = UDim.new(0, 8)
	CurveDropdown = Instance.new("Frame", ScreenGui)
	CurveDropdown.Size = UDim2.new(0, 150, 0, #CURVE_LIST * 28 + 10)
	CurveDropdown.Position = UDim2.new(0.5, -75, 0.35, 48)
	CurveDropdown.BackgroundColor3 = Color3.fromRGB(15, 15, 15); CurveDropdown.BackgroundTransparency = 0.05
	Instance.new("UICorner", CurveDropdown).CornerRadius = UDim.new(0, 10)
	Instance.new("UIStroke", CurveDropdown).Color = ORANGE
	CurveDropdown.Visible = false
	for i = 1, #CURVE_LIST do
		local cname = CURVE_LIST[i]
		local btn = Instance.new("TextButton", CurveDropdown)
		btn.Size = UDim2.new(1, -10, 0, 26)
		btn.Position = UDim2.new(0, 5, 0, 5 + (i - 1) * 28)
		btn.BackgroundColor3 = Color3.fromRGB(25, 25, 25); btn.Text = ""; btn.AutoButtonColor = false
		btn.Name = cname
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
		local bS = Instance.new("UIStroke", btn)
		bS.Color = ORANGE; bS.Transparency = 0.6; bS.Thickness = 1
		local ic = Instance.new("Frame", btn)
		ic.Size = UDim2.new(0, 8, 0, 8); ic.Position = UDim2.new(0, 10, 0.5, -4)
		ic.BackgroundColor3 = Color3.fromRGB(0, 0, 0); ic.BorderSizePixel = 0
		Instance.new("UICorner", ic).CornerRadius = UDim.new(0, 2)
		local icS = Instance.new("UIStroke", ic)
		icS.Color = ORANGE; icS.Transparency = 0.4; icS.Thickness = 1
		local lbl = Instance.new("TextLabel", btn)
		lbl.Size = UDim2.new(1, -40, 1, 0); lbl.Position = UDim2.new(0, 24, 0, 0)
		lbl.BackgroundTransparency = 1; lbl.Text = string.upper(cname)
		lbl.TextColor3 = ORANGE; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		local dot = Instance.new("Frame", btn)
		dot.Size = UDim2.new(0, 6, 0, 6); dot.Position = UDim2.new(1, -14, 0.5, -3)
		dot.BackgroundColor3 = Color3.fromRGB(70, 70, 70); dot.BorderSizePixel = 0
		Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
		CurveBtnStyles[cname] = { label = lbl, stroke = bS, iconStroke = icS, dot = dot }
		btn.MouseButton1Click:Connect(function()
			CurveSelected = cname; cfg.curveType = cname
			ResetCurveLast()
			UpdateCurveUI(); isCurveOpen = false; CurveDropdown.Visible = false
			SaveConfig()
		end)
	end
	UpdateCurveUI()
	CurveMainBtn.MouseButton1Click:Connect(function()
		if not CurveMainFrame.Visible then return end
		isCurveOpen = not isCurveOpen
		CurveDropdown.Visible = isCurveOpen
		if isCurveOpen then UpdateCurveUI() end
	end)
	MakeDraggable(CurveMainFrame, function(pos)
		if CurveDropdown then CurveDropdown.Position = UDim2.new(pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset + 48) end
	end, "CurveMainFrame")
end
CreateCurveUI()
local function SetCurveTypeFromUI(newType)
	if CurveSelected == newType then return end
	CurveSelected = newType; cfg.curveType = newType
	ResetCurveLast(); UpdateCurveUI()
end

KeybindMainFrame, KeybindDropdown = nil, nil
isKeybindOpen = false
ActiveBindTarget = nil
isCurveListOpen = false
KeyBindData = {
	spam = Enum.KeyCode.P,
	trigger = Enum.KeyCode.T,
	curve = {},
}
if _G._417_savedBinds then
	local sb = _G._417_savedBinds
	local function parseKey(str)
		if type(str) ~= "string" then return nil end
		if str == "NONE" or str == "None" then return NONE end
		return Enum.KeyCode[str]
	end
	local s = parseKey(sb.spam); if s then KeyBindData.spam = s end
	local t = parseKey(sb.trigger); if t then KeyBindData.trigger = t end
	if type(sb.curve) == "table" then
		for cname, kn in pairs(sb.curve) do
			local k = parseKey(kn)
			if k then KeyBindData.curve[cname] = k end
		end
	end
end
local function SaveBinds()
	local saved = {
		spam = KeyBindData.spam and KeyBindData.spam.Name or "NONE",
		trigger = KeyBindData.trigger and KeyBindData.trigger.Name or "NONE",
		curve = {},
	}
	for cname, kc in pairs(KeyBindData.curve) do
		saved.curve[cname] = kc and kc.Name or "NONE"
	end
	_G._417_savedBinds = saved
	SaveConfig()
end
KeybindBtnStyles = {}
curveRows = {}
spamRowBtn, triggerRowBtn, curveHeaderArrow, CurvesContainer = nil, nil, nil, nil
BASE_HEIGHT = 162
CURVE_ROW_STRIDE = 38
local function isBound(kc) return kc ~= nil and kc ~= NONE end
local function UpdateKeybindUI()
	if spamRowBtn then
		if isBound(KeyBindData.spam) then
			spamRowBtn.Text = KeyBindData.spam.Name
			spamRowBtn.TextColor3 = WHITE
		else
			spamRowBtn.Text = "NONE"
			spamRowBtn.TextColor3 = GREY_TXT
		end
	end
	if triggerRowBtn then
		if isBound(KeyBindData.trigger) then
			triggerRowBtn.Text = KeyBindData.trigger.Name
			triggerRowBtn.TextColor3 = WHITE
		else
			triggerRowBtn.Text = "NONE"
			triggerRowBtn.TextColor3 = GREY_TXT
		end
	end
	for cname, ref in pairs(curveRows) do
		local kc = KeyBindData.curve[cname]
		if isBound(kc) then
			ref.keyBtn.Text = kc.Name
			ref.keyBtn.TextColor3 = WHITE
		else
			ref.keyBtn.Text = "NONE"
			ref.keyBtn.TextColor3 = GREY_TXT
		end
		if cfg.curveType == cname then
			ref.rowStroke.Color = Color3.fromRGB(0, 220, 90)
			ref.rowStroke.Transparency = 0.1
		else
			ref.rowStroke.Color = ORANGE
			ref.rowStroke.Transparency = 0.6
		end
	end
	if curveHeaderArrow then
		curveHeaderArrow.Text = isCurveListOpen and "▼" or "▶"
	end
	for name, style in pairs(KeybindBtnStyles) do
		local active = false
		if ActiveBindTarget then
			local cur = nil
			if ActiveBindTarget.kind == "spam" then cur = KeyBindData.spam
			elseif ActiveBindTarget.kind == "trigger" then cur = KeyBindData.trigger
			elseif ActiveBindTarget.kind == "curve" then cur = KeyBindData.curve[ActiveBindTarget.name] end
			if name == "NONE" then
				active = not isBound(cur)
			else
				active = isBound(cur) and cur.Name == name
			end
		end
		if active then
			TweenService:Create(style.label, TweenInfo.new(0.2), {TextColor3 = WHITE}):Play()
			TweenService:Create(style.stroke, TweenInfo.new(0.2), {Transparency = 0}):Play()
			TweenService:Create(style.iconStroke, TweenInfo.new(0.2), {Color = WHITE, Transparency = 0}):Play()
			TweenService:Create(style.dot, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(0, 220, 90)}):Play()
		else
			TweenService:Create(style.label, TweenInfo.new(0.2), {TextColor3 = name == "NONE" and GREY_TXT or ORANGE}):Play()
			TweenService:Create(style.stroke, TweenInfo.new(0.2), {Transparency = 0.6}):Play()
			TweenService:Create(style.iconStroke, TweenInfo.new(0.2), {Color = ORANGE, Transparency = 0.4}):Play()
			TweenService:Create(style.dot, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(70, 70, 70)}):Play()
		end
	end
end
local function OpenBindPicker(kind, curveName)
	ActiveBindTarget = { kind = kind, name = curveName }
	isKeybindOpen = true
	KeybindDropdown.Visible = true
	local pos = KeybindMainFrame.Position
	KeybindDropdown.Position = UDim2.new(pos.X.Scale, pos.X.Offset + 228, pos.Y.Scale, pos.Y.Offset)
	UpdateKeybindUI()
end
local function CreateKeybindUI()
	KeybindMainFrame = Instance.new("Frame", ScreenGui)
	KeybindMainFrame.Size = UDim2.new(0, 220, 0, BASE_HEIGHT)
	KeybindMainFrame.Position = DEFAULT_POSITIONS.KeybindMainFrame
	KeybindMainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); KeybindMainFrame.BackgroundTransparency = 0.1
	Instance.new("UICorner", KeybindMainFrame).CornerRadius = UDim.new(0, 10)
	Instance.new("UIStroke", KeybindMainFrame).Color = ORANGE
	KeybindMainFrame.ClipsDescendants = true
	KeybindMainFrame.Visible = false
	local title = Instance.new("TextLabel", KeybindMainFrame)
	title.Size = UDim2.new(1, -16, 0, 24); title.Position = UDim2.new(0, 8, 0, 6)
	title.BackgroundTransparency = 1; title.Text = "KEY BINDINGS"
	title.TextColor3 = ORANGE; title.Font = Enum.Font.GothamBold; title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Center
	local spamRow = Instance.new("Frame", KeybindMainFrame)
	spamRow.Size = UDim2.new(1, -16, 0, 36); spamRow.Position = UDim2.new(0, 8, 0, 34)
	spamRow.BackgroundColor3 = Color3.fromRGB(28, 28, 28); spamRow.BorderSizePixel = 0
	Instance.new("UICorner", spamRow).CornerRadius = UDim.new(0, 6)
	local sStr = Instance.new("UIStroke", spamRow)
	sStr.Color = ORANGE; sStr.Transparency = 0.6; sStr.Thickness = 1
	local sLbl = Instance.new("TextLabel", spamRow)
	sLbl.Size = UDim2.new(0.5, -8, 1, 0); sLbl.Position = UDim2.new(0, 14, 0, 0)
	sLbl.BackgroundTransparency = 1; sLbl.Text = "SPAM"
	sLbl.TextColor3 = ORANGE; sLbl.Font = Enum.Font.GothamBold; sLbl.TextSize = 12
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	spamRowBtn = Instance.new("TextButton", spamRow)
	spamRowBtn.Size = UDim2.new(0.5, -14, 1, -8); spamRowBtn.Position = UDim2.new(0.5, 0, 0, 4)
	spamRowBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	spamRowBtn.Text = isBound(KeyBindData.spam) and KeyBindData.spam.Name or "NONE"
	spamRowBtn.TextColor3 = isBound(KeyBindData.spam) and WHITE or GREY_TXT
	spamRowBtn.Font = Enum.Font.GothamBold; spamRowBtn.TextSize = 11; spamRowBtn.AutoButtonColor = false
	Instance.new("UICorner", spamRowBtn).CornerRadius = UDim.new(0, 5)
	local sKS = Instance.new("UIStroke", spamRowBtn)
	sKS.Color = ORANGE; sKS.Transparency = 0.3; sKS.Thickness = 1
	spamRowBtn.MouseEnter:Connect(function() TweenService:Create(sKS, TweenInfo.new(0.2), {Transparency = 0}):Play() end)
	spamRowBtn.MouseLeave:Connect(function() TweenService:Create(sKS, TweenInfo.new(0.2), {Transparency = 0.3}):Play() end)
	spamRowBtn.MouseButton1Click:Connect(function() OpenBindPicker("spam", nil) end)
	local trigRow = Instance.new("Frame", KeybindMainFrame)
	trigRow.Size = UDim2.new(1, -16, 0, 36); trigRow.Position = UDim2.new(0, 8, 0, 74)
	trigRow.BackgroundColor3 = Color3.fromRGB(28, 28, 28); trigRow.BorderSizePixel = 0
	Instance.new("UICorner", trigRow).CornerRadius = UDim.new(0, 6)
	local tStr = Instance.new("UIStroke", trigRow)
	tStr.Color = ORANGE; tStr.Transparency = 0.6; tStr.Thickness = 1
	local tLbl = Instance.new("TextLabel", trigRow)
	tLbl.Size = UDim2.new(0.5, -8, 1, 0); tLbl.Position = UDim2.new(0, 14, 0, 0)
	tLbl.BackgroundTransparency = 1; tLbl.Text = "TRIGGER"
	tLbl.TextColor3 = ORANGE; tLbl.Font = Enum.Font.GothamBold; tLbl.TextSize = 12
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	triggerRowBtn = Instance.new("TextButton", trigRow)
	triggerRowBtn.Size = UDim2.new(0.5, -14, 1, -8); triggerRowBtn.Position = UDim2.new(0.5, 0, 0, 4)
	triggerRowBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	triggerRowBtn.Text = isBound(KeyBindData.trigger) and KeyBindData.trigger.Name or "NONE"
	triggerRowBtn.TextColor3 = isBound(KeyBindData.trigger) and WHITE or GREY_TXT
	triggerRowBtn.Font = Enum.Font.GothamBold; triggerRowBtn.TextSize = 11; triggerRowBtn.AutoButtonColor = false
	Instance.new("UICorner", triggerRowBtn).CornerRadius = UDim.new(0, 5)
	local tKS = Instance.new("UIStroke", triggerRowBtn)
	tKS.Color = ORANGE; tKS.Transparency = 0.3; tKS.Thickness = 1
	triggerRowBtn.MouseEnter:Connect(function() TweenService:Create(tKS, TweenInfo.new(0.2), {Transparency = 0}):Play() end)
	triggerRowBtn.MouseLeave:Connect(function() TweenService:Create(tKS, TweenInfo.new(0.2), {Transparency = 0.3}):Play() end)
	triggerRowBtn.MouseButton1Click:Connect(function() OpenBindPicker("trigger", nil) end)
	local curveHeader = Instance.new("TextButton", KeybindMainFrame)
	curveHeader.Size = UDim2.new(1, -16, 0, 36); curveHeader.Position = UDim2.new(0, 8, 0, 114)
	curveHeader.BackgroundColor3 = Color3.fromRGB(28, 28, 28); curveHeader.BorderSizePixel = 0
	curveHeader.Text = ""; curveHeader.AutoButtonColor = false
	Instance.new("UICorner", curveHeader).CornerRadius = UDim.new(0, 6)
	local cHStr = Instance.new("UIStroke", curveHeader)
	cHStr.Color = ORANGE; cHStr.Transparency = 0.6; cHStr.Thickness = 1
	local cHLbl = Instance.new("TextLabel", curveHeader)
	cHLbl.Size = UDim2.new(1, -50, 1, 0); cHLbl.Position = UDim2.new(0, 14, 0, 0)
	cHLbl.BackgroundTransparency = 1; cHLbl.Text = "CURVE"
	cHLbl.TextColor3 = ORANGE; cHLbl.Font = Enum.Font.GothamBold; cHLbl.TextSize = 12
	cHLbl.TextXAlignment = Enum.TextXAlignment.Left
	curveHeaderArrow = Instance.new("TextLabel", curveHeader)
	curveHeaderArrow.Size = UDim2.new(0, 30, 1, 0); curveHeaderArrow.Position = UDim2.new(1, -34, 0, 0)
	curveHeaderArrow.BackgroundTransparency = 1; curveHeaderArrow.Text = "▶"
	curveHeaderArrow.TextColor3 = ORANGE; curveHeaderArrow.Font = Enum.Font.GothamBold; curveHeaderArrow.TextSize = 12
	curveHeaderArrow.TextXAlignment = Enum.TextXAlignment.Center
	curveHeader.MouseEnter:Connect(function() TweenService:Create(cHStr, TweenInfo.new(0.2), {Transparency = 0}):Play() end)
	curveHeader.MouseLeave:Connect(function() TweenService:Create(cHStr, TweenInfo.new(0.2), {Transparency = 0.6}):Play() end)
	CurvesContainer = Instance.new("Frame", KeybindMainFrame)
	CurvesContainer.Size = UDim2.new(1, 0, 0, #CURVE_LIST * CURVE_ROW_STRIDE)
	CurvesContainer.Position = UDim2.new(0, 0, 0, 158)
	CurvesContainer.BackgroundTransparency = 1
	CurvesContainer.Visible = false
	for i, cname in ipairs(CURVE_LIST) do
		local row = Instance.new("Frame", CurvesContainer)
		row.Size = UDim2.new(1, -16, 0, 34); row.Position = UDim2.new(0, 8, 0, (i - 1) * CURVE_ROW_STRIDE)
		row.BackgroundColor3 = Color3.fromRGB(25, 25, 25); row.BorderSizePixel = 0
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
		local rStr = Instance.new("UIStroke", row)
		rStr.Color = ORANGE; rStr.Transparency = 0.6; rStr.Thickness = 1
		local lbl = Instance.new("TextLabel", row)
		lbl.Size = UDim2.new(0.5, -8, 1, 0); lbl.Position = UDim2.new(0, 20, 0, 0)
		lbl.BackgroundTransparency = 1; lbl.Text = string.upper(cname)
		lbl.TextColor3 = ORANGE; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		local kb = Instance.new("TextButton", row)
		kb.Size = UDim2.new(0.5, -22, 1, -8); kb.Position = UDim2.new(0.5, 2, 0, 4)
		kb.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		kb.Text = "NONE"; kb.TextColor3 = GREY_TXT
		kb.Font = Enum.Font.GothamBold; kb.TextSize = 10; kb.AutoButtonColor = false
		Instance.new("UICorner", kb).CornerRadius = UDim.new(0, 5)
		local kStr = Instance.new("UIStroke", kb)
		kStr.Color = ORANGE; kStr.Transparency = 0.3; kStr.Thickness = 1
		kb.MouseEnter:Connect(function() TweenService:Create(kStr, TweenInfo.new(0.2), {Transparency = 0}):Play() end)
		kb.MouseLeave:Connect(function() TweenService:Create(kStr, TweenInfo.new(0.2), {Transparency = 0.3}):Play() end)
		kb.MouseButton1Click:Connect(function() OpenBindPicker("curve", cname) end)
		curveRows[cname] = { keyBtn = kb, rowStroke = rStr, row = row }
	end
	curveHeader.MouseButton1Click:Connect(function()
		isCurveListOpen = not isCurveListOpen
		CurvesContainer.Visible = isCurveListOpen
		local th = BASE_HEIGHT + (isCurveListOpen and (#CURVE_LIST * CURVE_ROW_STRIDE) or 0)
		TweenService:Create(KeybindMainFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(0, 220, 0, th)}):Play()
		UpdateKeybindUI()
	end)
	KeybindDropdown = Instance.new("ScrollingFrame", ScreenGui)
	KeybindDropdown.Size = UDim2.new(0, 160, 0, 320)
	KeybindDropdown.Position = UDim2.new(0.5, 100, 0.45, 0)
	KeybindDropdown.BackgroundColor3 = Color3.fromRGB(15, 15, 15); KeybindDropdown.BackgroundTransparency = 0.05
	KeybindDropdown.BorderSizePixel = 0
	KeybindDropdown.CanvasSize = UDim2.new(0, 0, 0, 0)
	KeybindDropdown.ScrollBarThickness = 3
	KeybindDropdown.ScrollBarImageColor3 = ORANGE
	Instance.new("UICorner", KeybindDropdown).CornerRadius = UDim.new(0, 10)
	Instance.new("UIStroke", KeybindDropdown).Color = ORANGE
	KeybindDropdown.Visible = false
	local listLayout = Instance.new("UIListLayout", KeybindDropdown)
	listLayout.Padding = UDim.new(0, 2)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local letters = {
		"NONE",
		"A","B","C","D","E","F","G","H","I","J","K","L","M",
		"N","O","P","Q","R","S","T","U","V","W","X","Y","Z",
		"Space","LeftShift","RightShift","LeftControl","RightControl",
		"LeftAlt","RightAlt","Tab","CapsLock","Escape",
		"F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12"
	}
	for i, keyName in ipairs(letters) do
		local btn = Instance.new("TextButton", KeybindDropdown)
		btn.Size = UDim2.new(1, -8, 0, 26)
		btn.LayoutOrder = i
		btn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
		btn.Text = ""; btn.AutoButtonColor = false
		btn.Name = keyName
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
		local bS = Instance.new("UIStroke", btn)
		bS.Color = ORANGE; bS.Transparency = 0.6; bS.Thickness = 1
		local ic = Instance.new("Frame", btn)
		ic.Size = UDim2.new(0, 8, 0, 8); ic.Position = UDim2.new(0, 10, 0.5, -4)
		ic.BackgroundColor3 = Color3.fromRGB(0, 0, 0); ic.BorderSizePixel = 0
		Instance.new("UICorner", ic).CornerRadius = UDim.new(0, 2)
		local icS = Instance.new("UIStroke", ic)
		icS.Color = ORANGE; icS.Transparency = 0.4; icS.Thickness = 1
		local lbl = Instance.new("TextLabel", btn)
		lbl.Size = UDim2.new(1, -40, 1, 0); lbl.Position = UDim2.new(0, 24, 0, 0)
		lbl.BackgroundTransparency = 1; lbl.Text = keyName
		lbl.TextColor3 = (keyName == "NONE") and GREY_TXT or ORANGE
		lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		local dot = Instance.new("Frame", btn)
		dot.Size = UDim2.new(0, 6, 0, 6); dot.Position = UDim2.new(1, -14, 0.5, -3)
		dot.BackgroundColor3 = Color3.fromRGB(70, 70, 70); dot.BorderSizePixel = 0
		Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
		KeybindBtnStyles[keyName] = { label = lbl, stroke = bS, iconStroke = icS, dot = dot }
		btn.MouseButton1Click:Connect(function()
			if ActiveBindTarget then
				local newKey
				if keyName == "NONE" then
					newKey = NONE
				else
					newKey = Enum.KeyCode[keyName]
				end
				if newKey then
					if ActiveBindTarget.kind == "spam" then
						KeyBindData.spam = newKey
					elseif ActiveBindTarget.kind == "trigger" then
						KeyBindData.trigger = newKey
					elseif ActiveBindTarget.kind == "curve" then
						KeyBindData.curve[ActiveBindTarget.name] = newKey
					end
					SaveBinds()
				end
			end
			isKeybindOpen = false
			KeybindDropdown.Visible = false
			ActiveBindTarget = nil
			UpdateKeybindUI()
		end)
	end
	task.defer(function()
		KeybindDropdown.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 10)
	end)
	UpdateKeybindUI()
	MakeDraggable(KeybindMainFrame, function(pos)
		if KeybindDropdown and isKeybindOpen then
			KeybindDropdown.Position = UDim2.new(pos.X.Scale, pos.X.Offset + 228, pos.Y.Scale, pos.Y.Offset)
		end
	end, "KeybindMainFrame")
end
CreateKeybindUI()

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if not ParryRemote then return end
	local kc = input.KeyCode
	if isBound(KeyBindData.spam) and kc == KeyBindData.spam then
		spamActive = not spamActive
		if not spamActive then
			spamDeadline = 0
			spamSmoothed = 0
		end
		SetButtonActive(spamActive, StatusBtn, StatusLabel, StatusStroke)
		return
	end
	if isBound(KeyBindData.trigger) and kc == KeyBindData.trigger then
		cfg.trigger = not cfg.trigger
		SetButtonActive(cfg.trigger, TBBtn, TBLabel, TBStroke)
		SaveConfig()
		return
	end
	for cname, bind in pairs(KeyBindData.curve) do
		if isBound(bind) and bind == kc then
			cfg.curveType = cname
			CurveSelected = cname
			ResetCurveLast()
			UpdateCurveUI(); UpdateKeybindUI(); SaveConfig()
			break
		end
	end
end)
StatusBtn.MouseButton1Click:Connect(function()
	if not ParryRemote then StatusLabel.Text = "NO REMOTE!"; task.wait(1); StatusLabel.Text = "SPAM"; return end
	spamActive = not spamActive
	if not spamActive then
		spamDeadline = 0
		spamSmoothed = 0
	end
	SetButtonActive(spamActive, StatusBtn, StatusLabel, StatusStroke)
end)
TBBtn.MouseButton1Click:Connect(function()
	if not ParryRemote then TBLabel.Text = "NO REMOTE!"; task.wait(1); TBLabel.Text = "TRIGGER"; return end
	cfg.trigger = not cfg.trigger
	SetButtonActive(cfg.trigger, TBBtn, TBLabel, TBStroke)
	SaveConfig()
end)
ImmBtn.MouseButton1Click:Connect(function()
	if not ParryRemote then ImmLabel.Text = "NO REMOTE!"; task.wait(1); ImmLabel.Text = "IMMORTAL"; return end
	cfg.immortality = not cfg.immortality
	SetButtonActive(cfg.immortality, ImmBtn, ImmLabel, ImmStroke)
	pcall(SetImmortalityHook, cfg.immortality)
	SaveConfig()
end)
SetButtonActive(spamActive, StatusBtn, StatusLabel, StatusStroke)
SetButtonActive(cfg.trigger, TBBtn, TBLabel, TBStroke)
SetButtonActive(cfg.immortality, ImmBtn, ImmLabel, ImmStroke)

UIToggleRefs, UISliderRefs, UIDropdownRefs = {}, {}, {}
local function ResetAllButtonPositions()
	cfg.buttonPositions = {}
	for id, reset in pairs(frameResetters) do pcall(reset) end
	SaveConfig()
end
local function ApplyCfgToUI()
	local function T(n, v) local r = UIToggleRefs[n]; if r and r.SetValue then pcall(function() r:SetValue(v) end) end end
	local function S(n, v) local r = UISliderRefs[n]; if r and r.SetValue then pcall(function() r:SetValue(v) end) end end
	local function D(n, v) local r = UIDropdownRefs[n]; if r and r.SetValue then pcall(function() r:SetValue(v) end) end end
    T("parry", cfg.parry); T("autoAccuracy", cfg.autoAccuracy); T("animfix", cfg.animfix)
	T("curveEscalate", cfg.curveEscalate); T("curveJitter", cfg.curveJitter)
	S("curveMul", math.floor((cfg.curveMul or 1) * 10))
	T("curveSmooth", cfg.curveSmooth)
	T("curveOnAutoParry", cfg.curveOnAutoParry)
	T("spamParry", cfg.spamParry); T("trigger", cfg.trigger); T("immortality", cfg.immortality)
	T("showStats", cfg.showStats); T("showFpsUI", cfg.showFpsUI); T("showBindWindow", cfg.showBindWindow)
	T("showSpamUI", cfg.showSpamUI); T("showTriggerUI", cfg.showTriggerUI); T("showImmortalUI", cfg.showImmortalUI)
	T("showCurveUI", cfg.showCurveUI)
	T("saveButtonPositions", cfg.saveButtonPositions)
	T("optim_unlimitedKBPS", cfg.optim.unlimitedKBPS)
	T("optim_headless", cfg.optim.headless); T("optim_korblox", cfg.optim.korblox)
	T("optim_noRender", cfg.optim.noRender)
	T("ability_cooldown_protection", cfg.ability.cooldown_protection)
	T("unlock_all", cfg.unlock_all)
    S("accuracy", cfg.accuracy); S("cps", cfg.cps); S("spamThreshold", cfg.spamThreshold)
	S("imm_angle", cfg.imm.angle); S("imm_height", cfg.imm.height); S("imm_depth", -cfg.imm.depth); S("imm_radius", cfg.imm.radius)
	T("imm_hook", cfg.imm.hook); T("imm_lite", cfg.imm.lite)
	D("curveType", cfg.curveType)
end
local function ResetCfgToDefaults()
	cfg.parry = true; cfg.animfix = false; cfg.spamParry = false; cfg.trigger = false
	cfg.immortality = false; cfg.autoAccuracy = false; cfg.accuracy = 75; cfg.cps = 200
    cfg.spamThreshold = 1.0; cfg.curveType = 'straight'
	cfg.curveEscalate = true; cfg.curveJitter = true
	cfg.curveSmooth = true; cfg.curveRampMax = 16; cfg.curveMul = 1
	cfg.showStats = false; cfg.showFpsUI = false; cfg.showBindWindow = false
	cfg.showSpamUI = false; cfg.showTriggerUI = false; cfg.showImmortalUI = false
	cfg.showCurveUI = false
	cfg.saveButtonPositions = false; cfg.buttonPositions = {}
	cfg.imm = { angle = 70, height = 15, depth = -8, radius = 6, hook = true, lite = false, ui = false }
	cfg.optim = { destroyParticles = false, unlimitedKBPS = false, headless = false, korblox = false, noRender = false }
	cfg.ability = { cooldown_protection = false }
	cfg.unlock_all = false
	cfg.favorite_swords = {}; cfg.favorite_explosions = {}
	cfg.deleted_swords = {}; cfg.deleted_explosions = {}
	cfg.last_equipped_sword = ""; cfg.last_equipped_explosion = ""
	_G._417_savedKeybind = "P"
	_G._417_savedBinds = { spam = "P", trigger = "T", curve = {} }
	KeyBindData.spam = Enum.KeyCode.P
	KeyBindData.trigger = Enum.KeyCode.T
	KeyBindData.curve = {}
	CurveSelected = 'straight'
	pcall(UpdateKeybindUI); pcall(UpdateCurveUI)
end
function ApplyCfgToWorld()
	statsFrame.Visible = cfg.showStats
	fpsFrame.Visible = cfg.showFpsUI
	MainFrame.Visible = cfg.showSpamUI
	TBFrame.Visible = cfg.showTriggerUI
	ImmFrame.Visible = cfg.showImmortalUI
	if CurveMainFrame then CurveMainFrame.Visible = cfg.showCurveUI end
	if KeybindMainFrame then KeybindMainFrame.Visible = cfg.showBindWindow end
	if not cfg.showCurveUI and isCurveOpen and CurveDropdown then CurveDropdown.Visible = false; isCurveOpen = false end
	if not cfg.showBindWindow and isKeybindOpen and KeybindDropdown then KeybindDropdown.Visible = false; isKeybindOpen = false; ActiveBindTarget = nil end
	spamActive = false
	SetButtonActive(false, StatusBtn, StatusLabel, StatusStroke)
	SetButtonActive(cfg.trigger, TBBtn, TBLabel, TBStroke)
	SetButtonActive(cfg.immortality, ImmBtn, ImmLabel, ImmStroke)
	pcall(SetImmortalityHook, cfg.immortality)
	ApplyOptim('unlimitedKBPS', cfg.optim.unlimitedKBPS)
	ApplyOptim('noRender', cfg.optim.noRender)
	pcall(UpdateKeybindUI); pcall(function() SetCurveTypeFromUI(cfg.curveType) end)
end
local function DeleteCurrentConfig()
	if isfile and delfile and isfile(CONFIG_FILE) then delfile(CONFIG_FILE) end
	ResetCfgToDefaults(); ResetAllButtonPositions(); ApplyCfgToUI(); ApplyCfgToWorld()
end

local oxy_tbl18 = {
	parry_connections = {},
	fire_sword_connections = {},
	play_parry = nil,
	sword_fn = nil,
}

do
	remotes = ReplicatedStorage:WaitForChild("Remotes", 15)
	parrySuccessAll = remotes and remotes:WaitForChild("ParrySuccessAll", 10)
	if parrySuccessAll and type(getconnections) == "function" then
		ok, conns = pcall(getconnections, parrySuccessAll.OnClientEvent)
		if ok and type(conns) == "table" then
			for _, c in ipairs(conns) do
				ok2, fn = pcall(function() return c.Function end)
				if ok2 and type(fn) == "function" then
					table.insert(oxy_tbl18.parry_connections, c)
					oxy_tbl18.play_parry = fn
				end
			end
		end
	end
	fireSwordInfo = remotes and remotes:WaitForChild("FireSwordInfo", 10)
	if fireSwordInfo and type(getconnections) == "function" then
		ok, conns = pcall(getconnections, fireSwordInfo.OnClientEvent)
		if ok and type(conns) == "table" then
			for _, c in ipairs(conns) do
				ok2, fn = pcall(function() return c.Function end)
				if ok2 and type(fn) == "function" then
					table.insert(oxy_tbl18.fire_sword_connections, c)
					oxy_tbl18.sword_fn = fn
				end
			end
		end
	end
end

local OXY = {
	enabled = false,
	ready = false,
	shop_controller = nil,
	shop_api = nil,
	shop = nil,
	swords = nil,
	sword_fn = oxy_tbl18.sword_fn,
	selected_sword = nil,
	original_sword = nil,
	explosion_module = nil,
	explosion_original = nil,
	explosion_hooked = false,
	selected_explosion = nil,
	unlock_originals = setmetatable({}, { __mode = "k" }),
	unlocked = {},
	shadow_connections = setmetatable({}, { __mode = "k" }),
	page_connections = {},
	refresh_generation = {},
	modern_originals = setmetatable({}, { __mode = "k" }),
	modern_tag = "417_unlock_all",
	original_set_equipped = nil,
	original_buy_fns = {},
	parry_connections = oxy_tbl18.parry_connections,
	fire_connections = oxy_tbl18.fire_sword_connections,
	play_parry = oxy_tbl18.play_parry,
	chroma_bound = false,
	character_connection = nil,
	added_connection = nil,
	sword_attr_connection = nil,
}

local function oxy_enable_conn(conn, enable)
	pcall(function()
		if enable then conn:Enable() else conn:Disable() end
	end)
end

function OXY:set_sword_override(enable)
	for _, c in ipairs(self.parry_connections) do oxy_enable_conn(c, not enable) end
	for _, c in ipairs(self.fire_connections) do oxy_enable_conn(c, not enable) end
end

function OXY:apply_chroma(model, swordData)
	local colorConfig = swordData.ColorConfig or swordData.TweenColorConfig
	if not colorConfig then
		if swordData.Name:find("Chroma") or swordData.Name:find("Rainbow") then
			colorConfig = "Chroma"
		end
	end
	if colorConfig then
		model:SetAttribute("ColorConfig", colorConfig)
		model:AddTag("TweenColor")
	end
end

function OXY:is_fav(itemType, name)
	if itemType == "Sword" then
		return cfg.favorite_swords and cfg.favorite_swords[name] == true
	end
	if itemType == "Explosion" then
		return cfg.favorite_explosions and cfg.favorite_explosions[name] == true
	end
	return false
end

function OXY:is_deleted(itemType, name)
	if itemType == "Sword" then
		return cfg.deleted_swords and cfg.deleted_swords[name] == true
	end
	if itemType == "Explosion" then
		return cfg.deleted_explosions and cfg.deleted_explosions[name] == true
	end
	return false
end

function OXY:native_fav_map()
	if self.native_map then return self.native_map end
	if not self.shop_controller or type(self.shop_controller._inventoryPages) ~= "table" then return nil end
	for _, page in pairs(self.shop_controller._inventoryPages) do
		if type(page) == "table" and type(page.MarkDirty) == "function" then
			local ok, ups = pcall(debug.getupvalues, page.MarkDirty)
			if ok and type(ups) == "table" then
				for _, u in pairs(ups) do
					if type(u) == "function" then
						local ok2, ups2 = pcall(debug.getupvalues, u)
						if ok2 and type(ups2) == "table" then
							for _, u2 in pairs(ups2) do
								if type(u2) == "function" then
									local ok3, ups3 = pcall(debug.getupvalues, u2)
									if ok3 and type(ups3) == "table" then
										for _, u3 in pairs(ups3) do
											if type(u3) == "table" and u3.Sword ~= nil and u3.Explosion ~= nil and not u3._virtualItems then
												self.native_map = u3
												return u3
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return nil
end

function OXY:sync_fav_map(itemType)
	local map = self:native_fav_map()
	if not map then return end
	local bucket = map[itemType]
	if type(bucket) ~= "table" then return end
	local favorites = itemType == "Sword" and cfg.favorite_swords or itemType == "Explosion" and cfg.favorite_explosions or {}
	for k in pairs(bucket) do
		if not favorites[k] then bucket[k] = nil end
	end
	for k, v in pairs(favorites) do
		bucket[k] = (v and true) or nil
	end
end

function OXY:slot_fav_visual(itemType, slot)
	if not slot or not slot:IsA("GuiObject") then return end
	local name = slot:GetAttribute("Name")
	if not name or name == "" then return end
	local fav = self:is_fav(itemType, name)
	local favIcon = slot:FindFirstChild("Favorited")
	if favIcon and favIcon:IsA("ImageLabel") then
		favIcon.Visible = fav
		if fav then favIcon.Image = "rbxassetid://15697987058" end
	end
	local shadow = slot:FindFirstChild("Shadow")
	if shadow and self.unlocked[itemType] then
		shadow.Enabled = false
	end
end

function OXY:bind_shadow(itemType, shadow)
	if self.shadow_connections[shadow] then return end
	local function check()
		if self.unlocked[itemType] and shadow.Parent and shadow.Enabled then
			shadow.Enabled = false
		end
	end
	self.shadow_connections[shadow] = shadow:GetPropertyChangedSignal("Enabled"):Connect(check)
	check()
end

function OXY:refresh_shop_item(itemType, name, owned)
	local virtualItems = self.shop_controller and self.shop_controller._virtualItems[itemType]
	local invPage = self.shop_controller and self.shop_controller._inventoryPages[itemType]
	if type(virtualItems) == "table" then
		for _, item in pairs(virtualItems) do
			if item.Name == name then
				item.Section = owned and "Owned" or "Unowned"
				if item.OwnsItem and type(item.OwnsItem.Set) == "function" then
					pcall(item.OwnsItem.Set, item.OwnsItem, owned)
				end
				if not owned then
					item.IsFavorited = false
					item.Name_ = (item.Name_ or item.Name):gsub("^#", "")
					item.LayoutOrder = item.OriginalLayoutOrder or item.LayoutOrder or 0
				end
				if invPage and invPage.MarkDirty then
					invPage.MarkDirty(item, false, true)
				end
				break
			end
		end
	end
	if invPage and invPage.MarkDirty then
		invPage.MarkDirty(nil, true, true)
	end
end

function OXY:delete_item(itemType, name)
	if itemType == "Sword" then
		cfg.deleted_swords = cfg.deleted_swords or {}
		cfg.deleted_swords[name] = true
		if cfg.favorite_swords then cfg.favorite_swords[name] = nil end
		if self.selected_sword == name then self:restore_sword() end
	elseif itemType == "Explosion" then
		cfg.deleted_explosions = cfg.deleted_explosions or {}
		cfg.deleted_explosions[name] = true
		if cfg.favorite_explosions then cfg.favorite_explosions[name] = nil end
		if self.selected_explosion == name then self.selected_explosion = nil end
	end
	pcall(SaveConfig)
	self:sync_fav_map(itemType)
	if self.shop_controller then
		self:refresh_shop_item(itemType, name, false)
	end
	self:refresh_selected()
end

function OXY:undelete_item(itemType, name)
	if itemType == "Sword" and cfg.deleted_swords then
		cfg.deleted_swords[name] = nil
	elseif itemType == "Explosion" and cfg.deleted_explosions then
		cfg.deleted_explosions[name] = nil
	end
	pcall(SaveConfig)
	self:sync_fav_map(itemType)
	if self.shop_controller then
		self:refresh_shop_item(itemType, name, true)
	end
	self:refresh_selected()
end

function OXY:toggle_fav(itemType, name)
	if self:is_deleted(itemType, name) then return end
	if itemType == "Sword" then
		cfg.favorite_swords = cfg.favorite_swords or {}
		cfg.favorite_swords[name] = cfg.favorite_swords[name] and nil or true
	elseif itemType == "Explosion" then
		cfg.favorite_explosions = cfg.favorite_explosions or {}
		cfg.favorite_explosions[name] = cfg.favorite_explosions[name] and nil or true
	end
	pcall(SaveConfig)
	self:sync_fav_map(itemType)
	local virtualItems = self.shop_controller and self.shop_controller._virtualItems and self.shop_controller._virtualItems[itemType]
	local invPage = self.shop_controller and self.shop_controller._inventoryPages and self.shop_controller._inventoryPages[itemType]
	local fav = self:is_fav(itemType, name)
	if type(virtualItems) == "table" then
		for _, item in pairs(virtualItems) do
			if item.Name == name then
				item.IsFavorited = fav
				if item.OwnsItem and type(item.OwnsItem.Set) == "function" then
					pcall(item.OwnsItem.Set, item.OwnsItem, true)
				end
				local orig = item.OriginalLayoutOrder or item.LayoutOrder or 0
				item.OriginalLayoutOrder = orig
				if fav then
					item.LayoutOrder = orig - 1000
					item.Name_ = "#" .. (item.Name_ or item.Name):gsub("^#", "")
				else
					item.LayoutOrder = orig
					item.Name_ = (item.Name_ or item.Name):gsub("^#", "")
				end
				break
			end
		end
	end
	if invPage and invPage.MarkDirty then
		invPage.MarkDirty(nil, true, true)
	end
	self:refresh_selected()
end

function OXY:refresh_favs(itemType)
	if not self.shop_controller then return end
	self:sync_fav_map(itemType)
	local virtualItems = self.shop_controller._virtualItems[itemType]
	local invPage = self.shop_controller._inventoryPages[itemType]
	if type(virtualItems) ~= "table" then return end
	for _, item in pairs(virtualItems) do
		local fav = self:is_fav(itemType, item.Name)
		item.IsFavorited = fav
		if item.OwnsItem and type(item.OwnsItem.Set) == "function" then
			pcall(item.OwnsItem.Set, item.OwnsItem, true)
		end
		local orig = item.OriginalLayoutOrder or item.LayoutOrder or 0
		item.OriginalLayoutOrder = orig
		if fav then
			item.LayoutOrder = orig - 1000
			item.Name_ = "#" .. (item.Name_ or item.Name):gsub("^#", "")
		else
			item.LayoutOrder = orig
			item.Name_ = (item.Name_ or item.Name):gsub("^#", "")
		end
	end
	if invPage and invPage.MarkDirty then
		invPage.MarkDirty(nil, true, true)
	end
end

function OXY:equip_sword(name, isRestore)
	if not self.swords then return false end
	local ok, sword = pcall(function() return self.swords:GetSword(name) end)
	if not ok or not sword then return false end
	local character = player.Character
	if not character then return false end
	if not isRestore and not self.original_sword then
		self.original_sword = player:GetAttribute("CurrentlyEquippedSword") or character:GetAttribute("CurrentlyEquippedSword")
	end
	if isRestore then
		self.selected_sword = nil
		skinChangerEnabled = false
		skinChangerModel = ""
	else
		self.selected_sword = sword.Name
		cfg.last_equipped_sword = sword.Name
		skinChangerEnabled = true
		skinChangerModel = sword.Name
		self:set_sword_override(true)
	end
	player:SetAttribute("CurrentlyEquippedSword", sword.Name)
	character:SetAttribute("CurrentlyEquippedSword", sword.Name)
	pcall(function()
		local equipSwordTo = self.swords.EquipSwordTo
		for k, v in pairs(debug.getupvalues(equipSwordTo)) do
			if v == true then
				debug.setupvalue(equipSwordTo, k, false)
				break
			end
		end
	end)
	if not pcall(function() self.swords:EquipSwordTo(character, sword.Name) end) then
		return false
	end
	local swordModel = character:FindFirstChild(sword.Name)
	if swordModel then
		pcall(function() self:apply_chroma(swordModel, sword) end)
	end
	if self.sword_fn then pcall(self.sword_fn, sword.Name) end
	return true
end

function OXY:restore_sword()
	if self.original_sword and self.original_sword ~= "" then
		self:equip_sword(self.original_sword, true)
	else
		self.selected_sword = nil
	end
	self.original_sword = nil
	skinChangerEnabled = false
	skinChangerModel = ""
	self:set_sword_override(false)
end

function OXY:ensure_explosion_wrap()
	if self.explosion_hooked or not self.explosion_module then return end
	self.explosion_hooked = true
	self.explosion_original = self.explosion_module.PlayExplosion
	self.explosion_module.PlayExplosion = function(a, b, c, d, e, f, g)
		if OXY.enabled and OXY.selected_explosion and OXY.selected_explosion ~= "" and g and f == player.Character then
			b = OXY.selected_explosion
		end
		return OXY.explosion_original(a, b, c, d, e, f, g)
	end
end

function OXY:equip_explosion(name)
	if self:is_deleted("Explosion", name) then
		self:undelete_item("Explosion", name)
	end
	self.selected_explosion = name
	cfg.last_equipped_explosion = name
	self:ensure_explosion_wrap()
	return true
end

function OXY:refresh_visuals(itemType)
	if not self.shop_controller then return end
	local invPage = self.shop_controller._inventoryPages[itemType]
	local virtualItems = self.shop_controller._virtualItems[itemType]
	if not invPage or not invPage.Scroll or type(virtualItems) ~= "table" then return end
	if not self.page_connections[itemType] and invPage.ScrollingFrame then
		self.page_connections[itemType] = invPage.ScrollingFrame.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("GuiObject") then
				task.defer(function()
					self:slot_fav_visual(itemType, descendant)
					local shadow = descendant:FindFirstChild("Shadow") or (descendant.Name == "Shadow" and descendant)
					if shadow and self.unlocked[itemType] then
						self:bind_shadow(itemType, shadow)
					end
				end)
			end
		end)
	end
	task.defer(function()
		for _, item in pairs(virtualItems) do
			local ok, slot = pcall(invPage.Scroll.GetRenderedSlot, virtualItems, item)
			if ok and slot then
				self:slot_fav_visual(itemType, slot)
				local shadow = slot:FindFirstChild("Shadow")
				if shadow then
					if self.unlocked[itemType] then
						self:bind_shadow(itemType, shadow)
					else
						shadow.Enabled = not item.OwnsItem:Get()
					end
				end
			end
		end
	end)
end

function OXY:set_category_unlock(itemType, on)
	if not self.shop_controller then return end
	if on then
		self:sync_fav_map(itemType)
	end
	local virtualItems = self.shop_controller._virtualItems[itemType]
	local invPage = self.shop_controller._inventoryPages[itemType]
	if type(virtualItems) ~= "table" then return end
	if invPage and invPage.BeginBatch then invPage:BeginBatch() end
	if on then
		self.unlocked[itemType] = true
		local inventoryKeys = {}
		for _, item in pairs(virtualItems) do
			if item.InventoryKey then inventoryKeys[item.Name] = true end
		end
		for _, item in pairs(virtualItems) do
			if not self.unlock_originals[item] then
				self.unlock_originals[item] = {
					Section = item.Section,
					ForceHide = item.ForceHide,
					OriginalLayoutOrder = item.OriginalLayoutOrder or item.LayoutOrder,
				}
			end
			local deleted = self:is_deleted(itemType, item.Name)
			local section = deleted and "Unowned" or "Owned"
			local dirty = false
			if item.Section ~= section then item.Section = section; dirty = true end
			if item.OwnsItem and type(item.OwnsItem.Set) == "function" then
				pcall(item.OwnsItem.Set, item.OwnsItem, not deleted)
			end
			local fav = not deleted and self:is_fav(itemType, item.Name)
			item.IsFavorited = fav
			local orig = item.OriginalLayoutOrder or item.LayoutOrder or 0
			item.OriginalLayoutOrder = orig
			local newLayout = orig - (fav and 1000 or 0)
			if item.LayoutOrder ~= newLayout then item.LayoutOrder = newLayout; dirty = true end
			if fav then
				local newName = "#" .. (item.Name_ or item.Name):gsub("^#", "")
				if item.Name_ ~= newName then
					item.OriginalName_ = item.OriginalName_ or item.Name_
					item.Name_ = newName
					dirty = true
				end
			else
				local newName = (item.Name_ or item.Name):gsub("^#", "")
				if item.Name_ ~= newName then item.Name_ = newName; dirty = true end
			end
			local forceHide = (not item.InventoryKey) and inventoryKeys[item.Name] or false
			if item.ForceHide ~= forceHide then item.ForceHide = forceHide; dirty = true end
			if dirty and invPage and invPage.MarkDirty then
				invPage.MarkDirty(item, false, true)
			end
		end
	else
		self.unlocked[itemType] = nil
		for _, item in pairs(virtualItems) do
			local orig = self.unlock_originals[item]
			if orig then
				local dirty = false
				if item.Section ~= orig.Section then item.Section = orig.Section; dirty = true end
				if item.ForceHide ~= orig.ForceHide then item.ForceHide = orig.ForceHide; dirty = true end
				if dirty and invPage and invPage.MarkDirty then
					invPage.MarkDirty(item, false, true)
				end
				self.unlock_originals[item] = nil
			end
		end
	end
	if invPage and invPage.MarkDirty then invPage.MarkDirty(nil, true, true) end
	if invPage and invPage.EndBatch then invPage:EndBatch() end
	self:refresh_visuals(itemType)
end

function OXY:expected_size(itemType)
	local n = 0
	if itemType == "Sword" and self.swords then
		local ok, col = pcall(function() return self.swords:GetCollection() end)
		if ok and type(col) == "table" then
			for _ in pairs(col) do n += 1 end
		end
	elseif itemType == "Explosion" then
		local misc = ReplicatedStorage:FindFirstChild("Misc")
		local dataExplosions = misc and misc:FindFirstChild("DataExplosions")
		if dataExplosions then
			for _, c in ipairs(dataExplosions:GetChildren()) do
				if not c:GetAttribute("Hidden") then n += 1 end
			end
		end
	end
	return n
end

function OXY:schedule_refresh(itemType)
	self.refresh_generation[itemType] = (self.refresh_generation[itemType] or 0) + 1
	local gen = self.refresh_generation[itemType]
	if type(self.shop_controller._loadInventoryPage) == "function" then
		pcall(self.shop_controller._loadInventoryPage, itemType)
	end
	task.spawn(function()
		local expected = self:expected_size(itemType)
		local lastCount = -1
		local stable = 0
		for _ = 1, 120 do
			RunService.Heartbeat:Wait()
			if not self.enabled or not self.unlocked[itemType] or self.refresh_generation[itemType] ~= gen then return end
			local virtualItems = self.shop_controller._virtualItems[itemType]
			local count = 0
			if type(virtualItems) == "table" then
				for _, item in pairs(virtualItems) do
					if not item.InventoryKey then count += 1 end
				end
			end
			if count == lastCount and count > 0 then stable += 1 else stable = 0; lastCount = count end
			if (expected > 0 and count >= expected) or (expected == 0 and stable >= 5) then
				RunService.Heartbeat:Wait()
				self:set_category_unlock(itemType, true)
				return
			end
		end
		if self.enabled and self.unlocked[itemType] and self.refresh_generation[itemType] == gen then
			self:set_category_unlock(itemType, true)
		end
	end)
end

function OXY:refresh_selected()
	if not self.shop_controller or not self.shop then return end
	local sel = self.shop_controller._selectedItem
	if not sel then return end
	local buyButton = self.shop.Holder.InfoBG:FindFirstChild("BuyButton")
	local fav = self.shop.Holder:FindFirstChild("Favorite")
	local del = self.shop.Holder.InfoBG:FindFirstChild("Delete")
	if self.enabled and self.unlocked[sel.type] and (sel.type == "Sword" or sel.type == "Explosion") then
		local virtualItems = self.shop_controller._virtualItems and self.shop_controller._virtualItems[sel.type]
		local item = nil
		if virtualItems then item = virtualItems[sel.key or sel.name] end
		if self:is_deleted(sel.type, sel.name) or (item and item.Section == "Unowned") then
			if buyButton then buyButton.Visible = false end
			if fav then fav.Visible = false end
			if del then del.Visible = true end
		else
			if buyButton then
				buyButton.Visible = true
				if buyButton:FindFirstChild("PriceTag") and buyButton.PriceTag:FindFirstChild("TextLabel") then
					buyButton.PriceTag.TextLabel.Visible = true
					buyButton.PriceTag.TextLabel.Text = "Equip"
				end
				if buyButton:FindFirstChild("PriceTag") and buyButton.PriceTag:FindFirstChild("Price") then
					buyButton.PriceTag.Price.Visible = false
				end
			end
			if fav then
				fav.Visible = true
				local isFav = self:is_fav(sel.type, sel.name)
				fav.Image = isFav and "rbxassetid://15697987058" or "rbxassetid://15697981750"
				fav.HoverImage = isFav and "rbxassetid://15697983062" or "rbxassetid://15697987058"
			end
			if del then del.Visible = true end
		end
	end
end

function OXY:set_modern_unlock(itemType, on)
	local shopApi = self.shop_api
	local ownedBases = shopApi and shopApi.OwnedBases and shopApi.OwnedBases[itemType]
	if type(ownedBases) ~= "table" then return end
	for name, base in pairs(ownedBases) do
		local ok, parsedKey = pcall(shopApi.ParseItemKey, shopApi, itemType, { Name = name })
		local ownedCopies = nil
		if ok and parsedKey then
			local ok2, data = pcall(shopApi.GetItemData, shopApi, itemType, parsedKey)
			if ok2 and type(data) == "table" then ownedCopies = data.OwnedCopies end
		end
		local canSet = on and ownedCopies and type(ownedCopies.Get) == "function" and type(ownedCopies.Set) == "function"
		if canSet then
			if not self.modern_originals[ownedCopies] then
				local ok2, val = pcall(ownedCopies.Get, ownedCopies)
				if ok2 then self.modern_originals[ownedCopies] = { Value = val } end
			end
			local ok2, val = pcall(ownedCopies.Get, ownedCopies)
			if ok2 and (type(val) ~= "number" or val < 1) then
				pcall(ownedCopies.Set, ownedCopies, 1)
			end
		end
		if base and type(base.SetTag) == "function" then
			pcall(base.SetTag, base, self.modern_tag, on and true or nil)
		end
		if not on and ownedCopies then
			local orig = self.modern_originals[ownedCopies]
			if orig and type(ownedCopies.Set) == "function" then
				local state = base and base.State
				local isEquipped = false
				if state and type(state.Get) == "function" then
					local ok2, v = pcall(state.Get, state)
					isEquipped = ok2 and v == true
				end
				if not isEquipped then
					pcall(ownedCopies.Set, ownedCopies, orig.Value)
				end
				self.modern_originals[ownedCopies] = nil
			end
		end
	end
end

function OXY:hook_modern_shop()
	local shopApi = self.shop_api
	if not shopApi or self.original_set_equipped then return end
	if type(shopApi.SetEquipped) ~= "function" then return end
	self.original_set_equipped = shopApi.SetEquipped
	shopApi.SetEquipped = function(self_, ...)
		local args = { ... }
		local itemType = args[1]
		local name = args[2]
		if type(itemType) == "table" then
			name = itemType.Name
			itemType = itemType.ItemType
		elseif type(name) == "table" then
			name = name.Name
		end
		local ownedBases = shopApi.OwnedBases
		local isOwnedType = type(ownedBases) == "table" and ownedBases[itemType]
		local isKnown = type(isOwnedType) == "table" and isOwnedType[name] ~= nil
		if OXY.enabled and (isKnown or itemType == "Sword" or itemType == "Explosion") then
			local isSword = itemType == "Sword" or tostring(itemType):lower():find("sword")
			if isSword and OXY:equip_sword(name, false) then return true end
			local isExplosion = itemType == "Explosion" or tostring(itemType):lower():find("explosion")
			if isExplosion then return OXY:equip_explosion(name) end
		end
		return self.original_set_equipped(self_, unpack(args))
	end
end

function OXY:hook_shop()
	local shop = player:WaitForChild("PlayerGui"):FindFirstChild("Shop")
	local holder = shop and shop:FindFirstChild("Holder")
	local infoBG = holder and holder:FindFirstChild("InfoBG")
	local buyButton = infoBG and infoBG:FindFirstChild("BuyButton")
	if not shop or not buyButton then return false end
	self.shop = shop
	if type(getconnections) == "function" then
		for _, c in ipairs(getconnections(buyButton.Activated)) do
			if c and c.Function then
				table.insert(self.original_buy_fns, c.Function)
				c:Disable()
			end
		end
		local favBtn = holder:FindFirstChild("Favorite")
		if favBtn then
			for _, c in ipairs(getconnections(favBtn.Activated)) do
				if c and c.Function then c:Disable() end
			end
			favBtn.Activated:Connect(function()
				local sel = self.shop_controller and self.shop_controller._selectedItem
				if sel and self.enabled and (sel.type == "Sword" or sel.type == "Explosion") then
					self:toggle_fav(sel.type, sel.name)
				end
			end)
		end
		local delBtn = infoBG:FindFirstChild("Delete")
		if delBtn then
			for _, c in ipairs(getconnections(delBtn.Activated)) do
				if c and c.Function then c:Disable() end
			end
			delBtn.Activated:Connect(function()
				local sel = self.shop_controller and self.shop_controller._selectedItem
				if not sel or not self.enabled then return end
				if sel.type ~= "Sword" and sel.type ~= "Explosion" then return end
				if self:is_deleted(sel.type, sel.name) then
					self:undelete_item(sel.type, sel.name)
				else
					self:delete_item(sel.type, sel.name)
				end
			end)
		end
	end
	game:GetService("GuiService"):GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if not self.enabled or not self.shop or not self.shop.Enabled then return end
		task.defer(function() self:refresh_selected() end)
	end)
	buyButton.Activated:Connect(function()
		local sel = self.shop_controller._selectedItem
		if not sel then return end
		if self.enabled and self.unlocked[sel.type] then
			if self:is_deleted(sel.type, sel.name) then
				self:undelete_item(sel.type, sel.name)
			end
			if sel.type == "Sword" then
				if self:equip_sword(sel.name, false) then
					buyButton.PriceTag.TextLabel.Text = "Equipped"
				end
				return
			end
			if sel.type == "Explosion" then
				self:equip_explosion(sel.name)
				buyButton.PriceTag.TextLabel.Text = "Equipped"
				return
			end
		end
		for _, fn in ipairs(self.original_buy_fns) do task.spawn(fn) end
	end)

	if self.shop_controller.itemSelected then
		self.shop_controller.itemSelected:Connect(function(item)
			if item and self.unlocked[item.type] then
				self:set_category_unlock(item.type, true)
			end
			task.defer(function()
				self:refresh_selected()
			end)
		end)
	end

	local function refreshVisible()
		if not self.shop.Enabled or not self.enabled then return end
		for _, t in ipairs({ "Sword", "Explosion" }) do
			if self.unlocked[t] then self:schedule_refresh(t) end
		end
	end
	self.shop:GetPropertyChangedSignal("Enabled"):Connect(function()
		if self.shop.Enabled then task.defer(refreshVisible) end
	end)
	if self.shop.Enabled then task.defer(refreshVisible) end
	return true
end

function OXY:hook_sword_fx()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local parrySuccessAll = remotes and remotes:FindFirstChild("ParrySuccessAll")
	if parrySuccessAll then
		parrySuccessAll.OnClientEvent:Connect(function(...)
			if not self.enabled or not self.selected_sword or not self.play_parry then return end
			local args = { ... }
			local sword = self.swords and self.swords:GetSword(self.selected_sword)
			if sword and args[4] and tostring(args[4]) == player.Name then
				args[1] = sword.SlashName
				args[3] = sword.Name
			end
			return self.play_parry(unpack(args))
		end)
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	shared = shared and shared:FindFirstChild("ReplicatedInstances")
	shared = shared and shared:FindFirstChild("Swords")
	if shared then
		local ok, swords = pcall(require, shared)
		if ok then self.swords = swords end
	end
end

function OXY:setup_character(character)
	if self.character_connection then
		pcall(function() self.character_connection:Disconnect() end)
		self.character_connection = nil
	end
	if not character then return end
	if self.enabled and cfg.last_equipped_sword and cfg.last_equipped_sword ~= "" then
		task.defer(function()
			if self.enabled and cfg.last_equipped_sword ~= "" then
				self:equip_sword(cfg.last_equipped_sword, false)
			end
		end)
	end
	local function onChild(child)
		if not self.enabled or not child:IsA("Model") or not self.swords or not self.selected_sword then return end
		local ok, sword = pcall(function() return self.swords:GetSword(child.Name) end)
		if not ok or not sword then return end
		if child.Name ~= self.selected_sword then
			local selected = self.selected_sword
			task.defer(function()
				if self.enabled and self.selected_sword == selected then
					self:equip_sword(selected, false)
				end
			end)
		else
			pcall(function() self:apply_chroma(child, sword) end)
			if self.sword_fn then
				task.defer(function()
					if self.enabled and self.selected_sword == child.Name then
						pcall(self.sword_fn, child.Name)
					end
				end)
			end
		end
	end
	self.character_connection = character.ChildAdded:Connect(onChild)
	for _, c in ipairs(character:GetChildren()) do onChild(c) end
end

function OXY:hook_chroma()
	if self.chroma_bound then return end
	self.chroma_bound = true
	self.added_connection = player.CharacterAdded:Connect(function(character)
		self:setup_character(character)
	end)
	if player.Character then
		task.defer(function() self:setup_character(player.Character) end)
	end
	self.sword_attr_connection = player:GetAttributeChangedSignal("CurrentlyEquippedSword"):Connect(function()
		local selected = self.selected_sword
		if not self.enabled or not selected or player:GetAttribute("CurrentlyEquippedSword") == selected then return end
		player:SetAttribute("CurrentlyEquippedSword", selected)
		if player.Character then
			player.Character:SetAttribute("CurrentlyEquippedSword", selected)
		end
		if self.sword_fn then pcall(self.sword_fn, selected) end
	end)
end

function OXY:initialize()
	local ui = ReplicatedStorage.Controllers:FindFirstChild("UI")
	local shopController = ui and ui:FindFirstChild("ShopController")
	local shopApi = ui and ui:FindFirstChild("ShopControllerAPI")
	local ok1, sc = pcall(require, shopController)
	local ok2, sa = pcall(require, shopApi)
	if not ok1 or type(sc) ~= "table" then sc = nil end
	if not ok2 or type(sa) ~= "table" then sa = nil end
	if not sc and not sa then
		warn("[417] unlock all: failed to load shop controllers")
		return
	end
	self.shop_controller = sc
	self.shop_api = sa
	self:hook_sword_fx()
	self:hook_chroma()
	pcall(function()
		self.explosion_module = require(ReplicatedStorage.Controllers.VFXController)
	end)
	self:ensure_explosion_wrap()
	if self.shop_controller then pcall(function() self:hook_shop() end) end
	if self.shop_api then pcall(function() self:hook_modern_shop() end) end
	self.ready = true
	self:set_enabled(self.enabled)
	if self.enabled and cfg.last_equipped_sword and cfg.last_equipped_sword ~= "" then
		task.defer(function()
			if self.enabled then self:equip_sword(cfg.last_equipped_sword, false) end
		end)
	end
	if self.enabled and cfg.last_equipped_explosion and cfg.last_equipped_explosion ~= "" then
		task.defer(function()
			if self.enabled then self:equip_explosion(cfg.last_equipped_explosion) end
		end)
	end
end

function OXY:set_enabled(on)
	self.enabled = on == true
	cfg.unlock_all = self.enabled
	if not self.enabled then
		skinChangerEnabled = false
	end
	if not self.ready then return end
	for _, t in ipairs({ "Sword", "Explosion" }) do
		if self.enabled then
			if self.shop_controller then
				self:set_category_unlock(t, true)
				self:schedule_refresh(t)
			end
			self:set_modern_unlock(t, true)
		else
			if self.shop_controller then
				self.refresh_generation[t] = (self.refresh_generation[t] or 0) + 1
				self:set_category_unlock(t, false)
			end
			self:set_modern_unlock(t, false)
		end
	end
	if not self.enabled then
		self:restore_sword()
		self.selected_explosion = nil
	else
		self:refresh_selected()
	end
	pcall(SaveConfig)
end

if cfg.unlock_all then
	task.spawn(function() pcall(function() OXY:initialize() end) end)
end

local NEVERLOSE = (function()
	local Mouse = player:GetMouse()
	local InputService = game:GetService('UserInputService')
	local TextService = game:GetService('TextService')
	local CoreGui = game:FindFirstChild('CoreGui') or player.PlayerGui
	local ProtectGui = protectgui or (syn and syn.protect_gui) or (function() end)
	local ORANGE = Color3.fromRGB(255, 140, 0)

	local function cretate_button(asd)
		local button=Instance.new('TextButton')
		button.Size=UDim2.new(1,0,1,0)
		button.BackgroundTransparency=1
		button.TextTransparency=1
		button.Text=""
		button.Parent=asd
		button.ZIndex=5000
		return button
	end

	local function scrolling_connect(scrollframe)
		task.spawn(function()
			local addres = 45
			local UIListLayout = scrollframe:WaitForChild('UIListLayout',9999999)
			scrollframe.CanvasSize=UDim2.new(0,0,0,UIListLayout.AbsoluteContentSize.Y+addres)
			UIListLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
				scrollframe.CanvasSize=UDim2.new(0,0,0,UIListLayout.AbsoluteContentSize.Y+addres)
			end)
		end)
	end

	local NEVERLOSE = {
		auto_function = {},
		Themes = {
			BlackgroundColor = Color3.fromRGB(20, 20, 20),
			BlackColor = Color3.fromRGB(15, 15, 15),
			HeaderColor = Color3.fromRGB(28, 28, 28),
			TraceColor = Color3.fromRGB(100, 100, 100),
			MainColor = ORANGE,
			MainColorDrop = Color3.fromRGB(65, 54, 31),
			SectionColor = Color3.fromRGB(22, 22, 22),
			StrokeColor = Color3.fromRGB(255, 140, 0),
			ButtonBlackgroundColor = Color3.fromRGB(30, 30, 30)
		},
		_Version="10.C",
		_Name="NEVERLOSE"
	}

	function NEVERLOSE:Theme(name)
		name = tostring(name or "original"):lower()
		if name == "original" then
			NEVERLOSE.Themes.BlackgroundColor = Color3.fromRGB(1, 17, 33)
			NEVERLOSE.Themes.BlackColor = Color3.fromRGB(9, 9, 19)
			NEVERLOSE.Themes.HeaderColor = Color3.fromRGB(7, 7, 17)
			NEVERLOSE.Themes.TraceColor = Color3.fromRGB(0, 34, 44)
			NEVERLOSE.Themes.MainColor = Color3.fromRGB(19, 176, 243)
			NEVERLOSE.Themes.MainColorDrop = Color3.fromRGB(3, 6, 25)
			NEVERLOSE.Themes.SectionColor = Color3.fromRGB(0, 17, 35)
			NEVERLOSE.Themes.StrokeColor = Color3.fromRGB(3, 35, 50)
			NEVERLOSE.Themes.ButtonBlackgroundColor = Color3.fromRGB(2, 5, 22)
		end
		if name == "nightly" then
			NEVERLOSE.Themes.BlackgroundColor = Color3.fromRGB(20, 20, 20)
			NEVERLOSE.Themes.BlackColor       = Color3.fromRGB(15, 15, 15)
			NEVERLOSE.Themes.HeaderColor      = Color3.fromRGB(28, 28, 28)
			NEVERLOSE.Themes.TraceColor       = Color3.fromRGB(255, 140, 0)
			NEVERLOSE.Themes.MainColor        = Color3.fromRGB(255, 140, 0)
			NEVERLOSE.Themes.MainColorDrop    = Color3.fromRGB(65, 54, 31)
			NEVERLOSE.Themes.SectionColor     = Color3.fromRGB(22, 22, 22)
			NEVERLOSE.Themes.StrokeColor      = Color3.fromRGB(255, 140, 0)
			NEVERLOSE.Themes.ButtonBlackgroundColor = Color3.fromRGB(30, 30, 30)
		end
		if name == "dark" then
			NEVERLOSE.Themes.BlackgroundColor = Color3.fromRGB(37, 37, 37)
			NEVERLOSE.Themes.BlackColor = Color3.fromRGB(8, 8, 8)
			NEVERLOSE.Themes.HeaderColor = Color3.fromRGB(8, 8, 8)
			NEVERLOSE.Themes.TraceColor = Color3.fromRGB(25, 25, 25)
			NEVERLOSE.Themes.MainColor = Color3.fromRGB(0, 172, 247)
			NEVERLOSE.Themes.MainColorDrop = Color3.fromRGB(64, 65, 67)
			NEVERLOSE.Themes.SectionColor = Color3.fromRGB(13, 13, 13)
			NEVERLOSE.Themes.StrokeColor = Color3.fromRGB(28, 28, 28)
			NEVERLOSE.Themes.ButtonBlackgroundColor = Color3.fromRGB(13, 13, 13)
		end
	end

	function NEVERLOSE:AddWindow(NameScriptHub,Text,UICustomSize)
		local WindowFunctinos={}
		local ooldsize=UICustomSize or UDim2.new(0.200000003, 210, 0.200000003, 175)
		local Tabs={}

		local ScreenGui = Instance.new("ScreenGui")
		local Frame = Instance.new("Frame")
		local UICorner = Instance.new("UICorner")
		local Frame_2 = Instance.new("Frame")
		local UICorner_2 = Instance.new("UICorner")
		local Frame_3 = Instance.new("Frame")
		local UICorner_3 = Instance.new("UICorner")
		local DropShadow = Instance.new("ImageLabel")
		local HeadName = Instance.new("TextLabel")
		local TabButtons = Instance.new("ScrollingFrame")
		local UIListLayout = Instance.new("UIListLayout")
		local TabHose = Instance.new("Frame")
		local outlo = Instance.new("Frame")
		local UICorner_4 = Instance.new("UICorner")
		local outlo_2 = Instance.new("Frame")
		local UICorner_5 = Instance.new("UICorner")
		local outlo_3 = Instance.new("Frame")
		local UICorner_6 = Instance.new("UICorner")
		local UserData = Instance.new("Frame")
		local UICorner_7 = Instance.new("UICorner")
		local UserImage = Instance.new("ImageLabel")
		local UICorner_8 = Instance.new("UICorner")
		local UserName = Instance.new("TextLabel")
		local headd2text
		local oldPositionClose

		ScreenGui:GetPropertyChangedSignal('Enabled'):Connect(function()
			if not ScreenGui.Enabled then
				ScreenGui.Enabled=true
			end
		end)

		task.spawn(function()
			if Text then
				local TextLabel = Instance.new("TextLabel")
				TextLabel.Parent = Frame
				TextLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				TextLabel.BackgroundTransparency = 1.000
				TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
				TextLabel.BorderSizePixel = 0
				TextLabel.Position = UDim2.new(0.243000001, 0, 0.0250000004, 0)
				TextLabel.Size = UDim2.new(0.666889787, 0, 0.0627818182, 0)
				TextLabel.ZIndex = 5
				TextLabel.Font = Enum.Font.SourceSansBold
				TextLabel.Text = Text or" "
				TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				TextLabel.TextScaled = true
				TextLabel.TextSize = 14.000
				TextLabel.TextStrokeColor3 = ORANGE
				TextLabel.TextStrokeTransparency = 0.900
				TextLabel.TextWrapped = true
				TextLabel.TextXAlignment = Enum.TextXAlignment.Left
				TextLabel.RichText=true
				headd2text=TextLabel
			end
		end)

		local toggle_valu = true

		local function ui_toggleong(val)
			local uptime=1.4
			if val then
				TweenService:Create(Frame,TweenInfo.new(uptime,Enum.EasingStyle.Quint),{Size=ooldsize,Position=UDim2.new(0.5,0,0.5,0)}):Play()
				TweenService:Create(HeadName,TweenInfo.new(uptime/3,Enum.EasingStyle.Quint),{Size=UDim2.new(0.205458686, 0, 0.133462012, 0),Position=UDim2.new(0.0100000342, 0, 0.010000146, 0)}):Play()
				TweenService:Create(TabHose,TweenInfo.new(0.3),{Position=UDim2.new(.223,0,0.143,0)}):Play()
				TweenService:Create(TabButtons,TweenInfo.new(0.3),{Position=UDim2.new(.008,0,0.143,0)}):Play()
				if headd2text then
					TweenService:Create(headd2text,TweenInfo.new(0.3),{TextTransparency=0,TextStrokeTransparency=0.900}):Play()
				end
				TweenService:Create(UserName,TweenInfo.new(0.3),{TextTransparency=0,TextStrokeTransparency=1}):Play()
				TweenService:Create(UserImage,TweenInfo.new(0.3),{ImageTransparency=0}):Play()
				TweenService:Create(outlo,TweenInfo.new(0.3),{BackgroundTransparency=0.55}):Play()
				TweenService:Create(outlo_2,TweenInfo.new(0.3),{BackgroundTransparency=0.55}):Play()
				TweenService:Create(outlo_3,TweenInfo.new(0.3),{BackgroundTransparency=0.55}):Play()
				TweenService:Create(Frame_2,TweenInfo.new(0.3),{BackgroundTransparency=0.55}):Play()
				TweenService:Create(Frame_3,TweenInfo.new(0.3),{BackgroundTransparency=0.7}):Play()
				TweenService:Create(DropShadow,TweenInfo.new(0.3),{ImageTransparency=0.86}):Play()
			else
				TweenService:Create(Frame,TweenInfo.new(uptime,Enum.EasingStyle.Quint),{Size=UDim2.new(0.14, 0,0.14, 0),Position=oldPositionClose}):Play()
				TweenService:Create(HeadName,TweenInfo.new(uptime/1.2,Enum.EasingStyle.Quint),{Size=UDim2.new(0.9, 0,0.5, 0),Position=UDim2.new(0.046,0,0.24,0)}):Play()
				TweenService:Create(TabHose,TweenInfo.new(0.3),{Position=UDim2.new(1.5,0,0.143,0)}):Play()
				TweenService:Create(TabButtons,TweenInfo.new(0.3),{Position=UDim2.new(-1.25,0,0.143,0)}):Play()
				if headd2text then
					TweenService:Create(headd2text,TweenInfo.new(0.3),{TextTransparency=1,TextStrokeTransparency=1}):Play()
				end
				TweenService:Create(UserName,TweenInfo.new(0.3),{TextTransparency=1,TextStrokeTransparency=1}):Play()
				TweenService:Create(UserImage,TweenInfo.new(0.3),{ImageTransparency=1}):Play()
				TweenService:Create(outlo,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				TweenService:Create(outlo_2,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				TweenService:Create(outlo_3,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				TweenService:Create(Frame_2,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				TweenService:Create(Frame_3,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				TweenService:Create(DropShadow,TweenInfo.new(0.3),{ImageTransparency=1}):Play()
			end
		end

		task.spawn(function()
			local ImageButton = Instance.new("ImageButton")
			ImageButton.Parent = Frame
			ImageButton.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			ImageButton.BackgroundTransparency = 1.000
			ImageButton.BorderColor3 = Color3.fromRGB(0, 0, 0)
			ImageButton.BorderSizePixel = 0
			ImageButton.Position = UDim2.new(0.908723712, 0, 0.0239103697, 0)
			ImageButton.Size = UDim2.new(0.0900000036, 0, 0.0900000036, 0)
			ImageButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
			ImageButton.ZIndex = 4
			ImageButton.Image = "rbxassetid://10002398990"
			ImageButton.ScaleType = Enum.ScaleType.Fit

			ImageButton.MouseButton1Click:Connect(function()
				toggle_valu=not toggle_valu
				if toggle_valu then
					oldPositionClose = Frame.Position
					TweenService:Create(ImageButton,TweenInfo.new(0.5),{
						Size=UDim2.new(0.0900000036, 0, 0.0900000036, 0),
						Position=UDim2.new(0.908723712, 0, 0.0239103697, 0),
						AnchorPoint=Vector2.new(0,0)
					}):Play()
				else
					TweenService:Create(ImageButton,TweenInfo.new(0.5),{
						Size=UDim2.new(0.3, 0,0.3, 0),
						Position=UDim2.new(1,0,-0.009,0),
						AnchorPoint=Vector2.new(1,0)
					}):Play()
				end
				ui_toggleong(toggle_valu)
			end)
		end)

		task.spawn(function()
			local dragToggle = nil
			local dragSpeed = 0.15
			local dragStart = nil
			local startPos = nil

			local function updateInput(input)
				local delta = input.Position - dragStart
				local position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y)
				game:GetService('TweenService'):Create(Frame, TweenInfo.new(dragSpeed), {Position = position}):Play()
			end

			Frame.InputBegan:Connect(function(input)
				if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not toggle_valu then 
					dragToggle = true
					dragStart = input.Position
					startPos = Frame.Position
					input.Changed:Connect(function()
						if input.UserInputState == Enum.UserInputState.End then
							dragToggle = false
						end
					end)
				end
			end)

			InputService.InputChanged:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
					if dragToggle and not toggle_valu then
						updateInput(input)
					end
				end
			end)
		end)

		ScreenGui.Parent = CoreGui
		ScreenGui.ResetOnSpawn = false
		ScreenGui.IgnoreGuiInset = true
		ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
		ProtectGui(ScreenGui)

		Frame.Parent = ScreenGui
		Frame.Active = true
		Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		Frame.BackgroundColor3 = NEVERLOSE.Themes.BlackgroundColor
		Frame.BackgroundTransparency = 0.45
		Frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Frame.BorderSizePixel = 0
		Frame.Position = UDim2.new(0.5, 0, 0.5, 0)
		Frame.Size = UDim2.new(0,0,0,0)
		Frame.ZIndex = 2
		Frame.ClipsDescendants=true

		TweenService:Create(Frame,TweenInfo.new(1,Enum.EasingStyle.Quint),{Size=ooldsize}):Play()

		UICorner.CornerRadius = UDim.new(0, 12)
		UICorner.Parent = Frame

		local GlassOuter = Instance.new("UIStroke")
		GlassOuter.Color = ORANGE
		GlassOuter.Transparency = 0.4
		GlassOuter.Thickness = 1
		GlassOuter.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		GlassOuter.Parent = Frame

		Frame_2.Parent = Frame
		Frame_2.BackgroundColor3 = NEVERLOSE.Themes.BlackColor
		Frame_2.BackgroundTransparency = 0.55
		Frame_2.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Frame_2.BorderSizePixel = 0
		Frame_2.Position = UDim2.new(0.223214373, 0, 0, 0)
		Frame_2.Size = UDim2.new(0.774634778, 0, 1, 0)
		Frame_2.ZIndex = 2

		UICorner_2.CornerRadius = UDim.new(0, 0)
		UICorner_2.TopRightRadius = UDim.new(0, 10)
		UICorner_2.BottomRightRadius = UDim.new(0, 10)
		UICorner_2.Parent = Frame_2

		Frame_3.Parent = Frame
		Frame_3.BackgroundColor3 = NEVERLOSE.Themes.HeaderColor
		Frame_3.BackgroundTransparency = 0.7
		Frame_3.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Frame_3.BorderSizePixel = 0
		Frame_3.Position = UDim2.new(0.223214373, 0, 0, 0)
		Frame_3.Size = UDim2.new(0.774999976, 0, 0.140000001, 0)
		Frame_3.ZIndex = 4

		UICorner_3.CornerRadius = UDim.new(0, 10)
		UICorner_3.Parent = Frame_3

		DropShadow.Name = "DropShadow"
		DropShadow.Parent = Frame
		DropShadow.AnchorPoint = Vector2.new(0.5, 0.5)
		DropShadow.BackgroundTransparency = 1.000
		DropShadow.BorderSizePixel = 0
		DropShadow.Position = UDim2.new(0.963742971, 0, 0.5, 0)
		DropShadow.Size = UDim2.new(-0.0510042384, 47, 0.839458942, 47)
		DropShadow.ZIndex = 3
		DropShadow.Image = "rbxassetid://6014261993"
		DropShadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
		DropShadow.ImageTransparency = 0.860
		DropShadow.ScaleType = Enum.ScaleType.Slice
		DropShadow.SliceCenter = Rect.new(49, 49, 450, 450)

		HeadName.Name = "HeadName"
		HeadName.Parent = Frame
		HeadName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		HeadName.BackgroundTransparency = 1.000
		HeadName.BorderColor3 = Color3.fromRGB(0, 0, 0)
		HeadName.BorderSizePixel = 0
		HeadName.Position = UDim2.new(0.0100000342, 0, 0.010000146, 0)
		HeadName.Size = UDim2.new(0.205458686, 0, 0.133462012, 0)
		HeadName.ZIndex = 4
		HeadName.Font = Enum.Font.SourceSansBold
		HeadName.Text = NameScriptHub or "NEVERLOSE"
		HeadName.TextColor3 = Color3.fromRGB(255, 255, 255)
		HeadName.TextScaled = true
		HeadName.TextSize = 14.000
		HeadName.TextStrokeColor3 = ORANGE
		HeadName.TextStrokeTransparency = 0.720
		HeadName.TextWrapped = true

		local Gradient = Instance.new("UIGradient")
		Gradient.Parent = HeadName
		Gradient.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, ORANGE), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 190, 60)), ColorSequenceKeypoint.new(1, ORANGE)})
		Gradient.Offset = Vector2.new(-1, 0)
		TweenService:Create(Gradient, TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Offset = Vector2.new(1, 0)}):Play()

		TabButtons.Name = "TabButtons"
		TabButtons.Parent = Frame
		TabButtons.Active = true
		TabButtons.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		TabButtons.BackgroundTransparency = 1.000
		TabButtons.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TabButtons.BorderSizePixel = 0
		TabButtons.Position = UDim2.new(0.00760957832, 0, 0.143462211, 0)
		TabButtons.Size = UDim2.new(0.20784913, 0, 0.753122032, 0)
		TabButtons.ZIndex = 5
		TabButtons.CanvasSize = UDim2.new(0, 0, 0, 0)
		TabButtons.ScrollBarThickness = 1

		UIListLayout.Parent = TabButtons
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Padding = UDim.new(0, 4)

		scrolling_connect(TabButtons)

		TabHose.Name = "TabHose"
		TabHose.Parent = Frame
		TabHose.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		TabHose.BackgroundTransparency = 1.000
		TabHose.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TabHose.BorderSizePixel = 0
		TabHose.Position = UDim2.new(0.223214373, 0, 0.143462211, 0)
		TabHose.Size = UDim2.new(0.774635077, 0, 0.856537759, 0)
		TabHose.ZIndex = 5

		outlo.Name = "outlo"
		outlo.Parent = Frame
		outlo.AnchorPoint = Vector2.new(1, 0)
		outlo.BackgroundColor3 = NEVERLOSE.Themes.TraceColor
		outlo.BackgroundTransparency = 0.55
		outlo.BorderColor3 = Color3.fromRGB(0, 0, 0)
		outlo.BorderSizePixel = 0
		outlo.Position = UDim2.new(1, 0, 0.136999995, 0)
		outlo.Size = UDim2.new(0.774999976, 0, 0, 1)
		outlo.ZIndex = 4

		UICorner_4.CornerRadius = UDim.new(0, 4)
		UICorner_4.Parent = outlo

		outlo_2.Name = "outlo"
		outlo_2.Parent = Frame
		outlo_2.AnchorPoint = Vector2.new(1, 0.5)
		outlo_2.BackgroundColor3 = NEVERLOSE.Themes.TraceColor
		outlo_2.BackgroundTransparency = 0.55
		outlo_2.BorderColor3 = Color3.fromRGB(0, 0, 0)
		outlo_2.BorderSizePixel = 0
		outlo_2.Position = UDim2.new(0.223908007, 0, 0.5, 0)
		outlo_2.Size = UDim2.new(0, 1, 1, 0)
		outlo_2.ZIndex = 4

		UICorner_5.CornerRadius = UDim.new(0, 4)
		UICorner_5.Parent = outlo_2

		outlo_3.Name = "outlo"
		outlo_3.Parent = Frame
		outlo_3.AnchorPoint = Vector2.new(1, 0)
		outlo_3.BackgroundColor3 = NEVERLOSE.Themes.TraceColor
		outlo_3.BackgroundTransparency = 0.55
		outlo_3.BorderColor3 = Color3.fromRGB(0, 0, 0)
		outlo_3.BorderSizePixel = 0
		outlo_3.Position = UDim2.new(0.223908007, 0, 0.923109949, 0)
		outlo_3.Size = UDim2.new(0.223908007, 0, 0, 1)
		outlo_3.ZIndex = 4

		UICorner_6.CornerRadius = UDim.new(0, 4)
		UICorner_6.Parent = outlo_3

		UserData.Name = "UserData"
		UserData.Parent = Frame
		UserData.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		UserData.BackgroundTransparency = 1.000
		UserData.BorderColor3 = Color3.fromRGB(0, 0, 0)
		UserData.BorderSizePixel = 0
		UserData.Position = UDim2.new(-0.000179085735, 0, 0.926525652, 0)
		UserData.Size = UDim2.new(0.225179195, 0, 0.0718210712, 0)
		UserData.ZIndex = 5

		UICorner_7.CornerRadius = UDim.new(0, 2)
		UICorner_7.Parent = UserData

		UserImage.Name = "UserImage"
		UserImage.Parent = UserData
		UserImage.AnchorPoint = Vector2.new(0.5, 0.5)
		UserImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		UserImage.BackgroundTransparency = 1.000
		UserImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
		UserImage.BorderSizePixel = 0
		UserImage.Position = UDim2.new(0.150000006, 0, 0.5, 0)
		UserImage.Size = UDim2.new(0.949999988, 0, 0.949999988, 0)
		UserImage.SizeConstraint = Enum.SizeConstraint.RelativeYY
		UserImage.ZIndex = 5
		pcall(function()
			UserImage.Image = game:GetService('Players'):GetUserThumbnailAsync(player.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)
		end)

		UICorner_8.CornerRadius = UDim.new(0.5, 0)
		UICorner_8.Parent = UserImage

		UserName.Name = "UserName"
		UserName.Parent = UserData
		UserName.AnchorPoint = Vector2.new(0, 0.5)
		UserName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		UserName.BackgroundTransparency = 1.000
		UserName.BorderColor3 = Color3.fromRGB(0, 0, 0)
		UserName.BorderSizePixel = 0
		UserName.Position = UDim2.new(0.31400001, 0, 0.5, 0)
		UserName.Size = UDim2.new(0.717000008, 0, 0.649999976, 0)
		UserName.ZIndex = 5
		UserName.Font = Enum.Font.SourceSansSemibold
		UserName.Text = player.DisplayName or "Player"
		UserName.TextColor3 = Color3.fromRGB(255, 255, 255)
		UserName.TextScaled = true
		UserName.TextSize = 14.000
		UserName.TextWrapped = true
		UserName.TextXAlignment = Enum.TextXAlignment.Left

		function WindowFunctinos:AddTabLabel(Label)
			local TabTitle = Instance.new("TextLabel")
			local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
			TabTitle.Name = "TabTitle"
			TabTitle.Parent = TabButtons
			TabTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			TabTitle.BackgroundTransparency = 1.000
			TabTitle.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TabTitle.BorderSizePixel = 0
			TabTitle.Size = UDim2.new(0.949999988, 0, 0.5, 0)
			TabTitle.ZIndex = 5
			TabTitle.Font = Enum.Font.SourceSansSemibold
			TabTitle.Text = Label or "Home"
			TabTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
			TabTitle.TextScaled = true
			TabTitle.TextSize = 14.000
			TabTitle.TextTransparency = 0.610
			TabTitle.TextWrapped = true
			TabTitle.TextXAlignment = Enum.TextXAlignment.Left
			UIAspectRatioConstraint.Parent = TabTitle
			UIAspectRatioConstraint.AspectRatio = 7.000
			UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
			local funcs = {}
			function funcs:Text(a) TabTitle.Text=tostring(a) end
			function funcs:Delete() TabTitle:Destroy() end
			return funcs
		end

		function WindowFunctinos:AddTab(TabNameString,IconType)
			local TabFunctions ={}
			local TabButton = Instance.new("Frame")
			local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
			local UICorner = Instance.new("UICorner")
			local Image = Instance.new("ImageLabel")
			local UICorner_2 = Instance.new("UICorner")
			local Label = Instance.new("TextLabel")

			local cc = NEVERLOSE.Themes.MainColor
			if cc == Color3.fromRGB(0, 172, 247) then
				cc = NEVERLOSE.Themes.BlackgroundColor
			end

			TabButton.Name = "TabButton"
			TabButton.Parent = TabButtons
			TabButton.BackgroundColor3 = cc
			TabButton.BackgroundTransparency = 1
			TabButton.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TabButton.BorderSizePixel = 0
			TabButton.Size = UDim2.new(0.899999976, 0, 0.5, 0)
			TabButton.ZIndex = 5

			UIAspectRatioConstraint.Parent = TabButton
			UIAspectRatioConstraint.AspectRatio = 4.000
			UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize

			UICorner.CornerRadius = UDim.new(0, 8)
			UICorner.Parent = TabButton

			Image.Name = "Image"
			Image.Parent = TabButton
			Image.AnchorPoint = Vector2.new(0, 0.5)
			Image.BackgroundTransparency = 1.000
			Image.BorderSizePixel = 0
			Image.Position = UDim2.new(0.0149999997, 0, 0.5, 0)
			Image.Size = UDim2.new(0.850000024, 0, 0.800000012, 0)
			Image.SizeConstraint = Enum.SizeConstraint.RelativeYY
			Image.ZIndex = 5
			Image.ImageColor3 = NEVERLOSE.Themes.MainColor
			Image.Image = IconType or "rbxassetid://3926305904"
			UICorner_2.CornerRadius = UDim.new(0, 3)
			UICorner_2.Parent = Image

			Label.Name = "Label"
			Label.Parent = TabButton
			Label.AnchorPoint = Vector2.new(0.5, 0.5)
			Label.BackgroundTransparency = 1.000
			Label.BorderSizePixel = 0
			Label.Position = UDim2.new(0.640507042, 0, 0.500000238, 0)
			Label.Size = UDim2.new(0.718986034, 0, 0.600000024, 0)
			Label.ZIndex = 5
			Label.Font = Enum.Font.SourceSansBold
			Label.Text = TabNameString or "Index"
			Label.TextColor3 = Color3.fromRGB(255, 255, 255)
			Label.TextScaled = true
			Label.TextSize = 14.000
			Label.TextWrapped = true
			Label.TextXAlignment = Enum.TextXAlignment.Left
			Label.TextYAlignment = Enum.TextYAlignment.Top

			local Tab = Instance.new("Frame")
			local Left = Instance.new("ScrollingFrame")
			local UIListLayout = Instance.new("UIListLayout")
			local Right = Instance.new("ScrollingFrame")
			local UIListLayout_2 = Instance.new("UIListLayout")

			Tab.Name = "Tab"
			Tab.Parent = TabHose
			Tab.AnchorPoint = Vector2.new(0.5, 0.5)
			Tab.BackgroundTransparency = 1.000
			Tab.BorderSizePixel = 0
			Tab.ClipsDescendants = true
			Tab.Position = UDim2.new(0.5, 0, 0.5, 0)
			Tab.Size = UDim2.new(0.99000001, 0, 0.99000001, 0)
			Tab.ZIndex = 6

			Left.Name = "Left"
			Left.Parent = Tab
			Left.Active = true
			Left.AnchorPoint = Vector2.new(0, 0.5)
			Left.BackgroundTransparency = 1.000
			Left.BorderSizePixel = 0
			Left.ClipsDescendants = false
			Left.Position = UDim2.new(0, 0, 0.5, 0)
			Left.Size = UDim2.new(0.499000001, 0, 0.980000019, 0)
			Left.ZIndex = 5
			Left.ScrollBarThickness = 0
			Left.VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Left

			UIListLayout.Parent = Left
			UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Padding = UDim.new(0, 5)

			Right.Name = "Right"
			Right.Parent = Tab
			Right.Active = true
			Right.AnchorPoint = Vector2.new(1, 0.5)
			Right.BackgroundTransparency = 1.000
			Right.BorderSizePixel = 0
			Right.ClipsDescendants = false
			Right.Position = UDim2.new(1, 0, 0.5, 0)
			Right.Size = UDim2.new(0.499000001, 0, 0.980000019, 0)
			Right.ZIndex = 5
			Right.ScrollBarThickness = 0

			UIListLayout_2.Parent = Right
			UIListLayout_2.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout_2.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout_2.Padding = UDim.new(0, 5)

			scrolling_connect(Right)
			scrolling_connect(Left)

			local function bedisea()
				if headd2text then
					TweenService:Create(headd2text,TweenInfo.new(.1),{TextTransparency = 0.1,TextStrokeTransparency=.95}):Play()
					task.wait(.11)
					TweenService:Create(headd2text,TweenInfo.new(.1),{TextTransparency = 0,TextStrokeTransparency=.9}):Play()
				end
			end

			local function tabcall(val,bas)
				if val then
					if not Tab.Visible then
						task.spawn(bedisea)
						Tab.Position=UDim2.new(0.5,0,0,0)
						Tab.Size=UDim2.new(0.85, 0, 0, 0)
					end
					Tab.Visible=true
					TweenService:Create(Tab,TweenInfo.new(.3,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position = UDim2.new(0.5, 0, 0.5, 0)}):Play()
					TweenService:Create(Tab,TweenInfo.new(.75,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Size = UDim2.new(0.99000001, 0, 0.99000001, 0)}):Play()
					TweenService:Create(TabButton,TweenInfo.new(0.3),{BackgroundTransparency=0.55}):Play()
				else
					Tab.Visible=false
					TweenService:Create(Tab,TweenInfo.new(.5),{Position = UDim2.new(0.5, 0, 1.5, 0)}):Play()
					TweenService:Create(TabButton,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
				end
			end

			if #Tabs==0 then tabcall(true,0) else tabcall(false,0) end
			table.insert(Tabs,{Tab,tabcall})

			cretate_button(TabButton).MouseButton1Click:Connect(function()
				for i,v in ipairs(Tabs) do
					if v[1]==Tab then
						v[2](true,0.4)
						task.wait()
					else
						v[2](false,0.4)
					end
				end
			end)

			function TabFunctions:AddSection(SectionName,parentname)
				parentname = parentname or "left"
				local Section = Instance.new("Frame")
				local UICorner = Instance.new("UICorner")
				local UIStroke = Instance.new("UIStroke")
				local Header = Instance.new("TextLabel")
				local UIListLayout = Instance.new("UIListLayout")
				local lay = Instance.new("Frame")
				local UICorner_2 = Instance.new("UICorner")

				Section.Name = "Section"
				Section.Parent = (parentname=="left"and Left) or (parentname=="right"and Right) or nil
				Section.BackgroundColor3 = NEVERLOSE.Themes.SectionColor
				Section.BorderSizePixel = 0
				Section.Size = UDim2.new(0.970000029, 0, 0, 0)
				Section.ZIndex = 5

				UICorner.CornerRadius = UDim.new(0, 10)
				UICorner.Parent = Section

				UIStroke.Color = ORANGE
				UIStroke.Transparency = 0.5
				UIStroke.Thickness = 1
				UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				UIStroke.Parent = Section

				Header.Name = "Header"
				Header.Parent = Section
				Header.AnchorPoint = Vector2.new(0.5, 0)
				Header.BackgroundTransparency = 1.000
				Header.BorderSizePixel = 0
				Header.Position = UDim2.new(0.5, 0, 0.100000001, 0)
				Header.Size = UDim2.new(0.949999988, 0, 0, 15)
				Header.ZIndex = 5
				Header.Font = Enum.Font.SourceSansSemibold
				Header.Text = SectionName or "Section"
				Header.TextColor3 = ORANGE
				Header.TextScaled = true
				Header.TextSize = 14.000
				Header.TextWrapped = true
				Header.TextXAlignment = Enum.TextXAlignment.Left
				Header.TextTransparency=1
				TweenService:Create(Header,TweenInfo.new(0.3),{TextTransparency=0}):Play()

				UIListLayout.Parent = Section
				UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Padding = UDim.new(0, 4)

				lay.Name = "lay"
				lay.Parent = Section
				lay.BackgroundColor3 = ORANGE
				lay.BorderSizePixel = 0
				lay.Size = UDim2.new(0.970000029, 0, 0, 1)
				lay.ZIndex = 5
				lay.BackgroundTransparency=1
				Section.BackgroundTransparency=1
				UIStroke.Transparency=1

				TweenService:Create(lay,TweenInfo.new(1),{BackgroundTransparency=0.5}):Play()
				TweenService:Create(Section,TweenInfo.new(1),{BackgroundTransparency=0.55}):Play()
				TweenService:Create(UIStroke,TweenInfo.new(1),{Transparency=0.5}):Play()

				local section_value = true
				UICorner_2.CornerRadius = UDim.new(1, 0)
				UICorner_2.Parent = lay

				local lastSectionSize = -1
				local function update_section_size(va)
					if not va and (not Section.Visible or not section_value) then return end
					local a = 1
					for _, v in ipairs(Section:GetChildren()) do
						if (v:IsA("Frame") or v:IsA("TextLabel")) and v.Visible then
							a += v.AbsoluteSize.Y * 1.2
						end
					end
					a = math.ceil(a)
					if a == lastSectionSize then return end
					lastSectionSize = a
					TweenService:Create(Section, TweenInfo.new(0.2), {Size = UDim2.new(0.97, 0, 0, 15 + a)}):Play()
				end

				table.insert(NEVERLOSE.auto_function,update_section_size)

				Section:GetPropertyChangedSignal('Size'):Connect(function()
					if Section.Size.Y.Offset <= 1 then Section.Visible=false else Section.Visible=true end
				end)
				Section.InputBegan:Connect(update_section_size)
				update_section_size()

				local sectionfunc = {}

				function sectionfunc:AddButton(ButtonName,callback)
					callback=callback or function() end
					local Button = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")
					local UIStroke = Instance.new("UIStroke")

					Button.Name = "Button"
					Button.Parent = Section
					Button.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
					Button.BackgroundTransparency = 0.55
					Button.BorderSizePixel = 0
					Button.Size = UDim2.new(0.899999976, 0, -0.351014495, 0)
					Button.ZIndex = 5

					UIAspectRatioConstraint.Parent = Button
					UIAspectRatioConstraint.AspectRatio = 7.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize

					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Button

					UIStroke.Thickness = 1
					UIStroke.Color = ORANGE
					UIStroke.Transparency = 0.5
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					UIStroke.Parent = Button

					LabelText.Name = "LabelText"
					LabelText.Parent = Button
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.5, 0, 0.5, 0)
					LabelText.Size = UDim2.new(0.899999976, 0, 0.75, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = ButtonName or"Kill all"
					LabelText.TextColor3 = ORANGE
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextTransparency = 0.300
					LabelText.TextWrapped = true

					cretate_button(Button).MouseButton1Click:Connect(function() callback() end)
					Button.MouseEnter:Connect(function()
						TweenService:Create(LabelText,TweenInfo.new(0.1),{TextTransparency=0}):Play()
						TweenService:Create(UIStroke,TweenInfo.new(0.2),{Transparency=0}):Play()
					end)
					Button.MouseLeave:Connect(function()
						TweenService:Create(LabelText,TweenInfo.new(0.1),{TextTransparency=0.3}):Play()
						TweenService:Create(UIStroke,TweenInfo.new(0.2),{Transparency=0.5}):Play()
					end)

					local button_func={}
					function button_func:Fire(...) callback(...) end
					function button_func:Text(a) LabelText.Text=tostring(a) end
					return button_func
				end

				function sectionfunc:AddLabel(LabelNameString)
					local Label = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")

					Label.Name = "Label"
					Label.Parent = Section
					Label.BackgroundTransparency = 1.000
					Label.BorderSizePixel = 0
					Label.Size = UDim2.new(0.899999976, 0, 0.5, 0)
					Label.ZIndex = 5

					UIAspectRatioConstraint.Parent = Label
					UIAspectRatioConstraint.AspectRatio = 6.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Label

					LabelText.Name = "LabelText"
					LabelText.Parent = Label
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.5, 0, 0.5, 0)
					LabelText.Size = UDim2.new(1, 0, 0.649999976, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = LabelNameString or"Label"
					LabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextTransparency = 0.300
					LabelText.TextWrapped = true
					LabelText.TextXAlignment = Enum.TextXAlignment.Left
					update_section_size()

					LabelText:GetPropertyChangedSignal('TextTransparency'):Connect(function()
						if LabelText.TextTransparency <= 0.99 then Label.Visible=true else Label.Visible=false end
					end)

					local button_func = {}
					function button_func:Text(a) LabelText.Text=tostring(a) end
					function button_func:Status(val)
						if val then
							TweenService:Create(Label,TweenInfo.new(1,Enum.EasingStyle.Quint),{Size = UDim2.new(0.899999976, 0, 0.5, 0)}):Play()
							TweenService:Create(LabelText,TweenInfo.new(0.7,Enum.EasingStyle.Quint),{TextTransparency = 0.3}):Play()
						else
							TweenService:Create(Label,TweenInfo.new(.8,Enum.EasingStyle.Quint),{Size = UDim2.new(0,0,0,0)}):Play()
							TweenService:Create(LabelText,TweenInfo.new(1,Enum.EasingStyle.Quint),{TextTransparency = 1}):Play()
						end
					end
					return button_func
				end

				function sectionfunc:AddToggle(ToggleName,Default,callback)
					callback=callback or function() end
					local Toggle = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")
					local Effect = Instance.new("Frame")
					local UICorner_2 = Instance.new("UICorner")
					local Icon = Instance.new("Frame")
					local UICorner_3 = Instance.new("UICorner")

					Toggle.Name = "Toggle"
					Toggle.Parent = Section
					Toggle.BackgroundTransparency = 1.000
					Toggle.BorderSizePixel = 0
					Toggle.Size = UDim2.new(0.899999976, 0, -0.351014495, 0)
					Toggle.ZIndex = 5

					UIAspectRatioConstraint.Parent = Toggle
					UIAspectRatioConstraint.AspectRatio = 7.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize

					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Toggle

					LabelText.Name = "LabelText"
					LabelText.Parent = Toggle
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.38587454, 0, 0.499999583, 0)
					LabelText.Size = UDim2.new(0.772000015, 0, 0.75, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = ToggleName or "Label-Test"
					LabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextWrapped = true
					LabelText.TextXAlignment = Enum.TextXAlignment.Left

					Effect.Name = "Effect"
					Effect.Parent = Toggle
					Effect.AnchorPoint = Vector2.new(0, 0.5)
					Effect.BackgroundColor3 = NEVERLOSE.Themes.MainColorDrop
					Effect.BorderSizePixel = 0
					Effect.Position = UDim2.new(0.800000012, 0, 0.5, 0)
					Effect.Size = UDim2.new(0.180000006, 0, 0.55, 0)
					Effect.ZIndex = 6

					UICorner_2.CornerRadius = UDim.new(0.5, 0)
					UICorner_2.Parent = Effect

					Icon.Name = "Icon"
					Icon.Parent = Effect
					Icon.AnchorPoint = Vector2.new(0.5, 0.5)
					Icon.BackgroundColor3 = NEVERLOSE.Themes.MainColor
					Icon.BorderSizePixel = 0
					Icon.Position = UDim2.new(0.75, 0, 0.5, 0)
					Icon.Size = UDim2.new(1, 0, 1, 0)
					Icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
					Icon.ZIndex = 7

					UICorner_3.CornerRadius = UDim.new(0.5, 0)
					UICorner_3.Parent = Icon

					local function toggleval(val,timea)
						if val then
							TweenService:Create(LabelText,TweenInfo.new(timea),{TextTransparency=0}):Play()
							TweenService:Create(Icon,TweenInfo.new(timea),{Position=UDim2.new(0.75,0,0.5,0),BackgroundColor3=NEVERLOSE.Themes.MainColor}):Play()
						else
							TweenService:Create(LabelText,TweenInfo.new(timea),{TextTransparency=0.3}):Play()
							TweenService:Create(Icon,TweenInfo.new(timea),{Position=UDim2.new(0.25,0,0.5,0),BackgroundColor3=Color3.fromRGB(194, 194, 194)}):Play()
						end
					end

					toggleval(Default,0)

					cretate_button(Toggle).MouseButton1Click:Connect(function()
						Default=not Default
						toggleval(Default,0.1)
						callback(Default)
					end)

					local button_func = {}
					function button_func:Text(a) LabelText.Text=tostring(a) end
					function button_func:Value(a) Default=a; toggleval(a,0.1); callback(a) end
					function button_func:SetValue(a) Default=a; toggleval(a,0.1) end
					function button_func:Status(val)
						if val then
							local dex = (Default==true and 0) or .3
							TweenService:Create(Toggle,TweenInfo.new(.5,Enum.EasingStyle.Quint),{Size = UDim2.new(0.899999976, 0, -0.351014495, 0)}):Play()
							TweenService:Create(LabelText,TweenInfo.new(1,Enum.EasingStyle.Quint),{TextTransparency = dex}):Play()
							TweenService:Create(Effect,TweenInfo.new(0.4),{BackgroundTransparency=0}):Play()
							TweenService:Create(Icon,TweenInfo.new(0.4),{BackgroundTransparency=0}):Play()
						else
							TweenService:Create(Effect,TweenInfo.new(0.4),{BackgroundTransparency=1}):Play()
							TweenService:Create(Icon,TweenInfo.new(0.4),{BackgroundTransparency=1}):Play()
							TweenService:Create(Toggle,TweenInfo.new(1.5,Enum.EasingStyle.Quint),{Size = UDim2.new(0,0,0,0)}):Play()
							TweenService:Create(LabelText,TweenInfo.new(1,Enum.EasingStyle.Quint),{TextTransparency = 1}):Play()
						end
					end
					return button_func
				end

				function sectionfunc:AddKeybind(KeybindNameString,Default,callback)
					callback=callback or function() end
					local function gt(a) if not a then return "None" else return a.Name end end

					local Keybind = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")
					local BrindText = Instance.new("Frame")
					local UICorner_2 = Instance.new("UICorner")
					local UIStroke = Instance.new("UIStroke")
					local ValueText = Instance.new("TextLabel")

					Keybind.Name = "Keybind"
					Keybind.Parent = Section
					Keybind.BackgroundTransparency = 1.000
					Keybind.BorderSizePixel = 0
					Keybind.Size = UDim2.new(0.899999976, 0, -0.351014495, 0)
					Keybind.ZIndex = 5

					UIAspectRatioConstraint.Parent = Keybind
					UIAspectRatioConstraint.AspectRatio = 7.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Keybind

					LabelText.Name = "LabelText"
					LabelText.Parent = Keybind
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.296665907, 0, 0.499999106, 0)
					LabelText.Size = UDim2.new(0.593582749, 0, 0.75, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = KeybindNameString or ''
					LabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextWrapped = true
					LabelText.TextXAlignment = Enum.TextXAlignment.Left
					LabelText.TextTransparency=.3

					BrindText.Name = "BrindText"
					BrindText.Parent = Keybind
					BrindText.AnchorPoint = Vector2.new(1, 0.5)
					BrindText.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
					BrindText.BackgroundTransparency = 0.5
					BrindText.BorderSizePixel = 0
					BrindText.Position = UDim2.new(0.998, 0, 0.5, 0)
					BrindText.Size = UDim2.new(0.150000006, 0, 0.5, 0)
					BrindText.ZIndex = 6

					UICorner_2.CornerRadius = UDim.new(1, 0)
					UICorner_2.Parent = BrindText

					UIStroke.Thickness = 1
					UIStroke.Color = ORANGE
					UIStroke.Transparency = 0.5
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					UIStroke.Parent = BrindText

					ValueText.Name = "ValueText"
					ValueText.Parent = BrindText
					ValueText.AnchorPoint = Vector2.new(0.5, 0.5)
					ValueText.BackgroundTransparency = 1.000
					ValueText.BorderSizePixel = 0
					ValueText.Position = UDim2.new(0.5, 0, 0.5, 0)
					ValueText.Size = UDim2.new(0.980000019, 0, 0.998000026, 0)
					ValueText.ZIndex = 6
					ValueText.Font = Enum.Font.SourceSansSemibold
					ValueText.Text = gt(Default)
					ValueText.TextColor3 = Color3.fromRGB(255, 255, 255)
					ValueText.TextScaled = true
					ValueText.TextSize = 14.000
					ValueText.TextWrapped = true

					local function UpdateText()
						local size = TextService:GetTextSize(ValueText.Text,ValueText.TextSize,ValueText.Font,Vector2.new(math.huge,math.huge))
						TweenService:Create(BrindText,TweenInfo.new(0.2),{Size = UDim2.new(0, size.X + 1, 0.550000012, 0)}):Play()
					end

					local Binding = false
					cretate_button(Keybind).MouseButton1Click:Connect(function()
						if Binding then return end
						Binding = true
						local targetloadded = nil
						local hook = InputService.InputBegan:Connect(function(is)
							if is.KeyCode ~= Enum.KeyCode.Unknown then
								targetloadded = is.KeyCode
							end
						end)
						TweenService:Create(LabelText,TweenInfo.new(0.3),{TextTransparency=0}):Play()
						ValueText.Text = "..."
						repeat task.wait() UpdateText() until targetloadded or not Binding
						TweenService:Create(LabelText,TweenInfo.new(0.3),{TextTransparency=0.3}):Play()
						Binding = false
						if hook then hook:Disconnect() end
						if targetloadded then
							ValueText.Text = gt(targetloadded)
							Default = targetloadded
							UpdateText()
							callback(targetloadded)
						end
					end)

					UpdateText()

					local KeybindFunctions = {}
					function KeybindFunctions:Text(a) LabelText.Text = tostring(a); UpdateText() end
					function KeybindFunctions:Value(l) ValueText.Text = gt(l); Default = l; UpdateText(); callback(l) end
					return KeybindFunctions
				end

				function sectionfunc:AddSlider(SliderNameString,Min,Max,Default,callback)
					Min=Min or 1; Max=Max or 100; Default=Default or Min
					callback=callback or function() end

					local Slider = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")
					local Box = Instance.new("Frame")
					local UICorner_2 = Instance.new("UICorner")
					local UIStroke = Instance.new("UIStroke")
					local ValueText = Instance.new("TextLabel")
					local MoveFrame = Instance.new("Frame")
					local UICorner_3 = Instance.new("UICorner")
					local Inline = Instance.new("Frame")
					local UICorner_4 = Instance.new("UICorner")
					local Cir = Instance.new("Frame")
					local UICorner_5 = Instance.new("UICorner")
					local Frame = Instance.new("Frame")

					Slider.Name = "Slider"
					Slider.Parent = Section
					Slider.BackgroundTransparency = 1.000
					Slider.BorderSizePixel = 0
					Slider.Size = UDim2.new(0.899999976, 0, -0.351014495, 0)
					Slider.ZIndex = 5

					UIAspectRatioConstraint.Parent = Slider
					UIAspectRatioConstraint.AspectRatio = 7.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Slider

					LabelText.Name = "LabelText"
					LabelText.Parent = Slider
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.238462642, 0, 0.499999374, 0)
					LabelText.Size = UDim2.new(0.477176398, 0, 0.75, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = SliderNameString or "Control"
					LabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextWrapped = true
					LabelText.TextXAlignment = Enum.TextXAlignment.Left
					LabelText.TextTransparency=.3

					Box.Name = "Box"
					Box.Parent = Slider
					Box.AnchorPoint = Vector2.new(0, 0.5)
					Box.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
					Box.BackgroundTransparency = 0.5
					Box.BorderSizePixel = 0
					Box.Position = UDim2.new(0.800000012, 0, 0.5, 0)
					Box.Size = UDim2.new(0.150000006, 0, 0.5, 0)
					Box.ZIndex = 6

					UICorner_2.CornerRadius = UDim.new(1, 0)
					UICorner_2.Parent = Box

					UIStroke.Thickness = 1
					UIStroke.Color = ORANGE
					UIStroke.Transparency = 0.5
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					UIStroke.Parent = Box

					ValueText.Name = "ValueText"
					ValueText.Parent = Box
					ValueText.AnchorPoint = Vector2.new(0.5, 0.5)
					ValueText.BackgroundTransparency = 1.000
					ValueText.BorderSizePixel = 0
					ValueText.Position = UDim2.new(0.5, 0, 0.5, 0)
					ValueText.Size = UDim2.new(0.99000001, 0, 0.99000001, 0)
					ValueText.ZIndex = 6
					ValueText.Font = Enum.Font.SourceSansSemibold
					ValueText.Text = tostring(Default)
					ValueText.TextColor3 = Color3.fromRGB(255, 255, 255)
					ValueText.TextScaled = true
					ValueText.TextSize = 14.000
					ValueText.TextWrapped = true

					MoveFrame.Name = "MoveFrame"
					MoveFrame.Parent = Slider
					MoveFrame.AnchorPoint = Vector2.new(0, 0.5)
					MoveFrame.BackgroundColor3 = NEVERLOSE.Themes.MainColorDrop
					MoveFrame.BorderSizePixel = 0
					MoveFrame.ClipsDescendants = true
					MoveFrame.Position = UDim2.new(0.477050841, 0, 0.50000006, 0)
					MoveFrame.Size = UDim2.new(0.290949076, 0, 0.099999994, 0)
					MoveFrame.ZIndex = 5

					UICorner_3.CornerRadius = UDim.new(1, 0)
					UICorner_3.Parent = MoveFrame

					Inline.Name = "Inline"
					Inline.Parent = MoveFrame
					Inline.AnchorPoint = Vector2.new(0, 0.5)
					Inline.BackgroundColor3 = NEVERLOSE.Themes.MainColor
					Inline.BorderSizePixel = 0
					Inline.Position = UDim2.new(0, 0, 0.5, 0)
					Inline.Size = UDim2.new((Default/Max), 0, 1, 0)
					Inline.ZIndex = 5

					UICorner_4.CornerRadius = UDim.new(1, 0)
					UICorner_4.Parent = Inline

					Cir.Name = "Cir"
					Cir.Parent = Inline
					Cir.AnchorPoint = Vector2.new(1, 0.5)
					Cir.BackgroundColor3 = NEVERLOSE.Themes.MainColor
					Cir.BorderSizePixel = 0
					Cir.Position = UDim2.new(1, 0, 0.5, 0)
					Cir.Size = UDim2.new(3, 0, 3, 0)
					Cir.SizeConstraint = Enum.SizeConstraint.RelativeYY
					Cir.ZIndex = 5

					UICorner_5.CornerRadius = UDim.new(0.5, 0)
					UICorner_5.Parent = Cir

					Frame.Parent = Slider
					Frame.AnchorPoint = Vector2.new(0, 0.5)
					Frame.BackgroundTransparency = 1.000
					Frame.BorderSizePixel = 0
					Frame.Position = UDim2.new(0.477050841, 0, 0.500000358, 0)
					Frame.Size = UDim2.new(0.322948873, 0, 0.900000036, 0)
					Frame.ZIndex = 5

					local danger = false
					local function update(Input)
						local SizeScale = math.clamp((((Input.Position.X) - MoveFrame.AbsolutePosition.X) / MoveFrame.AbsoluteSize.X), 0, 1)
						local Valuea = math.floor(((Max - Min) * SizeScale) + Min)
						local Size = UDim2.fromScale(math.clamp(SizeScale+0.15,0,1), 1)
						ValueText.Text = tostring(Valuea)
						TweenService:Create(Inline,TweenInfo.new(0.1),{Size = Size}):Play()
						callback(Valuea)
					end

					Frame.InputBegan:Connect(function(Input)
						if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
							danger = true
							update(Input)
							TweenService:Create(LabelText,TweenInfo.new(0.1),{TextTransparency=0}):Play()
						end
					end)
					Frame.InputEnded:Connect(function(Input)
						if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
							danger = false
							TweenService:Create(LabelText,TweenInfo.new(0.1),{TextTransparency=0.3}):Play()
						end
					end)
					InputService.InputChanged:Connect(function(Input)
						if danger then
							if (Input.UserInputType==Enum.UserInputType.MouseMovement or Input.UserInputType==Enum.UserInputType.Touch) then
								update(Input)
							end
						end
					end)

					local func={}
					function func:Value(s) ValueText.Text = tostring(s); Inline.Size=UDim2.fromScale((s/Max),1); callback(s) end
					function func:SetValue(s) ValueText.Text = tostring(s); Inline.Size=UDim2.fromScale((s/Max),1) end
					function func:Text(t) LabelText.Text=tostring(t) end
					update_section_size()
					return func
				end

				function sectionfunc:AddDropdown(DropdownName,data,Default,callback)
					data=data or {}; Default=Default or data[1]
					callback=callback or function() end

					local Dropdown = Instance.new("Frame")
					local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
					local UICorner = Instance.new("UICorner")
					local LabelText = Instance.new("TextLabel")
					local TopBar = Instance.new("Frame")
					local UICorner_2 = Instance.new("UICorner")
					local UIStroke = Instance.new("UIStroke")
					local ValueText = Instance.new("TextLabel")
					local Icon = Instance.new("TextLabel")
					local DownBar = Instance.new("Frame")
					local UICorner_3 = Instance.new("UICorner")
					local UIStroke_2 = Instance.new("UIStroke")
					local UIListLayout = Instance.new("UIListLayout")

					Dropdown.Name = "Dropdown"
					Dropdown.Parent = Section
					Dropdown.BackgroundTransparency = 1.000
					Dropdown.BorderSizePixel = 0
					Dropdown.Size = UDim2.new(0.899999976, 0, -0.351014495, 0)
					Dropdown.ZIndex = 5

					UIAspectRatioConstraint.Parent = Dropdown
					UIAspectRatioConstraint.AspectRatio = 7.000
					UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
					UICorner.CornerRadius = UDim.new(0, 8)
					UICorner.Parent = Dropdown

					LabelText.Name = "LabelText"
					LabelText.Parent = Dropdown
					LabelText.AnchorPoint = Vector2.new(0.5, 0.5)
					LabelText.BackgroundTransparency = 1.000
					LabelText.BorderSizePixel = 0
					LabelText.Position = UDim2.new(0.296666116, 0, 0.499999374, 0)
					LabelText.Size = UDim2.new(0.593582511, 0, 0.75, 0)
					LabelText.ZIndex = 6
					LabelText.Font = Enum.Font.SourceSansSemibold
					LabelText.Text = DropdownName or "Label-Test"
					LabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					LabelText.TextScaled = true
					LabelText.TextSize = 14.000
					LabelText.TextWrapped = true
					LabelText.TextXAlignment = Enum.TextXAlignment.Left

					TopBar.Name = "TopBar"
					TopBar.Parent = Dropdown
					TopBar.Active = true
					TopBar.AnchorPoint = Vector2.new(1, 0.5)
					TopBar.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
					TopBar.BackgroundTransparency = 0.5
					TopBar.BorderSizePixel = 0
					TopBar.Position = UDim2.new(0.950000167, 0, 0.500000715, 0)
					TopBar.Size = UDim2.new(0.313529521, 0, 0.5, 0)
					TopBar.ZIndex = 6

					UICorner_2.CornerRadius = UDim.new(1, 0)
					UICorner_2.Parent = TopBar

					UIStroke.Thickness = 1
					UIStroke.Color = ORANGE
					UIStroke.Transparency = 0.5
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					UIStroke.Parent = TopBar

					ValueText.Name = "ValueText"
					ValueText.Parent = TopBar
					ValueText.AnchorPoint = Vector2.new(0.5, 0.5)
					ValueText.BackgroundTransparency = 1.000
					ValueText.BorderSizePixel = 0
					ValueText.Position = UDim2.new(0.358571023, 0, 0.500001013, 0)
					ValueText.Size = UDim2.new(0.697142839, 0, 0.998000145, 0)
					ValueText.ZIndex = 6
					ValueText.Font = Enum.Font.SourceSansSemibold
					ValueText.Text = tostring(Default)
					ValueText.TextColor3 = Color3.fromRGB(255, 255, 255)
					ValueText.TextScaled = true
					ValueText.TextSize = 14.000
					ValueText.TextWrapped = true

					Icon.Name = "Icon"
					Icon.Parent = TopBar
					Icon.AnchorPoint = Vector2.new(1, 0.5)
					Icon.BackgroundTransparency = 1.000
					Icon.BorderSizePixel = 0
					Icon.Position = UDim2.new(1, 0, 0.5, 0)
					Icon.Rotation = 90.000
					Icon.Size = UDim2.new(0.949999988, 0, 0.949999988, 0)
					Icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
					Icon.ZIndex = 6
					Icon.Font = Enum.Font.SourceSans
					Icon.Text = "<"
					Icon.TextColor3 = ORANGE
					Icon.TextScaled = true
					Icon.TextSize = 14.000
					Icon.TextWrapped = true

					DownBar.Name = "DownBar"
					DownBar.Parent = Dropdown
					DownBar.Active = true
					DownBar.AnchorPoint = Vector2.new(1, 0)
					DownBar.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
					DownBar.BackgroundTransparency = 0.15
					DownBar.BorderSizePixel = 0
					DownBar.Position = UDim2.new(0.948214233, 0, 0.873961239, 0)
					DownBar.Size = UDim2.new(0.308999985, 0, 0, 0)
					DownBar.Visible = false
					DownBar.ZIndex = 10

					UICorner_3.CornerRadius = UDim.new(0, 10)
					UICorner_3.Parent = DownBar

					UIStroke_2.Thickness = 1
					UIStroke_2.Color = ORANGE
					UIStroke_2.Transparency = 0.5
					UIStroke_2.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					UIStroke_2.Parent = DownBar

					UIListLayout.Parent = DownBar
					UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
					UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					UIListLayout.Padding = UDim.new(0, 2)

					local choose = Default
					local DropdownToggle = false

					DownBar:GetPropertyChangedSignal('Size'):Connect(function()
						if DownBar.Size.Y.Offset<4 then DownBar.Visible=false else DownBar.Visible=true end
					end)

					local function get_list_size()
						local a=0
						for i,v in ipairs(DownBar:GetChildren()) do
							if v:isA('TextButton') then a=a + 9 end
						end
						return a + 15
					end
					local function get_list_v4()
						local a=0
						for i,v in ipairs(DownBar:GetChildren()) do
							if v:isA('TextButton') then a=a + v.AbsoluteSize.Y end
						end
						return a + 15
					end
					local function auto_updatea()
						if DropdownToggle then
							TweenService:Create(DownBar,TweenInfo.new(0.1),{Size=UDim2.new(0.4,0,0,get_list_v4())}):Play()
						else
							TweenService:Create(DownBar,TweenInfo.new(0.1),{Size=UDim2.new(0.4,0,0,0)}):Play()
						end
					end

					local function DropdownToggleEffect(val)
						if val then
							Dropdown.Visible=true
							TweenService:Create(Icon,TweenInfo.new(0.15),{Rotation=90}):Play()
							TweenService:Create(LabelText,TweenInfo.new(0.4),{TextTransparency=0}):Play()
							TweenService:Create(DownBar,TweenInfo.new(0.1),{Size=UDim2.new(0.4,0,0,get_list_size())}):Play()
							auto_updatea()
							for i,v in ipairs(DownBar:GetChildren()) do
								if v:isA('TextButton') then
									v.Size=UDim2.new(0,0,0,0)
									v.TextTransparency=1
									TweenService:Create(v,TweenInfo.new(0.01+(i/100)),{Size=UDim2.new(0.99000001, 0, 0.5, 0),TextTransparency=0.3}):Play()
								end
							end
						else
							for i,v in ipairs(DownBar:GetChildren()) do
								if v:isA('TextButton') then
									v.TextTransparency=.3
									TweenService:Create(v,TweenInfo.new(0.04),{Size=UDim2.new(0,0,0,0),TextTransparency=1}):Play()
								end
							end
							TweenService:Create(Icon,TweenInfo.new(0.15),{Rotation=-90}):Play()
							TweenService:Create(LabelText,TweenInfo.new(0.4),{TextTransparency=0.3}):Play()
							TweenService:Create(DownBar,TweenInfo.new(0.1),{Size=UDim2.new(0.4,0,0,0)}):Play()
						end
					end

					DropdownToggleEffect(DropdownToggle)

					cretate_button(Dropdown).MouseButton1Click:Connect(function()
						DropdownToggle=not DropdownToggle
						DropdownToggleEffect(DropdownToggle)
					end)

					local function newbutton()
						local Dropdown = Instance.new("TextButton")
						local UIAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
						Dropdown.Parent = DownBar
						Dropdown.BackgroundTransparency = 1.000
						Dropdown.BorderSizePixel = 0
						Dropdown.Size = UDim2.new(0.99000001, 0, 0.5, 0)
						Dropdown.ZIndex = 10000
						Dropdown.Font = Enum.Font.SourceSansSemibold
						Dropdown.Text = "List"
						Dropdown.TextColor3 = Color3.fromRGB(255, 255, 255)
						Dropdown.TextScaled = true
						Dropdown.TextSize = 14.000
						Dropdown.TextWrapped = true
						TweenService:Create(Dropdown,TweenInfo.new(0.1),{TextTransparency=0.3}):Play()
						UIAspectRatioConstraint.Parent = Dropdown
						UIAspectRatioConstraint.AspectRatio = 4.5
						UIAspectRatioConstraint.AspectType = Enum.AspectType.ScaleWithParentSize
						Dropdown.MouseEnter:Connect(function() TweenService:Create(Dropdown,TweenInfo.new(0.1),{TextTransparency=0}):Play() end)
						Dropdown.MouseLeave:Connect(function() TweenService:Create(Dropdown,TweenInfo.new(0.1),{TextTransparency=0.3}):Play() end)
						return Dropdown
					end

					local function refresh()
						for i,v in ipairs(DownBar:GetChildren()) do
							if v:isA('TextButton') then v:Destroy() end
						end
						for i,v in ipairs(data) do
							local button=newbutton()
							button.Text=tostring(v)
							button.MouseButton1Click:Connect(function()
								ValueText.Text=tostring(v)
								choose=v
								callback(v)
							end)
						end
					end

					table.insert(NEVERLOSE.auto_function,auto_updatea)
					refresh()

					local func={}
					function func:Refresh(new) data=new or data; refresh() end
					function func:Text(a) LabelText.Text=tostring(a) end
					function func:Get() return choose end
					function func:SetValue(v) ValueText.Text=tostring(v); choose=v end
					update_section_size()
					return func
				end

				function sectionfunc:Hide()
					TweenService:Create(Section,TweenInfo.new(0.2),{Size=UDim2.new(0.97,0,0,1)}):Play()
					section_value=false
					TweenService:Create(lay,TweenInfo.new(1),{BackgroundTransparency=1}):Play()
					TweenService:Create(Section,TweenInfo.new(1),{BackgroundTransparency=1}):Play()
					TweenService:Create(UIStroke,TweenInfo.new(1),{Transparency=1}):Play()
					TweenService:Create(Header,TweenInfo.new(0.3),{TextTransparency=1}):Play()
				end

				function sectionfunc:Show()
					update_section_size(true); section_value=true
					TweenService:Create(Header,TweenInfo.new(0.3),{TextTransparency=0}):Play()
					TweenService:Create(lay,TweenInfo.new(1),{BackgroundTransparency=0.5}):Play()
					TweenService:Create(Section,TweenInfo.new(1),{BackgroundTransparency=0.55}):Play()
					TweenService:Create(UIStroke,TweenInfo.new(1),{Transparency=0.5}):Play()
				end
				return sectionfunc
			end
			return TabFunctions
		end

		function WindowFunctinos:UpdateHeader(NameScriptHub, Text)
			HeadName.Text = NameScriptHub or "NEVERLOSE"
			if headd2text and Text then
				headd2text.Text = Text or "Script Hub"
			end
		end

		function WindowFunctinos:Delete()
			return ScreenGui:Destroy()
		end

		local dragToggle = nil
		local dragSpeed = 0.1
		local dragStart = nil
		local startPos = nil
		local function updateInput(input)
			local delta = input.Position - dragStart
			local position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			game:GetService('TweenService'):Create(Frame, TweenInfo.new(dragSpeed), {Position = position}):Play()
		end

		Frame_3.InputBegan:Connect(function(input)
			if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then 
				dragToggle = true
				dragStart = input.Position
				startPos = Frame.Position
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then dragToggle = false end
				end)
			end
		end)

		InputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if dragToggle then updateInput(input) end
			end
		end)

		return WindowFunctinos
	end

	function NEVERLOSE:KeySystem(TitleName,LinkKey,callback)
		local Functions = {}
		local ScreenGui = Instance.new("ScreenGui")
		local Frame = Instance.new("Frame")
		local UICorner = Instance.new("UICorner")
		local Frame_2 = Instance.new("Frame")
		local UICorner_2 = Instance.new("UICorner")
		local Title = Instance.new("TextLabel")
		local PasteKey = Instance.new("TextBox")
		local UIStroke = Instance.new("UIStroke")
		local UICorner_3 = Instance.new("UICorner")
		local CopyKey = Instance.new("TextButton")
		local UIStroke_2 = Instance.new("UIStroke")
		local UICorner_4 = Instance.new("UICorner")
		local Submit = Instance.new("TextButton")
		local UIStroke_3 = Instance.new("UIStroke")
		local UICorner_5 = Instance.new("UICorner")

		ScreenGui.Parent = CoreGui
		ScreenGui.ResetOnSpawn = false
		ScreenGui.IgnoreGuiInset=true
		ScreenGui.ZIndexBehavior=Enum.ZIndexBehavior.Global

		Frame.Parent = ScreenGui
		Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		Frame.BackgroundColor3 = NEVERLOSE.Themes.BlackgroundColor
		Frame.BackgroundTransparency = 0.35
		Frame.BorderSizePixel = 0
		Frame.Position = UDim2.new(0.5, 0, 0.5, 0)
		Frame.Size = UDim2.new(0, 0, 0, 0)

		UICorner.CornerRadius = UDim.new(0, 12)
		UICorner.Parent = Frame

		Frame_2.Parent = Frame
		Frame_2.BackgroundColor3 = NEVERLOSE.Themes.BlackColor
		Frame_2.BackgroundTransparency = 0.45
		Frame_2.BorderSizePixel = 0
		Frame_2.Position = UDim2.new(-0.00109238492, 0, 0.081521742, 0)
		Frame_2.Size = UDim2.new(1, 0, 0.913586974, 0)
		Frame_2.ZIndex = 2

		UICorner_2.CornerRadius = UDim.new(0, 10)
		UICorner_2.Parent = Frame_2

		Title.Name = "Title"
		Title.Parent = Frame
		Title.AnchorPoint = Vector2.new(0.5, 0)
		Title.BackgroundTransparency = 1.000
		Title.BorderSizePixel = 0
		Title.Position = UDim2.new(0.5, 0, 0.143000007, 0)
		Title.Size = UDim2.new(0.899999976, 0, 0.150000006, 0)
		Title.ZIndex = 4
		Title.Font = Enum.Font.SourceSansBold
		Title.Text = TitleName or "Key System"
		Title.TextColor3 = ORANGE
		Title.TextScaled = true
		Title.TextSize = 14.000
		Title.TextStrokeColor3 = ORANGE
		Title.TextStrokeTransparency = 0.860
		Title.TextWrapped = true

		PasteKey.Name = "PasteKey"
		PasteKey.Parent = Frame
		PasteKey.AnchorPoint = Vector2.new(0.5, 0)
		PasteKey.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
		PasteKey.BackgroundTransparency = 0.5
		PasteKey.BorderSizePixel = 0
		PasteKey.Position = UDim2.new(0.50000006, 0, 0.373641312, 0)
		PasteKey.Size = UDim2.new(0.899999976, 0, 0.25, 0)
		PasteKey.ZIndex = 4
		PasteKey.ClearTextOnFocus = false
		PasteKey.Font = Enum.Font.SourceSansSemibold
		PasteKey.Text = ""
		PasteKey.TextColor3 = Color3.fromRGB(255, 255, 255)
		PasteKey.TextScaled = true
		PasteKey.TextSize = 14.000
		PasteKey.TextTransparency = 0.390
		PasteKey.TextWrapped = true

		UIStroke.Color = ORANGE
		UIStroke.Transparency = 0.5
		UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		UIStroke.Parent = PasteKey

		UICorner_3.CornerRadius = UDim.new(0, 8)
		UICorner_3.Parent = PasteKey

		CopyKey.Name = "CopyKey"
		CopyKey.Parent = Frame
		CopyKey.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
		CopyKey.BackgroundTransparency = 0.55
		CopyKey.BorderSizePixel = 0
		CopyKey.Position = UDim2.new(0.0489396416, 0, 0.754076123, 0)
		CopyKey.Size = UDim2.new(0.42039147, 0, 0.182608709, 0)
		CopyKey.ZIndex = 5
		CopyKey.Font = Enum.Font.SourceSansBold
		CopyKey.Text = "Get Key"
		CopyKey.TextColor3 = ORANGE
		CopyKey.TextScaled = true
		CopyKey.TextSize = 14.000
		CopyKey.TextWrapped = true

		UIStroke_2.Color = ORANGE
		UIStroke_2.Transparency = 0.5
		UIStroke_2.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		UIStroke_2.Parent = CopyKey

		UICorner_4.CornerRadius = UDim.new(1, 0)
		UICorner_4.Parent = CopyKey

		Submit.Name = "Submit"
		Submit.Parent = Frame
		Submit.BackgroundColor3 = NEVERLOSE.Themes.ButtonBlackgroundColor
		Submit.BackgroundTransparency = 0.55
		Submit.BorderSizePixel = 0
		Submit.Position = UDim2.new(0.517944396, 0, 0.754076123, 0)
		Submit.Size = UDim2.new(0.428548098, 0, 0.182608709, 0)
		Submit.ZIndex = 5
		Submit.Font = Enum.Font.SourceSansBold
		Submit.Text = "Submit"
		Submit.TextColor3 = ORANGE
		Submit.TextScaled = true
		Submit.TextSize = 14.000
		Submit.TextWrapped = true

		UIStroke_3.Color = ORANGE
		UIStroke_3.Transparency = 0.5
		UIStroke_3.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		UIStroke_3.Parent = Submit

		UICorner_5.CornerRadius = UDim.new(1, 0)
		UICorner_5.Parent = Submit

		TweenService:Create(Frame,TweenInfo.new(0.4,Enum.EasingStyle.Quint),{Size=UDim2.new(0.25, 0, 0.25, 0)}):Play()

		CopyKey.MouseButton1Click:Connect(function()
			pcall(function() setclipboard(tostring(LinkKey)) end)
			pcall(function() toclipboard(tostring(LinkKey)) end)
		end)

		local asd=false
		local function_call

		Submit.MouseButton1Click:Connect(function()
			if asd then return end
			asd=true
			if callback(PasteKey.Text) then
				TweenService:Create(Frame,TweenInfo.new(0.4,Enum.EasingStyle.Quint,Enum.EasingDirection.InOut),{Size=UDim2.new(0,0,0,0)}):Play()
				function_call=function_call or function() end
				task.spawn(function()
					task.wait(.45)
					ScreenGui:Destroy()
				end)
				function_call(PasteKey.Text)
				return
			else
				PasteKey.Text=''
			end
			asd=false
		end)

		task.spawn(function()
			local dragToggle = nil
			local dragSpeed = 0.2
			local dragStart = nil
			local startPos = nil
			local function updateInput(input)
				local delta = input.Position - dragStart
				local position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
				game:GetService('TweenService'):Create(Frame, TweenInfo.new(dragSpeed), {Position = position}):Play()
			end
			Frame.InputBegan:Connect(function(input)
				if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then 
					dragToggle = true
					dragStart = input.Position
					startPos = Frame.Position
					input.Changed:Connect(function()
						if input.UserInputState == Enum.UserInputState.End then dragToggle = false end
					end)
				end
			end)
			InputService.InputChanged:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
					if dragToggle then updateInput(input) end
				end
			end)
		end)

		function Functions:Callback(func) function_call=func end
		return Functions
	end

	function NEVERLOSE:Notification()
		local Notification_ = { MaxNotifications = 5 }
		local Notification = Instance.new("ScreenGui")
		local MainFrame = Instance.new("Frame")
		local UIListLayout = Instance.new("UIListLayout")

		Notification.Name = "Notification"
		Notification.Parent = CoreGui
		Notification.ResetOnSpawn = false
		Notification.ZIndexBehavior=Enum.ZIndexBehavior.Global
		Notification.IgnoreGuiInset=true
		ProtectGui(Notification)

		MainFrame.Name = "MainFrame"
		MainFrame.Parent = Notification
		MainFrame.AnchorPoint = Vector2.new(1, 1)
		MainFrame.BackgroundTransparency = 1.000
		MainFrame.BorderSizePixel = 0
		MainFrame.Position = UDim2.new(0.99000001, 0, 0.99000001, 0)
		MainFrame.Size = UDim2.new(0.35, 0, 0.100000001, 0)

		UIListLayout.Parent = MainFrame
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		UIListLayout.Padding = UDim.new(0, 4)

		function Notification_:Notify(Type,Head,Body,countdown)
			if (#MainFrame:GetChildren()) > Notification_.MaxNotifications then return false end
			local typeicon = {
				['error'] = "9072920609", ['success'] = "9073052584",
				['warning'] = "9072448788", ['info'] = "9072944922"
			}
			local iconId = typeicon[tostring(Type or "error"):lower()]

			local Notify = Instance.new("Frame")
			local UICorner = Instance.new("UICorner")
			local UIStroke = Instance.new("UIStroke")
			local IconImage = Instance.new("ImageLabel")
			local HeadTitle = Instance.new("TextLabel")
			local BodyTitle = Instance.new("TextLabel")
			local Countdown = Instance.new("Frame")
			local CloseButton = Instance.new("ImageButton")

			Notify.Name = "Notify"
			Notify.Parent = MainFrame
			Notify.BackgroundColor3 = NEVERLOSE.Themes.SectionColor
			Notify.BackgroundTransparency = 0.5
			Notify.BorderSizePixel = 0
			Notify.ClipsDescendants = true
			Notify.Size = UDim2.new(0.75,0,0,0)

			UICorner.CornerRadius = UDim.new(0, 10)
			UICorner.Parent = Notify

			UIStroke.Color = ORANGE
			UIStroke.Transparency = 0.5
			UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			UIStroke.Parent = Notify

			IconImage.Name = "IconImage"
			IconImage.Parent = Notify
			IconImage.AnchorPoint = Vector2.new(0.5, 0.5)
			IconImage.BackgroundTransparency = 1.000
			IconImage.BorderSizePixel = 0
			IconImage.Position = UDim2.new(0.0549999997, 0, 0.5, 0)
			IconImage.Size = UDim2.new(0.850000024, 0, 0.850000024, 0)
			IconImage.SizeConstraint = Enum.SizeConstraint.RelativeYY
			IconImage.ZIndex = 5
			IconImage.Image = "rbxassetid://"..tostring(iconId)
			IconImage.ImageTransparency=1
			IconImage.ImageColor3=NEVERLOSE.Themes.MainColor

			HeadTitle.Name = "HeadTitle"
			HeadTitle.Parent = Notify
			HeadTitle.BackgroundTransparency = 1.000
			HeadTitle.BorderSizePixel = 0
			HeadTitle.Position = UDim2.new(0.130612239, 0, 0.0750002638, 0)
			HeadTitle.Size = UDim2.new(0.738775492, 0, 0.369384199, 0)
			HeadTitle.ZIndex = 7
			HeadTitle.Font = Enum.Font.SourceSansSemibold
			HeadTitle.Text = Head or "Head"
			HeadTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
			HeadTitle.TextScaled = true
			HeadTitle.TextSize = 14.000
			HeadTitle.TextWrapped = true
			HeadTitle.TextXAlignment = Enum.TextXAlignment.Left
			HeadTitle.TextTransparency=1

			BodyTitle.Name = "BodyTitle"
			BodyTitle.Parent = Notify
			BodyTitle.BackgroundTransparency = 1.000
			BodyTitle.BorderSizePixel = 0
			BodyTitle.Position = UDim2.new(0.130612239, 0, 0.444384605, 0)
			BodyTitle.Size = UDim2.new(0.738775492, 0, 0.47554332, 0)
			BodyTitle.ZIndex = 7
			BodyTitle.Font = Enum.Font.SourceSansSemibold
			BodyTitle.Text = Body or "Body"
			BodyTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
			BodyTitle.TextScaled = true
			BodyTitle.TextSize = 14.000
			BodyTitle.TextTransparency = 1
			BodyTitle.TextWrapped = true
			BodyTitle.TextXAlignment = Enum.TextXAlignment.Left

			Countdown.Name = "Countdown"
			Countdown.Parent = Notify
			Countdown.AnchorPoint = Vector2.new(0, 1)
			Countdown.BackgroundColor3 = NEVERLOSE.Themes.MainColor
			Countdown.BorderSizePixel = 0
			Countdown.Position = UDim2.new(0, 0, 1.07500005, 0)
			Countdown.Size = UDim2.new(0, 0, 0.100000001, 0)
			Countdown.ZIndex = 6
			Countdown.BackgroundTransparency=1

			CloseButton.Name = "CloseButton"
			CloseButton.Parent = Notify
			CloseButton.AnchorPoint = Vector2.new(0.5, 0.5)
			CloseButton.BackgroundTransparency = 1.000
			CloseButton.BorderSizePixel = 0
			CloseButton.Position = UDim2.new(0.939999998, 0, 0.5, 0)
			CloseButton.Size = UDim2.new(0.550000012, 0, 0.550000012, 0)
			CloseButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
			CloseButton.ZIndex = 5
			CloseButton.Image = "rbxassetid://9127564477"
			CloseButton.ScaleType = Enum.ScaleType.Fit
			CloseButton.ImageTransparency=1

			local currenttime = 0.3
			local function start_vu()
				TweenService:Create(Notify,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quint),{Size=UDim2.new(0.99,0,0.75,0)}):Play()
				TweenService:Create(UIStroke,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{Transparency=0.5}):Play()
				TweenService:Create(HeadTitle,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{TextTransparency=0}):Play()
				TweenService:Create(BodyTitle,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{TextTransparency=0.3}):Play()
				TweenService:Create(Countdown,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{BackgroundTransparency=0}):Play()
				TweenService:Create(IconImage,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{ImageTransparency=0}):Play()
				TweenService:Create(CloseButton,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{ImageTransparency=0}):Play()
			end

			local function end_vu()
				local trantween = TweenService:Create(Notify,TweenInfo.new(currenttime,Enum.EasingStyle.Quint,Enum.EasingDirection.In),{Size=UDim2.new(0.75,0,0,0)})
				TweenService:Create(UIStroke,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{Transparency=1}):Play()
				TweenService:Create(HeadTitle,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{TextTransparency=1}):Play()
				TweenService:Create(BodyTitle,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{TextTransparency=1}):Play()
				TweenService:Create(Countdown,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{BackgroundTransparency=1}):Play()
				TweenService:Create(IconImage,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{ImageTransparency=1}):Play()
				TweenService:Create(CloseButton,TweenInfo.new(currenttime/2,Enum.EasingStyle.Quad),{ImageTransparency=1}):Play()
				trantween:Play()
				trantween.Completed:Connect(function() Notify:Destroy() end)
			end

			start_vu()

			task.spawn(function()
				CloseButton.MouseButton1Click:Connect(end_vu)
				if countdown then
					pcall(function()
						task.wait(1.3)
						local tween = TweenService:Create(Countdown,TweenInfo.new(tonumber(countdown) or 3,Enum.EasingStyle.Linear),{Size=UDim2.new(1,0,0.1,0)})
						tween:Play()
						tween.Completed:Wait()
						task.wait(0.5)
						end_vu()
					end)
				end
			end)
		end

		return Notification_
	end

	task.spawn(function()
		_G.index_neverlose=true
		while _G.index_neverlose do
			task.wait(0.5)
			pcall(function()
				for _, v in ipairs(NEVERLOSE.auto_function) do
					pcall(v)
				end
			end)
		end
	end)

	return NEVERLOSE
end)()

if NEVERLOSE then
	(function()
		NEVERLOSE:Theme("nightly")
		local Win = NEVERLOSE:AddWindow("417ButBetter", "NO REMOTE FOUND (must parry first self)", UDim2.new(0, 420, 0, 260))
		task.spawn(function()
			repeat
				task.wait(0.01)
			until ParryRemote ~= nil
			Win:UpdateHeader("417ButBetter", "Remote Found")
			NEVERLOSE:Notification():Notify("success", "Remote Found", "Parry Remote Found, you can now use the script :3", 3)
		end)
		local Tab = Win:AddTab('AP', 'rbxassetid://130551565616516')
		local MainSec = Tab:AddSection('Main', 'left')
		UIToggleRefs.parry = MainSec:AddToggle('Auto Parry', cfg.parry, function(v)
			cfg.parry = v
			pcall(function()
				for k in pairs(parried_balls) do parried_balls[k] = nil end
				for k in pairs(triggered_balls) do triggered_balls[k] = nil end
				for k in pairs(AchaoticBallState) do AchaoticBallState[k] = nil end
			end)
			pcall(function() parryQueue = {} end)
			ParryProcessing = false
			ParryCooldownActive = false
			ParryLocked = false
			ParryM1Stop = false
			lastParryTime = 0
			SaveConfig()
		end)
		UISliderRefs.accuracy = MainSec:AddSlider('Accuracy', 0, 100, cfg.accuracy, function(v) cfg.accuracy = v; SaveConfig() end)
		UIToggleRefs.autoAccuracy = MainSec:AddToggle('Auto Accuracy', cfg.autoAccuracy, function(v) cfg.autoAccuracy = v; SaveConfig() end)
		UIToggleRefs.ability_cooldown_protection = MainSec:AddToggle('CD Protect', cfg.ability.cooldown_protection, function(v)
			cfg.ability.cooldown_protection = v
			SaveConfig()
		end)
		UIToggleRefs.spamParry = MainSec:AddToggle('Auto Spam', cfg.spamParry, function(v)
			cfg.spamParry = v; if not v then autospamActive = false end; SaveConfig()
		end)
		UISliderRefs.spamThreshold = MainSec:AddSlider('Spam Threshold', 1.0, 2.0, cfg.spamThreshold, function(v) cfg.spamThreshold = v; SaveConfig() end)
        UIDropdownRefs.curveType = MainSec:AddDropdown('Curve Type', CURVE_LIST, cfg.curveType, function(v)
			cfg.curveType = v; SetCurveTypeFromUI(v); UpdateKeybindUI(); SaveConfig()
		end)
		UISliderRefs.curveMul = MainSec:AddSlider('Curve Power', 2, 30, math.floor((cfg.curveMul or 1) * 10), function(v)
			cfg.curveMul = v / 10; SaveConfig()
		end)
		UIToggleRefs.curveEscalate = MainSec:AddToggle('Curve Escalate', cfg.curveEscalate, function(v)
			cfg.curveEscalate = v; if not v then curveRamp = 0 end; SaveConfig()
		end)
		UIToggleRefs.curveJitter = MainSec:AddToggle('Curve Jitter', cfg.curveJitter, function(v)
			cfg.curveJitter = v; SaveConfig()
		end)
		UIToggleRefs.curveSmooth = MainSec:AddToggle('Curve Smooth', cfg.curveSmooth, function(v)
			cfg.curveSmooth = v; curveLast.set = false; SaveConfig()
		end)
		local SetSec = Tab:AddSection('Settings', 'left')
		UISliderRefs.cps = SetSec:AddSlider('CPS', 100, 500, cfg.cps, function(v) cfg.cps = v; SaveConfig() end)
		UIToggleRefs.animfix = SetSec:AddToggle('Anim Fix', cfg.animfix, function(v) cfg.animfix = v; SaveConfig() end)
		local UIVisSec = Tab:AddSection('UI Visibility', 'right')
		UIToggleRefs.showStats = UIVisSec:AddToggle('Show Ball Stats', cfg.showStats, function(v) cfg.showStats = v; statsFrame.Visible = v; SaveConfig() end)
		UIToggleRefs.showFpsUI = UIVisSec:AddToggle('Fps UI', cfg.showFpsUI, function(v) cfg.showFpsUI = v; fpsFrame.Visible = v; SaveConfig() end)
		UIToggleRefs.showBindWindow = UIVisSec:AddToggle('Show Keybind UI', cfg.showBindWindow, function(v)
			cfg.showBindWindow = v; KeybindMainFrame.Visible = v
			if not v then isKeybindOpen = false; KeybindDropdown.Visible = false; ActiveBindTarget = nil; UpdateKeybindUI() end
			SaveConfig()
		end)
		UIToggleRefs.showSpamUI = UIVisSec:AddToggle('Show Spam UI', cfg.showSpamUI, function(v) cfg.showSpamUI = v; MainFrame.Visible = v; SaveConfig() end)
		UIToggleRefs.showTriggerUI = UIVisSec:AddToggle('Show TriggerBot UI', cfg.showTriggerUI, function(v) cfg.showTriggerUI = v; TBFrame.Visible = v; SaveConfig() end)
		UIToggleRefs.showImmortalUI = UIVisSec:AddToggle('Show Immortal UI', cfg.showImmortalUI, function(v) cfg.showImmortalUI = v; ImmFrame.Visible = v; SaveConfig() end)
		UIToggleRefs.showCurveUI = UIVisSec:AddToggle('Show Curves UI', cfg.showCurveUI, function(v)
			cfg.showCurveUI = v
			if CurveMainFrame then
				CurveMainFrame.Visible = v
				if not v then isCurveOpen = false; if CurveDropdown then CurveDropdown.Visible = false end end
			end
			SaveConfig()
		end)
		local ImmSec = Tab:AddSection('Immortal (bannable)', 'right')
		UIToggleRefs.immortality = ImmSec:AddToggle('Enabled', cfg.immortality, function(v)
			cfg.immortality = v
			SetButtonActive(cfg.immortality, ImmBtn, ImmLabel, ImmStroke)
			pcall(SetImmortalityHook, cfg.immortality)
			SaveConfig()
		end)
		UISliderRefs.imm_angle = ImmSec:AddSlider('Angle', 0, 70, cfg.imm.angle, function(v) cfg.imm.angle = v; SaveConfig() end)
		UISliderRefs.imm_height = ImmSec:AddSlider('Height', 0, 50, cfg.imm.height, function(v) cfg.imm.height = v; SaveConfig() end)
		UISliderRefs.imm_depth = ImmSec:AddSlider('Depth', 0, 8, -cfg.imm.depth, function(v) cfg.imm.depth = -v; SaveConfig() end)
		UISliderRefs.imm_radius = ImmSec:AddSlider('Radius', 0, 20, cfg.imm.radius, function(v) cfg.imm.radius = v; SaveConfig() end)
		UIToggleRefs.imm_hook = ImmSec:AddToggle('Hook', cfg.imm.hook, function(v)
			cfg.imm.hook = v
			pcall(SetImmortalityHook, cfg.immortality)
			SaveConfig()
		end)
		UIToggleRefs.imm_lite = ImmSec:AddToggle('Lite', cfg.imm.lite, function(v)
			cfg.imm.lite = v
			SaveConfig()
		end)
		UIToggleRefs.imm_ground = ImmSec:AddToggle('Ground', cfg.imm.ground ~= false, function(v)
			cfg.imm.ground = v
			SaveConfig()
		end)

		local OptimTab = Win:AddTab('OPTIM', 'rbxassetid://80758916183665')
		local LooksSec = OptimTab:AddSection('Looks', 'left')
		UIToggleRefs.optim_headless = LooksSec:AddToggle('Headless', cfg.optim.headless, function(v)
			cfg.optim.headless = v
			if player.Character then UpdateKorbloxHeadless(player.Character) end
			SaveConfig()
		end)
		UIToggleRefs.optim_korblox = LooksSec:AddToggle('Korblox', cfg.optim.korblox, function(v)
			cfg.optim.korblox = v
			if player.Character then UpdateKorbloxHeadless(player.Character) end
			SaveConfig()
		end)
		UIToggleRefs.unlock_all = LooksSec:AddToggle('Unlock All (Bannable)', cfg.unlock_all, function(v)
			if not OXY.ready then
				pcall(function() OXY:initialize() end)
			end
			OXY:set_enabled(v)
		end)
		local OptimEffects = OptimTab:AddSection('Effects', 'left')
		UIToggleRefs.optim_noRender = OptimEffects:AddToggle('No Render', cfg.optim.noRender, function(v)
			cfg.optim.noRender = v; ApplyOptim('noRender', v); SaveConfig()
		end)
		local OptimConfig = OptimTab:AddSection('Config', 'left')
		UIToggleRefs.saveButtonPositions = OptimConfig:AddToggle('Save Config', cfg.saveButtonPositions, function(v)
			cfg.saveButtonPositions = v; SaveConfig()
		end)
		OptimConfig:AddButton('Delete Current Config', function() DeleteCurrentConfig() end)
		OptimConfig:AddButton('Reset Buttons', function() ResetAllButtonPositions() end)
		local OptimNetwork = OptimTab:AddSection('Network', 'right')
		UIToggleRefs.optim_unlimitedKBPS = OptimNetwork:AddToggle('Unlimited KBPS', cfg.optim.unlimitedKBPS, function(v)
			cfg.optim.unlimitedKBPS = v; ApplyOptim('unlimitedKBPS', v); SaveConfig()
		end)
		local SpooferSec = OptimTab:AddSection('Spoofer', 'right')
		SpooferSec:AddButton('PC', function()
			pcall(RunSpoofer)
		end)
	end)()
end

ApplyCfgToWorld()
