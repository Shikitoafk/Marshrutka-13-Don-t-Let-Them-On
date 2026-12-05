--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArtConfig")).UI

local Style = { UI = UI }

function Style.surface(frame: GuiObject, color: Color3)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UI.CornerRadius
	corner.Parent = frame
end

function Style.label(parent: Instance, text: string, size: number, heading: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = UI.Text
	label.Font = if heading then UI.HeadingFont else UI.BodyFont
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

function Style.button(parent: Instance, text: string): TextButton
	local button = Instance.new("TextButton")
	Style.surface(button, UI.Surface)
	button.Text = text
	button.TextColor3 = UI.Text
	button.Font = UI.HeadingFont
	button.TextScaled = true
	button.TextWrapped = true
	local size = Instance.new("UITextSizeConstraint")
	size.MinTextSize, size.MaxTextSize = 12, 18
	size.Parent = button
	button.Parent = parent
	return button
end

function Style.scroll(parent: Frame, top: number): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.Position = UDim2.new(0, 0, 0, top)
	list.Size = UDim2.new(1, 0, 1, -top)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.fromScale(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = UI.Border
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = parent
	return list
end

return Style
