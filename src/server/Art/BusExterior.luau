--!strict

local BusExterior = {}
local BusCabin = require(script.Parent.BusCabin)

local REPLACED_FINISHES: { [string]: boolean } = {
	RoofFinish = true, BackWallFinish = true, FrontPanelFinish = true, WindshieldFinish = true,
	WheelFinish = true, WallFinish = true, SideLining = true, WindowFinish = true, FloorFinish = true,
	CabinDiffuser = true, SeatSkirt = true, DriverCushion = true, DriverBackrest = true,
}
local PREVIOUS_SHELL: { [string]: boolean } = {
	Aluminium = true, Body_Ochre = true, Paper = true, Tail_Lamp = true, Curtain = true,
	Grab_Rail = true, Ivory = true, Rubber = true, Seat_Insert = true, Vinyl = true,
}
local HEADLAMP_COLOR = Color3.fromRGB(255, 224, 178)

local function addRoutePlate(root: BasePart, exterior: Model)
	local plate = Instance.new("Part")
	plate.Name = "RoutePlate13"
	plate.Size = Vector3.new(2.25, 1.07, 0.07)
	plate.CFrame = root.CFrame * CFrame.new(2.12, 8.47, -15.19) * CFrame.Angles(math.rad(22), 0, 0)
	plate.Color = Color3.fromRGB(45, 49, 44)
	plate.Material = Enum.Material.SmoothPlastic
	plate.CastShadow, plate.Massless = false, true
	plate.CanCollide, plate.CanQuery, plate.CanTouch = false, false, false
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, plate
	weld.Parent = plate
	plate.Parent = exterior

	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Front
	face.CanvasSize = Vector2.new(216, 103)
	face.LightInfluence = 0.3
	face.MaxDistance = 120
	face.Parent = plate

	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromScale(0.045, 0.08)
	label.Size = UDim2.fromScale(0.91, 0.84)
	label.BackgroundColor3 = Color3.fromRGB(242, 203, 129)
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.fromRGB(52, 43, 34)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "13"
	label.Parent = face
end

function BusExterior.prepare(bus: Model, root: BasePart, art: Model)
	local template = script.Parent:FindFirstChild("GazelleV2")
	if not (template and template:IsA("Model")) then return end
	local exterior = template:Clone()
	local meshes = exterior:GetChildren()
	if #meshes ~= 18 then
		exterior:Destroy()
		warn("[BusArt] Ожидалось 18 мешей кузова и салона")
		return
	end
	for _, mesh in meshes do
		if not mesh:IsA("MeshPart") then
			exterior:Destroy()
			return
		end
		local pose = mesh.CFrame
		if mesh.Name == "GX_Lining" then mesh.Color = Color3.fromRGB(151, 148, 141) end
		if mesh.Name == "GX_Headliner" then
			mesh.Color = Color3.fromRGB(118, 121, 116)
			-- Pull the visible liner up toward its fixed top edge. The outer
			-- shell and the gameplay roof, seats and camera pose stay in place.
			local inset = mesh.Size.Y * .42
			mesh.Size -= Vector3.new(0, inset, 0)
			pose += Vector3.new(0, inset * .5, 0)
		end
		mesh.CFrame = root.CFrame * pose
		mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = false, false, false
		mesh.Massless, mesh.Anchored = true, false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, mesh
		weld.Parent = mesh
	end
	for _, side in { -1, 1 } do
		local attachment = Instance.new("Attachment")
		attachment.Name = if side < 0 then "HeadlampLeft" else "HeadlampRight"
		attachment.CFrame = CFrame.new(side * 3.584, 4.03, -18.60) * CFrame.Angles(math.rad(-10), 0, 0)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Angle = 52
		light.Range = 55
		light.Brightness = 2.2
		light.Color = HEADLAMP_COLOR
		light.Shadows = false
		light.Parent = attachment
		attachment.Parent = root
	end
	addRoutePlate(root, exterior)
	BusCabin.prepare(bus, root, exterior)
	exterior.Parent = art

	local finish = art:FindFirstChild("BodyAndCabinFinish")
	if finish then
		for _, part in finish:GetChildren() do
			if part:IsA("BasePart") and REPLACED_FINISHES[part.Name] then
				part.Transparency, part.CastShadow = 1, false
			end
		end
	end
	for _, part in art:GetChildren() do
		if part:IsA("MeshPart") and PREVIOUS_SHELL[part.Name] then
			part.Transparency, part.CastShadow = 1, false
		end
	end
end

return BusExterior
