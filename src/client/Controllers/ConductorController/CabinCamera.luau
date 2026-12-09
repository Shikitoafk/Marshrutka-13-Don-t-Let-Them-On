--!strict

local CabinCamera = {}

-- Leave room for the visible lining and the camera's near plane inside the gameplay body.
local SIDE_CLEARANCE = 1.1
local END_CLEARANCE = 1.25
local CEILING_CLEARANCE = 1.2
local FLOOR_CLEARANCE = 0.65
local FIRST_PERSON_DISTANCE = 1

local function boundFraction(start: number, finish: number, lower: number, upper: number): number
	if finish < lower then return (lower - start) / (finish - start) end
	if finish > upper then return (upper - start) / (finish - start) end
	return 1
end

function CabinCamera.keepInside(camera: Camera?, bus: Model?, character: Model?, root: BasePart?)
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or not bus or not character or not root then return end
	local subject = camera.CameraSubject
	if not subject or not subject:IsA("Humanoid") or subject.Parent ~= character then return end

	local view, focus = camera.CFrame, camera.Focus.Position
	if (view.Position - focus).Magnitude <= FIRST_PERSON_DISTANCE then return end
	local body = bus:FindFirstChild("Body")
	if not body then return end
	local floor, roof = body:FindFirstChild("Floor"), body:FindFirstChild("Roof")
	if not floor or not floor:IsA("BasePart") or not roof or not roof:IsA("BasePart") then return end

	local frame = floor.CFrame
	local half = floor.Size / 2
	local ceiling = frame:PointToObjectSpace(roof.Position).Y - roof.Size.Y / 2
	local playerPosition = frame:PointToObjectSpace(root.Position)
	if math.abs(playerPosition.X) >= half.X or math.abs(playerPosition.Z) >= half.Z
		or playerPosition.Y < half.Y or playerPosition.Y >= ceiling then return end

	-- Poppercam can look through the transparent gameplay body and the non-queryable art.
	-- Shorten only the stock third-person view, in the moving bus's own coordinates.
	local low = Vector3.new(-half.X + SIDE_CLEARANCE, half.Y + FLOOR_CLEARANCE, -half.Z + END_CLEARANCE)
	local high = Vector3.new(half.X - SIDE_CLEARANCE, ceiling - CEILING_CLEARANCE, half.Z - END_CLEARANCE)
	local anchor = frame:PointToObjectSpace(focus)
	anchor = Vector3.new(math.clamp(anchor.X, low.X, high.X), math.clamp(anchor.Y, low.Y, high.Y), math.clamp(anchor.Z, low.Z, high.Z))
	local desired = frame:PointToObjectSpace(view.Position)
	local fraction = math.min(
		boundFraction(anchor.X, desired.X, low.X, high.X),
		boundFraction(anchor.Y, desired.Y, low.Y, high.Y),
		boundFraction(anchor.Z, desired.Z, low.Z, high.Z)
	)
	if fraction < 1 then
		local position = frame:PointToWorldSpace(anchor:Lerp(desired, fraction))
		camera.CFrame = CFrame.new(position) * view.Rotation
	end
end

return CabinCamera
