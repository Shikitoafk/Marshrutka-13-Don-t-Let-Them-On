--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local ModalInput = require(script.Parent.Parent.ModalInput)
local PassengerSpeech = require(script.Parent.PassengerSpeechController)
local Flashlight = require(script.Flashlight)
local Mirror = require(script.Mirror)
local StudioPreview = require(script.StudioPreview)
local CabinCamera = require(script.CabinCamera)

local ConductorController = {}

local PANEL = Color3.fromRGB(21, 28, 39)
local BUTTON = Color3.fromRGB(52, 66, 84)
local TEXT = Color3.fromRGB(250, 244, 231)
local AMBER = Color3.fromRGB(246, 198, 110)
local PAPER = Color3.fromRGB(240, 221, 175)
local CABIN_REFRESH = 0.1 -- Частота обновления модели салона и подсказок фонаря.
local CAMERA_STEP = "MarshrutkaConductorCabin"

type Target = { model: Model, part: BasePart, id: string, ticket: ProximityPrompt, eject: ProximityPrompt }
type Tool = "Ticket" | "Flashlight"
type TicketData = { Route: string, Date: string, Coin: string? }
local COIN_MARKS = {
	["coin.tenge_100"] = "100",
	["coin.kopeck_1961"] = "1961",
	["coin.blank"] = "",
}

local function constrain(gui: GuiObject, minSize: Vector2, maxSize: Vector2)
	local size = Instance.new("UISizeConstraint")
	size.MinSize = minSize
	size.MaxSize = maxSize
	size.Parent = gui
end

local function corners(gui: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = gui
end

local function limitText(gui: GuiObject, maxSize: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 15
	limit.MaxTextSize = maxSize
	limit.Parent = gui
end

local function button(parent: Instance, name: string, caption: string, position: UDim2, size: UDim2): TextButton
	local gui = Instance.new("TextButton")
	gui.Name = name
	gui.Text = caption
	gui.Position = position
	gui.Size = size
	gui.BorderSizePixel = 0
	gui.BackgroundColor3 = BUTTON
	gui.Font = Enum.Font.GothamBold
	gui.TextColor3 = TEXT
	gui.TextScaled = true
	limitText(gui, 21)
	corners(gui)
	gui.Parent = parent
	return gui
end

local function label(parent: Instance, caption: string, position: UDim2, size: UDim2): TextLabel
	local gui = Instance.new("TextLabel")
	gui.Text = caption
	gui.Position = position
	gui.Size = size
	gui.BackgroundTransparency = 1
	gui.Font = Enum.Font.GothamBold
	gui.TextColor3 = TEXT
	gui.TextScaled = true
	limitText(gui, 23)
	gui.Parent = parent
	return gui
end

local function toolIcon(parent: TextButton, color: Color3, x: number, y: number, width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(width, height)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function shortcut(parent: GuiObject, name: string, key: string, position: UDim2, width: number): TextLabel
	local hint = label(parent, key, position, UDim2.fromOffset(width, 19))
	hint.Name = name
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.BackgroundColor3 = PANEL
	hint.BackgroundTransparency = 0
	hint.BorderSizePixel = 0
	hint.TextScaled = false
	hint.TextSize = 13
	corners(hint)
	return hint
end

local function overlay(screen: ScreenGui, name: string, depth: number, ratio: number, maxSize: Vector2): (Frame, Frame)
	local shade = Instance.new("Frame")
	shade.Name = name
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new()
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.Active = true
	shade.Visible = false
	shade.ZIndex = depth
	shade.Parent = screen

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.9)
	panel.BackgroundColor3 = PANEL
	panel.BorderSizePixel = 0
	constrain(panel, Vector2.zero, maxSize)
	corners(panel)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = ratio
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.Parent = panel
	panel.Parent = shade
	return shade, panel
end

local function makePrompt(parent: BasePart, caption: string, key: Enum.KeyCode, gamepadKey: Enum.KeyCode, y: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.AutoLocalize = false
	prompt.ActionText = caption
	prompt.ObjectText = Strings.get("conductor.passenger")
	prompt.MaxActivationDistance = Config.INSPECT_RANGE
	prompt.KeyboardKeyCode = key
	prompt.GamepadKeyCode = gamepadKey
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.UIOffset = Vector2.new(0, y)
	prompt.ClickablePrompt = true
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Enabled = false
	prompt.Parent = parent
	return prompt
end

local function getBus(): Model?
	local map = Workspace:FindFirstChild("Map")
	local bus = if map then map:FindFirstChild("Bus") else nil
	return if bus and bus:IsA("Model") then bus else nil
end

local function getRoot(model: Model?): BasePart?
	if not model then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else model.PrimaryPart
end

local function getPromptPart(model: Model): BasePart?
	for _, name in { "UpperTorso", "Head", "Torso" } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local dispatcher: any = nil
function ConductorController:Init(controllers: { [string]: any })
	dispatcher = controllers.DispatcherController
end

function ConductorController:Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.AutoLocalize = false
	screen.Name = "ConductorTools"
	screen.DisplayOrder = 3
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.Enabled = false
	screen.Parent = playerGui

	local toolbar = Instance.new("Frame")
	toolbar.AnchorPoint = Vector2.new(1, 1)
	toolbar.Position = UDim2.fromScale(0.97, 0.77)
	toolbar.Size = UDim2.fromScale(0.32, 0.15)
	toolbar.BackgroundTransparency = 1
	constrain(toolbar, Vector2.new(114, 52), Vector2.new(146, 66))
	toolbar.Parent = screen
	local mirrorButton = button(toolbar, "OpenMirror", "", UDim2.fromScale(0, 0), UDim2.fromScale(0.46, 1))
	local lightButton = button(toolbar, "Flashlight", "", UDim2.fromScale(0.54, 0), UDim2.fromScale(0.46, 1))
	local doorButton = button(toolbar, "ConductorDoors", Strings.get("driver.doors"), UDim2.fromScale(0.54, -1.13), UDim2.fromScale(0.46, 1))
	doorButton.Visible = false
	for _, control in { mirrorButton, lightButton, doorButton } do
		local corner = control:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = control
	end
	local glass = toolIcon(mirrorButton, TEXT, 0.22, 0.3, 0.56, 0.32)
	corners(glass)
	local reflection = toolIcon(mirrorButton, BUTTON, 0.32, 0.36, 0.28, 0.055)
	reflection.Rotation = -15
	toolIcon(mirrorButton, TEXT, 0.47, 0.59, 0.06, 0.11)
	local lightLens = toolIcon(lightButton, TEXT, 0.32, 0.21, 0.36, 0.13)
	local lightGrip = toolIcon(lightButton, TEXT, 0.42, 0.34, 0.16, 0.24)
	local batteryLabel = label(lightButton, "", UDim2.fromScale(0.11, 0.61), UDim2.fromScale(0.78, 0.29))

	local mirrorHint = shortcut(mirrorButton, "MirrorShortcut", "M", UDim2.fromScale(0.5, 1), 24)
	local lightHint = shortcut(lightButton, "FlashlightShortcut", "F", UDim2.fromScale(0.5, 1), 24)
	local cursorHint = shortcut(toolbar, "CursorShortcut", "Alt  ↖", UDim2.new(0, -29, 0.35, 0), 48)
	local releaseToolbarCursor: (() -> ())? = nil
	local function updateShortcutHints()
		local desktop = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		mirrorHint.Visible, lightHint.Visible = desktop, desktop
		cursorHint.Visible = desktop and (releaseToolbarCursor ~= nil or UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default)
	end
	local function releaseCursor()
		local release = releaseToolbarCursor
		releaseToolbarCursor = nil
		if release then release() end
		updateShortcutHints()
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then releaseCursor() end
		updateShortcutHints()
	end)
	UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(updateShortcutHints)
	UserInputService.WindowFocusReleased:Connect(releaseCursor)
	updateShortcutHints()

	local mirrorShade, mirrorPanel = overlay(screen, "CabinMirror", 2, 1.65, Vector2.new(610, 370))
	label(mirrorPanel, Strings.get("conductor.rearview"), UDim2.fromScale(0.05, 0.03), UDim2.fromScale(0.9, 0.13))
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Cabin"
	viewport.Position = UDim2.fromScale(0.045, 0.18)
	viewport.Size = UDim2.fromScale(0.91, 0.52)
	viewport.BackgroundColor3 = Color3.fromRGB(9, 15, 24)
	viewport.BorderSizePixel = 0
	corners(viewport)
	viewport.Parent = mirrorPanel
	local missingCabin = label(mirrorPanel, Strings.get("conductor.cabin_unavailable"), viewport.Position, viewport.Size)
	missingCabin.ZIndex = 2
	local mirrorClose = button(mirrorPanel, "CloseMirror", Strings.get("ui.close"), UDim2.fromScale(0.045, 0.96), UDim2.fromScale(0.91, 0.23))
	mirrorClose.AnchorPoint = Vector2.new(0, 1)
	constrain(mirrorClose, Vector2.new(0, 48), Vector2.new(math.huge, math.huge))

	local dialog, dialogPanel = overlay(screen, "PassengerDialog", 3, 1.4, Vector2.new(425, 302))
	local dialogTitle = label(dialogPanel, "", UDim2.fromScale(0.06, 0.075), UDim2.fromScale(0.88, 0.22))
	local dialogBody = label(dialogPanel, "", UDim2.fromScale(0.06, 0.31), UDim2.fromScale(0.88, 0.33))
	dialogBody.TextWrapped = true
	local coin = label(dialogPanel, "", UDim2.fromScale(0.72, 0.22), UDim2.fromScale(0.18, 0.22))
	coin.BackgroundTransparency = 0
	coin.BackgroundColor3 = Color3.fromRGB(178, 134, 58)
	coin.TextColor3 = PANEL
	coin.Visible = false
	local coinCorner = Instance.new("UICorner")
	coinCorner.CornerRadius = UDim.new(0.5, 0)
	coinCorner.Parent = coin
	local coinAspect = Instance.new("UIAspectRatioConstraint")
	coinAspect.AspectRatio = 1
	coinAspect.Parent = coin
	local coinCaption = label(dialogPanel, "", UDim2.fromScale(0.6, 0.41), UDim2.fromScale(0.36, 0.13))
	coinCaption.TextColor3 = PANEL
	coinCaption.TextWrapped = true
	coinCaption.Visible = false
	local ticketSpeech = label(dialogPanel, "", UDim2.fromScale(0.06, 0.55), UDim2.fromScale(0.88, 0.14))
	ticketSpeech.Name = "TicketSpeech"
	ticketSpeech.TextColor3 = PANEL
	ticketSpeech.Font = Enum.Font.GothamMedium
	ticketSpeech.TextWrapped = true
	ticketSpeech.Visible = false
	local dialogClose = button(dialogPanel, "CloseDialog", Strings.get("ui.close"), UDim2.fromScale(0.055, 0.94), UDim2.fromScale(0.89, 0.23))
	local confirm = button(dialogPanel, "ConfirmEject", Strings.get("conductor.eject"), UDim2.fromScale(0.52, 0.94), UDim2.fromScale(0.425, 0.23))
	confirm.BackgroundColor3 = Color3.fromRGB(116, 49, 47)
	for _, control in { dialogClose, confirm } do
		control.AnchorPoint = Vector2.new(0, 1)
		constrain(control, Vector2.new(0, 48), Vector2.new(math.huge, math.huge))
	end

	local mirror = Mirror.new(viewport)
	local previewMode = RunService:IsStudio() and Workspace:GetAttribute("StudioHudLobbyPreview") == true
	local flashlight = Flashlight.new(previewMode)
	local previewBus: Model? = nil
	local roundState = "Lobby"
	local role: string? = nil
	local isGhost = false
	local battery = Config.FLASHLIGHT_BATTERY
	local lightOn = false
	local busStopped, doorsOpen = false, false
	local waitingStop: number? = nil
	local waitingZone: BasePart? = nil
	local tickConnection: RBXScriptConnection? = nil
	local targets: { [Model]: Target } = {}
	local seenByFlashlight: { [Model]: boolean } = {}
	local nextInspectAt = 0
	local queuedTicket: Target? = nil
	local pendingTicket: Target? = nil
	local dialogTarget: Target? = nil
	local requestInspect: (string, Tool) -> ()
	local requestEject: (string) -> ()
	local requestDoors: ((boolean) -> ())? = nil

	local function currentBus(): Model?
		if not previewMode then
			return getBus()
		end
		local root = getRoot(player.Character)
		if not previewBus and screen.Enabled and root then
			previewBus = StudioPreview.create(root.CFrame)
		end
		return previewBus
	end

	local function isCurrent(target: Target): boolean
		local bus = currentBus()
		local folder = if bus then bus:FindFirstChild("Passengers") else nil
		return screen.Enabled and folder ~= nil
			and target.model.Parent == folder
			and target.part:IsDescendantOf(target.model)
			and target.model:GetAttribute("PassengerId") == target.id
	end

	local function updateDoorButton(bus: Model?)
		local front = if bus then bus:FindFirstChild("DoorFront") else nil
		local character = player.Character
		local root = getRoot(character)
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not screen.Enabled or not busStopped or not bus or not root or not front or not front:IsA("PVInstance")
			or not humanoid or humanoid.Health <= 0
		then
			doorButton.Visible = false
			return
		end
		local driverId = bus:GetAttribute("DriverUserId")
		local driverSeat = bus:FindFirstChild("DriverSeat")
		local autopilot = if type(driverId) == "number" then driverId == 0
			else driverSeat ~= nil and driverSeat:FindFirstChild("SeatWeld") == nil
		doorButton.Visible = autopilot and (root.Position - front:GetPivot().Position).Magnitude <= Config.INSPECT_RANGE
			and not mirrorShade.Visible and not dialog.Visible
		doorButton.BackgroundColor3 = if doorsOpen then AMBER else BUTTON
		doorButton.TextColor3 = if doorsOpen then PANEL else TEXT
	end

	local function canReach(target: Target): boolean
		local root = getRoot(player.Character)
		local passengerRoot = getRoot(target.model) or target.part
		return isCurrent(target) and root ~= nil and (passengerRoot.Position - root.Position).Magnitude <= Config.INSPECT_RANGE
	end

	local function updatePromptVisibility()
		local visible = screen.Enabled and not mirrorShade.Visible and not dialog.Visible
		for _, target in targets do
			target.ticket.Enabled = visible
			target.eject.Enabled = visible
		end
	end

	local function updateLightButton()
		local text = tostring(math.ceil(battery))
		if batteryLabel.Text ~= text then
			batteryLabel.Text = text
		end
	end

	local function setLight(enabled: boolean)
		lightOn = enabled and battery > 0
		flashlight.setEnabled(lightOn)
		if lightOn and dispatcher then dispatcher:Action("light") end
		table.clear(seenByFlashlight)
		lightButton.BackgroundColor3 = if lightOn then AMBER else BUTTON
		local color = if lightOn then PANEL else TEXT
		lightLens.BackgroundColor3 = color
		lightGrip.BackgroundColor3 = color
		batteryLabel.TextColor3 = color
		updateLightButton()
	end

	local function setMirror(open: boolean)
		mirrorShade.Visible = open
		if open then
			missingCabin.Visible = not mirror.update(currentBus())
			if not missingCabin.Visible and dispatcher then dispatcher:Action("mirror") end
		else
			mirror.clear()
		end
		updatePromptVisibility()
	end

	local function closeDialog()
		dialogTarget = nil
		dialog.Visible = false
		PassengerSpeech.setInspection(nil, nil)
		updatePromptVisibility()
	end

	local function showTicket(id: string, tool: string, data: TicketData)
		local target = pendingTicket
		if tool ~= "Ticket" or not target or target.id ~= id then
			return
		end
		pendingTicket = nil
		if not canReach(target) or dialog.Visible or mirrorShade.Visible then
			return
		end
		if type(data) ~= "table" or type(data.Route) ~= "string" or type(data.Date) ~= "string" then
			return
		end
		dialogTarget = target
		dialogPanel.BackgroundColor3 = PAPER
		dialogTitle.TextColor3 = PANEL
		dialogTitle.Text = Strings.get("conductor.ticket")
		dialogTitle.Position = UDim2.fromScale(0.06, 0.035)
		dialogTitle.Size = UDim2.fromScale(0.88, 0.17)
		dialogBody.TextColor3 = PANEL
		dialogBody.Text = Strings.get("conductor.ticket_details", { route = data.Route, date = data.Date })
		local coinKey = data.Coin
		local mark = if type(coinKey) == "string" then COIN_MARKS[coinKey] else nil
		coin.Visible = mark ~= nil
		coinCaption.Visible = coin.Visible
		coin.Text = mark or ""
		if coinKey and mark ~= nil then
			coin.BackgroundColor3 = if coinKey == "coin.tenge_100" then Color3.fromRGB(193, 158, 81) else Color3.fromRGB(159, 150, 128)
			coinCaption.Text = Strings.get(coinKey)
		end
		dialogBody.Position = UDim2.fromScale(0.06, 0.21)
		dialogBody.Size = UDim2.fromScale(if coin.Visible then 0.53 else 0.88, 0.31)
		dialogClose.Text = Strings.get("ui.close")
		dialogClose.Size = UDim2.fromScale(0.89, 0.23)
		if dispatcher then dispatcher:Action("ticket") end
		confirm.Visible = false
		dialog.Visible = true
		PassengerSpeech.setInspection(id, ticketSpeech)
		updatePromptVisibility()
	end

	local function showEject(target: Target)
		queuedTicket = nil
		pendingTicket = nil
		dialogTarget = target
		dialogPanel.BackgroundColor3 = PANEL
		dialogTitle.TextColor3 = TEXT
		dialogTitle.Text = Strings.get("conductor.eject_title")
		dialogTitle.Position = UDim2.fromScale(0.06, 0.075)
		dialogTitle.Size = UDim2.fromScale(0.88, 0.22)
		dialogBody.TextColor3 = TEXT
		dialogBody.Text = Strings.get("conductor.eject_confirm")
		dialogBody.Position = UDim2.fromScale(0.06, 0.31)
		dialogBody.Size = UDim2.fromScale(0.88, 0.33)
		coin.Visible, coinCaption.Visible = false, false
		dialogClose.Text = Strings.get("ui.cancel")
		dialogClose.Size = UDim2.fromScale(0.425, 0.23)
		confirm.Visible = true
		dialog.Visible = true
		updatePromptVisibility()
	end

	local function sendQueuedTicket(now: number)
		local target = queuedTicket
		if not target then
			return
		end
		if not canReach(target) then
			queuedTicket = nil
		elseif now >= nextInspectAt then
			queuedTicket = nil
			pendingTicket = target
			nextInspectAt = now + Config.INSPECT_COOLDOWN
			requestInspect(target.id, "Ticket")
		end
	end

	local function removeTarget(target: Target)
		target.ticket:Destroy()
		target.eject:Destroy()
		targets[target.model] = nil
		seenByFlashlight[target.model] = nil
		if target == dialogTarget then
			closeDialog()
		end
		if target == queuedTicket then
			queuedTicket = nil
		end
		if target == pendingTicket then
			pendingTicket = nil
		end
	end

	local function refreshTargets(bus: Model?): { Model }
		local folder = if bus then bus:FindFirstChild("Passengers") else nil
		for model, target in targets do
			if not folder or model.Parent ~= folder or not target.part:IsDescendantOf(model) or model:GetAttribute("PassengerId") ~= target.id then
				removeTarget(target)
			end
		end

		local models: { Model } = {}
		if not folder then
			return models
		end
		for _, model in folder:GetChildren() do
			if not model:IsA("Model") then
				continue
			end
			local id = model:GetAttribute("PassengerId")
			local part = getPromptPart(model)
			if type(id) ~= "string" or id == "" or not part then
				continue
			end
			table.insert(models, model)
			if not targets[model] then
				local ticketPrompt = makePrompt(part, Strings.get("conductor.inspect"), Enum.KeyCode.E, Enum.KeyCode.ButtonX, -37)
				local ejectPrompt = makePrompt(part, Strings.get("conductor.eject"), Enum.KeyCode.R, Enum.KeyCode.ButtonY, 37)
				local target = { model = model, id = id, part = part, ticket = ticketPrompt, eject = ejectPrompt }
				targets[model] = target
				ticketPrompt.Triggered:Connect(function(triggeringPlayer)
					if triggeringPlayer == player and ticketPrompt.Enabled and canReach(target) then
						pendingTicket = nil
						queuedTicket = target
						sendQueuedTicket(os.clock())
					end
				end)
				ejectPrompt.Triggered:Connect(function(triggeringPlayer)
					if triggeringPlayer == player and ejectPrompt.Enabled and canReach(target) then
						showEject(target)
					end
				end)
			end
		end
		updatePromptVisibility()
		return models
	end

	local function refreshCabin()
		local bus = currentBus()
		local models = refreshTargets(bus)
		if dialogTarget and not canReach(dialogTarget) then
			closeDialog()
		end
		updateDoorButton(bus)
		if not previewMode then
			local tool = Flashlight.find(player.Character)
			local held = tool or Flashlight.find(player:FindFirstChildOfClass("Backpack"))
			local charge = if held then held:GetAttribute("Battery") else nil
			battery = if type(charge) == "number" then charge else Config.FLASHLIGHT_BATTERY
			local lampOn = flashlight.isOn(tool)
			if lampOn ~= lightOn then
				setLight(lampOn)
			else
				updateLightButton()
			end
		end
		if mirrorShade.Visible then
			missingCabin.Visible = not mirror.update(bus)
		end

		local now = os.clock()
		sendQueuedTicket(now)
		if lightOn then
			-- Late runners can show a flashlight clue before boarding.
			-- Only models in Bus.Passengers have targets for inspection or ejection.
			if doorsOpen and waitingStop then
				local map = Workspace:FindFirstChild("Map")
				local stops = if map then map:FindFirstChild("Stops") else nil
				if stops and (not waitingZone or waitingZone.Parent ~= stops) then
					waitingZone = nil
					for _, zone in stops:GetChildren() do
						if zone:IsA("BasePart") and zone:GetAttribute("StopIndex") == waitingStop then
							waitingZone = zone
							break
						end
					end
				end
				if waitingZone and waitingZone.Parent == stops then
					for _, model in waitingZone:GetChildren() do
						if model:IsA("Model") and type(model:GetAttribute("PassengerId")) == "string" then
							table.insert(models, model)
						end
					end
				end
			end
			for _, model in flashlight.update(models) do
				local target = targets[model]
				if target and not seenByFlashlight[model] and now >= nextInspectAt and canReach(target) then
					seenByFlashlight[model] = true
					nextInspectAt = now + Config.INSPECT_COOLDOWN
					requestInspect(target.id, "Flashlight")
					break
				end
			end
		end
	end

	local function updateTools()
		local enabled = role == "Conductor" and roundState == "Running" and not isGhost
		if screen.Enabled == enabled then
			return
		end
		screen.Enabled = enabled
		if enabled then
			if not previewMode then
				RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 1, function()
					local character = player.Character
					CabinCamera.keepInside(Workspace.CurrentCamera, getBus(), character, getRoot(character))
				end)
			end
			flashlight.setActive(true, player)
			refreshCabin()
			local elapsed = 0
			tickConnection = RunService.Heartbeat:Connect(function(dt)
				if previewMode and lightOn then
					battery = math.max(0, battery - dt)
					if battery == 0 then
						setLight(false)
					else
						updateLightButton()
					end
				end
				elapsed += dt
				if elapsed >= CABIN_REFRESH then
					elapsed %= CABIN_REFRESH
					refreshCabin()
				end
			end)
		else
			RunService:UnbindFromRenderStep(CAMERA_STEP)
			if tickConnection then
				tickConnection:Disconnect()
				tickConnection = nil
			end
			queuedTicket = nil
			pendingTicket = nil
			releaseCursor()
			closeDialog()
			setMirror(false)
			setLight(false)
			flashlight.setActive(false, player)
			doorButton.Visible = false
			for _, target in targets do
				removeTarget(target)
			end
			if previewBus then
				previewBus:Destroy()
				previewBus = nil
			end
		end
	end

	local function applyRoundState(state: string)
		if state ~= roundState and (state == "Lobby" or state == "Results") then
			role = nil
			isGhost = false
			battery = Config.FLASHLIGHT_BATTERY
			busStopped, doorsOpen = false, false
			waitingStop, waitingZone = nil, nil
			nextInspectAt = 0
			updateLightButton()
		end
		roundState = state
		updateTools()
	end

	local function toggleMirror()
		if not screen.Enabled or dialog.Visible or ModalInput.isOpen(mirrorShade) then return end
		queuedTicket = nil
		pendingTicket = nil
		setMirror(not mirrorShade.Visible)
	end
	mirrorButton.Activated:Connect(toggleMirror)
	ModalInput.bind(mirrorShade, mirrorClose, screen.DisplayOrder, function()
		setMirror(false)
	end)
	doorButton.Activated:Connect(function()
		updateDoorButton(currentBus())
		local request = requestDoors
		if doorButton.Visible and request then request(not doorsOpen) end
	end)
	local function toggleLight()
		if screen.Enabled and not dialog.Visible and not mirrorShade.Visible and not ModalInput.isOpen() then
			if previewMode then
				setLight(not lightOn)
				return
			end
			local equipped = Flashlight.find(player.Character)
			if not equipped then
				local tool = Flashlight.find(player:FindFirstChildOfClass("Backpack"))
				local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
				if tool and humanoid then
					humanoid:EquipTool(tool)
					equipped = Flashlight.find(player.Character)
				end
			end
			if equipped then setLight(flashlight.toggle(equipped)) end
		end
	end
	lightButton.Activated:Connect(toggleLight)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.Keyboard or not screen.Enabled
			or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return end
		if input.KeyCode == Enum.KeyCode.M then
			toggleMirror()
		elseif input.KeyCode == Enum.KeyCode.F then
			toggleLight()
		elseif input.KeyCode == Enum.KeyCode.LeftAlt and not releaseToolbarCursor and not ModalInput.isOpen()
			and UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
			releaseToolbarCursor = ModalInput.acquireCursor()
			updateShortcutHints()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftAlt then releaseCursor() end
	end)
	ModalInput.bind(dialog, dialogClose, screen.DisplayOrder, closeDialog)
	confirm.Activated:Connect(function()
		local target = dialogTarget
		closeDialog()
		if target and canReach(target) then
			if dispatcher then dispatcher:Action("eject", target.id) end
			requestEject(target.id)
		end
	end)
	player.CharacterRemoving:Connect(function()
		releaseCursor()
		queuedTicket = nil
		pendingTicket = nil
		closeDialog()
		setMirror(false)
		setLight(false)
	end)
	updateLightButton()

	if previewMode then
		requestInspect = function(id, tool)
			if tool == "Ticket" then
				showTicket(id, tool, StudioPreview.ticket(id))
			end
		end
		requestEject = function(id)
			local bus = currentBus()
			local folder = if bus then bus:FindFirstChild("Passengers") else nil
			local model = if folder then folder:FindFirstChild(id) else nil
			if model then
				model:Destroy()
			end
		end
		local previewEvent = playerGui:WaitForChild("StudioRoundPreview") :: BindableEvent
		previewEvent.Event:Connect(function(state: string)
			if state == "Running" then
				role = "Conductor"
			end
			applyRoundState(state)
		end)
		return
	end

	local inspectRemote = Remotes.Event("InspectPassenger")
	local ejectRemote = Remotes.Event("EjectPassenger")
	local doorsRemote = Remotes.Event("DoorsRequest")
	requestInspect = function(id, tool)
		inspectRemote:FireServer(id, tool)
	end
	requestEject = function(id)
		ejectRemote:FireServer(id)
	end
	requestDoors = function(open)
		doorsRemote:FireServer(open)
	end
	Remotes.Event("StopChanged").OnClientEvent:Connect(function(index: number, _name: string, phase: string)
		waitingStop = if phase == "AtStop" then index else nil
		waitingZone = nil
	end)
	Remotes.Event("BusState").OnClientEvent:Connect(function(speed: number, _health: number, open: boolean)
		busStopped, doorsOpen = math.abs(speed) < 1, open
		if screen.Enabled then updateDoorButton(currentBus()) end
	end)
	Remotes.Event("InspectResult").OnClientEvent:Connect(showTicket)
	Remotes.Event("RoleAssigned").OnClientEvent:Connect(function(assignedRole: string)
		role = assignedRole
		updateTools()
	end)
	Remotes.Event("GhostState").OnClientEvent:Connect(function(ghost: boolean)
		isGhost = ghost == true
		updateTools()
	end)
	Remotes.Event("RoundState").OnClientEvent:Connect(applyRoundState)
end

return ConductorController
