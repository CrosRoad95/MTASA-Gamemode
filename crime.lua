local activeStoreRobberies = {}
local activeRobberyByPlayer = {}
local storeCooldowns = {}

local function configuredStores()
	local crime = RPG_CONFIG.crime
	if type(crime.stores) == "table" and #crime.stores > 0 then
		return crime.stores
	end
	local shop = RPG_CONFIG.shops.items
	return {{
		key = "default",
		label = shop.label or "Sklep 24/7",
		position = shop.position,
		interior = crime.storeInterior or 0,
		dimension = crime.storeDimension or 0,
	}}
end

local function findNearbyStore(player)
	local crime = RPG_CONFIG.crime
	local nearest, nearestDistance
	for index, store in ipairs(configuredStores()) do
		local position = type(store) == "table" and store.position
		if type(position) == "table" and #position >= 3
			and getElementInterior(player) == (tonumber(store.interior) or tonumber(crime.storeInterior) or 0)
			and getElementDimension(player) == (tonumber(store.dimension) or tonumber(crime.storeDimension) or 0) then
			local distance = distanceFromPoint(player, position)
			if distance <= math.max(1, tonumber(crime.startDistance) or 4) and (not nearestDistance or distance < nearestDistance) then
				nearest = { key = tostring(store.key or index), label = tostring(store.label or "Sklep 24/7"), position = position }
				nearestDistance = distance
			end
		end
	end
	return nearest
end

local function robberyCount()
	local count = 0
	for _ in pairs(activeStoreRobberies) do count = count + 1 end
	return count
end

local function nearbyPoliceCount()
	local count = 0
	for _, player in ipairs(getFactionDutyPlayers("police")) do
		if isPlayerLoggedIn(player) then count = count + 1 end
	end
	return count
end

local function buildCrimeStatus()
	local result = {}
	local now = getTickCount()
	for index, store in ipairs(configuredStores()) do
		local key = tostring(store.key or index)
		result[#result + 1] = {
			key = key,
			active = activeStoreRobberies[key] ~= nil,
			cooldownSeconds = math.max(0, math.ceil(((storeCooldowns[key] or 0) - now) / 1000)),
		}
	end
	return result
end

local function broadcastCrimeStatus()
	local status = buildCrimeStatus()
	for _, player in ipairs(getElementsByType("player")) do
		if isPlayerLoggedIn(player) then
			triggerClientEvent(player, "rpg:crimeStatus", resourceRoot, status)
		end
	end
end

local function sendCrimeStatus(player)
	if isElement(player) and isPlayerLoggedIn(player) then
		triggerClientEvent(player, "rpg:crimeStatus", resourceRoot, buildCrimeStatus())
	end
end

local function setCrimeWaypoint(player, value)
	local index = math.floor(tonumber(value) or 0)
	local store = configuredStores()[index]
	if not store or type(store.position) ~= "table" or #store.position < 3 then return end
	triggerClientEvent(player, "rpg:crimeWaypoint", resourceRoot,
		store.position[1], store.position[2], store.position[3], store.label or "Sklep 24/7")
end

local function clearRobbery(state)
	if not state or activeStoreRobberies[state.store.key] ~= state then return false end
	if state.timer and isTimer(state.timer) then killTimer(state.timer) end
	activeStoreRobberies[state.store.key] = nil
	if activeRobberyByPlayer[state.player] == state then activeRobberyByPlayer[state.player] = nil end
	broadcastCrimeStatus()
	return true
end

local function notifyPoliceOfRobbery(position, message)
	local color = RPG_CONFIG.crime.alertColor
	for _, officer in ipairs(getFactionDutyPlayers("police")) do
		if isPlayerLoggedIn(officer) then
			outputChatBox(message, officer, color[1], color[2], color[3], false)
			triggerClientEvent(officer, "rpg:lawWaypoint", resourceRoot, position[1], position[2], position[3])
		end
	end
end

local function siteMessage(template, store)
	return tostring(template or "Alarm w sklepie 24/7."):gsub("{store}", store.label)
end

local function failStoreRobbery(state, reason)
	if not clearRobbery(state) then return end
	local player = state.player
	if isElement(player) then notifyPlayer(player, reason or RPG_CONFIG.crime.messages.aborted, "error") end
	notifyPoliceOfRobbery(state.store.position, siteMessage(RPG_CONFIG.crime.messages.policeEscape, state.store))
end

local function completeStoreRobbery(state)
	if activeStoreRobberies[state.store.key] ~= state then return end
	local player = state.player
	local currentStore = isElement(player) and findNearbyStore(player) or nil
	if not isElement(player) or not isPlayerLoggedIn(player) or getElementHealth(player) <= 0
		or getPedOccupiedVehicle(player) or not currentStore or currentStore.key ~= state.store.key then
		failStoreRobbery(state)
		return
	end

	clearRobbery(state)
	local crime = RPG_CONFIG.crime
	local minimumReward = math.max(0, math.floor(tonumber(crime.minimumRewardCents) or 0))
	local maximumReward = math.max(minimumReward, math.floor(tonumber(crime.maximumRewardCents) or minimumReward))
	local reward = math.random(minimumReward, maximumReward)
	local skillMultiplier = getPlayerSkillRewardMultiplier(player, "robbery")
	reward = math.floor(reward * skillMultiplier)
	giveMoneyToPlayer(player, reward, "napad na sklep")
	addWantedLevel(player, crime.successWantedLevel, crime.messages.successCrime)
	if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(player, "robbery", 25) end
	if type(trackAchievementProgress) == "function" then trackAchievementProgress(player, "robbery", 1) end
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "robbery", 1) end
	notifyPlayer(player, (crime.messages.success or "Napad udany. Zdobyto %d,%02d zł."):format(
		math.floor(reward / 100), reward % 100), "success")
	notifyPoliceOfRobbery(state.store.position, siteMessage(crime.messages.policeSuccess, state.store))
end

local function startStoreRobbery(player)
	local crime = RPG_CONFIG.crime
	if not crime.enabled then return end
	if activeRobberyByPlayer[player] then
		notifyPlayer(player, crime.messages.active, "error")
		return
	end
	local store = findNearbyStore(player)
	if getPedOccupiedVehicle(player) or not store then
		notifyPlayer(player, crime.messages.locationRequired, "error")
		return
	end
	if activeStoreRobberies[store.key] then
		notifyPlayer(player, crime.messages.siteActive or "W tym sklepie trwa już napad.", "error")
		return
	end
	if robberyCount() >= math.max(1, math.floor(tonumber(crime.maximumConcurrentRobberies) or 4)) then
		notifyPlayer(player, crime.messages.cityActive or "Policja obsługuje już maksymalną liczbę napadów.", "error")
		return
	end
	if nearbyPoliceCount() < math.max(0, math.floor(tonumber(crime.minimumPoliceOnDuty) or 0)) then
		notifyPlayer(player, crime.messages.tooFewPolice, "error")
		return
	end
	if not checkRateLimit(player, "storeRobbery:" .. store.key, crime.cooldownMs) then return end
	local now = getTickCount()
	if now < (storeCooldowns[store.key] or 0) then
		notifyPlayer(player, crime.messages.siteCooldown or crime.messages.globalCooldown, "error")
		return
	end

	local duration = math.max(1000, math.floor(tonumber(crime.durationMs) or 1000))
	local state = { player = player, store = store, startedAt = now }
	activeStoreRobberies[store.key] = state
	activeRobberyByPlayer[player] = state
	storeCooldowns[store.key] = now + math.max(0, tonumber(crime.storeCooldownMs or crime.globalCooldownMs) or duration)
	broadcastCrimeStatus()
	addWantedLevel(player, crime.alarmWantedLevel, crime.messages.alarmCrime)
	notifyPlayer(player, siteMessage(crime.messages.started, store), "info")
	notifyPoliceOfRobbery(store.position, siteMessage(crime.messages.policeStart, store))
	state.timer = setTimer(function()
		if activeStoreRobberies[store.key] ~= state then return end
		if not isElement(player) then clearRobbery(state) return end
		local currentStore = findNearbyStore(player)
		if not isPlayerLoggedIn(player) or getElementHealth(player) <= 0 or getPedOccupiedVehicle(player)
			or not currentStore or currentStore.key ~= store.key then
			failStoreRobbery(state)
			return
		end
		if getTickCount() - state.startedAt >= duration then completeStoreRobbery(state) end
	end, math.max(250, math.min(1000, tonumber(crime.validationIntervalMs) or 1000)), 0)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshCrimeStatus" then
		if checkRateLimit(player, "crimeStatus", 1000) then sendCrimeStatus(player) end
		return
	end
	if action == "setCrimeWaypoint" then
		if checkRateLimit(player, "crimeWaypoint", 750) then setCrimeWaypoint(player, value) end
		return
	end
	if action == "startStoreRobbery" and isElement(player) and isPlayerLoggedIn(player) then
		startStoreRobbery(player)
	end
end)

addEventHandler("onPlayerWasted", root, function()
	local state = activeRobberyByPlayer[source]
	if state then failStoreRobbery(state, RPG_CONFIG.crime.messages.unconscious) end
end)

addEventHandler("onPlayerQuit", root, function()
	local state = activeRobberyByPlayer[source]
	if state then clearRobbery(state) end
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, state in pairs(activeStoreRobberies) do clearRobbery(state) end
end)
