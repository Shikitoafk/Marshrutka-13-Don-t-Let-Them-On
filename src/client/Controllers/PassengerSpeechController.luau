--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local findPassenger = require(script.Parent.Parent.FindPassenger)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))

local PassengerSpeechController = {}
local BUBBLE_TIME = 3.5
local REPLICATION_WAIT = 0.9
local MAX_DISTANCE = 28
local MAX_PENDING = 6
local MAX_WAIT = 3 * BUBBLE_TIME

type Message = { id: string?, head: BasePart?, line: string, queuedAt: number }
type Display = { message: Message, bubble: BillboardGui?, caption: TextLabel?, endsAt: number }

local pending: { Message } = {}
local active: Display? = nil
local inspectedId: string? = nil
local inspectionCaption: TextLabel? = nil
local running = false
local worker: RBXScriptConnection? = nil

local function getHead(id: string): BasePart?
	local map = Workspace:FindFirstChild("Map")
	local bus = if map then map:FindFirstChild("Bus") else nil
	local passenger = findPassenger(if bus then bus:FindFirstChild("Passengers") else nil, id)
	local head = if passenger then passenger:FindFirstChild("Head") else nil
	return if head and head:IsA("BasePart") then head else nil
end

local function createBubble(head: BasePart, line: string): BillboardGui
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "PassengerSpeech"
	bubble.AutoLocalize = false
	bubble.AlwaysOnTop = true
	bubble.MaxDistance = MAX_DISTANCE
	bubble.StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y / 2 + 0.9, 0)
	bubble.Size = UDim2.fromScale(5.3, 1.3)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(24, 27, 36)
	label.BackgroundTransparency = 0.1
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.fromRGB(255, 239, 207)
	label.TextWrapped = true
	label.TextScaled = true
	label.Font = Enum.Font.GothamMedium
	label.Text = line
	label.Parent = bubble

	local size = Instance.new("UITextSizeConstraint")
	size.MaxTextSize = 22
	size.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	padding.Parent = label
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0.2, 0)
	corners.Parent = label

	bubble.Parent = head
	return bubble
end

local function clearDisplay()
	local display = active
	active = nil
	if not display then return end
	if display.bubble then display.bubble:Destroy() end
	if display.caption then
		display.caption.Visible = false
		display.caption.Text = ""
	end
end

local function update(now: number)
	local display = active
	if display and (now >= display.endsAt or (display.bubble and not display.bubble:IsDescendantOf(Workspace))) then
		clearDisplay()
	end
	for index = #pending, 1, -1 do
		if now - pending[index].queuedAt >= MAX_WAIT then table.remove(pending, index) end
	end
	if active then return end

	local camera = Workspace.CurrentCamera
	for index, message in pending do
		local caption = inspectionCaption
		if caption then
			if message.id ~= inspectedId then continue end
			caption.Text = message.line
			caption.Visible = true
			active = { message = message, caption = caption, endsAt = now + BUBBLE_TIME }
		else
			local head = message.head
			if not head or not head:IsDescendantOf(Workspace) then
				head = if message.id then getHead(message.id) else nil
				message.head = head
			end
			if not head then
				if now - message.queuedAt < REPLICATION_WAIT then break end
				continue
			end
			if not camera or (head.Position - camera.CFrame.Position).Magnitude > MAX_DISTANCE then continue end
			local _, onScreen = camera:WorldToViewportPoint(head.Position)
			if not onScreen then continue end
			active = { message = message, bubble = createBubble(head, message.line), endsAt = now + BUBBLE_TIME }
		end
		table.remove(pending, index)
		break
	end

	if not active and #pending == 0 and worker then
		worker:Disconnect()
		worker = nil
	end
end

local function refresh()
	if not worker then
		local nextUpdate = 0
		worker = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now >= nextUpdate then
				nextUpdate = now + 0.1
				update(now)
			end
		end)
	end
	update(os.clock())
end

function PassengerSpeechController.setInspection(id: string?, caption: TextLabel?)
	if inspectedId == id and inspectionCaption == caption then return end
	inspectedId, inspectionCaption = id, caption
	local display = active
	if display then
		clearDisplay()
		-- Keep a boarding line for after the ticket closes. Keep the selected line for the ticket itself.
		if caption and display.bubble and display.message.id then
			table.insert(pending, 1, display.message)
		end
	end
	refresh()
end

function PassengerSpeechController.showLocal(head: BasePart, key: string): boolean
	if not running or active or #pending > 0 or inspectionCaption or not head:IsDescendantOf(Workspace) then return false end
	local now = os.clock()
	local id = if head.Parent then head.Parent:GetAttribute("PassengerId") else nil
	table.insert(pending, { id = if type(id) == "string" then id else nil, head = head, line = Strings.get(key), queuedAt = now })
	refresh()
	return true
end

function PassengerSpeechController:Start()
	Remotes.Event("RoundState").OnClientEvent:Connect(function(state: string)
		running = state == "Running"
		if not running then
			table.clear(pending)
			clearDisplay()
			inspectedId, inspectionCaption = nil, nil
			refresh()
		end
	end)
	Remotes.Event("PassengerLeft").OnClientEvent:Connect(function(id: string)
		for index = #pending, 1, -1 do
			if pending[index].id == id then table.remove(pending, index) end
		end
		if active and active.message.id == id then clearDisplay() end
		refresh()
	end)
	Remotes.Event("PassengerSpeak").OnClientEvent:Connect(function(id: unknown, key: unknown)
		if not running or type(id) ~= "string" or type(key) ~= "string" or not string.match(key, "^line%.") then return end
		local line = Strings.get(key)
		if line == key then return end

		local message = { id = id, line = line, queuedAt = os.clock() }
		if id == inspectedId then
			clearDisplay()
			table.insert(pending, 1, message)
		else
			table.insert(pending, message)
		end
		if #pending > MAX_PENDING then
			local first = pending[1]
			table.remove(pending, if first.id == inspectedId then 2 else 1)
		end
		refresh()
	end)
end

return PassengerSpeechController
