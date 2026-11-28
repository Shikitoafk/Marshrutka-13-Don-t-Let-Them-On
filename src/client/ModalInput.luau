--!strict

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ModalInput = {}
local CURSOR_STEP = "MarshrutkaModalCursor"
local openCount = 0
local previousBehavior = Enum.MouseBehavior.Default
local previousIconEnabled = true

local function freeCursor()
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = true
	end
end

local function setCursorOpen(open: boolean)
	openCount += if open then 1 else -1
	if open and openCount == 1 then
		previousBehavior = UserInputService.MouseBehavior
		previousIconEnabled = UserInputService.MouseIconEnabled
		freeCursor()
		-- First-person camera code can request LockCenter again on the next frame.
		RunService:BindToRenderStep(CURSOR_STEP, Enum.RenderPriority.Camera.Value + 1, freeCursor)
	elseif openCount == 0 then
		RunService:UnbindFromRenderStep(CURSOR_STEP)
		UserInputService.MouseBehavior = previousBehavior
		UserInputService.MouseIconEnabled = previousIconEnabled
	end
end

function ModalInput.bind(shade: GuiObject, closeButton: GuiButton, priorityOffset: number, close: () -> ())
	local action = "MarshrutkaClose" .. shade.Name
	local pressed: Enum.KeyCode? = nil
	local open = false

	shade:GetPropertyChangedSignal("Visible"):Connect(function()
		if open == shade.Visible then return end
		open = shade.Visible
		closeButton.Modal = open
		setCursorOpen(open)
		pressed = nil
		if not open then
			ContextActionService:UnbindAction(action)
			return
		end
		ContextActionService:BindActionAtPriority(action, function(_, state, input)
			if UserInputService:GetFocusedTextBox() then
				pressed = nil
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				pressed = input.KeyCode
			elseif state == Enum.UserInputState.End and pressed == input.KeyCode then
				-- Ignore release of the E press that opened the prompt.
				close()
			elseif state == Enum.UserInputState.Cancel then
				pressed = nil
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + priorityOffset,
			Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	end)
	closeButton.Activated:Connect(close)
end

return ModalInput
