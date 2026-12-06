--!strict

local CollectionService = game:GetService("CollectionService")
local TAG = "GXAmberDiffuser"
local connections: { [Instance]: RBXScriptConnection } = {}

local function connect(lens: Instance)
	if not lens:IsA("BasePart") or connections[lens] then return end
	local source = lens:WaitForChild("LightSource", 5)
	if not (source and source:IsA("ObjectValue")) then return end
	local light = source.Value
	if not (light and light:IsA("PointLight") and CollectionService:HasTag(lens, TAG)) then return end
	local function sync()
		lens.Material = if light.Enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
		lens.Color = if light.Enabled then Color3.fromRGB(224, 112, 34) else Color3.fromRGB(101, 71, 44)
	end
	connections[lens] = light:GetPropertyChangedSignal("Enabled"):Connect(sync)
	sync()
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(connect)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(lens)
	local connection = connections[lens]
	if connection then
		connection:Disconnect()
		connections[lens] = nil
	end
end)
for _, lens in CollectionService:GetTagged(TAG) do task.spawn(connect, lens) end
