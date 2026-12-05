--!strict

export type PassengerWardrobe = {
	Name: string,
	Shirts: { number },
	Pants: { number },
	Color: Color3,
	Hat: number?,
	Hair: number?,
}

-- По два верха, два низа и два варианта головного убора на группу: 32 комплекта.
-- ID предметов Marketplace, которые принимает HumanoidDescription.
local passengerWardrobes: { PassengerWardrobe } = {
	{
		Name = "Worker",
		Shirts = { 94383018683119, 13876591343 }, -- синяя рабочая куртка, оливковое худи
		Pants = { 8284837041, 7806278269 }, -- рабочие брюки, чёрные карго
		Color = Color3.fromRGB(69, 88, 70),
		Hat = 48474313, -- Red Roblox Cap
	},
	{
		Name = "Student",
		Shirts = { 7603603884, 1042309314 }, -- серое и бордовое худи
		Pants = { 9328549614, 10926399681 }, -- синие и чёрные джинсы
		Color = Color3.fromRGB(105, 66, 81),
		Hair = 63690008, -- Pal Hair
	},
	{
		Name = "Elder",
		Shirts = { 6090531114, 6015126804 }, -- вязаный и цветочный кардиганы
		Pants = { 9887870819, 10926399681 }, -- юбка с чулками, тёмные брюки
		Color = Color3.fromRGB(156, 135, 110),
		Hair = 82542076097067, -- Mini Dark Grey Bun
	},
	{
		Name = "Commuter",
		Shirts = { 13666622036, 75414888638472 }, -- фланель и зимняя куртка
		Pants = { 9328549614, 7806278269 }, -- джинсы и карго
		Color = Color3.fromRGB(68, 81, 108),
		Hat = 48474313, -- Red Roblox Cap
	},
}

for _, wardrobe in passengerWardrobes do
	table.freeze(wardrobe.Shirts)
	table.freeze(wardrobe.Pants)
	table.freeze(wardrobe)
end

local uiPalette = table.freeze({
	Background = Color3.fromRGB(11, 18, 27),
	Panel = Color3.fromRGB(21, 34, 47),
	Surface = Color3.fromRGB(35, 53, 68),
	Border = Color3.fromRGB(97, 124, 141),
	Text = Color3.fromRGB(246, 239, 218),
	MutedText = Color3.fromRGB(174, 192, 203),
	Primary = Color3.fromRGB(249, 187, 95),
	PrimaryText = Color3.fromRGB(33, 23, 13),
	PrimaryHover = Color3.fromRGB(255, 207, 128),
	Focus = Color3.fromRGB(143, 198, 225),
	Success = Color3.fromRGB(151, 215, 174),
	Warning = Color3.fromRGB(255, 207, 128),
	Danger = Color3.fromRGB(250, 142, 128),
	BodyFont = Enum.Font.GothamMedium,
	HeadingFont = Enum.Font.GothamBold,
	CornerRadius = UDim.new(0, 8),
	MinTouchSize = Vector2.new(48, 48),
})

return table.freeze({
	PassengerWardrobes = table.freeze(passengerWardrobes),
	UI = uiPalette,
})
