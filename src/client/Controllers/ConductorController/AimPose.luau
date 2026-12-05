--!strict

local AimPose = {}

local TURN_SPEED = 13
local PITCH_LIMIT = math.rad(70)
type Shoulder = Motor6D | Attachment
type Pose = {
	character: Model,
	tool: Tool,
	humanoid: Humanoid,
	autoRotate: boolean,
	shoulder: Shoulder?,
	rest: CFrame?,
}

local function findShoulder(character: Model): (Shoulder?, CFrame?)
	local joint = character:FindFirstChild("RightShoulder", true) or character:FindFirstChild("Right Shoulder", true)
	if joint and joint:IsA("Motor6D") then return joint, joint.C0 end
	if joint and joint:IsA("AnimationConstraint") and joint.Attachment0 then
		return joint.Attachment0, joint.Attachment0.CFrame
	end
	return nil, nil
end

local function setShoulder(shoulder: Shoulder, offset: CFrame)
	if not shoulder.Parent then return end
	if shoulder:IsA("Motor6D") then
		shoulder.C0 = offset
	else
		shoulder.CFrame = offset
	end
end

function AimPose.new()
	local active: Pose? = nil

	local function clear()
		local pose = active
		if not pose then return end
		active = nil
		if pose.humanoid.Parent then pose.humanoid.AutoRotate = pose.autoRotate end
		if pose.shoulder and pose.rest then setShoulder(pose.shoulder, pose.rest) end
	end

	local function update(character: Model, tool: Tool, direction: Vector3, dt: number)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if not humanoid or not root or humanoid.Health <= 0 then
			clear()
			return
		end
		local current = active
		local pose: Pose
		if current and current.character == character and current.tool == tool and current.humanoid == humanoid then
			pose = current
		else
			clear()
			local shoulder, rest = findShoulder(character)
			pose = { character = character, tool = tool, humanoid = humanoid, autoRotate = humanoid.AutoRotate,
				shoulder = shoulder, rest = rest }
			active = pose
		end

		-- Keep the seat weld and scripted anchoring in charge while seated or held in place.
		local canTurn = humanoid.SeatPart == nil and not root.Anchored
		local autoRotate = not canTurn and pose.autoRotate
		if humanoid.AutoRotate ~= autoRotate then humanoid.AutoRotate = autoRotate end
		if canTurn then
			local flat = Vector3.new(direction.X, 0, direction.Z)
			if flat.Magnitude > 0.001 and root.CFrame.LookVector:Dot(flat.Unit) < 0.99999 then
				local target = CFrame.lookAlong(root.Position, flat)
				root.CFrame = root.CFrame:Lerp(target, 1 - math.exp(-TURN_SPEED * dt))
			end
		end

		local serverRest = tool:GetAttribute("FlashlightArmRest")
		if typeof(serverRest) == "CFrame" then pose.rest = serverRest end
		local shoulder, rest = pose.shoulder, pose.rest
		if shoulder and rest then
			local pitch = math.clamp(math.asin(math.clamp(direction.Y, -1, 1)), -PITCH_LIMIT, PITCH_LIMIT)
			setShoulder(shoulder, CFrame.new(rest.Position) * CFrame.Angles(pitch, 0, 0) * rest.Rotation)
		end
	end

	return { clear = clear, update = update }
end

return AimPose
