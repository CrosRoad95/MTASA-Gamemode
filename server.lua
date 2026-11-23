activeJobs = {}
local rateLimits = {}

function notifyPlayer(player, message, kind)
	if isElement(player) then
		triggerClientEvent(player, "rpg:notify", resourceRoot, tostring(message), kind or "info")
	end
end

function isPlayerLoggedIn(player)
	return isElement(player) and getAccountForPlayer(player) ~= false
end

function checkRateLimit(player, name, milliseconds)
	local now = getTickCount()
	rateLimits[player] = rateLimits[player] or {}
	if (rateLimits[player][name] or 0) > now then
		return false
	end
	rateLimits[player][name] = now + milliseconds
	return true
end

function distanceFromPoint(player, point)
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, point[1], point[2], point[3])
end

function moneyToDatabase(cents)
	cents = math.max(0, math.floor(tonumber(cents) or 0))
	return ("%d.%02d"):format(math.floor(cents / 100), cents % 100)
end

function getPlayerProfile(player)
	local account = getAccountForPlayer(player)
	if not account then
		return false
	end

	local job = activeJobs[player]
	return {
		username = account.username,
		moneyCents = account.moneyCents,
		level = account.level,
		experience = account.experience,
		faction = account.faction,
		licenses = account.licenses,
		inventory = account.inventory,
		vehicles = account.vehicles,
		wardrobe = account.wardrobe,
		skin = account.skin,
		bankCents = account.bankCents or 0,
		properties = account.properties or {},
		organization = account.organization or false,
		job = job and job.key or false,
		adminRank = account.adminRank or 0,
	}
end

function sendPlayerProfile(player)
	local profile = getPlayerProfile(player)
	if profile then
		triggerClientEvent(player, "rpg:profile", resourceRoot, profile)
	end
end

function savePlayerAccount(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	async(function()
		awaitQuery(
			"UPDATE accounts SET money=?, level=?, experience=?, faction=?, last_ip=?, last_serial=? WHERE id=?",
			moneyToDatabase(account.moneyCents),
			account.level,
			account.experience,
			account.faction or nil,
			getPlayerIP(player),
			getPlayerSerial(player),
			account.id
		)
	end)
	saveInventoryForPlayer(player)
end

addEvent("rpg:serverAction", true)
addEventHandler("rpg:serverAction", resourceRoot, function(action, argument)
	local player = client
	if not isPlayerLoggedIn(player) or type(action) ~= "string" then
		return
	end

	if action == "open" then
		sendPlayerProfile(player)
		return
	end

	triggerEvent("rpg:internalAction", resourceRoot, player, action, argument)
end)

addEventHandler("onResourceStart", resourceRoot, function()
	for key, shop in pairs(RPG_CONFIG.shops) do
		local position = shop.position
		local color = { 80, 180, 245 }
		local icon = 17

		if key == "clothes" then
			color = { 180, 105, 240 }
			icon = 45
		elseif key == "tuning" then
			color = { 250, 155, 65 }
			icon = 27
		end

		createMarker(
			position[1],
			position[2],
			position[3] - 1,
			"cylinder",
			1.4,
			color[1],
			color[2],
			color[3],
			150
		)
		createBlip(
			position[1],
			position[2],
			position[3],
			icon,
			2,
			color[1],
			color[2],
			color[3],
			255,
			0,
			250
		)
	end

	local school = RPG_CONFIG.drivingLicense.school
	createMarker(school.x, school.y, school.z - 1, "cylinder", 1.5, 75, 175, 245, 160)
	createBlip(school.x, school.y, school.z, 55, 2, 75, 175, 245, 255, 0, 250)

	for _, job in pairs(RPG_CONFIG.jobs) do
		createMarker(
			job.start[1],
			job.start[2],
			job.start[3] - 1,
			"cylinder",
			1.2,
			75,
			200,
			150,
			130
		)
	end
end)

addEventHandler("onPlayerJoin", root, function()
	local player = source
	setPlayerHudComponentVisible(player, "all", false)
	setTimer(function()
		if isElement(player) then
			triggerClientEvent(player, "rpg:showAuth", resourceRoot)
		end
	end, 750, 1)
end)

addEventHandler("onPlayerSpawn", root, function()
	setPlayerHudComponentVisible(source, "all", false)
end)

addEventHandler("onPlayerQuit", root, function()
	local player = source
	savePlayerAccount(player)
	saveOwnedVehiclesForPlayer(player, true)
	cleanPlayerJob(player)
	cleanPlayerLicenseTrial(player)
	stopPlayerFactionDuty(player)
	clearAccountForPlayer(player)
	rateLimits[player] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		flushAccountForPlayer(player)
		flushOwnedVehiclesImmediately(player)
	end
end)

setTimer(function()
	for _, player in ipairs(getElementsByType("player")) do
		if isPlayerLoggedIn(player) then
			savePlayerAccount(player)
			saveOwnedVehiclesForPlayer(player, false)
		end
	end
end, RPG_CONFIG.autosaveMinutes * 60000, 0)

addEvent("rpg:databaseReady", false)
addEventHandler("rpg:databaseReady", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		triggerClientEvent(player, "rpg:showAuth", resourceRoot)
	end
end)

addCommandHandler("konto", function(player)
	if not isPlayerLoggedIn(player) then
		triggerClientEvent(player, "rpg:showAuth", resourceRoot)
		return
	end

	sendPlayerProfile(player)
	triggerClientEvent(player, "rpg:toggle", resourceRoot, true)
end)
