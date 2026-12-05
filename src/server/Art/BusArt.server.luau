--!strict

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MODEL_NAME = "Marshrutka13"
local MESH_LIMIT = 24

local assets = ServerStorage:FindFirstChild("GXAssets")
local template = if assets then assets:FindFirstChild(MODEL_NAME) else nil
if not (template and template:IsA("Model")) then return end

local map = Workspace:WaitForChild("Map", 30)
local bus = if map then map:WaitForChild("Bus", 15) else nil
if not (bus and bus:IsA("Model") and bus.PrimaryPart) then return end
local root = bus.PrimaryPart
local body = bus:FindFirstChild("Body")
local floor = if body then body:FindFirstChild("Floor") else nil
-- Модель сделана под размеры Greybox. Плейс с автобусом другого размера использует свой декор.
if not (floor and floor:IsA("BasePart") and floor.Size == Vector3.new(11, 1, 32)) then return end
if bus:FindFirstChild(MODEL_NAME) then return end

local art = template:Clone()
local meshes: { MeshPart } = {}
for _, item in art:GetDescendants() do
	if item:IsA("MeshPart") then
		table.insert(meshes, item)
	elseif item:IsA("LuaSourceContainer") or item:IsA("BasePart") or item:IsA("Constraint") or item:IsA("JointInstance") then
		art:Destroy()
		warn("[BusArt] В модели должны быть только меши и их материалы")
		return
	end
end
if #meshes == 0 or #meshes > MESH_LIMIT then
	art:Destroy()
	warn("[BusArt] Количество мешей выходит за бюджет")
	return
end

art:PivotTo(root.CFrame)
for _, mesh in meshes do
	mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = false, false, false
	mesh.Massless, mesh.Anchored = true, false
	mesh.RenderFidelity = Enum.RenderFidelity.Automatic
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, mesh
	weld.Parent = mesh
end
art.Parent = bus
