--!strict

local HttpService = game:GetService("HttpService")

local FavoriteVerifier = { RetrySeconds = 15 }

local function endpoint(): string?
	local url = script:GetAttribute("Endpoint")
	return if type(url) == "string" and string.match(url, "^https://[%w%.%-]+/[%w/_%-]+$") then url else nil
end

function FavoriteVerifier.available(): boolean
	return game.GameId > 0 and endpoint() ~= nil
end

function FavoriteVerifier.check(userId: number): boolean?
	local url = endpoint()
	if not (url and FavoriteVerifier.available()) or userId < 1 or userId % 1 ~= 0 then return nil end
	local success, result = pcall(function()
		local token = HttpService:GetSecret("MARSHRUTKA_FAVORITES_TOKEN")
		local response = HttpService:RequestAsync({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", Authorization = token:AddPrefix("Bearer ") },
			Body = HttpService:JSONEncode({ userId = userId, universeId = game.GameId }),
		})
		if not response.Success then return nil end
		local data = HttpService:JSONDecode(response.Body)
		if type(data) == "table" and type(data.favorite) == "boolean" then return data.favorite end
		return nil
	end)
	return if success then result else nil
end

return FavoriteVerifier
