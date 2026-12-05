--!strict

local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local Style = require(script.Parent.Style)
local UI = Style.UI

local entries = { "progress", "winter", "nights" }
local Updates = { Id = "Updates", Title = "meta.updates", Count = #entries }

local function favoriteRow(list: ScrollingFrame)
	local row = Instance.new("Frame")
	row.Name = "FavoriteReward"
	row.LayoutOrder = 0
	row.Size = UDim2.new(1, -9, 0, 91)
	Style.surface(row, UI.Surface)
	row.Parent = list
	local heading = Style.label(row, Strings.get("favorite.title", { amount = Config.FINISH_BONUS }), 16, true)
	heading.Position = UDim2.fromScale(0.035, 0.06)
	heading.Size = UDim2.fromScale(0.93, 0.33)
	local status = Style.label(row, Strings.get("favorite.unavailable"), 14)
	status.Position = UDim2.fromScale(0.035, 0.43)
	status.Size = UDim2.fromScale(0.93, 0.48)
	status.TextColor3 = UI.MutedText
	local player = Players.LocalPlayer
	local available = player:GetAttribute("FavoriteRewardAvailable") == true
	local ok, remote = pcall(Remotes.Function, "FavoriteReward")
	local buttons: { TextButton } = {}
	local function received()
		status.Text, status.TextColor3 = Strings.get("favorite.received"), UI.Success
		for _, button in buttons do button.Visible = false end
		row.Size = UDim2.new(1, -9, 0, 91)
	end
	task.spawn(function()
		local loaded, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
		if row.Parent and loaded and type(profile) == "table" and profile.FavoriteRewarded == true then received() end
	end)
	if not available or not ok then return end

	row.Size = UDim2.new(1, -9, 0, 142)
	heading.Position, heading.Size = UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 31)
	status.Position, status.Size = UDim2.fromOffset(10, 36), UDim2.new(1, -20, 0, 44)
	status.Text = Strings.get("favorite.instructions")
	local prompt = Style.button(row, Strings.get("favorite.add"))
	prompt.Position = UDim2.new(0, 10, 0, 83)
	prompt.Size = UDim2.new(0.5, -15, 0, UI.MinTouchSize.Y)
	local verify = Style.button(row, Strings.get("favorite.verify"))
	buttons = { prompt, verify }
	verify.Position = UDim2.new(0.5, 5, 0, 83)
	verify.Size = UDim2.new(0.5, -15, 0, UI.MinTouchSize.Y)
	verify.BackgroundColor3, verify.TextColor3 = UI.Primary, UI.PrimaryText
	prompt.Activated:Connect(function()
		local shown = pcall(AvatarEditorService.PromptSetFavorite, AvatarEditorService, game.PlaceId, Enum.AvatarItemType.Asset, true)
		if not shown then status.Text = Strings.get("favorite.instructions") end
	end)
	verify.Activated:Connect(function()
		if not verify.Interactable then return end
		verify.Interactable = false
		status.Text = Strings.get("favorite.checking")
		local called, result = pcall(function() return remote:InvokeServer() end)
		if not row.Parent then return end
		if called and result == "favorite.received" then
			received()
			return
		end
		if called and (result == "favorite.missing" or result == "favorite.wait") then
			status.Text = Strings.get(result)
		else
			status.Text = Strings.get("favorite.unavailable")
		end
		verify.Interactable = true
	end)
end

function Updates.mount(body: Frame)
	local list = Style.scroll(body, 0)
	for index, id in entries do
		local row = Instance.new("Frame")
		row.Name = id
		row.LayoutOrder = index
		row.Size = UDim2.new(1, -9, 0, 100)
		Style.surface(row, UI.Surface)
		row.Parent = list
		local title = Style.label(row, Strings.get(`updates.{id}.title`), 17, true)
		title.Position = UDim2.fromScale(0.035, 0.06)
		title.Size = UDim2.fromScale(0.93, 0.29)
		title.TextColor3 = UI.Primary
		local detail = Style.label(row, Strings.get(`updates.{id}.body`), 14)
		detail.Position = UDim2.fromScale(0.035, 0.38)
		detail.Size = UDim2.fromScale(0.93, 0.56)
		detail.TextColor3 = UI.MutedText
		detail.TextYAlignment = Enum.TextYAlignment.Top
	end
	favoriteRow(list)
end

return Updates
