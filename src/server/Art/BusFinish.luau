--!strict

local BusFinish = {}

local GRAPHITE = Color3.fromRGB(49, 53, 54)
local ENAMEL = Color3.fromRGB(184, 137, 53)
local RUBBER = Color3.fromRGB(33, 36, 38)
local GLASS = Color3.fromRGB(115, 136, 145)
local UPHOLSTERY = Color3.fromRGB(48, 65, 63)
local LAMP_GLASS = Color3.fromRGB(233, 206, 163)

type Finish = { Color: Color3, Material: Enum.Material, Transparency: number? }

local bodyFinishes: { [string]: Finish } = {
	Floor = { Color = RUBBER, Material = Enum.Material.Rubber },
	Roof = { Color = Color3.fromRGB(66, 68, 65), Material = Enum.Material.SmoothPlastic },
	BackWall = { Color = GRAPHITE, Material = Enum.Material.SmoothPlastic },
	FrontPanel = { Color = GRAPHITE, Material = Enum.Material.SmoothPlastic },
	Dashboard = { Color = RUBBER, Material = Enum.Material.SmoothPlastic },
	Wall = { Color = ENAMEL, Material = Enum.Material.SmoothPlastic },
	Window = { Color = GLASS, Material = Enum.Material.SmoothPlastic, Transparency = 0.76 },
	Windshield = { Color = GLASS, Material = Enum.Material.SmoothPlastic, Transparency = 0.84 },
	Wheel = { Color = RUBBER, Material = Enum.Material.Rubber },
}

function BusFinish.prepare(bus: Model, root: BasePart, body: Instance, art: Model): { BasePart }
	local finish = Instance.new("Folder")
	finish.Name = "BodyAndCabinFinish"
	finish.Parent = art
	local hide: { BasePart } = {}

	local function panel(name: string, anchor: BasePart, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame = name, size, frame
		part.Color, part.Material = color, material
		part.Massless, part.CastShadow = true, false
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = anchor, part
		weld.Parent = part
		part.Parent = finish
		return part
	end

	for _, source in body:GetChildren() do
		local style = bodyFinishes[source.Name]
		if not (source:IsA("Part") and style) then continue end
		local skin = panel(source.Name .. "Finish", root, source.Size, source.CFrame, style.Color, style.Material)
		skin.Shape = source.Shape
		skin.Transparency = style.Transparency or 0
		if source.Name == "Wall" then
			local side = if root.CFrame:PointToObjectSpace(source.Position).X > 0 then 1 else -1
			local inset = CFrame.new(-side * (source.Size.X / 2 + 0.035), 0, 0)
			panel("SideLining", root, Vector3.new(0.06, source.Size.Y, source.Size.Z), source.CFrame * inset, GRAPHITE, Enum.Material.SmoothPlastic)
		end
		table.insert(hide, source)
	end

	local seats = bus:FindFirstChild("Seats")
	if seats then
		for _, seat in seats:GetChildren() do
			if not seat:IsA("Seat") then continue end
			panel("SeatSkirt", root, Vector3.new(1.54, 0.3, 1.64), seat.CFrame * CFrame.new(0, 0.24, 0), UPHOLSTERY, Enum.Material.Leather)
			table.insert(hide, seat)
		end
	end
	local driver = bus:FindFirstChild("DriverSeat")
	if driver and driver:IsA("BasePart") then
		panel("DriverCushion", root, Vector3.new(2.05, 0.2, 1.95), driver.CFrame * CFrame.new(0, 0.43, 0), UPHOLSTERY, Enum.Material.Leather)
		panel("DriverBackrest", root, Vector3.new(1.9, 1.96, 0.29), driver.CFrame * CFrame.new(0, 1.43, 0.9), UPHOLSTERY, Enum.Material.Leather)
		table.insert(hide, driver)
	end
	for _, name in { "DoorFront", "DoorBack" } do
		local door = bus:FindFirstChild(name)
		if not (door and door:IsA("BasePart")) then continue end
		local depth, height, width = door.Size.X, door.Size.Y, door.Size.Z
		local lower = height * 0.43
		panel("DoorKickPanel", door, Vector3.new(depth, lower, width), door.CFrame * CFrame.new(0, (lower - height) / 2, 0), GRAPHITE, Enum.Material.SmoothPlastic)
		local glass = panel("DoorWindow", door, Vector3.new(depth * 0.68, height - lower, width), door.CFrame * CFrame.new(0, lower / 2, 0), GLASS, Enum.Material.SmoothPlastic)
		glass.Transparency = 0.88
		for _, edge in { -1, 1 } do
			panel("DoorWindowFrame", door, Vector3.new(depth + 0.05, height - lower, 0.16), door.CFrame * CFrame.new(0, lower / 2, edge * (width / 2 - 0.08)), GRAPHITE, Enum.Material.SmoothPlastic)
		end
		table.insert(hide, door)
	end

	local fixtures = bus:FindFirstChild("InteriorLights")
	if fixtures then
		for _, light in fixtures:GetDescendants() do
			local lamp = light.Parent
			if not (light:IsA("PointLight") and lamp and lamp:IsA("BasePart")) then continue end
			panel("CabinDiffuser", root, lamp.Size, lamp.CFrame, LAMP_GLASS, Enum.Material.SmoothPlastic)
			table.insert(hide, lamp)
		end
	end

	return hide
end

return BusFinish
