local parkingMarkers = {}

local function findNearbyMeter(player)
	if type(RPG_CONFIG.parking) ~= "table" or RPG_CONFIG.parking.enabled ~= true then return false end
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then return false end
	local nearest, nearestDistance
	for key, meter in pairs(RPG_CONFIG.parking.meters) do
		local distance = distanceFromPoint(player, meter.position)
		if distance <= RPG_CONFIG.parking.interactionDistance and (not nearestDistance or distance < nearestDistance) then
			nearest = { key = key, definition = meter }
			nearestDistance = distance
		end
	end
	return nearest
end

local function getPlayerParkingVehicle(player)
	local vehicle = getPedOccupiedVehicle(player)
	if not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 then return false end
	local vehicleId = getOwnedVehicleIdForPlayer(player, vehicle)
	if not vehicleId then return false end
	return vehicle, vehicleId
end

local function vehicleCanBuyTicket(player, vehicle)
	if not vehicle then return false end
	local vx, vy, vz = getElementVelocity(vehicle)
	return math.sqrt(vx * vx + vy * vy + vz * vz) * 180 <= RPG_CONFIG.parking.maximumSpeed
end

local function findNearbyPrivateVehicle(player)
	local px, py, pz = getElementPosition(player)
	local nearestId, nearestDistance
	local nearbyVehicles = getElementsWithinRange(px, py, pz,
		RPG_CONFIG.parking.inspectionDistance, "vehicle", 0, 0)
	for _, vehicle in ipairs(nearbyVehicles or {}) do
		local vehicleId = getPersistentVehicleId(vehicle)
		if vehicleId then
			local x, y, z = getElementPosition(vehicle)
			local distance = getDistanceBetweenPoints3D(px, py, pz, x, y, z)
			if distance <= RPG_CONFIG.parking.inspectionDistance and (not nearestDistance or distance < nearestDistance) then
				nearestId, nearestDistance = vehicleId, distance
			end
		end
	end
	return nearestId
end

local function sendParkingPanelData(player)
	if not isPlayerLoggedIn(player) then return end
	local meter = findNearbyMeter(player)
	local vehicle, vehicleId = getPlayerParkingVehicle(player)
	local account = getAccountForPlayer(player)
	local data = {
		nearMeter = meter ~= nil and meter ~= false,
		meterLabel = meter and meter.definition.label or false,
		canPurchase = meter ~= nil and meter ~= false and vehicleCanBuyTicket(player, vehicle),
		hasVehicle = vehicle ~= false,
		isPolice = isPlayerOnFactionDuty(player, "police") == true,
		maximumMinutes = RPG_CONFIG.parking.maximumMinutes,
		pricePerMinuteCents = RPG_CONFIG.parking.pricePerMinuteCents,
		remainingSeconds = 0,
	}
	async(function()
		if vehicleId then
			local rows = awaitQuery(
				"SELECT UNIX_TIMESTAMP(expires_at) AS expires_at, meter_key FROM parking_tickets WHERE vehicle_id=? AND owner_id=? LIMIT 1",
				vehicleId,
				account.id
			)
			if rows == false then
				if isElement(player) then triggerClientEvent(player, "rpg:parkingPanelData", resourceRoot, data) end
				return
			end
			local row = rows and rows[1]
			data.remainingSeconds = math.max(0, (tonumber(row and row.expires_at) or 0) - getRealTime().timestamp)
			local ticketMeter = row and RPG_CONFIG.parking.meters[row.meter_key]
			data.ticketMeterLabel = ticketMeter and ticketMeter.label or false
		end
		if isElement(player) then triggerClientEvent(player, "rpg:parkingPanelData", resourceRoot, data) end
	end)
end

local function inspectParkingVehicle(player)
	if not isPlayerLoggedIn(player) or not isPlayerOnFactionDuty(player, "police") then
		notifyPlayer(player, "Kontrola parkingu jest dostępna dla policji na służbie.", "error")
		return
	end
	if not findNearbyMeter(player) then
		notifyPlayer(player, "Podejdź do parkometru, aby rozpocząć kontrolę.", "error")
		return
	end
	if not checkRateLimit(player, "parkingInspection", 1200) then return end
	local vehicleId = findNearbyPrivateVehicle(player)
	if not vehicleId then
		triggerClientEvent(player, "rpg:parkingInspectionResult", resourceRoot, false, "W pobliżu nie ma prywatnego pojazdu do kontroli.")
		return
	end
	async(function()
		local rows = awaitQuery(
			"SELECT UNIX_TIMESTAMP(expires_at) AS expires_at FROM parking_tickets WHERE vehicle_id=? LIMIT 1",
			vehicleId
		)
		if rows == false then
			if isElement(player) then triggerClientEvent(player, "rpg:parkingInspectionResult", resourceRoot, false, "Nie udało się odczytać danych biletu.") end
			return
		end
		local remaining = tonumber(rows and rows[1] and rows[1].expires_at) or 0
		remaining = remaining - getRealTime().timestamp
		local valid = remaining > 0
		local message = valid
			and ("Pojazd ma ważny bilet. Pozostało %d min."):format(math.ceil(remaining / 60))
			or "Pojazd nie ma ważnego biletu parkingowego."
		if isElement(player) then triggerClientEvent(player, "rpg:parkingInspectionResult", resourceRoot, valid, message) end
	end)
end

local function purchaseParkingTicket(player, minutesValue)
	if not isPlayerLoggedIn(player) or type(RPG_CONFIG.parking) ~= "table" or not RPG_CONFIG.parking.enabled then return end
	if not checkRateLimit(player, "parkingPurchase", RPG_CONFIG.parking.purchaseCooldownMs) then return end
	local minutes = tonumber(minutesValue)
	if not minutes or minutes ~= math.floor(minutes) or minutes < 1 or minutes > RPG_CONFIG.parking.maximumMinutes then
		notifyPlayer(player, "Wybierz poprawny czas postoju w panelu parkingowym.", "error")
		return
	end
	local meter = findNearbyMeter(player)
	local vehicle, vehicleId = getPlayerParkingVehicle(player)
	if not meter or not vehicle then
		notifyPlayer(player, "Podjedź własnym pojazdem do parkometru i usiądź za kierownicą.", "error")
		return
	end
	if not vehicleCanBuyTicket(player, vehicle) then
		notifyPlayer(player, "Zatrzymaj pojazd przy parkometrze przed opłaceniem postoju.", "error")
		return
	end
	local account = getAccountForPlayer(player)
	local cost = minutes * RPG_CONFIG.parking.pricePerMinuteCents
	if account.moneyCents < cost then
		notifyPlayer(player, ("Potrzebujesz %s zł gotówki."):format(moneyToDatabase(cost)), "error")
		return
	end
	setVehicleEngineState(vehicle, false)
	account.moneyCents = account.moneyCents - cost
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	local now = getRealTime().timestamp
	async(function()
		local rows = awaitQuery(
			"SELECT UNIX_TIMESTAMP(expires_at) AS expires_at FROM parking_tickets WHERE vehicle_id=? AND owner_id=? LIMIT 1",
			vehicleId,
			account.id
		)
		if rows == false then
			account.moneyCents = account.moneyCents + cost
			if isElement(player) then setPlayerMoney(player, math.floor(account.moneyCents / 100)) end
			awaitQuery("UPDATE accounts SET money=? WHERE id=?", moneyToDatabase(account.moneyCents), account.id)
			if isElement(player) then notifyPlayer(player, "Nie udało się odczytać poprzedniego biletu. Opłata została zwrócona.", "error") end
			return
		end
		local oldExpiry = tonumber(rows and rows[1] and rows[1].expires_at) or now
		local expiresAt = math.max(now, oldExpiry) + minutes * 60
		local result = awaitQuery(
			[[INSERT INTO parking_tickets (vehicle_id, owner_id, meter_key, expires_at)
				VALUES (?, ?, ?, FROM_UNIXTIME(?)) ON DUPLICATE KEY UPDATE
				owner_id=VALUES(owner_id), meter_key=VALUES(meter_key), expires_at=VALUES(expires_at)]],
			vehicleId,
			account.id,
			meter.key,
			expiresAt
		)
		if result == false then
			account.moneyCents = account.moneyCents + cost
			if isElement(player) then setPlayerMoney(player, math.floor(account.moneyCents / 100)) end
			awaitQuery("UPDATE accounts SET money=? WHERE id=?", moneyToDatabase(account.moneyCents), account.id)
			if isElement(player) then notifyPlayer(player, "Nie udało się zapisać biletu. Opłata została zwrócona.", "error") end
			return
		end
		awaitQuery("UPDATE accounts SET money=? WHERE id=?", moneyToDatabase(account.moneyCents), account.id)
		if isElement(player) then
			triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "bilet parkingowy")
			notifyPlayer(player, ("Opłacono %d min. postoju za %s zł."):format(minutes, moneyToDatabase(cost)), "success")
			sendParkingPanelData(player)
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "requestParkingPanel" then
		sendParkingPanelData(player)
	elseif action == "purchaseParkingTicket" then
		purchaseParkingTicket(player, value)
	elseif action == "inspectParkingVehicle" then
		inspectParkingVehicle(player)
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	if type(RPG_CONFIG.parking) ~= "table" or RPG_CONFIG.parking.enabled ~= true then return end
	for key, meter in pairs(RPG_CONFIG.parking.meters) do
		local position = meter.position
		local marker = createMarker(position[1], position[2], position[3] - 1, "cylinder", 1.2, 60, 185, 120, 150)
		local blip = createBlip(position[1], position[2], position[3], 35, 1, 60, 185, 120, 180)
		if isElement(marker) then
			setElementData(marker, "rpg:parkingMeter", key, false)
			addEventHandler("onMarkerHit", marker, function(hitElement, matchingDimension)
				if not matchingDimension then return end
				local player = hitElement
				if getElementType(hitElement) == "vehicle" then player = getVehicleOccupant(hitElement, 0) end
				if not isElement(player) or getElementType(player) ~= "player" or not isPlayerLoggedIn(player) then return end
				triggerClientEvent(player, "rpg:parkingPanelOpen", resourceRoot, key)
			end)
		end
		parkingMarkers[#parkingMarkers + 1] = marker
		parkingMarkers[#parkingMarkers + 1] = blip
	end
	whenDatabaseReady(function()
		awaitQuery("DELETE FROM parking_tickets WHERE expires_at < CURRENT_TIMESTAMP - INTERVAL 1 DAY")
	end)
end)
