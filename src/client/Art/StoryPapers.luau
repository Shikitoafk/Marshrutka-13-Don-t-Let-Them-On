--!strict

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local StoryAssets = require(Shared:WaitForChild("StoryAssets"))

local StoryPapers = {}

local function placePaper(frame: CFrame, shift: number): BasePart
	local sheet = Instance.new("Part")
	sheet.Name = `Shift{shift}`
	sheet.Size, sheet.CFrame = Vector3.new(.86, .024, 1.13), frame
	sheet.Color, sheet.Material = Color3.fromRGB(216, 195, 145), Enum.Material.SmoothPlastic
	sheet.TopSurface, sheet.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	sheet.Anchored, sheet.CastShadow = true, false
	sheet.CanCollide, sheet.CanTouch, sheet.CanQuery = false, false, false

	local face = Instance.new("SurfaceGui")
	face.Face, face.CanvasSize = Enum.NormalId.Top, Vector2.new(86, 113)
	face.MaxDistance, face.LightInfluence = 14, .7
	face.Parent = sheet
	for index, width in { .62, .49, .57, .38 } do
		local line = Instance.new("Frame")
		line.Position, line.Size = UDim2.fromScale(.17, .23 + index * .11), UDim2.fromScale(width, .031)
		line.BackgroundColor3, line.BorderSizePixel = Color3.fromRGB(103, 75, 55), 0
		line.Rotation = index % 2 * 3 - 1
		line.Parent = face
	end

	local prompt = Instance.new("ProximityPrompt")
	local isRussian = string.match(string.lower(LocalizationService.RobloxLocaleId), "^ru") ~= nil
	prompt.Name = "ReadStoryNote"
	prompt.ActionText = if isRussian then "Прочитать" else "Read"
	prompt.ObjectText = if isRussian then `Записка · смена {shift}` else `Note · shift {shift}`
	prompt.KeyboardKeyCode, prompt.MaxActivationDistance = Enum.KeyCode.E, 4.6
	prompt:SetAttribute("StoryShift", shift)
	prompt.Parent = sheet
	return sheet
end

function StoryPapers:Start()
	local depot = Workspace:WaitForChild("Depot", 20)
	local corner = if depot then depot:WaitForChild("StoryCorner", 10) else nil
	local spots = if corner then corner:WaitForChild("NoteSpots", 10) else nil
	if not (corner and spots) then return end

	local positions: { [number]: CFrame } = {}
	for shift in StoryAssets.Notes do
		local spot = spots:WaitForChild(`Shift{shift}`, 5)
		if spot and spot:IsA("CFrameValue") then
			positions[shift] = spot.Value
		end
	end
	local papers = Instance.new("Folder")
	papers.Name = "LocalStoryPapers"
	papers.Parent = corner

	local player = Players.LocalPlayer
	local request = 0
	local function refresh()
		-- BestStars stores which nights this player actually cleared, including
		-- profiles that completed nights out of order while in a party.
		if typeof(player:GetAttribute("UnlockedNight")) ~= "number" then return end
		request += 1
		local current = request
		local ok, profile = pcall(function()
			return Remotes.Function("GetProfile"):InvokeServer()
		end)
		if not ok or current ~= request or not papers.Parent
			or type(profile) ~= "table" or type(profile.BestStars) ~= "table" then return end
		for shift, frame in positions do
			local stars = profile.BestStars[tostring(shift - 1)]
			local sheet = papers:FindFirstChild(`Shift{shift}`)
			if type(stars) == "number" and stars > 0 then
				if not sheet then placePaper(frame, shift).Parent = papers end
			elseif sheet then
				sheet:Destroy()
			end
		end
	end

	local changed = player:GetAttributeChangedSignal("UnlockedNight"):Connect(refresh)
	papers.Destroying:Once(function() changed:Disconnect() end)
	refresh()
end

return StoryPapers
