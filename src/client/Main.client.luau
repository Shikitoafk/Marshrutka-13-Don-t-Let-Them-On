--!strict
-- Точка входа клиента. НЕ добавляйте сюда логику.
-- Загружает все ModuleScript из папки Controllers (кроме тех, что начинаются с "_"),
-- вызывает :Init(registry), затем :Start() в отдельных потоках.
-- :AfterStart() запускается, когда все контроллеры успешно завершили :Start().

local controllersFolder = script.Parent:WaitForChild("Controllers")

local registry: { [string]: any } = {}
local startupSucceeded = true

for _, child in controllersFolder:GetChildren() do
	if child:IsA("ModuleScript") and string.sub(child.Name, 1, 1) ~= "_" then
		local ok, result = pcall(require, child)
		if ok then
			registry[child.Name] = result
		else
			startupSucceeded = false
			warn(`[Client] Не удалось загрузить {child.Name}: {result}`)
		end
	end
end

for name, controller in registry do
	if type(controller) == "table" and type(controller.Init) == "function" then
		local ok, err = pcall(controller.Init, controller, registry)
		if not ok then
			startupSucceeded = false
			warn(`[Client] {name}:Init упал: {err}`)
		end
	end
end

-- The initial count keeps fast Start calls from completing the barrier while others are still being scheduled.
local startsPending = 1
local function finishStart()
	startsPending -= 1
	if startsPending ~= 0 or not startupSucceeded then return end

	for name, controller in registry do
		if type(controller) == "table" and type(controller.AfterStart) == "function" then
			task.spawn(function()
				local ok, err = pcall(controller.AfterStart, controller)
				if not ok then
					warn(`[Client] {name}:AfterStart упал: {err}`)
				end
			end)
		end
	end
end

for name, controller in registry do
	if type(controller) == "table" and type(controller.Start) == "function" then
		startsPending += 1
		task.spawn(function()
			local ok, err = pcall(controller.Start, controller)
			if not ok then
				startupSucceeded = false
				warn(`[Client] {name}:Start упал: {err}`)
			end
			finishStart()
		end)
	end
end
finishStart()
