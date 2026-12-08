--!strict

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ModalInput = {}
local CURSOR_STEP = "MarshrutkaModalCursor"
local cursorUsers = 0
local previousBehavior = Enum.MouseBehavior.Default
local previousIconEnabled = true
local openShades: { [GuiObject]: boolean } = {}

local function freeCursor()
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = true
	end
end

function ModalInput.acquireCursor(): () -> ()
	cursorUsers += 1
	if cursorUsers == 1 then
		previousBehavior = UserInputService.MouseBehavior
		previousIconEnabled = UserInputService.MouseIconEnabled
		freeCursor()
		-- First-person camera code can request LockCenter again on the next frame.
		RunService:BindToRenderStep(CURSOR_STEP, Enum.RenderPriority.Camera.Value + 1, freeCursor)
	end
	local held = true
	return function()
		if not held then return end
		held = false
		cursorUsers -= 1
		if cursorUsers == 0 then
			RunService:UnbindFromRenderStep(CURSOR_STEP)
			UserInputService.MouseBehavior = previousBehavior
			UserInputService.MouseIconEnabled = previousIconEnabled
		end
	end
end

function ModalInput.isOpen(except: GuiObject?): boolean
	for shade in openShades do
		if shade ~= except then return true end
	end
	return false
end

function ModalInput.bind(shade: GuiObject, closeButton: GuiButton, priorityOffset: number, close: () -> ())
	local screen = shade:FindFirstAncestorWhichIsA("ScreenGui")
	local action = "MarshrutkaClose" .. shade.Name
	local pressed: Enum.KeyCode? = nil
	local releaseCursor: (() -> ())? = nil

	local function deactivate()
		local release = releaseCursor
		if not release then return end
		releaseCursor = nil
		openShades[shade] = nil
		closeButton.Modal = false
		pressed = nil
		ContextActionService:UnbindAction(action)
		release()
	end

	local function sync()
		local visible = shade.Visible and screen ~= nil and screen.Enabled and screen.Parent ~= nil
			and shade:IsDescendantOf(screen)
		if not visible then
			deactivate()
			return
		end
		if releaseCursor then return end
		releaseCursor = ModalInput.acquireCursor()
		openShades[shade] = true
		closeButton.Modal = true
		ContextActionService:BindActionAtPriority(action, function(_, state, input)
			if UserInputService:GetFocusedTextBox() then
				pressed = nil
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				pressed = input.KeyCode
			elseif state == Enum.UserInputState.End and pressed == input.KeyCode then
				-- Ignore release of the E press that opened the prompt.
				pressed = nil
				close()
			elseif state == Enum.UserInputState.Cancel then
				pressed = nil
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + priorityOffset,
			Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	end

	shade:GetPropertyChangedSignal("Visible"):Connect(sync)
	if screen then
		local enabled = screen:GetPropertyChangedSignal("Enabled"):Connect(sync)
		local ancestry = shade.AncestryChanged:Connect(sync)
		shade.Destroying:Connect(function()
			enabled:Disconnect()
			ancestry:Disconnect()
			deactivate()
		end)
	end
	closeButton.Activated:Connect(close)
	sync()
end

return ModalInput
