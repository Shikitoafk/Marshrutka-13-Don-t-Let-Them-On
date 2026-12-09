--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Nights = require(Shared:WaitForChild("Nights"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local Quests = require(Shared:WaitForChild("Quests"))
local ArtUI = require(Shared:WaitForChild("ArtConfig")).UI

local ResultsController = {}

local PANEL = Color3.fromRGB(21, 28, 39)
local TILE = Color3.fromRGB(32, 43, 58)
local TEXT = Color3.fromRGB(250, 244, 231)
local MUTED = Color3.fromRGB(196, 208, 223)
local AMBER = Color3.fromRGB(246, 198, 110)
local GOOD = Color3.fromRGB(147, 223, 177)
local BAD = Color3.fromRGB(255, 156, 149)
local TOAST_DURATION = 3
local MAX_QUEUED_NOTICES = 4
local DEPOT_ACK_TIMEOUT = 15

local TOAST_COLORS: { [string]: Color3 } = {
	Info = Color3.fromRGB(35, 65, 96),
	Warn = Color3.fromRGB(103, 72, 29),
	Good = Color3.fromRGB(28, 83, 60),
	Bad = Color3.fromRGB(118, 44, 50),
}

type Notice = { text: string, color: Color3, centerColor: Color3? }

type Summary = { Won: boolean, Tenge: number, Caught: number, Mistakes: number, StopsReached: number, Night: number?, Stars: number?, Ending: string? }

local function roundCorners(gui: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = gui
end

local function constrain(gui: GuiObject, minSize: Vector2, maxSize: Vector2)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = minSize
	limit.MaxSize = maxSize
	limit.Parent = gui
end

local function limitText(gui: GuiObject, maxSize: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 15
	limit.MaxTextSize = maxSize
	limit.Parent = gui
end

local function label(parent: Instance, name: string, position: UDim2, size: UDim2, maxSize: number): TextLabel
	local gui = Instance.new("TextLabel")
	gui.Name = name
	gui.Position = position
	gui.Size = size
	gui.BackgroundTransparency = 1
	gui.TextColor3 = TEXT
	gui.Font = Enum.Font.GothamBold
	gui.TextScaled = true
	gui.TextTruncate = Enum.TextTruncate.AtEnd
	limitText(gui, maxSize)
	gui.Parent = parent
	return gui
end

local function button(parent: Instance, name: string, caption: string, position: UDim2, size: UDim2): TextButton
	local gui = Instance.new("TextButton")
	gui.Name = name
	gui.Text = caption
	gui.Position = position
	gui.Size = size
	gui.BorderSizePixel = 0
	gui.BackgroundColor3 = AMBER
	gui.TextColor3 = PANEL
	gui.Font = Enum.Font.GothamBold
	gui.TextScaled = true
	limitText(gui, 21)
	roundCorners(gui)
	gui.Parent = parent
	return gui
end

local function metric(parent: Frame, name: string, caption: string, x: number, y: number): TextLabel
	local tile = Instance.new("Frame")
	tile.Position = UDim2.new(x, 0, 0, y)
	tile.Size = UDim2.new(0.43, 0, 0, 48)
	tile.BackgroundColor3 = TILE
	tile.BorderSizePixel = 0
	roundCorners(tile)
	tile.Parent = parent
	local title = label(tile, "Label", UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.34), 17)
	title.Text = caption
	title.TextColor3 = MUTED
	return label(tile, name, UDim2.fromScale(0.04, 0.44), UDim2.fromScale(0.92, 0.48), 25)
end

local function screenGui(parent: Instance, name: string, order: number): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.AutoLocalize = false
	screen.Name = name
	screen.DisplayOrder = order
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.ResetOnSpawn = false
	screen.Parent = parent
	return screen
end

function ResultsController:Init(_controllers: { [string]: any }) end

function ResultsController:Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local isStudio = RunService:IsStudio()
	local previewActions = isStudio and Workspace:GetAttribute("StudioResultsPreview") == true
	local separateDepot = script.Parent:FindFirstChild("PartyController") ~= nil
	local places = Config.PLACE_IDS
	local separateGame = not isStudio and places.Lobby > 0 and places.Game > 0
		and places.Lobby ~= places.Game and game.PlaceId == places.Game
	local results = screenGui(playerGui, "TripResults", 5)
	results.Enabled = false

	local backdrop = Instance.new("Frame")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new()
	backdrop.BackgroundTransparency = 0.35
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Parent = results

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.92)
	panel.BackgroundColor3 = PANEL
	panel.BorderSizePixel = 0
	roundCorners(panel)
	constrain(panel, Vector2.zero, Vector2.new(490, 378))
	panel.Parent = backdrop

	local resultNotice = Instance.new("Frame")
	resultNotice.Name = "ResultNotice"
	resultNotice.Position = UDim2.new(0.06, 0, 0, 6)
	resultNotice.Size = UDim2.new(0.88, 0, 0, 48)
	resultNotice.BorderSizePixel = 0
	resultNotice.Visible = false
	roundCorners(resultNotice)
	resultNotice.Parent = panel
	local resultMessage = label(resultNotice, "Message", UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.88), 18)
	resultMessage.TextTruncate = Enum.TextTruncate.None
	resultMessage.TextWrapped = true

	local body = Instance.new("ScrollingFrame")
	body.Name = "Details"
	body.Position = UDim2.fromOffset(0, 4)
	body.Size = UDim2.new(1, 0, 1, -64)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.fromScale(0, 0)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 4
	body.Parent = panel
	local stack = Instance.new("UIListLayout")
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Padding = UDim.new(0, 4)
	stack.Parent = body
	local title = label(body, "Outcome", UDim2.fromScale(0, 0), UDim2.new(1, -8, 0, 30), 29)
	local rating = label(body, "NightStars", UDim2.fromScale(0, 0), UDim2.new(1, -8, 0, 22), 21)
	rating.LayoutOrder = 1
	rating.TextColor3 = AMBER
	local metrics = Instance.new("Frame")
	metrics.LayoutOrder = 3
	metrics.Size = UDim2.new(1, 0, 0, 100)
	metrics.BackgroundTransparency = 1
	metrics.Parent = body
	local earnings = metric(metrics, "TripEarnings", Strings.get("results.earnings"), 0.06, 0)
	local caught = metric(metrics, "Caught", Strings.get("results.caught"), 0.51, 0)
	local mistakes = metric(metrics, "Mistakes", Strings.get("results.mistakes"), 0.06, 52)
	local stops = metric(metrics, "StopsReached", Strings.get("results.stops"), 0.51, 52)
	local unlock = label(body, "NightUnlocked", UDim2.fromScale(0, 0), UDim2.new(1, -12, 0, 20), 17)
	unlock.LayoutOrder = 4
	unlock.TextColor3 = AMBER
	local storyNote = label(body, "StoryNote", UDim2.fromScale(0, 0), UDim2.new(1, -14, 0, 0), 17)
	storyNote.Visible = false
	local quests = label(body, "QuestProgress", UDim2.fromScale(0, 0), UDim2.new(1, -14, 0, 0), 16)
	local badges = label(body, "NewBadges", UDim2.fromScale(0, 0), UDim2.new(1, -14, 0, 0), 16)
	for index, line in { storyNote, quests, badges } do
		-- Keep the note ahead of the statistics when a notice shortens the scroll window.
		line.LayoutOrder = if line == storyNote then 2 else 3 + index
		line.TextScaled = false
		line.TextSize = 14
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.TextWrapped = true
		line.TextTruncate = Enum.TextTruncate.None
		line.TextColor3 = if line == storyNote then AMBER else ArtUI.MutedText
	end
	local depot = button(panel, "ReturnToDepot", Strings.get("results.depot"), UDim2.new(0.06, 0, 1, -6), UDim2.new(0.43, 0, 0, 48))
	depot.AnchorPoint = Vector2.new(0, 1)
	depot.Modal = true
	local repeatTrip = button(panel, "AnotherTrip", Strings.get("results.another_trip"), UDim2.new(0.51, 0, 1, -6), UDim2.new(0.43, 0, 0, 48))
	repeatTrip.AnchorPoint = Vector2.new(0, 1)
	depot.BackgroundColor3 = TILE
	depot.TextColor3 = TEXT

	local toastGui = screenGui(playerGui, "NotifyToast", 9)
	local toast = Instance.new("Frame")
	toast.Name = "BottomNotice"
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.fromScale(0.5, 0.96)
	toast.Size = UDim2.fromScale(0.88, 0.13)
	toast.BorderSizePixel = 0
	toast.Visible = false
	roundCorners(toast)
	constrain(toast, Vector2.new(0, 48), Vector2.new(490, 72))
	toast.Parent = toastGui
	local message = label(toast, "Message", UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.88), 20)
	message.TextTruncate = Enum.TextTruncate.None
	message.TextWrapped = true
	local center = label(toastGui, "CenterFeedback", UDim2.fromScale(0.5, 0.48), UDim2.fromScale(0.84, 0.18), 44)
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Font = ArtUI.HeadingFont
	center.TextStrokeTransparency = 0.24
	center.TextWrapped = true
	center.TextTruncate = Enum.TextTruncate.None
	center.Visible = false
	local centerKeys: { [string]: string } = {
		["notify.anomaly_ejected"] = "feedback.ejected",
		["notify.journal_discovered"] = "feedback.discovery",
		["notify.stop_skipped"] = "feedback.skipped",
	}
	local pending: { Notice } = {}
	local current: Notice? = nil
	local function renderNotice()
		local notice = current
		local inResults = notice ~= nil and results.Enabled
		resultNotice.Visible = inResults
		toast.Visible = notice ~= nil and not inResults and notice.centerColor == nil
		center.Visible = notice ~= nil and not inResults and notice.centerColor ~= nil
		body.Position = UDim2.fromOffset(0, if inResults then 58 else 4)
		body.Size = UDim2.new(1, 0, 1, if inResults then -118 else -64)
		if not notice then return end
		if inResults then
			resultNotice.BackgroundColor3 = notice.color
			resultMessage.Text = notice.text
		elseif notice.centerColor then
			center.Text, center.TextColor3 = notice.text, notice.centerColor
		else
			toast.BackgroundColor3 = notice.color
			message.Text = notice.text
		end
	end
	results:GetPropertyChangedSignal("Enabled"):Connect(renderNotice)

	local function enqueueNotice(notice: Notice)
		if #pending >= MAX_QUEUED_NOTICES then table.remove(pending, 1) end
		table.insert(pending, notice)
		if current then return end
		current = table.remove(pending, 1)
		task.spawn(function()
			while current do
				renderNotice()
				task.wait(TOAST_DURATION)
				current = table.remove(pending, 1)
			end
			renderNotice()
		end)
	end

	local returningToDepot = false
	local depotRequest = 0
	local function setReturning(value: boolean)
		returningToDepot = value
		depotRequest += 1
		depot.Text = Strings.get(if value then "lobby.departing" else "results.depot")
		depot.Interactable, repeatTrip.Interactable = not value, not value
	end
	local roundState: string? = nil
	local readyAfterResults = false
	local localPlayer = Players.LocalPlayer
	local unlockedBefore: number? = nil
	local eligibleUnlock: number? = nil
	local ratingVersion = 0
	local questRequest = 0
	local earnedBadges: { [string]: boolean } = {}
	local badgeIds: { [string]: number } = Config.BADGES
	local function renderBadges()
		local names = {}
		for key in earnedBadges do
			local name = if string.match(key, "^Night[1-5]$") then Strings.get("results.badge.night", { number = string.sub(key, 6) }) else Strings.get(`results.badge.{key}`)
			table.insert(names, name)
		end
		table.sort(names)
		badges.Text = if #names > 0 then Strings.get("results.badges", { names = table.concat(names, ", ") }) else Strings.get("results.no_badges")
	end
	local function refreshQuests()
		if not results.Enabled then return end
		questRequest += 1
		local request = questRequest
		task.spawn(function()
			local ok, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
			if request ~= questRequest or not results.Enabled then return end
			if not ok or type(profile) ~= "table" or type(profile.Quests) ~= "table" then return end
			local lines = {}
			for _, period in Quests.Periods do
				local counts = profile.Quests[period].Counts
				local values: { [string]: string } = {}
				for _, goal in Quests.Goals[period] do values[goal.Metric] = `{counts[goal.Metric] or 0}/{goal.Target}` end
				table.insert(lines, Strings.get(`results.quests.{period}`, values))
			end
			quests.Text = table.concat(lines, "\n")
		end)
	end
	localPlayer:GetAttributeChangedSignal("QuestProgressRevision"):Connect(refreshQuests)

	local function showUnlock()
		local before, nextNight = unlockedBefore, eligibleUnlock
		local value = localPlayer:GetAttribute("UnlockedNight")
		unlock.Text = if before and nextNight and before < nextNight and type(value) == "number" and value >= nextNight
			then Strings.get("night.unlocked", { number = nextNight })
			else ""
		unlock.Visible = unlock.Text ~= ""
	end
	localPlayer:GetAttributeChangedSignal("UnlockedNight"):Connect(showUnlock)

	local function notify(key: string, kind: string, parameters: Strings.Parameters?)
		if type(key) ~= "string" or key == "" then
			return
		end
		if key == "notify.badge_earned" then
			local badge = if parameters then parameters.badge else nil
			if type(badge) == "string" and badgeIds[badge] ~= nil then
				earnedBadges[badge] = true
				renderBadges()
			end
			return
		end
		if key == "notify.teleport_failed" and returningToDepot then
			setReturning(false)
		end
		local feedbackKey = centerKeys[key]
		local highlight = if key == "notify.stop_skipped" then ArtUI.Danger else ArtUI.Primary
		enqueueNotice({
			text = if feedbackKey then Strings.get(feedbackKey, parameters) else Strings.notify(key, parameters),
			color = TOAST_COLORS[kind] or TOAST_COLORS.Info,
			centerColor = if feedbackKey then highlight else nil,
		})
	end

	Remotes.Event("Notify").OnClientEvent:Connect(notify)
	if separateDepot then
		return
	end

	local lobbyReady = Remotes.Event("LobbyReady")
	local depotAction = Remotes.Event("PartyAction")
	local function applyRoundState(state: string, data: { Ready: { [string]: boolean }? }?)
		if (state == "Lobby" or state == "Countdown") and readyAfterResults then
			readyAfterResults = false
			local ready = if data then data.Ready else nil
			if not ready or ready[tostring(localPlayer.UserId)] ~= true then
				lobbyReady:FireServer(true)
			end
		elseif state == "Running" then
			readyAfterResults = false
		end
		if state == "Running" and roundState ~= "Running" then
			table.clear(earnedBadges)
			local value = localPlayer:GetAttribute("UnlockedNight")
			unlockedBefore = if type(value) == "number" then value else nil
			eligibleUnlock = nil
		end
		if state ~= "Results" and state ~= roundState and not (state == "Lobby" and separateGame) then
			results.Enabled = false
			setReturning(false)
			ratingVersion += 1
			questRequest += 1
		end
		roundState = state
	end

	local function showResults(summary: Summary)
		if roundState == "Lobby" or roundState == "Countdown" then
			return
		end
		title.Text = Strings.get(if summary.Won then "results.win" else "results.loss")
		title.TextColor3 = if summary.Won then GOOD else BAD
		local prefix = if summary.Tenge > 0 then "+" else ""
		earnings.Text = `{prefix}{summary.Tenge} ₸`
		caught.Text = tostring(summary.Caught)
		mistakes.Text = tostring(summary.Mistakes)
		stops.Text = `{summary.StopsReached}/{#Config.STOP_NAMES}`
		ratingVersion += 1
		local version = ratingVersion
		local night = if summary.Night then Nights[summary.Night] else nil
		local stars = if summary.Stars then math.clamp(math.floor(summary.Stars), 0, 3) else 0
		eligibleUnlock = if night and stars > 0 and Nights[night.Index + 1] then night.Index + 1 else nil
		showUnlock()
		local shift = if night and stars > 0 and Nights[night.Index + 1] then night.Index + 1 else nil
		storyNote.Text = if summary.Ending == "Good" or summary.Ending == "Bad" then Strings.get("story.results.unsigned")
			elseif shift then Strings.get("story.results.note", { number = shift })
			else ""
		storyNote.Visible = storyNote.Text ~= ""
		rating.Text = if night then "☆☆☆" else ""
		for index = 1, stars do
			task.delay(index * 0.22, function()
				if ratingVersion == version and results.Enabled and night then
					rating.Text = string.rep("★", index) .. string.rep("☆", 3 - index)
				end
			end)
		end
		body.CanvasPosition = Vector2.zero
		results.Enabled = true
		quests.Text = Strings.get("meta.loading")
		renderBadges()
		refreshQuests()
	end

	depot.Activated:Connect(function()
		if not results.Enabled or returningToDepot then return end
		if separateGame then
			setReturning(true)
			local request = depotRequest
			depotAction:FireServer("ReturnToDepot")
			task.delay(DEPOT_ACK_TIMEOUT, function()
				if depotRequest == request then setReturning(false) end
			end)
		else
			results.Enabled = false
		end
	end)
	repeatTrip.Activated:Connect(function()
		if not results.Enabled or returningToDepot then return end
		results.Enabled = false
		if not previewActions then
			if roundState == "Results" then
				readyAfterResults = true
			elseif roundState == "Lobby" or roundState == "Countdown" then
				lobbyReady:FireServer(true)
			end
		end
	end)

	if previewActions then
		local preview = screenGui(playerGui, "StudioResultsPreview", 4)
		local tools = Instance.new("Frame")
		tools.AnchorPoint = Vector2.new(0.5, 1)
		tools.Position = UDim2.fromScale(0.5, 0.79)
		tools.Size = UDim2.fromScale(0.93, 0.16)
		tools.BackgroundTransparency = 1
		constrain(tools, Vector2.new(0, 48), Vector2.new(450, 60))
		tools.Parent = preview
		local example = button(tools, "ShowResults", Strings.get("results.preview"), UDim2.fromScale(0, 0), UDim2.fromScale(0.48, 1))
		local exampleToast = button(tools, "ShowToast", Strings.get("results.preview_toast"), UDim2.fromScale(0.52, 0), UDim2.fromScale(0.48, 1))
		local won = true
		example.Activated:Connect(function()
			showResults({
				Won = won,
				Tenge = if won then Config.FINISH_BONUS else -Config.WRONG_EJECT_PENALTY,
				Caught = if won then 2 else 0,
				Mistakes = if won then 0 else 1,
				StopsReached = if won then #Config.STOP_NAMES else 3,
				Night = 2,
				Stars = if won then 3 else 0,
			})
			won = not won
		end)
		local examples: { { key: string, kind: string, params: Strings.Parameters? } } = {
			{ key = "notify.next_stop", kind = "Info" },
			{ key = "notify.doors_open", kind = "Warn" },
			{ key = "notify.anomaly_ejected", kind = "Good", params = { anomalyId = "WrongTicket", reward = Config.CATCH_REWARD } },
			{ key = "notify.human_ejected", kind = "Bad", params = { penalty = Config.WRONG_EJECT_PENALTY } },
			{ key = "notify.amulet_saved", kind = "Good", params = { player = Players.LocalPlayer.DisplayName } },
		}
		local index = 1
		exampleToast.Activated:Connect(function()
			local entry = examples[index]
			notify(entry.key, entry.kind, entry.params)
			index = index % #examples + 1
		end)
		return
	end

	Remotes.Event("RunEnded").OnClientEvent:Connect(showResults)
	Remotes.Event("RoundState").OnClientEvent:Connect(applyRoundState)
end

return ResultsController
