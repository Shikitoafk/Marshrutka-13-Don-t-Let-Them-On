--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local UI = require(Shared:WaitForChild("ArtConfig")).UI

local DispatcherController = {}
local STEPS = { "ticket", "light", "mirror", "eject", "freeze" }
local GREETING_SECONDS = 4
local action: (string, string?) -> () = function() end
local blackout: (number) -> () = function() end

function DispatcherController:Action(step: string, passengerId: string?)
	action(step, passengerId)
end

function DispatcherController:Blackout(duration: number)
	blackout(duration)
end

function DispatcherController:Start()
	local player = Players.LocalPlayer
	local screen = Instance.new("ScreenGui")
	screen.Name = "DispatcherRadio"
	screen.AutoLocalize = false
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 2
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.Enabled = false
	screen.Parent = player:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	local function layout()
		local size = screen.AbsoluteSize
		local compact = UserInputService.TouchEnabled and size.X > size.Y
		-- Reserve the toast height and a gap below the radio.
		local toastHeight = math.clamp(size.Y * 0.13, 48, 72)
		panel.Position = UDim2.new(0.5, 0, 0.96, -toastHeight - 10)
		panel.Size = UDim2.new(if compact then 0.50 else 0.76, 0, 0, 64)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(490, math.huge)
	limit.Parent = panel
	panel.BackgroundColor3 = UI.Panel
	panel.BorderSizePixel = 0
	panel.Parent = screen
	local radius = Instance.new("UICorner")
	radius.CornerRadius = UI.CornerRadius
	radius.Parent = panel
	local label = Instance.new("TextLabel")
	label.Name = "Instruction"
	label.Position = UDim2.fromScale(0.035, 0.12)
	label.Size = UDim2.fromScale(0.93, 0.76)
	label.BackgroundTransparency = 1
	label.TextColor3 = UI.Text
	label.Font = UI.HeadingFont
	label.TextScaled, label.TextWrapped = true, true
	label.Parent = panel
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MinTextSize, textLimit.MaxTextSize = 12, 21
	textLimit.Parent = label

	local running, started, used, ghost = false, false, false, false
	local night: number? = nil
	local conductor = false
	local step = 1
	local greeting = false
	local awaitingEject: string? = nil
	local freeze: RBXScriptConnection? = nil
	local function cancelFreeze()
		if freeze then freeze:Disconnect(); freeze = nil end
	end
	local function render()
		local current = STEPS[step]
		screen.Enabled = started and running and conductor and not ghost and current ~= nil
		if screen.Enabled then
			local suffix = if UserInputService.TouchEnabled and (current == "ticket" or current == "eject") then ".touch" else ""
			label.Text = Strings.get(if current == "ticket" and greeting then "dispatcher.welcome" else `dispatcher.{current}{suffix}`)
		else
			cancelFreeze()
		end
	end
	local function checkStart()
		if not used and running and conductor and not ghost and night == 1 and player:GetAttribute("ShowDispatcher") == true then
			started, used, greeting = true, true, true
			task.delay(GREETING_SECONDS, function()
				greeting = false
				render()
			end)
			task.spawn(function()
				pcall(function() Remotes.Function("UpdateSettings"):InvokeServer({ DispatcherSeen = true }) end)
			end)
		end
		render()
	end
	action = function(name, id)
		if not screen.Enabled or STEPS[step] ~= name then return end
		if name == "eject" then awaitingEject = id; return end
		step += 1
		render()
	end
	blackout = function(duration)
		if not screen.Enabled or STEPS[step] ~= "freeze" then return end
		cancelFreeze()
		local deadline = os.clock() + duration
		local moving = false
		freeze = RunService.Heartbeat:Connect(function()
			local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
			if not humanoid or humanoid.MoveDirection.Magnitude > 0 then moving = true end
			if os.clock() >= deadline then
				cancelFreeze()
				if not moving then action("freeze") end
			end
		end)
	end
	Remotes.Event("PassengerLeft").OnClientEvent:Connect(function(id: string, reason: string)
		if screen.Enabled and STEPS[step] == "eject" and id == awaitingEject and reason == "Ejected" then
			awaitingEject = nil
			step += 1
			render()
		end
	end)
	Remotes.Event("RoundState").OnClientEvent:Connect(function(state: string)
		if running and state ~= "Running" then
			started, conductor, ghost = false, false, false
			night, awaitingEject = nil, nil
		end
		running = state == "Running"
		checkStart()
	end)
	Remotes.Event("RoleAssigned").OnClientEvent:Connect(function(role: string)
		conductor = role == "Conductor"
		checkStart()
	end)
	Remotes.Event("NightInfo").OnClientEvent:Connect(function(index: number)
		night = index
		checkStart()
	end)
	Remotes.Event("GhostState").OnClientEvent:Connect(function(isGhost: boolean)
		ghost = isGhost
		checkStart()
	end)
	player:GetAttributeChangedSignal("ShowDispatcher"):Connect(checkStart)
end

return DispatcherController
