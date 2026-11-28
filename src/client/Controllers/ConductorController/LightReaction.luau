--!strict

local RunService = game:GetService("RunService")
local Speech = require(script.Parent.Parent.PassengerSpeechController)

local LightReaction = {}
local HOLD_TIME = 0.75
local LINES = { "line.light.1", "line.light.2", "line.light.3", "line.light.4" }
type Joint = Motor6D | AnimationConstraint
type Reaction = {
	neck: Joint?,
	base: CFrame,
	applied: CFrame?,
	target: CFrame,
	entered: number,
}

local function findNeck(head: BasePart): Joint?
	local found = if head.Parent then head.Parent:FindFirstChild("Neck", true) else nil
	if found and found:IsA("Motor6D") then return found end
	if found and found:IsA("AnimationConstraint") then return found end
	return nil
end

local function setTransform(neck: Joint, transform: CFrame)
	if neck:IsA("Motor6D") then
		neck.Transform = transform
	else
		neck.Transform = transform
	end
end

local function restore(reaction: Reaction)
	local neck = reaction.neck
	if neck and neck.Parent and neck.Transform == reaction.applied then
		setTransform(neck, reaction.base)
	end
end

function LightReaction.new()
	local reactions: { [BasePart]: Reaction } = {}
	local connection: RBXScriptConnection? = nil
	local nextLineAt = 0

	local function clear()
		for _, reaction in reactions do restore(reaction) end
		table.clear(reactions)
		if connection then connection:Disconnect() end
		connection = nil
	end

	local function pose()
		for _, reaction in reactions do
			local neck = reaction.neck
			if neck and neck.Parent then
				-- Keep the Animator's current pose and layer the turn away from the beam.
				if neck.Transform ~= reaction.applied then reaction.base = neck.Transform end
				setTransform(neck, reaction.base * reaction.target)
				reaction.applied = neck.Transform
			end
		end
	end

	local function update(affected: { [BasePart]: boolean }, origin: Vector3)
		if next(affected) == nil then
			clear()
			return
		end
		for head, reaction in reactions do
			if not affected[head] then
				restore(reaction)
				reactions[head] = nil
			end
		end
		local now = os.clock()
		for head in affected do
			local reaction = reactions[head]
			if not reaction then
				local neck = findNeck(head)
				local turn = if head.CFrame:PointToObjectSpace(origin).X >= 0 then 1 else -1
				reactions[head] = {
					neck = neck,
					base = if neck then neck.Transform else CFrame.identity,
					target = CFrame.Angles(math.rad(-12), math.rad(24) * turn, 0),
					entered = now,
				}
			elseif now >= nextLineAt and now - reaction.entered >= HOLD_TIME then
				if Speech.showLocal(head, LINES[math.random(#LINES)]) then
					nextLineAt = now + math.random(9, 15)
				end
			end
		end
		if not connection then connection = RunService.PreSimulation:Connect(pose) end
	end

	return { clear = clear, update = update }
end

return LightReaction
