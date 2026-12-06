--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Nights = require(Shared:WaitForChild("Nights"))
local StoryAssets = require(Shared:WaitForChild("StoryAssets"))
local Strings = require(Shared:WaitForChild("Strings"))
local Style = require(script.Parent.Style)
local UI = Style.UI

local StoryNotes = {}

local function line(parent: Frame, name: string, text: string, order: number, size: number, heading: boolean): TextLabel
	local label = Style.label(parent, text, size, heading)
	label.Name = name
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	return label
end

function StoryNotes.render(list: ScrollingFrame, bestStars: { [string]: number }, hasEnding: boolean): number
	local count = 0
	local compact = list.AbsoluteSize.X >= 310 and list.AbsoluteSize.Y < 200
	for completedNight = 1, #Nights do
		local final = completedNight == #Nights
		local nextShift = completedNight + 1
		local opened = if final then hasEnding else (bestStars[tostring(completedNight)] or 0) > 0
		local row = Instance.new("Frame")
		row.Name = if opened then `NoteAfter{completedNight}` else `LockedNote{completedNight}`
		row.LayoutOrder = completedNight
		row.Size = UDim2.new(1, -9, 0, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		Style.surface(row, UI.Surface)
		row.Parent = list
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 9)
		padding.PaddingBottom = UDim.new(0, 10)
		padding.PaddingLeft = UDim.new(0, 12)
		padding.PaddingRight = UDim.new(0, 12)
		padding.Parent = row
		local content = Instance.new("Frame")
		content.Name = "TextAndPhoto"
		content.BackgroundTransparency = 1
		content.Size = UDim2.fromScale(1, 0)
		content.AutomaticSize = Enum.AutomaticSize.Y
		content.Parent = row
		local stack = Instance.new("UIListLayout")
		stack.SortOrder = Enum.SortOrder.LayoutOrder
		stack.Padding = UDim.new(0, 6)
		stack.Parent = content
		if not opened then
			line(content, "Locked", Strings.get("story.note.locked", { number = completedNight }), 1, 15, true).TextColor3 = UI.MutedText
			continue
		end

		count += 1
		local heading = if final then Strings.get("story.note.unsigned") else Strings.get("story.note.shift", { number = nextShift })
		local bodyKey = if final then "story.note.unsigned.body" else `story.note.{nextShift}`
		line(content, "Title", heading, 1, 18, true).TextColor3 = UI.Primary
		line(content, "Transcript", Strings.get(bodyKey), 2, 17, false)
		local asset = StoryAssets.Notes[nextShift]
		if asset then
			local photo = Instance.new("ImageLabel")
			photo.Name = "Photo"
			photo.Image = asset
			photo.ScaleType = Enum.ScaleType.Fit
			photo.BackgroundTransparency = 1
			photo.LayoutOrder = 3
			if compact then
				content.Position = UDim2.fromOffset(96, 0)
				content.Size = UDim2.new(1, -96, 0, 0)
				photo.Size = UDim2.fromOffset(84, 84)
				photo.Parent = row
			else
				photo.Size = UDim2.new(1, 0, 0, 190)
				photo.Parent = content
			end
		end
	end
	return count
end

return StoryNotes
