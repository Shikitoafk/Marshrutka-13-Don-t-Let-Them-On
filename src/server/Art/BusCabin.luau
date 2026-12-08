--!strict

local CollectionService = game:GetService("CollectionService")
local BusCabin = {}

local LINING = Color3.fromRGB(151, 148, 141)
local ENAMEL = Color3.fromRGB(228, 182, 89)
local GRAPHITE = Color3.fromRGB(61, 55, 46)
local CLOTH = Color3.fromRGB(117, 38, 48)
local HEM = Color3.fromRGB(182, 107, 64)
local AMBER = Color3.fromRGB(237, 167, 112)

local function panel(parent: Instance, anchor: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, anchor.CFrame * offset
	part.Material, part.Color = Enum.Material.SmoothPlastic, color
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless, part.CastShadow = true, false
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = anchor, part
	weld.Parent = part
	part.Parent = parent
	return part
end

local function sign(parent: Instance, root: BasePart, name: string, pose: CFrame, message: string)
	local plate = panel(parent, root, name, Vector3.new(3.25, .61, .062), pose, Color3.fromRGB(188, 168, 120))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(325, 61)
	gui.LightInfluence = 0.38
	gui.MaxDistance = 38
	gui.Parent = plate
	local text = Instance.new("TextLabel")
	text.Size, text.Position = UDim2.fromScale(.93, .91), UDim2.fromScale(.035, .045)
	text.BackgroundTransparency = 1
	text.Text = message
	text.TextColor3 = Color3.fromRGB(77, 34, 28)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Parent = gui
end

function BusCabin.prepare(bus: Model, root: BasePart, shell: Model)
	sign(shell, root, "PayOnEntry", CFrame.new(2.34, 8.49, -13.57) * CFrame.Angles(0, math.pi, 0), "ОПЛАТА ПРИ ВХОДЕ")
	sign(shell, root, "PassTheFare", CFrame.new(-5.005, 5.77, -.7) * CFrame.Angles(0, -math.pi / 2, 0), "ПЕРЕДАЙТЕ ЗА ПРОЕЗД")
	local mirror = bus:FindFirstChild("Mirror")
	if mirror and mirror:IsA("BasePart") then
		panel(shell, mirror, "MirrorBezel", mirror.Size + Vector3.new(.17, .14, .12), CFrame.new(0, 0, .055), GRAPHITE)
	end
	-- The small tread fills the extreme rear edge outside the narrowed rear panel.
	panel(shell, root, "RearTread", Vector3.new(7.25, .14, .66), CFrame.new(0, 2.01, 15.64), GRAPHITE).Material = Enum.Material.DiamondPlate
	for _, name in { "DoorFront", "DoorBack" } do
		local door = bus:FindFirstChild(name)
		if not (door and door:IsA("BasePart")) then continue end
		local edge = door.Size.X / 2
		local y = door.Size.Y / 2 - .31
		local z = door.Size.Z / 2
		panel(shell, door, name .. "OuterSkin", Vector3.new(.075, door.Size.Y * .41, door.Size.Z - .035),
			CFrame.new(edge + .025, -door.Size.Y * .295, 0), ENAMEL)
		panel(shell, door, name .. "InnerSkin", Vector3.new(.06, door.Size.Y * .41, door.Size.Z - .035),
			CFrame.new(-edge - .025, -door.Size.Y * .295, 0), LINING)
		for i = 1, 12 do
			local center = -z + (i - .5) * door.Size.Z / 12
			local inset = -edge - .036 - .024 * (i % 2)
			panel(shell, door, "DoorCurtainPleat", Vector3.new(.07, .38 + .06 * (i % 2), door.Size.Z / 12),
				CFrame.new(inset, y, center), CLOTH)
			if i % 2 == 1 then
				panel(shell, door, "DoorCurtainFringe", Vector3.new(.07, .15, .055),
					CFrame.new(inset, y - .25, center), HEM)
			end
		end
	end

	local lights = bus:FindFirstChild("InteriorLights")
	if not lights then return end
	for _, light in lights:GetDescendants() do
		local fixture = light.Parent
		if not (light:IsA("PointLight") and fixture and fixture:IsA("BasePart")) then continue end
		local localPosition = root.CFrame:PointToObjectSpace(fixture.Position)
		local at = CFrame.new(localPosition.X, 10.02, localPosition.Z)
		panel(shell, root, "AmberLampHousing", Vector3.new(1.86, .11, .74), at, GRAPHITE)
		local lens = panel(shell, root, "AmberDiffuser", Vector3.new(1.58, .075, .56), at * CFrame.new(0, -.075, 0), Color3.fromRGB(183, 100, 44))
		lens.Material = Enum.Material.Neon
		-- Keep the original lamp and light in the contract subtree. Move the emission
		-- point below the lining so low graphics settings can light the cabin too.
		local emitter = Instance.new("Attachment")
		emitter.Name = "GXEmitter"
		emitter.Position = fixture.CFrame:PointToObjectSpace((root.CFrame * at * CFrame.new(0, -.23, 0)).Position)
		emitter.Parent = fixture
		light.Parent = emitter
		light.Color, light.Range, light.Brightness, light.Shadows = AMBER, 9.6, .39, false
		local source = Instance.new("ObjectValue")
		source.Name, source.Value, source.Parent = "LightSource", light, lens
		CollectionService:AddTag(lens, "GXAmberDiffuser")
	end
end

return BusCabin
