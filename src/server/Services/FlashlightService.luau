--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Cosmetics = require(Shared:WaitForChild("Cosmetics"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RateLimit = require(script.Parent.Parent.RateLimit)

local AIM_RATE = 12
local SYNC_INTERVAL = 0.1
local TOGGLE_COOLDOWN = 0.2
local ARM_PITCH_LIMIT = math.rad(70)

type Arm = { shoulder: Motor6D | Attachment, rest: CFrame }

type Lamp = {
	tool: Tool,
	lens: BasePart,
	pivot: Attachment,
	light: SpotLight,
	beam: Beam,
	beamEnd: Attachment,
	rayParams: RaycastParams,
	nextToggleAt: number,
	arm: Arm?,
}

local FlashlightService = {}
local registry: { [string]: any } = {}
local isLit = function(_position: Vector3): boolean return false end

function FlashlightService:IsLit(position: Vector3): boolean
	return isLit(position)
end

local function part(name: string, size: Vector3, color: Color3): Part
	local result = Instance.new("Part")
	result.Name = name
	result.Size = size
	result.Color = color
	result.Material = Enum.Material.SmoothPlastic
	result.CanCollide = false
	result.CanTouch = false
	result.CanQuery = false
	result.CastShadow = false
	result.Massless = true
	return result
end

local function makeLamp(player: Player, battery: number): Lamp
	local id = player:GetAttribute("EquippedFlashlight")
	local styles: { [string]: { color: Color3, angle: number } } = Cosmetics.Beams
	local style = if type(id) == "string" then styles[id] or styles.Classic else styles.Classic

	local tool = Instance.new("Tool")
	tool.Name = "Flashlight"
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.Grip = CFrame.new(0, -0.15, 0)
	tool:SetAttribute("ConductorFlashlight", true)
	tool:SetAttribute("Battery", math.ceil(battery))
	tool:SetAttribute("FlashlightOn", false)

	local handle = part("Handle", Vector3.new(0.35, 0.35, 0.9), style.color:Lerp(Color3.new(0.09, 0.1, 0.12), 0.72))
	handle.Parent = tool
	local lens = part("Lens", Vector3.new(0.5, 0.5, 0.2), style.color)
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.5)
	lens.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, lens
	weld.Parent = lens

	local pivot = Instance.new("Attachment")
	pivot.Name = "Aim"
	pivot.Position = Vector3.new(0, 0, -lens.Size.Z / 2)
	pivot.Parent = lens
	local light = Instance.new("SpotLight")
	light.Name = "Lamp"
	light.Face = Enum.NormalId.Front
	light.Enabled = false
	light.Range = 45
	light.Angle = math.clamp(style.angle + 22, 45, 55)
	light.Brightness = 5
	light.Color = style.color
	light.Shadows = true
	light.Parent = pivot

	local beamEnd = Instance.new("Attachment")
	beamEnd.Name = "BeamEnd"
	beamEnd.Parent = lens
	local beam = Instance.new("Beam")
	beam.Name = "VisibleBeam"
	beam.Attachment0, beam.Attachment1 = pivot, beamEnd
	beam.FaceCamera = true
	beam.Enabled = false
	beam.Width0 = 0.16
	beam.LightEmission = 0.55
	beam.Color = ColorSequence.new(style.color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.6, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = lens
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	return { tool = tool, lens = lens, pivot = pivot, light = light, beam = beam, beamEnd = beamEnd,
		rayParams = rayParams, nextToggleAt = 0 }
end

local function updateBeam(lamp: Lamp)
	local pose = lamp.pivot.WorldCFrame
	local hit = workspace:Raycast(pose.Position, pose.LookVector * lamp.light.Range, lamp.rayParams)
	local length = if hit then hit.Distance else lamp.light.Range
	lamp.beamEnd.CFrame = lamp.lens.CFrame:ToObjectSpace(pose * CFrame.new(0, 0, -length))
	lamp.beam.Width1 = math.max(lamp.beam.Width0, length * 2 * math.tan(math.rad(lamp.light.Angle / 2)))
end

local function findArm(character: Instance): Arm?
	local joint = character:FindFirstChild("RightShoulder", true) or character:FindFirstChild("Right Shoulder", true)
	if joint and joint:IsA("Motor6D") then return { shoulder = joint, rest = joint.C0 } end
	if joint and joint:IsA("AnimationConstraint") and joint.Attachment0 then
		return { shoulder = joint.Attachment0, rest = joint.Attachment0.CFrame }
	end
	return nil
end

local function setArm(arm: Arm, pitch: number)
	local shoulder, rest = arm.shoulder, arm.rest
	if not shoulder.Parent then return end
	local offset = if pitch == 0 then rest else CFrame.new(rest.Position) * CFrame.Angles(pitch, 0, 0) * rest.Rotation
	-- The replicated joint offset keeps the arm and the lens in the same pose on other clients.
	if shoulder:IsA("Motor6D") then
		shoulder.C0 = offset
	else
		shoulder.CFrame = offset
	end
end

local function restoreArm(lamp: Lamp)
	if lamp.arm then setArm(lamp.arm, 0) end
	lamp.arm = nil
end

local function setOn(lamp: Lamp, enabled: boolean)
	if enabled then
		local character = lamp.tool.Parent
		lamp.arm = if character then findArm(character) else nil
		lamp.tool:SetAttribute("FlashlightArmRest", if lamp.arm then lamp.arm.rest else nil)
		updateBeam(lamp)
	else
		restoreArm(lamp)
	end
	lamp.light.Enabled = enabled
	lamp.beam.Enabled = enabled
	lamp.lens.Material = if enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
	-- The holder disables their copy of the replicated light, so track state separately.
	lamp.tool:SetAttribute("FlashlightOn", enabled)
end

function FlashlightService:Init(services: { [string]: any })
	registry = services
end

function FlashlightService:Start()
	local round, route, roles, ghosts = registry.RoundService, registry.RouteService, registry.RoleService, registry.GhostService
	if not (round and route and roles and ghosts) then
		return
	end

	local running = false
	local lamps: { [Player]: Lamp } = {}
	local batteries: { [Player]: number } = {}
	local elapsed = 0

	local function canUse(player: Player)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		return running and not route:IsFinished() and table.find(round:GetRiders(), player) ~= nil
			and roles:GetDriver() ~= player and not ghosts:IsGhost(player) and humanoid ~= nil and humanoid.Health > 0
	end

	isLit = function(position: Vector3): boolean
		for player, lamp in lamps do
			if not lamp.light.Enabled or (batteries[player] or 0) <= 0
				or lamp.tool.Parent ~= player.Character or not canUse(player)
			then
				continue
			end
			local pose = lamp.pivot.WorldCFrame
			local offset = position - pose.Position
			local distance = offset.Magnitude
			if not (distance <= lamp.light.Range) then continue end
			if distance == 0 then return true end
			local coneEdge = math.cos(math.rad(lamp.light.Angle / 2))
			if pose.LookVector:Dot(offset.Unit) >= coneEdge and not workspace:Raycast(pose.Position, offset, lamp.rayParams) then
				return true
			end
		end
		return false
	end

	local function remove(player: Player)
		local lamp = lamps[player]
		if lamp then
			lamps[player] = nil
			restoreArm(lamp)
			lamp.tool:Destroy()
		end
	end

	local function give(player: Player, backpack: Backpack): Lamp
		local battery = batteries[player] or Config.FLASHLIGHT_BATTERY
		batteries[player] = battery
		local lamp = makeLamp(player, battery)
		lamps[player] = lamp
		lamp.tool.Activated:Connect(function()
			local now = os.clock()
			if lamps[player] ~= lamp or now < lamp.nextToggleAt or lamp.tool.Parent ~= player.Character or not canUse(player) then
				return
			end
			lamp.nextToggleAt = now + TOGGLE_COOLDOWN
			if (batteries[player] or 0) <= 0 then return end
			setOn(lamp, not lamp.light.Enabled)
		end)
		lamp.tool.Unequipped:Connect(function()
			setOn(lamp, false)
			lamp.pivot.Orientation = Vector3.zero
		end)
		lamp.tool.Parent = backpack
		return lamp
	end

	-- Движение камеры передаётся отдельно от штатного Tool.Activated.
	local allowAim = RateLimit.new(AIM_RATE)
	Remotes.Event("FlashlightAim").OnServerEvent:Connect(function(player: Player, direction: unknown)
		if not allowAim(player) or typeof(direction) ~= "Vector3" then return end
		local length = direction.Magnitude
		-- Сравнение диапазона отсекает также NaN и бесконечность.
		if not (length >= 0.99 and length <= 1.01) then return end
		local lamp = lamps[player]
		if not lamp or not lamp.light.Enabled or lamp.tool.Parent ~= player.Character or not canUse(player) then return end
		if lamp.arm then
			local pitch = math.clamp(math.asin(math.clamp(direction.Y, -1, 1)), -ARM_PITCH_LIMIT, ARM_PITCH_LIMIT)
			setArm(lamp.arm, pitch)
		end
		local pose = CFrame.lookAlong(lamp.pivot.WorldPosition, direction)
		lamp.pivot.CFrame = lamp.lens.CFrame:ToObjectSpace(pose)
		updateBeam(lamp)
	end)

	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		if index == 1 and phase == "Approaching" then
			running = true
			elapsed = 0
			table.clear(batteries)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		remove(player)
		batteries[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		if not running then return end
		elapsed += dt
		if elapsed < SYNC_INTERVAL then return end
		local step = elapsed
		elapsed = 0
		if route:IsFinished() then
			running = false
			for player in lamps do remove(player) end
			return
		end
		for player in lamps do
			if not canUse(player) then remove(player) end
		end
		for _, player: Player in round:GetRiders() do
			if not canUse(player) then continue end
			local backpack = player:FindFirstChildOfClass("Backpack")
			if not backpack then continue end
			local lamp = lamps[player]
			if not lamp or (lamp.tool.Parent ~= backpack and lamp.tool.Parent ~= player.Character) then
				remove(player)
				give(player, backpack)
			elseif lamp.light.Enabled then
				local battery = math.max(0, (batteries[player] or 0) - step)
				batteries[player] = battery
				lamp.tool:SetAttribute("Battery", math.ceil(battery))
				if battery == 0 then setOn(lamp, false) end
			end
		end
	end)
end

return FlashlightService
