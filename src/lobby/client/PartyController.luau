--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtUI = require(Shared:WaitForChild("ArtConfig")).UI
local Config = require(Shared:WaitForChild("Config"))
local Nights = require(Shared:WaitForChild("Nights"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))

type PartyState = { Bus: number, Host: number, Members: { number }, Night: number, Open: boolean, StartsAt: number? }

local PartyController = {}

local function round(gui: GuiObject)
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0, 8)
	corners.Parent = gui
end

local function limitText(gui: GuiObject, maximum: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maximum
	limit.MinTextSize = 14
	limit.Parent = gui
end

local function label(parent: Instance, name: string, y: number, height: number, order: number, maximum: number): TextLabel
	local gui = Instance.new("TextLabel")
	gui.Name = name
	gui.LayoutOrder = order
	gui.Size = UDim2.new(0.96, 0, 0, height)
	gui.Position = UDim2.fromOffset(0, y)
	gui.BackgroundTransparency = 1
	gui.TextScaled = true
	gui.TextTruncate = Enum.TextTruncate.AtEnd
	gui.TextColor3 = ArtUI.Text
	gui.Font = ArtUI.BodyFont
	limitText(gui, maximum)
	gui.Parent = parent
	return gui
end

local function button(parent: Instance, name: string, x: number, width: number): TextButton
	local gui = Instance.new("TextButton")
	gui.Name = name
	gui.Position = UDim2.fromScale(x, 0)
	gui.Size = UDim2.new(width, 0, 0, 48)
	gui.BackgroundColor3 = ArtUI.Surface
	gui.BorderSizePixel = 0
	gui.TextScaled = true
	gui.TextWrapped = true
	gui.TextColor3 = ArtUI.Text
	gui.Font = ArtUI.BodyFont
	limitText(gui, 18)
	round(gui)
	gui.Parent = parent
	return gui
end

local function setButton(gui: TextButton, enabled: boolean, selected: boolean?)
	gui.Interactable = enabled
	gui.AutoButtonColor = enabled
	gui.BackgroundColor3 = if selected then ArtUI.Primary else ArtUI.Surface
	gui.TextColor3 = if selected then ArtUI.Panel else if enabled then ArtUI.Text else ArtUI.MutedText
end

function PartyController:Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local partyAction = Remotes.Event("PartyAction")
	local nightSelect = Remotes.Event("NightSelect")

	local screen = Instance.new("ScreenGui")
	screen.Name = "DepotParty"
	screen.AutoLocalize = false
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.DisplayOrder = 5
	screen.Enabled = false
	screen.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.92)
	panel.BackgroundColor3 = ArtUI.Panel
	panel.BorderSizePixel = 0
	panel.Active = true
	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize = Vector2.new(460, 408)
	bounds.Parent = panel
	round(panel)
	panel.Parent = screen

	local title = label(panel, "Company", 3, 28, 0, 23)
	local countdown = label(panel, "Countdown", 30, 24, 0, 18)
	countdown.TextColor3 = ArtUI.Primary

	local body = Instance.new("ScrollingFrame")
	body.Name = "PartyDetails"
	body.Position = UDim2.new(0.04, 0, 0, 56)
	body.Size = UDim2.new(0.92, 0, 1, -114)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.CanvasSize = UDim2.fromScale(0, 0)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollBarThickness = 4
	body.Parent = panel
	local stack = Instance.new("UIListLayout")
	stack.Padding = UDim.new(0, 4)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.Parent = body

	local night = label(body, "Night", 0, 24, 0, 17)
	local choices = Instance.new("Frame")
	choices.Name = "NightPicker"
	choices.LayoutOrder = 1
	choices.Size = UDim2.new(0.98, -6, 0, 48)
	choices.BackgroundTransparency = 1
	choices.Parent = body
	local nightButtons: { TextButton } = {}
	for index in Nights do
		local control = button(choices, "Night" .. index, (index - 1) / #Nights, 0.92 / #Nights)
		control.Text = tostring(index)
		control.Activated:Connect(function()
			nightSelect:FireServer(index)
		end)
		nightButtons[index] = control
	end

	local access = button(body, "Access", 0, 0.96)
	access.LayoutOrder = 2
	local roster = label(body, "Roster", 0, 22, 3, 16)
	roster.TextColor3 = ArtUI.MutedText
	local rows: { TextLabel } = {}
	for index = 1, Config.MAX_PLAYERS_PER_BUS do
		local member = label(body, "Member" .. index, 0, 26, 3 + index, 17)
		member.TextXAlignment = Enum.TextXAlignment.Left
		rows[index] = member
	end

	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.Position = UDim2.new(0.04, 0, 1, -54)
	actions.Size = UDim2.new(0.92, 0, 0, 48)
	actions.BackgroundTransparency = 1
	actions.Parent = panel
	local leave = button(actions, "Leave", 0, 0.42)
	leave.Text = Strings.get("party.leave")
	local start = button(actions, "StartOrCancel", 0.45, 0.55)

	local state: PartyState? = nil
	local ticking: RBXScriptConnection? = nil
	local lastSeconds: number? = nil

	local function updateCountdown()
		local current = state
		local deadline = if current then current.StartsAt else nil
		local seconds = if deadline then math.max(0, math.ceil(deadline - Workspace:GetServerTimeNow())) else nil
		if lastSeconds == seconds then return end
		lastSeconds = seconds
		local canStartOrCancel = seconds ~= 0 and current ~= nil and current.Host == player.UserId
		setButton(start, canStartOrCancel, canStartOrCancel)
		setButton(leave, seconds ~= 0)
		countdown.Text = if not seconds then Strings.get("lobby.waiting_players")
			elseif seconds == 0 then Strings.get("lobby.departing")
			else Strings.get("lobby.countdown", { seconds = seconds })
	end

	local function render()
		local current = state
		if not current then return end
		local host = current.Host == player.UserId
		local available = player:GetAttribute("UnlockedNight")
		local unlocked = if RunService:IsStudio() and Workspace:GetAttribute("StudioAllNights") == true then #Nights
			elseif type(available) == "number" then math.max(available, current.Night)
			else current.Night
		local switching = current.StartsAt ~= nil
		title.Text = Strings.get("party.title", { bus = current.Bus })
		local selected = Nights[current.Night]
		night.Text = Strings.get("night.card", { number = current.Night, name = Strings.get(selected.NameKey) })
		choices.Visible = host
		for index, control in nightButtons do
			setButton(control, host and not switching and index <= unlocked, index == current.Night)
		end
		access.Text = Strings.get(if current.Open then "party.open" else "party.friends")
		setButton(access, host and not switching)
		roster.Text = Strings.get("party.members", { count = #current.Members, limit = Config.MAX_PLAYERS_PER_BUS })
		for index, row in rows do
			local userId = current.Members[index]
			row.Visible = userId ~= nil
			if userId then
				local member = Players:GetPlayerByUserId(userId)
				local name = if member then member.DisplayName else tostring(userId)
				row.Text = if userId == current.Host then Strings.get("party.host", { name = name }) else name
				row.TextColor3 = if userId == current.Host then ArtUI.Primary else ArtUI.Text
			end
		end
		start.Visible = host
		start.Text = Strings.get(if switching then "party.cancel" else "party.start")
		leave.Size = UDim2.new(if host then 0.42 else 1, 0, 0, 48)
	end

	access.Activated:Connect(function()
		if state then partyAction:FireServer(if state.Open then "Close" else "Open") end
	end)
	leave.Activated:Connect(function()
		partyAction:FireServer("Leave")
	end)
	start.Activated:Connect(function()
		if state then partyAction:FireServer(if state.StartsAt then "Cancel" else "Start") end
	end)

	player:GetAttributeChangedSignal("UnlockedNight"):Connect(render)
	Players.PlayerAdded:Connect(render)
	Remotes.Event("PartyState").OnClientEvent:Connect(function(nextState: PartyState?)
		if nextState and not state then
			body.CanvasPosition = Vector2.zero
		end
		state = nextState
		screen.Enabled = state ~= nil
		render()
		lastSeconds = -1
		updateCountdown()
		local running = nextState and nextState.StartsAt ~= nil
		if running and not ticking then
			ticking = RunService.Heartbeat:Connect(updateCountdown)
		elseif not running and ticking then
			ticking:Disconnect()
			ticking = nil
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt)
		local depot = Workspace:FindFirstChild("Depot")
		local buses = depot and depot:FindFirstChild("Buses")
		if prompt.Name == "Board" and buses and prompt:IsDescendantOf(buses) then
			prompt.ActionText = Strings.get("party.board")
		end
	end)
end

return PartyController
