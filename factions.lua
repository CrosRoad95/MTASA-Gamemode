local dutyVehicles = {}
local restrainedPlayers = {}
local serviceModels = { police = 596, fire = 407, ems = 416 }

function isPlayerRestrained(player)
	return restrainedPlayers[player] ~= nil
end

function removePlayerRestraint(player)
	if not restrainedPlayers[player] then
		return false
	end
	restrainedPlayers[player] = nil
	if isElement(player) then
		setElementFrozen(player, false)
	end
	return true
end

function isPlayerOnFactionDuty(player, factionKey)
	local vehicle = dutyVehicles[player]
	return getFactionForPlayer(player) == factionKey and vehicle and isElement(vehicle) or false
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, factionKey)
	if action ~= "joinFaction" then
		return
	end

	local faction = tostring(factionKey or "")
	local definition = RPG_CONFIG.factions[faction]
	local account = getAccountForPlayer(player)
	if not definition then
		return
	end
	if account.faction then
		notifyPlayer(player, "Najpierw opuść obecną frakcję przez administrację.", "error")
		return
	end

	async(function()
		awaitQuery(
			"INSERT INTO faction_applications (account_id, faction, status) VALUES (?, ?, 'pending') ON DUPLICATE KEY UPDATE status='pending', reviewed_by=NULL, created_at=CURRENT_TIMESTAMP",
			account.id,
			faction
		)
		notifyPlayer(player, "Podanie do frakcji " .. definition.label .. " zapisane.", "success")
	end)
end)

addCommandHandler("duty", function(player)
	if not isPlayerLoggedIn(player) then
		return
	end
	local faction = getFactionForPlayer(player)
	if not faction then
		notifyPlayer(player, "Nie należysz do frakcji.", "error")
		return
	end

	local vehicle = dutyVehicles[player]
	if vehicle and isElement(vehicle) then
		destroyElement(vehicle)
		dutyVehicles[player] = nil
		notifyPlayer(player, "Zakończono służbę.", "success")
		return
	end

	local spawn = RPG_CONFIG.factions[faction].spawn
	vehicle =
		createVehicle(serviceModels[faction], spawn.x + 4, spawn.y, spawn.z, 0, 0, spawn.rotation)
	if not vehicle then
		notifyPlayer(player, "Nie udało się utworzyć pojazdu służbowego.", "error")
		return
	end

	dutyVehicles[player] = vehicle
	warpPedIntoVehicle(player, vehicle)
	notifyPlayer(
		player,
		"Rozpoczęto służbę: " .. RPG_CONFIG.factions[faction].label .. ".",
		"success"
	)
end)

addCommandHandler("fcall", function(player, _, ...)
	local faction = getFactionForPlayer(player)
	local message = table.concat({ ... }, " ")
	if not faction or not dutyVehicles[player] or message == "" then
		notifyPlayer(player, "Użycie: /fcall wiadomość podczas służby.", "error")
		return
	end

	for _, target in ipairs(getElementsByType("player")) do
		if getFactionForPlayer(target) == faction and dutyVehicles[target] then
			outputChatBox(
				"[SŁUŻBA] " .. getPlayerName(player) .. ": " .. message,
				target,
				100,
				200,
				255
			)
		end
	end
end)

addCommandHandler("heal", function(player, _, targetName)
	if getFactionForPlayer(player) ~= "ems" or not dutyVehicles[player] then
		notifyPlayer(player, "Ratownik musi być na służbie.", "error")
		return
	end

	local target = targetName and getPlayerFromName(targetName)
	if not target then
		notifyPlayer(player, "Użycie: /heal nick", "error")
		return
	end

	local x, y, z = getElementPosition(player)
	local tx, ty, tz = getElementPosition(target)
	if getDistanceBetweenPoints3D(x, y, z, tx, ty, tz) > 5 then
		notifyPlayer(player, "Podejdź bliżej.", "error")
		return
	end

	setElementHealth(target, math.min(100, getElementHealth(target) + 35))
	notifyPlayer(target, "Ratownik udzielił Ci pomocy.", "success")
end)

addCommandHandler("odholuj", function(player, _, targetName)
	if getFactionForPlayer(player) ~= "police" or not dutyVehicles[player] then
		notifyPlayer(player, "Policjant musi być na służbie.", "error")
		return
	end

	local target = targetName and getPlayerFromName(targetName)
	local vehicle = target and getPedOccupiedVehicle(target)
	if not vehicle or getPedOccupiedVehicleSeat(target) ~= 0 then
		notifyPlayer(player, "Gracz musi prowadzić pojazd.", "error")
		return
	end

	if saveOwnedVehicle(vehicle) then
		destroyElement(vehicle)
		notifyPlayer(target, "Pojazd odholowany przez policję.", "error")
	else
		destroyElement(vehicle)
		notifyPlayer(target, "Pojazd odholowany przez policję.", "error")
	end
end)

addCommandHandler("gas", function(player)
	if getFactionForPlayer(player) ~= "fire" or not dutyVehicles[player] then
		notifyPlayer(player, "Strażak musi być na służbie.", "error")
		return
	end

	local x, y, z = getElementPosition(player)
	for _, fire in ipairs(getElementsByType("fire", root, true)) do
		local fx, fy, fz = getElementPosition(fire)
		if getDistanceBetweenPoints3D(x, y, z, fx, fy, fz) <= 18 then
			destroyElement(fire)
			notifyPlayer(player, "Ogień ugaszony.", "success")
			return
		end
	end
	notifyPlayer(player, "W pobliżu nie ma pożaru.")
end)

addCommandHandler("kajdanki", function(player, _, targetName)
	if getFactionForPlayer(player) ~= "police" or not dutyVehicles[player] then
		notifyPlayer(player, "Policjant musi być na służbie.", "error")
		return
	end
	local target = targetName and getPlayerFromName(targetName)
	if not target or target == player or not isPlayerLoggedIn(target) then
		notifyPlayer(player, "Użycie: /kajdanki nick", "error")
		return
	end
	if getWantedLevel(target) < 1 then
		notifyPlayer(player, "Możesz zakuć tylko osobę poszukiwaną.", "error")
		return
	end
	local x, y, z = getElementPosition(player)
	local tx, ty, tz = getElementPosition(target)
	if
		getDistanceBetweenPoints3D(x, y, z, tx, ty, tz) > 4
		or getElementDimension(player) ~= getElementDimension(target)
		or getElementInterior(player) ~= getElementInterior(target)
	then
		notifyPlayer(player, "Podejdź do zatrzymywanej osoby.", "error")
		return
	end

	if restrainedPlayers[target] then
		restrainedPlayers[target] = nil
		setElementFrozen(target, false)
		notifyPlayer(target, "Policjant zdjął kajdanki.", "success")
		notifyPlayer(player, "Zdjęto kajdanki.", "success")
		return
	end

	restrainedPlayers[target] = getAccountForPlayer(player).id
	setElementFrozen(target, true)
	notifyPlayer(target, "Zostałeś zatrzymany. Policjant założył Ci kajdanki.", "error")
	notifyPlayer(player, "Zatrzymano gracza.", "success")
end)

addEventHandler("onPlayerWasted", root, function()
	if restrainedPlayers[source] then
		restrainedPlayers[source] = nil
		setElementFrozen(source, false)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	restrainedPlayers[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for target in pairs(restrainedPlayers) do
		if isElement(target) then
			setElementFrozen(target, false)
		end
	end
end)

function stopPlayerFactionDuty(player)
	local vehicle = dutyVehicles[player]
	if vehicle and isElement(vehicle) then
		destroyElement(vehicle)
	end
	dutyVehicles[player] = nil
end
