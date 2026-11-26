local incidents = {}
local nextIncidentId = 0
local locations = RPG_CONFIG.fireIncidents.locations
local fireVisualPatchesByPlayer = {}

local function buildDispatchState()
	local state = {}
	for _, incident in pairs(incidents) do
		local remaining = 0
		for _, patch in ipairs(incident.patches) do
			if not patch.extinguished then remaining = remaining + 1 end
		end
		state[#state + 1] = {
			id = incident.id,
			label = incident.label,
			x = incident.x,
			y = incident.y,
			z = incident.z,
			remaining = remaining,
			total = #incident.patches,
		}
	end
	table.sort(state, function(first, second) return first.id < second.id end)
	return state
end

local function getFirePatchId(incidentId, patchIndex)
	return tostring(incidentId) .. ":" .. tostring(patchIndex)
end

local function buildNearbyFireWorldState(player)
	local state, indexed = {}, {}
	if not isElement(player) or getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return state, indexed
	end
	local px, py, pz = getElementPosition(player)
	local range = math.max(50, math.min(1000, tonumber(RPG_CONFIG.fireIncidents.visualSyncDistance) or 350))
	local rangeSquared = range * range
	for _, incident in pairs(incidents) do
		for index, patch in ipairs(incident.patches) do
			if not patch.extinguished then
				local dx, dy, dz = px - patch.x, py - patch.y, pz - patch.z
				if dx * dx + dy * dy + dz * dz <= rangeSquared then
					local id = getFirePatchId(incident.id, index)
					local row = { id = id, x = patch.x, y = patch.y, z = patch.z, size = RPG_CONFIG.fireIncidents.fireSize }
					state[#state + 1] = row
					indexed[id] = row
				end
			end
		end
	end
	return state, indexed
end

local function syncFireWorldForPlayer(player, fullState, deferDelta)
	if not isElement(player) or not isPlayerLoggedIn(player) then
		fireVisualPatchesByPlayer[player] = nil
		return false, {}, {}
	end
	local state, indexed = buildNearbyFireWorldState(player)
	local added, removed = {}, {}
	if fullState then
		triggerClientEvent(player, "rpg:fireWorld", resourceRoot, state)
	else
		local previous = fireVisualPatchesByPlayer[player] or {}
		for id, patch in pairs(indexed) do
			if not previous[id] then added[#added + 1] = patch end
		end
		for id in pairs(previous) do
			if not indexed[id] then removed[#removed + 1] = id end
		end
		if not deferDelta and (#added > 0 or #removed > 0) then
			triggerClientEvent(player, "rpg:fireWorldDelta", resourceRoot, added, removed)
		end
	end
	fireVisualPatchesByPlayer[player] = next(indexed) and indexed or nil
	return true, added, removed
end

local function syncFireWorldForPlayers()
	if not next(incidents) and not next(fireVisualPatchesByPlayer) then return end
	local groups = {}
	for _, player in ipairs(getElementsByType("player")) do
		if isPlayerLoggedIn(player) then
			local _, added, removed = syncFireWorldForPlayer(player, false, true)
			if #added > 0 or #removed > 0 then
				local addedIds = {}
				for _, patch in ipairs(added) do addedIds[#addedIds + 1] = patch.id end
				table.sort(addedIds)
				table.sort(removed)
				local key = table.concat(addedIds, ",") .. "|" .. table.concat(removed, ",")
				local group = groups[key]
				if not group then
					group = { players = {}, added = added, removed = removed }
					groups[key] = group
				end
				group.players[#group.players + 1] = player
			end
		end
	end
	for player in pairs(fireVisualPatchesByPlayer) do
		if not isElement(player) then fireVisualPatchesByPlayer[player] = nil end
	end
	for _, group in pairs(groups) do
		triggerClientEvent(group.players, "rpg:fireWorldDelta", resourceRoot, group.added, group.removed)
	end
end

function syncFireIncidentsForPlayer(player)
	if not isElement(player) then return false end
	local available = isPlayerOnFactionDuty(player, "fire")
	triggerClientEvent(player, "rpg:fireIncidents", resourceRoot, available and buildDispatchState() or {}, available)
	return true
end

local function updateDutyRoster()
	for _, player in ipairs(getFactionDutyPlayers("fire")) do
		syncFireIncidentsForPlayer(player)
	end
end

local function removeIncident(id, message)
	local incident = incidents[id]
	if not incident then return false end
	if incident.expiryTimer and isTimer(incident.expiryTimer) then killTimer(incident.expiryTimer) end
	incidents[id] = nil
	syncFireWorldForPlayers()
	updateDutyRoster()
	if message then
		for _, player in ipairs(getFactionDutyPlayers("fire")) do
			notifyPlayer(player, message, "info")
		end
	end
	return true
end

local function chooseLocation()
	local candidates = {}
	for _, location in ipairs(locations) do
		local safe = true
		for _, incident in pairs(incidents) do
			local distance = getDistanceBetweenPoints2D(
				location.position[1], location.position[2], incident.x, incident.y
			)
			if distance < RPG_CONFIG.fireIncidents.maximumSpawnDistance then
				safe = false
				break
			end
		end
		if safe then candidates[#candidates + 1] = location end
	end
	if #candidates == 0 then return false end
	return candidates[math.random(1, #candidates)]
end

local function spawnIncident()
	local settings = RPG_CONFIG.fireIncidents
	if not settings.enabled or #locations == 0 then return false end
	local count = 0
	for _ in pairs(incidents) do count = count + 1 end
	if count >= settings.maximumActive or math.random(1, 100) > settings.spawnChancePercent then return false end
	local location = chooseLocation()
	if not location then return false end

	nextIncidentId = nextIncidentId + 1
	local incident = {
		id = nextIncidentId,
		label = location.label,
		x = location.position[1],
		y = location.position[2],
		z = location.position[3],
		patches = {},
		contributors = {},
	}
	for index, offset in ipairs(settings.patchOffsets) do
		incident.patches[index] = {
			x = incident.x + (tonumber(offset[1]) or 0),
			y = incident.y + (tonumber(offset[2]) or 0),
			z = incident.z + (tonumber(offset[3]) or 0),
			extinguished = false,
		}
	end
	if #incident.patches == 0 then return false end
	incidents[incident.id] = incident
	incident.expiryTimer = setTimer(function(id)
		removeIncident(id, "Pożar w rejonie " .. incident.label .. " wygasł.")
	end, settings.incidentLifetimeMinutes * 60000, 1, incident.id)

	syncFireWorldForPlayers()
	updateDutyRoster()
	for _, player in ipairs(getFactionDutyPlayers("fire")) do
		notifyPlayer(player, "Nowe zgłoszenie: pożar w rejonie " .. incident.label .. ". Otwórz F6 → Frakcje.", "error")
	end
	return true
end

local function extinguishNearestPatch(player)
	if not isPlayerLoggedIn(player) or not isPlayerOnFactionDuty(player, "fire") then
		notifyPlayer(player, "Do obsługi pożaru potrzebujesz służby straży pożarnej.", "error")
		return
	end
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		notifyPlayer(player, "Pożary miejskie są dostępne poza wnętrzami.", "error")
		return
	end
	if not checkRateLimit(player, "fireExtinguish", RPG_CONFIG.fireIncidents.extinguishCooldownMs) then return end
	local px, py, pz = getElementPosition(player)
	local selectedIncident, selectedPatch, selectedDistance
	for _, incident in pairs(incidents) do
		for index, patch in ipairs(incident.patches) do
			if not patch.extinguished then
				local distance = getDistanceBetweenPoints3D(px, py, pz, patch.x, patch.y, patch.z)
				if distance <= RPG_CONFIG.fireIncidents.extinguishDistance and (not selectedDistance or distance < selectedDistance) then
					selectedIncident, selectedPatch, selectedDistance = incident, index, distance
				end
			end
		end
	end
	if not selectedIncident then
		notifyPlayer(player, "Podejdź do aktywnego ogniska pożaru, aby je ugasić.", "error")
		return
	end

	local patch = selectedIncident.patches[selectedPatch]
	patch.extinguished = true
	if recordWorkJobProgress then recordWorkJobProgress(player, "firefighter", 1) end
	syncFireWorldForPlayers()
	local account = getAccountForPlayer(player)
	selectedIncident.contributors[account.id] = player
	local baseReward = math.floor(RPG_CONFIG.fireIncidents.rewardCents / #selectedIncident.patches)
	local multiplier = getFactionServiceMultiplier and getFactionServiceMultiplier(player) or 1
	local reward = math.floor(baseReward * multiplier * getPlayerSkillRewardMultiplier(player, "fire_extinguish"))
	grantPlayerSkillExperience(player, "fire_extinguish", 10)
	trackCityProjectProgress(player, "city_safety", 1)
	if reward > 0 then giveMoneyToPlayer(player, reward, "akcja straży pożarnej") end
	local remaining = 0
	for _, entry in ipairs(selectedIncident.patches) do
		if not entry.extinguished then remaining = remaining + 1 end
	end
	if remaining > 0 then
		notifyPlayer(player, ("Ognisko ugaszone. Pozostałe: %d. Premia: %s zł."):format(remaining, moneyToDatabase(reward)), "success")
		updateDutyRoster()
		return
	end

	local contributors = selectedIncident.contributors
	removeIncident(selectedIncident.id)
	for accountId, contributor in pairs(contributors) do
		if isElement(contributor) and getAccountForPlayer(contributor) and tonumber(getAccountForPlayer(contributor).id) == tonumber(accountId) then
			trackAchievementProgress(contributor, "fire_extinguished", 1)
			notifyPlayer(contributor, "Pożar opanowany. Dziękujemy za udział w akcji.", "success")
		end
	end
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "requestFireIncidents" then
		syncFireWorldForPlayer(player, true)
		syncFireIncidentsForPlayer(player)
	elseif action == "refreshFireIncidents" then
		syncFireIncidentsForPlayer(player)
	elseif action == "extinguishFireIncident" then
		extinguishNearestPatch(player)
	elseif action == "setFireWaypoint" then
		local id = math.floor(tonumber(value) or 0)
		local incident = incidents[id]
		if incident and isPlayerOnFactionDuty(player, "fire") then
			triggerClientEvent(player, "rpg:fireWaypoint", resourceRoot, incident.x, incident.y, incident.z)
		end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	math.randomseed(getRealTime().timestamp + getTickCount())
	if not RPG_CONFIG.fireIncidents.enabled then return end
	setTimer(spawnIncident, RPG_CONFIG.fireIncidents.spawnIntervalMs, 0)
	setTimer(syncFireWorldForPlayers,
		math.max(1000, math.min(30000, tonumber(RPG_CONFIG.fireIncidents.visualSyncIntervalMs) or 5000)), 0)
end)

addEventHandler("onPlayerQuit", root, function()
	fireVisualPatchesByPlayer[source] = nil
end)
