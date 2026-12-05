--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Strings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Strings"))
local ModalInput = require(script.Parent.ModalInput)
local Style = require(script.Style)
local UI = Style.UI

local DepotPages = {}
local Updates = require(script.Updates)
local PAGES = { require(script.Journal), require(script.Daily), require(script.Quests), Updates }
local DISPLAY_ORDER = 13

function DepotPages.mount(screen: ScreenGui, lobby: Frame): ((string?) -> (), () -> ())
	local lobbyOrder = screen.DisplayOrder
	local shade = Instance.new("Frame")
	shade.Name = "DepotPages"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = UI.Background
	shade.BackgroundTransparency = 0.23
	shade.BorderSizePixel = 0
	shade.Active = true
	shade.Visible = false
	shade.Parent = screen

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(0.94, 0.93)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	Style.surface(panel, UI.Panel)
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(760, 520)
	cap.Parent = panel
	panel.Parent = shade

	local touch = UI.MinTouchSize.Y
	local heading = Style.label(panel, "", 21, true)
	heading.Position = UDim2.fromOffset(12, 8)
	heading.Size = UDim2.new(1, -130, 0, touch)
	local close = Style.button(panel, Strings.get("ui.close"))
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 8)
	close.Size = UDim2.fromOffset(108, touch)

	local current: Frame? = nil
	local navigation: { TextButton } = {}
	local pagesY = 8 + touch + 8 + (if #PAGES > 1 then touch + 8 else 0)
	local function show(index: number)
		if current then current:Destroy() end
		local page = PAGES[index]
		heading.Text = Strings.get(page.Title)
		for i, button in navigation do
			button.BackgroundColor3 = if i == index then UI.Primary else UI.Surface
			button.TextColor3 = if i == index then UI.PrimaryText else UI.Text
		end
		local body = Instance.new("Frame")
		body.Name = page.Id
		body.BackgroundTransparency = 1
		body.Position = UDim2.fromOffset(12, pagesY)
		body.Size = UDim2.new(1, -24, 1, -(pagesY + 10))
		body.Parent = panel
		current = body
		page.mount(body)
	end
	if #PAGES > 1 then
		for index, page in PAGES do
			local button = Style.button(panel, Strings.get(page.Title))
			button.Name = page.Id .. "Tab"
			button.Size = UDim2.new(1 / #PAGES, -8, 0, touch)
			button.Position = UDim2.new((index - 1) / #PAGES, 6, 0, 8 + touch + 8)
			button.Activated:Connect(function() show(index) end)
			table.insert(navigation, button)
		end
	end

	local function open(pageId: string?)
		if not lobby.Visible then return end
		lobby.Visible = false
		screen.DisplayOrder = DISPLAY_ORDER
		shade.Visible = true
		for index, page in PAGES do
			if page.Id == pageId then
				show(index)
				return
			end
		end
		show(1)
	end
	local function hide()
		if not shade.Visible then return end
		shade.Visible = false
		lobby.Visible = true
		screen.DisplayOrder = lobbyOrder
		if current then current:Destroy() end
		current = nil
	end
	ModalInput.bind(shade, close, DISPLAY_ORDER, hide)
	return open, hide
end

function DepotPages.updateTitle(): string
	return Strings.get("updates.button", { count = Updates.Count })
end

return DepotPages
