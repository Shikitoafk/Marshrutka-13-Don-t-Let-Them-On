--!strict
-- Детали внешности NPC (форма контролёра, платок бабушки): простая деталь, приваренная к части тела.
-- Без массы и столкновений, чтобы не мешать ходьбе, сиденью и автобусу.

local Players = game:GetService("Players")

local Outfit = {}

export type PassengerLook = {
	Shirt: number,
	Pants: number,
	Hat: number?,
	Hair: number?,
	Skin: Color3,
	Color: Color3,
}

function Outfit.attach(base: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CFrame = base.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = base, part
	weld.Parent = part
	part.Parent = base.Parent
	return part
end

-- Сохраняем каталоговый меш как деталь Look, для которой уже есть копирование и снятие.
local function moveAccessory(accessory: Accessory, look: Folder)
	local handle = accessory:FindFirstChild("Handle")
	local joint = if handle then handle:FindFirstChild("AccessoryWeld") else nil
	if not (handle and handle:IsA("BasePart") and joint and joint:IsA("Weld")) then return end

	local onPart0 = joint.Part0 == handle
	local body = if onPart0 then joint.Part1 else joint.Part0
	if not body or body.Parent ~= accessory.Parent then return end
	local bodyOffset = if onPart0 then joint.C1 else joint.C0
	local handleOffset = if onPart0 then joint.C0 else joint.C1
	joint:Destroy()
	handle.Name = accessory.Name
	handle.CFrame = body.CFrame * bodyOffset * handleOffset:Inverse()
	handle.CanCollide, handle.CanTouch, handle.CanQuery = false, false, false
	handle.Anchored, handle.Massless = false, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = body, handle
	weld.Parent = handle
	handle.Parent = look
end

function Outfit.createPassenger(data: PassengerLook): (Model?, string?)
	local description = Instance.new("HumanoidDescription")
	description.Shirt, description.Pants = data.Shirt, data.Pants
	description.HeadColor, description.LeftArmColor, description.RightArmColor = data.Skin, data.Skin, data.Skin
	description.TorsoColor = data.Color
	description.LeftLegColor, description.RightLegColor = Color3.fromRGB(55, 56, 64), Color3.fromRGB(55, 56, 64)
	if data.Hat then description.HatAccessory = tostring(data.Hat) end
	if data.Hair then description.HairAccessory = tostring(data.Hair) end

	local ok, model = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R15)
	description:Destroy()
	if not ok then return nil, tostring(model) end
	if not model:FindFirstChildOfClass("Shirt") or not model:FindFirstChildOfClass("Pants") then
		model:Destroy()
		return nil, "не загрузились рубашка или брюки"
	end

	for _, instance in model:GetDescendants() do
		if instance:IsA("LuaSourceContainer") then instance:Destroy() end
	end
	local look = Instance.new("Folder")
	look.Name = "Look"
	look.Parent = model
	for _, instance in model:GetChildren() do
		if instance:IsA("Accessory") then
			moveAccessory(instance, look)
			instance:Destroy()
		end
	end
	if (data.Hat or data.Hair) and #look:GetChildren() == 0 then
		model:Destroy()
		return nil, "не загрузился аксессуар с креплением"
	end
	return model
end

return Outfit
