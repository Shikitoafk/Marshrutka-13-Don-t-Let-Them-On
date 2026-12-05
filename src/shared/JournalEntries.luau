--!strict

local AnomalyTypes = require(script.Parent.AnomalyTypes)

local anomalies: { string } = {}
for _, entry in AnomalyTypes do
	table.insert(anomalies, entry.Id)
end

return table.freeze({
	DiscoveryReward = 25,
	Anomalies = table.freeze(anomalies),
	Events = table.freeze({ "WindowKnock", "RoofBang", "FigureOnRoad", "PhoneRing", "Stare", "BackSeatFigure", "Jumpscare", "Breakdown", "FakeStop" }),
	Endings = table.freeze({ "Good", "Bad" }),
})
