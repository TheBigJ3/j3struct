--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local Value = require(ReplicatedStorage.Shared.Core.Value)
local PerformanceTier = require(script.Parent.Parent.Performance.PerformanceTier)
local PerformanceBenchmark = require(script.Parent.Parent.Performance.PerformanceBenchmark)
local PerformanceConfig = require(script.Parent.Parent.Performance.PerformanceConfig)

type Tier = PerformanceTier.Tier

local PerformanceController = {
	tier = Value.valueCreate(PerformanceConfig.START_TIER) :: Value.Value<Tier>,
	autoTier = Value.valueCreate(PerformanceConfig.START_TIER) :: Value.Value<Tier>,
}

local measured: Tier = PerformanceConfig.START_TIER
local score: number? = nil
local graphicsCap: Tier = "Ultra"
local drops = 0
local override: Tier? = nil
local focused = true

local function performanceGetGraphicsCap(): Tier
	local level = UserGameSettings.SavedQualityLevel
	if level == Enum.SavedQualitySetting.Automatic then
		return "Ultra"
	end
	local n = level.Value
	return if n <= 3 then "Low" elseif n <= 5 then "Medium" elseif n <= 8 then "High" else "Ultra"
end

local function performanceTierFromScore(value: number): Tier
	for _, entry in PerformanceConfig.SCORE_TIERS do
		if value >= entry.score then
			return entry.tier
		end
	end
	return "Low"
end

local function performanceGetCap(): Tier
	return PerformanceTier.performanceTierMin(measured, graphicsCap)
end

local function performanceRecompute()
	local auto = PerformanceTier.performanceTierFromRank(PerformanceTier.performanceTierRank(performanceGetCap()) - drops)
	local tier = override or auto
	Value.valueSet(PerformanceController.autoTier, auto)
	Value.valueSet(PerformanceController.tier, tier)
	local player = Players.LocalPlayer
	player:SetAttribute("PerformanceTier", tier)
	player:SetAttribute("PerformanceScore", if score then math.round(score * 100) / 100 else nil)
	player:SetAttribute("PerformanceGraphicsCap", graphicsCap)
	player:SetAttribute("PerformanceDrops", drops)
end

local function performanceStartBackstop()
	local frames, elapsed = 0, 0
	local badSeconds, goodSeconds = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		if not focused or override then
			frames, elapsed = 0, 0
			return
		end
		frames += 1
		elapsed += dt
		if elapsed < 1 then
			return
		end
		local fps = frames / elapsed
		frames, elapsed = 0, 0
		if fps < PerformanceConfig.LOW_FPS then
			badSeconds += 1
			goodSeconds = 0
		elseif fps >= PerformanceConfig.GOOD_FPS then
			goodSeconds += 1
			badSeconds = 0
		else
			badSeconds = 0
		end
		local rank = PerformanceTier.performanceTierRank(PerformanceController.tier.current)
		if badSeconds >= PerformanceConfig.DOWN_AFTER_SECONDS and rank > 1 then
			drops += 1
			badSeconds = 0
			performanceRecompute()
		elseif goodSeconds >= PerformanceConfig.UP_AFTER_SECONDS and drops > 0 then
			drops -= 1
			goodSeconds = 0
			performanceRecompute()
		end
	end)
end

function PerformanceController.performanceGetTier(): Tier
	return PerformanceController.tier.current
end

function PerformanceController.performanceGetScore(): number?
	return score
end

function PerformanceController.performanceSetOverride(tier: Tier?)
	override = tier
	performanceRecompute()
end

function PerformanceController.performanceStartController()
	graphicsCap = performanceGetGraphicsCap()
	UserGameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
		graphicsCap = performanceGetGraphicsCap()
		performanceRecompute()
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	performanceRecompute()
	performanceStartBackstop()
	task.spawn(function()
		task.wait(PerformanceConfig.BENCHMARK_DELAY)
		local measuredScore = PerformanceBenchmark.performanceMeasure() / PerformanceConfig.REFERENCE_RATE
		score = measuredScore
		measured = performanceTierFromScore(measuredScore)
		performanceRecompute()
	end)
end

return PerformanceController
