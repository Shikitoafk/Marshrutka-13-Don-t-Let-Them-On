--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))

local RED = Color3.fromRGB(255, 79, 48)
local SIGN_BLUE = Color3.fromRGB(36, 75, 171)
local SIGN_EDGE = Color3.fromRGB(220, 231, 249)

local ShadowController = {}
local atmosphere: { SetShadow: (any, boolean) -> () }? = nil

local function emphasizeSign(instance: Instance)
	if not instance:IsA("TextLabel") then return end
	local billboard = instance.Parent
	local post = if billboard then billboard.Parent else nil
	local stop = if post then post.Parent else nil
	if not billboard or not billboard:IsA("BillboardGui") or not post or post.Name ~= "SignPost"
		or not stop or not stop:IsA("Folder") or stop.Name ~= "FakeStop"
		or (stop.Parent ~= Workspace and stop.Parent ~= Workspace:FindFirstChild("Map"))
	then
		return
	end
	billboard.LightInfluence = 0
	billboard.Brightness = 1.5
	instance.AutoLocalize = false
	instance.BackgroundColor3 = SIGN_BLUE
	instance.BorderSizePixel = 0
	if instance:FindFirstChild("BlankSignBorder") then return end
	local edge = Instance.new("UIStroke")
	edge.Name = "BlankSignBorder"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = SIGN_EDGE
	edge.Thickness = 2
	edge.Parent = instance
end

local function getFuse(): (BasePart?, ProximityPrompt?)
	local map = Workspace:FindFirstChild("Map")
	local bus = if map then map:FindFirstChild("Bus") else nil
	local panel = if bus then bus:FindFirstChild("FusePanel", true) else nil
	if not panel or not panel:IsA("BasePart") then return nil, nil end
	local prompt = panel:FindFirstChild("Fuse")
	return panel, if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

function ShadowController:Init(controllers: { [string]: any })
	atmosphere = controllers.AtmosphereController
end

function ShadowController:Start()
	local running = false
	local endsAt = 0
	local step: RBXScriptConnection? = nil
	local litPanel: BasePart? = nil
	local highlight: Highlight? = nil
	local emergencyLight: PointLight? = nil
	local fusePrompt: ProximityPrompt? = nil
	local originalAction = ""
	local originalAutoLocalize = true

	local sound: Sound? = nil
	local id = Config.SOUNDS.RadioStatic
	if id ~= "" and id ~= "rbxassetid://0" then
		local cue = Instance.new("Sound")
		cue.Name = "ShadowPowerCut"
		cue.SoundId = id
		cue.Volume = 0.42
		cue.Parent = SoundService
		sound = cue
	end

	local function restorePrompt()
		local prompt = fusePrompt
		if prompt and prompt.Parent then
			prompt.ActionText = originalAction
			prompt.AutoLocalize = originalAutoLocalize
		end
		fusePrompt = nil
	end

	local function attachRedLight(panel: BasePart?)
		if highlight then highlight:Destroy() end
		if emergencyLight then emergencyLight:Destroy() end
		highlight, emergencyLight, litPanel = nil, nil, panel
		if not panel then return end

		local outline = Instance.new("Highlight")
		outline.Name = "ShadowFuseOutline"
		outline.Adornee = panel
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.FillColor, outline.OutlineColor = RED, RED
		outline.FillTransparency = 0.72
		outline.Parent = panel
		highlight = outline

		local lamp = Instance.new("PointLight")
		lamp.Name = "ShadowEmergencyLight"
		lamp.Color, lamp.Range, lamp.Brightness = RED, 9, 1.2
		lamp.Parent = panel
		emergencyLight = lamp
	end

	local function clear()
		if endsAt == 0 then return end
		endsAt = 0
		if step then step:Disconnect() end
		step = nil
		restorePrompt()
		attachRedLight(nil)
		if sound then sound:Stop() end
		if atmosphere then atmosphere:SetShadow(false) end
	end

	local function update()
		if Workspace:GetServerTimeNow() >= endsAt then
			clear()
			return
		end
		local panel, prompt = getFuse()
		if panel ~= litPanel then attachRedLight(panel) end
		if prompt ~= fusePrompt then
			restorePrompt()
			if prompt then
				fusePrompt = prompt
				originalAction, originalAutoLocalize = prompt.ActionText, prompt.AutoLocalize
				prompt.AutoLocalize = false
				prompt.ActionText = Strings.get("shadow.fuse")
			end
		end
	end

	Workspace.DescendantAdded:Connect(emphasizeSign)
	local map = Workspace:FindFirstChild("Map")
	local stop = if map then map:FindFirstChild("FakeStop") else Workspace:FindFirstChild("FakeStop")
	if stop then
		for _, descendant in stop:GetDescendants() do emphasizeSign(descendant) end
	end
	Remotes.Event("RoundState").OnClientEvent:Connect(function(state: string)
		running = state == "Running"
		if not running then clear() end
	end)
	Remotes.Event("ScareEvent").OnClientEvent:Connect(function(name: string, data: { [string]: unknown })
		if name ~= "Shadow" or type(data) ~= "table" then return end
		if data.Active == false then
			clear()
			return
		end
		local deadline = data.EndsAt
		local now = Workspace:GetServerTimeNow()
		if not running or data.Active ~= true or type(deadline) ~= "number" or not (deadline > now and deadline < math.huge) then
			return
		end
		local wasActive = endsAt > 0
		endsAt = math.min(deadline, now + Config.SHADOW_BLACKOUT_MAX)
		if wasActive then return end
		if atmosphere then atmosphere:SetShadow(true) end
		if sound then sound:Play() end
		update()
		if endsAt == 0 then return end
		local elapsed = 0
		step = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= 0.15 then
				elapsed = 0
				update()
			end
		end)
	end)
end

return ShadowController
