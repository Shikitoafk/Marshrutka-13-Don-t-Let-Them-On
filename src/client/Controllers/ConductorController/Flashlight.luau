--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ClientSettings = require(script.Parent.Parent.Parent.ClientSettings)
local AimPose = require(script.Parent.AimPose)
local LightReaction = require(script.Parent.LightReaction)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Flashlight = {}
local localPose: CFrame? = nil

local RENDER_STEP = "MarshrutkaFlashlight"
local BEAM_RANGE = 45
local BEAM_ANGLE = 50
local AIM_INTERVAL = 0.1
local TOGGLE_COOLDOWN = 0.2
local ACK_TIMEOUT = 0.6
local LOW_CHARGE = 10
local FIRST_PERSON_OFFSET = CFrame.new(0.52, -0.44, -1.05)
type Fadeable = BasePart | Decal

local function setTransparency(part: Fadeable, value: number)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = value
	elseif part:IsA("Decal") then
		part.LocalTransparencyModifier = value
	end
end

local function effectPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local function makeEye(): Part
	local eye = effectPart("FlashlightEye")
	eye.Shape = Enum.PartType.Ball
	eye.Material = Enum.Material.Neon
	eye.Color = Color3.fromRGB(255, 22, 32)
	return eye
end

function Flashlight.find(container: Instance?): Tool?
	if container then
		for _, child in container:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("ConductorFlashlight") == true then
				return child
			end
		end
	end
	return nil
end

local function getLamp(tool: Tool?): (Attachment?, SpotLight?)
	local lens = if tool then tool:FindFirstChild("Lens") else nil
	local pivot = if lens then lens:FindFirstChild("Aim") else nil
	local lamp = if pivot then pivot:FindFirstChild("Lamp") else nil
	if pivot and pivot:IsA("Attachment") and lamp and lamp:IsA("SpotLight") then
		return pivot, lamp
	end
	return nil, nil
end

function Flashlight.beam(character: Model?, isLocalPlayer: boolean): (CFrame?, number, number)
	local tool = Flashlight.find(character)
	local aim, lamp = getLamp(tool)
	if not aim or not lamp then return nil, 0, 0 end
	local pose = if isLocalPlayer then localPose else if lamp.Enabled then aim.WorldCFrame else nil
	return pose, lamp.Range, lamp.Angle
end

function Flashlight.new(previewMode: boolean)
	local emitter = effectPart("MarshrutkaFlashlight")
	emitter.Size = Vector3.one * 0.15
	emitter.Transparency = 1

	local startAttachment = Instance.new("Attachment")
	startAttachment.Parent = emitter
	local endAttachment = Instance.new("Attachment")
	endAttachment.Parent = emitter
	local beam = Instance.new("Beam")
	beam.Attachment0 = startAttachment
	beam.Attachment1 = endAttachment
	beam.FaceCamera = true
	beam.Width0 = 0.18
	beam.Segments = 12
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 239, 189))
	beam.LightEmission = 0.55
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.6, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = emitter

	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = BEAM_ANGLE
	light.Range = BEAM_RANGE
	light.Brightness = 5
	light.Color = Color3.fromRGB(255, 244, 215)
	light.Shadows = true
	light.Enabled = false
	light.Parent = emitter

	local dustOrigin = Instance.new("Attachment")
	dustOrigin.Parent = emitter
	local dust = Instance.new("ParticleEmitter")
	dust.Enabled = false
	dust.Rate = 2
	dust.Lifetime = NumberRange.new(0.4, 0.7)
	dust.Speed = NumberRange.new(0.1, 0.35)
	dust.Size = NumberSequence.new(0.035, 0.015)
	dust.Transparency = NumberSequence.new(0.62, 1)
	dust.LightEmission = 0.4
	dust.SpreadAngle = Vector2.new(25, 25)
	dust.Parent = dustOrigin

	local viewHandle = effectPart("FlashlightViewHandle")
	local viewLens = effectPart("FlashlightViewLens")
	local viewHand = effectPart("FlashlightViewHand")
	viewHand.Size = Vector3.new(0.34, 0.36, 0.46)
	local click = Instance.new("Sound")
	click.Name = "FlashlightSwitch"
	click.SoundId = Config.SOUNDS.Knock
	click.PlaybackSpeed = 1.65
	click.Volume = 0.22
	click.Parent = SoundService

	local originalTransparency: { [Fadeable]: number } = {}
	local ghostParts: { [Fadeable]: boolean } = {}
	local litEyes: { [BasePart]: boolean } = {}
	local glowingEyes: { [BasePart]: { Part } } = {}
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local reaction = LightReaction.new()
	local aimPose = AimPose.new()
	local isOn = false
	local pulseAt = -math.huge
	local view: CFrame? = nil
	local beamRange = BEAM_RANGE
	local coneEdge = math.cos(math.rad(BEAM_ANGLE / 2))
	local nextAimAt = 0
	local nextToggleAt = 0
	local prediction: { tool: Tool, enabled: boolean, deadline: number }? = nil
	local renderedTool: Tool? = nil
	local replicatedLight: SpotLight? = nil
	local replicatedBeam: Beam? = nil
	local hiddenToolParts: { [BasePart]: number } = {}
	local aim = if previewMode then nil else Remotes.Event("FlashlightAim")

	local function readOn(tool: Tool?): boolean
		if not tool then return false end
		local charge = tool:GetAttribute("Battery")
		if type(charge) == "number" and charge <= 0 then
			prediction = nil
			return false
		end
		local confirmed = tool:GetAttribute("FlashlightOn") == true
		local pending = prediction
		if pending and pending.tool == tool then
			if confirmed ~= pending.enabled and os.clock() < pending.deadline then
				return pending.enabled
			end
			prediction = nil
		end
		return confirmed
	end

	local function playClick()
		if click.SoundId ~= "" and click.SoundId ~= "rbxassetid://0" then
			click.TimePosition = 0
			click:Play()
		end
	end

	local function toggle(tool: Tool): boolean
		local now = os.clock()
		local on = readOn(tool)
		local charge = tool:GetAttribute("Battery")
		if now < nextToggleAt or type(charge) ~= "number" or charge <= 0 then return on end
		nextToggleAt = now + TOGGLE_COOLDOWN
		prediction = { tool = tool, enabled = not on, deadline = now + ACK_TIMEOUT }
		tool:Activate()
		playClick()
		return not on
	end

	local function clearViewModel()
		viewHandle.Parent, viewLens.Parent, viewHand.Parent = nil, nil, nil
		for part, original in hiddenToolParts do part.LocalTransparencyModifier = original end
		table.clear(hiddenToolParts)
	end

	local function clearReplicatedLight()
		if replicatedLight and renderedTool then
			replicatedLight.Enabled = renderedTool:GetAttribute("FlashlightOn") == true
		end
		if replicatedBeam then replicatedBeam.LocalTransparencyModifier = 0 end
		renderedTool, replicatedLight, replicatedBeam = nil, nil, nil
		clearViewModel()
	end

	local function getOrigin(camera: Camera, character: Model?, tool: Tool?, pivot: Attachment?): Vector3?
		if previewMode then
			local head = if character then character:FindFirstChild("Head") else nil
			return if head and head:IsA("BasePart") then head.Position else nil
		end
		local handle = if tool then tool:FindFirstChild("Handle") else nil
		local lens = if pivot then pivot.Parent else nil
		local firstPerson = (camera.Focus.Position - camera.CFrame.Position).Magnitude < 1
		if not (firstPerson and pivot and lens and lens:IsA("BasePart") and handle and handle:IsA("BasePart")) then
			clearViewModel()
			return if pivot then pivot.WorldPosition else nil
		end
		for _, part in { handle, lens } do
			if hiddenToolParts[part] == nil then hiddenToolParts[part] = part.LocalTransparencyModifier end
			part.LocalTransparencyModifier = 1
		end
		viewHandle.Size, viewHandle.Color = handle.Size, handle.Color
		viewLens.Size, viewLens.Color = lens.Size, lens.Color
		viewLens.Material = if isOn then Enum.Material.Neon else Enum.Material.SmoothPlastic
		viewHandle.CFrame = camera.CFrame * FIRST_PERSON_OFFSET
		viewLens.CFrame = viewHandle.CFrame * handle.CFrame:ToObjectSpace(lens.CFrame)
		viewHand.CFrame = viewHandle.CFrame * CFrame.new(0, -0.17, 0.29)
		local hand = if character then character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") else nil
		viewHand.Color = if hand and hand:IsA("BasePart") then hand.Color else Color3.fromRGB(135, 106, 86)
		viewHandle.Parent, viewLens.Parent, viewHand.Parent = emitter, emitter, emitter
		return viewLens.CFrame:PointToWorldSpace(Vector3.new(0, 0, -lens.Size.Z / 2))
	end

	local function clearUnused()
		for part, original in originalTransparency do
			if not ghostParts[part] then
				setTransparency(part, original)
				originalTransparency[part] = nil
			end
		end
		for head, pair in glowingEyes do
			if not litEyes[head] then
				for _, eye in pair do
					eye:Destroy()
				end
				glowingEyes[head] = nil
			end
		end
	end

	local function updateBeam(character: Model?, dt: number)
		local camera = Workspace.CurrentCamera
		local tool = Flashlight.find(character)
		local pivot, lamp = getLamp(tool)
		if isOn and camera and character and tool and lamp then
			aimPose.update(character, tool, camera.CFrame.LookVector, dt)
		else
			aimPose.clear()
		end
		if tool ~= renderedTool then
			clearReplicatedLight()
			renderedTool = tool
		end
		if lamp then
			lamp.Enabled = false -- Local copy only. Other players see the replicated lamp.
			replicatedLight = lamp
			local lens = if pivot then pivot.Parent else nil
			local worldBeam = if lens then lens:FindFirstChild("VisibleBeam") else nil
			if worldBeam and worldBeam:IsA("Beam") then
				worldBeam.LocalTransparencyModifier = 1
				replicatedBeam = worldBeam
			end
		end
		local origin = if camera then getOrigin(camera, character, tool, pivot) else nil
		if not camera or not origin or not isOn then
			view = nil
			localPose = nil
			light.Enabled = false
			beam.Enabled = false
			dust.Enabled = false
			return
		end

		rayParams.FilterDescendantsInstances = if character then { character } else {}
		local direction = camera.CFrame.LookVector
		local pose = CFrame.lookAlong(origin, direction)
		local angle = if lamp then lamp.Angle else BEAM_ANGLE
		local color = if lamp then lamp.Color else Color3.fromRGB(255, 244, 215)
		beamRange = if lamp then lamp.Range else BEAM_RANGE
		local halfAngle = math.rad(angle / 2)
		coneEdge = math.cos(halfAngle)
		if light.Color ~= color then
			light.Color = color
			beam.Color = ColorSequence.new(color)
		end
		view = pose
		localPose = pose
		emitter.CFrame = pose
		local obstruction = Workspace:Raycast(origin, direction * beamRange, rayParams)
		local length = if obstruction then obstruction.Distance else beamRange
		endAttachment.Position = Vector3.new(0, 0, -length)
		beam.Width1 = math.max(beam.Width0, length * 2 * math.tan(halfAngle))
		local brightness = if lamp then lamp.Brightness else 5
		local now = os.clock()
		local reduced = ClientSettings.get().ReducedEffects
		local charge = if tool then tool:GetAttribute("Battery") else nil
		if not reduced then
			brightness *= 1 + 0.55 * math.clamp(1 - (now - pulseAt) / 0.18, 0, 1)
			if type(charge) == "number" and charge <= LOW_CHARGE and math.sin(now * 8) > 0.85 then
				brightness *= 0.38
			end
		end
		light.Angle, light.Range, light.Brightness = angle, beamRange, brightness
		light.Enabled = true
		beam.Enabled = true
		dustOrigin.Position = Vector3.new(0, 0, -math.min(length * 0.65, 5))
		dust.Enabled = length > 2 and not reduced and not UserInputService.TouchEnabled

		if lamp and aim and now >= nextAimAt then
			nextAimAt = now + AIM_INTERVAL
			aim:FireServer(direction)
		end
	end

	local function render(character: Model?, dt: number)
		updateBeam(character, dt)
		local fade = if ClientSettings.get().ReducedEffects then 0.6 else 0.6 + 0.12 * math.sin(os.clock() * 18)
		for part, original in originalTransparency do
			setTransparency(part, math.max(original, fade))
		end
		for head, pair in glowingEyes do
			for index, eye in pair do
				local side = if index == 1 then -1 else 1
				eye.CFrame = head.CFrame * CFrame.new(side * head.Size.X * 0.18, head.Size.Y * 0.1, -head.Size.Z * 0.54)
			end
		end
	end

	local function setEnabled(enabled: boolean)
		if enabled == isOn then
			return
		end
		isOn = enabled
		if enabled then
			pulseAt = os.clock()
		else
			view = nil
			localPose = nil
			aimPose.clear()
			table.clear(ghostParts)
			table.clear(litEyes)
			clearUnused()
			reaction.clear()
		end
	end

	local function setActive(active: boolean, player: Player)
		if active then
			emitter.Parent = Workspace
			RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
				render(player.Character, dt)
			end)
		else
			RunService:UnbindFromRenderStep(RENDER_STEP)
			setEnabled(false)
			prediction = nil
			clearReplicatedLight()
			emitter.Parent = nil
		end
	end

	local function update(passengers: { Model }): { Model }
		local illuminated: { Model } = {}
		table.clear(ghostParts)
		table.clear(litEyes)
		local pose = view
		if not pose then
			clearUnused()
			reaction.clear()
			return illuminated
		end

		local affected: { [BasePart]: boolean } = {}
		for _, passenger in passengers do
			local head = passenger:FindFirstChild("Head")
			local face = if head and head:IsA("BasePart") then head else nil
			local target = face or passenger.PrimaryPart or passenger:FindFirstChildWhichIsA("BasePart", true)
			if not target then
				continue
			end
			local direction = target.Position - pose.Position
			local distance = direction.Magnitude
			if distance <= 0 or distance > beamRange or pose.LookVector:Dot(direction.Unit) < coneEdge then
				continue
			end
			local hit = Workspace:Raycast(pose.Position, direction, rayParams)
			if hit and not hit.Instance:IsDescendantOf(passenger) then
				continue
			end

			table.insert(illuminated, passenger)
			if face and distance <= 15 then affected[face] = true end
			if passenger:GetAttribute("NoShadow") == true then
				for _, part in passenger:GetDescendants() do
					if part:IsA("BasePart") or part:IsA("Decal") then
						ghostParts[part] = true
						if originalTransparency[part] == nil then
							originalTransparency[part] = part.LocalTransparencyModifier
						end
					end
				end
			end
			if face and passenger:GetAttribute("GlowEyes") == true then
				litEyes[face] = true
				if not glowingEyes[face] then
					local pair = { makeEye(), makeEye() }
					for _, eye in pair do
						eye.Size = Vector3.one * (face.Size.Y * 0.19)
						eye.CFrame = face.CFrame
						eye.Parent = emitter
					end
					glowingEyes[face] = pair
				end
			end
		end
		clearUnused()
		reaction.update(affected, pose.Position)
		return illuminated
	end

	return { setActive = setActive, setEnabled = setEnabled, isOn = readOn, toggle = toggle, update = update }
end

return Flashlight
