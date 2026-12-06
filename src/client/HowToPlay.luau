--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = require(Shared:WaitForChild("ArtConfig")).UI
local Strings = require(Shared:WaitForChild("Strings"))
local ModalInput = require(script.Parent.ModalInput)

local HowToPlay = {}
local TUTORIAL_ORDER = 13

local CARDS = {
	{ Key = "roles", Image = "rbxassetid://82301212141634" },
	{ Key = "tools", Image = "rbxassetid://107432987335229" },
	{ Key = "eject", Image = "rbxassetid://75278828974443" },
	{ Key = "night", Image = "rbxassetid://110482539159341" },
}

local function corners(element: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UI.CornerRadius
	corner.Parent = element
end

local function limitText(element: GuiObject, maxSize: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 12
	limit.MaxTextSize = maxSize
	limit.Parent = element
end

local function label(parent: GuiObject, name: string, font: Enum.Font, size: number): TextLabel
	local element = Instance.new("TextLabel")
	element.Name = name
	element.BackgroundTransparency = 1
	element.TextXAlignment = Enum.TextXAlignment.Left
	element.TextColor3 = UI.Text
	element.Font = font
	element.TextScaled, element.TextWrapped = true, true
	limitText(element, size)
	element.Parent = parent
	return element
end

local function button(parent: Frame, name: string, x: number, width: number): TextButton
	local element = Instance.new("TextButton")
	element.Name = name
	element.AnchorPoint = Vector2.new(0, 1)
	element.Position = UDim2.fromScale(x, 0.95)
	element.Size = UDim2.new(width, 0, 0, UI.MinTouchSize.Y)
	element.BorderSizePixel = 0
	element.BackgroundColor3 = UI.Surface
	element.TextColor3 = UI.Text
	element.Font = UI.HeadingFont
	element.TextScaled, element.TextWrapped = true, true
	limitText(element, 19)
	corners(element)
	element.Parent = parent
	return element
end

function HowToPlay.mount(screen: ScreenGui, lobby: Frame): (() -> (), () -> ())
	local lobbyOrder = screen.DisplayOrder
	local backdrop = Instance.new("Frame")
	backdrop.Name = "TutorialBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = UI.Background
	backdrop.BackgroundTransparency = 0.28
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.Parent = screen

	local panel = Instance.new("Frame")
	panel.Name = "Tutorial"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.93, 0.91)
	panel.BackgroundColor3 = UI.Panel
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.Visible = false
	corners(panel)
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(780, 490)
	cap.Parent = panel
	panel.Parent = screen

	local heading = label(panel, "Heading", UI.HeadingFont, 23)
	heading.Position = UDim2.fromScale(0.045, 0.035)
	heading.Size = UDim2.fromScale(0.76, 0.11)
	local progress = label(panel, "CardProgress", UI.HeadingFont, 19)
	progress.Position = UDim2.fromScale(0.81, 0.035)
	progress.Size = UDim2.fromScale(0.145, 0.11)
	progress.TextXAlignment = Enum.TextXAlignment.Right
	progress.TextColor3 = UI.Primary

	local photo = Instance.new("ImageLabel")
	photo.Name = "CardImage"
	photo.BackgroundColor3 = UI.Background
	photo.BorderSizePixel = 0
	photo.ScaleType = Enum.ScaleType.Fit
	corners(photo)
	photo.Parent = panel
	local title = label(panel, "CardTitle", UI.HeadingFont, 27)
	title.TextColor3 = UI.Primary
	local copy = Instance.new("ScrollingFrame")
	copy.BackgroundTransparency = 1
	copy.BorderSizePixel = 0
	copy.CanvasSize = UDim2.fromScale(0, 0)
	copy.AutomaticCanvasSize = Enum.AutomaticSize.Y
	copy.ScrollingDirection = Enum.ScrollingDirection.Y
	copy.ScrollBarThickness = 4
	copy.Parent = panel
	local body = label(copy, "CardText", UI.BodyFont, 18)
	body.Size = UDim2.new(1, -8, 0, 0)
	body.TextScaled = false
	body.TextSize = 16
	body.TextYAlignment = Enum.TextYAlignment.Top
	local function sizeCopy()
		local width = math.max(copy.AbsoluteSize.X - 8, 1)
		local bounds = TextService:GetTextSize(body.Text, body.TextSize, body.Font, Vector2.new(width, math.huge))
		body.Size = UDim2.new(1, -8, 0, math.ceil(bounds.Y) + 4)
	end
	copy:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeCopy)

	local close = button(panel, "CloseTutorial", 0.045, 0.27)
	local back = button(panel, "PreviousCard", 0.36, 0.26)
	local nextCard = button(panel, "NextCard", 0.65, 0.305)
	nextCard.BackgroundColor3, nextCard.TextColor3 = UI.Primary, UI.PrimaryText

	local function layout()
		local wide = panel.AbsoluteSize.X >= panel.AbsoluteSize.Y * 1.2
		photo.Position = UDim2.fromScale(0.045, 0.16)
		photo.Size = if wide then UDim2.new(0.51, 0, 0.79, -60) else UDim2.fromScale(0.91, 0.34)
		title.Position = UDim2.fromScale(if wide then 0.59 else 0.045, if wide then 0.17 else 0.52)
		title.Size = UDim2.fromScale(if wide then 0.365 else 0.91, if wide then 0.23 else 0.12)
		copy.Position = UDim2.fromScale(if wide then 0.59 else 0.045, if wide then 0.41 else 0.64)
		copy.Size = UDim2.new(if wide then 0.365 else 0.91, 0, if wide then 0.54 else 0.31, -54)
	end
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	local index = 1
	local function showCard()
		local card = CARDS[index]
		heading.Text = Strings.get("tutorial.open")
		progress.Text = `{index} / {#CARDS}`
		photo.Image = card.Image
		title.Text = Strings.get(`tutorial.{card.Key}.title`)
		body.Text = Strings.get(`tutorial.{card.Key}.body`)
		sizeCopy()
		copy.CanvasPosition = Vector2.zero
		back.Visible = index > 1
		back.Text = Strings.get("tutorial.back")
		close.Text = Strings.get("ui.close")
		nextCard.Text = Strings.get(if index == #CARDS then "tutorial.done" else "tutorial.next")
	end

	local function open()
		index = 1
		showCard()
		screen.DisplayOrder = TUTORIAL_ORDER
		backdrop.Visible = true
		lobby.Visible, panel.Visible = false, true
	end

	local function hide()
		panel.Visible, lobby.Visible = false, true
		backdrop.Visible = false
		screen.DisplayOrder = lobbyOrder
	end

	ModalInput.bind(panel, close, TUTORIAL_ORDER, hide)
	back.Activated:Connect(function()
		if index <= 1 then return end
		index -= 1
		showCard()
	end)
	nextCard.Activated:Connect(function()
		if index == #CARDS then
			hide()
			return
		end
		index += 1
		showCard()
	end)
	return open, hide
end

return HowToPlay
