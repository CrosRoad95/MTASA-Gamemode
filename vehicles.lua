vehicleRows = {}
local vehiclesByPlayer = {}
local upgradeCatalog = {
	[1000] = true,
	[1001] = true,
	[1002] = true,
	[1003] = true,
	[1004] = true,
	[1005] = true,
	[1006] = true,
	[1010] = true,
	[1025] = true,
	[1073] = true,
	[1074] = true,
	[1075] = true,
	[1076] = true,
	[1077] = true,
	[1078] = true,
	[1079] = true,
	[1080] = true,
	[1081] = true,
	[1082] = true,
	[1083] = true,
	[1084] = true,
	[1085] = true,
	[1086] = true,
	[1087] = true,
}

local function captureVehicle(vehicle)
	local x, y, z = getElementPosition(vehicle)
	local rx, ry, rz = getElementRotation(vehicle)
	local doors, panels, lights, upgrades = {}, {}, {}, {}

	for index = 0, 5 do
		doors[#doors + 1] = getVehicleDoorState(vehicle, index)
	end
	for index = 0, 6 do
		panels[#panels + 1] = getVehiclePanelState(vehicle, index)
	end
	for index = 0, 3 do
		lights[#lights + 1] = getVehicleLightState(vehicle, index)
	end
	for slot = 0, 16 do
		local upgrade = getVehicleUpgradeOnSlot(vehicle, slot)
		if upgrade then
			upgrades[#upgrades + 1] = upgrade
		end
	end

	local wheel1, wheel2, wheel3, wheel4 = getVehicleWheelStates(vehicle)
	local row = vehicleRows[vehicle]
	local fuel = row and row.state and tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity
	return {
		position = { x, y, z },
		rotation = { rx, ry, rz },
		health = getElementHealth(vehicle),
		colors = { getVehicleColor(vehicle, true) },
		paintjob = getVehiclePaintjob(vehicle),
		upgrades = upgrades,
		doors = doors,
		panels = panels,
		lights = lights,
		wheels = { wheel1, wheel2, wheel3, wheel4 },
		locked = isVehicleLocked(vehicle),
		plate = getVehiclePlateText(vehicle),
		engine = getVehicleEngineState(vehicle),
		overrideLights = getVehicleOverrideLights(vehicle),
		taxiLight = isVehicleTaxiLightOn(vehicle),
		landingGear = getVehicleLandingGearDown(vehicle),
		damageProof = isVehicleDamageProof(vehicle),
		fuel = math.max(0, math.min(RPG_CONFIG.fuel.capacity, fuel)),
		interior = getElementInterior(vehicle),
		dimension = getElementDimension(vehicle),
	}
end

function saveOwnedVehicle(vehicle)
	local row = vehicleRows[vehicle]
	if not row or not isElement(vehicle) then
		return false
	end

	row.state = captureVehicle(vehicle)
	async(function()
		awaitQuery("UPDATE vehicles SET state=? WHERE id=?", toJSON(row.state), row.id)
	end)
	return true
end

local function restoreVehicle(vehicle, state)
	if type(state) ~= "table" then
		return
	end
	state.fuel = math.max(
		0,
		math.min(RPG_CONFIG.fuel.capacity, tonumber(state.fuel) or RPG_CONFIG.fuel.capacity)
	)

	if state.colors then
		setVehicleColor(vehicle, unpack(state.colors))
	end
	if state.paintjob then
		setVehiclePaintjob(vehicle, tonumber(state.paintjob) or 3)
	end
	for _, upgrade in ipairs(state.upgrades or {}) do
		addVehicleUpgrade(vehicle, tonumber(upgrade))
	end
	for index, value in ipairs(state.doors or {}) do
		setVehicleDoorState(vehicle, index - 1, value)
	end
	for index, value in ipairs(state.panels or {}) do
		setVehiclePanelState(vehicle, index - 1, value)
	end
	for index, value in ipairs(state.lights or {}) do
		setVehicleLightState(vehicle, index - 1, value)
	end
	if state.wheels then
		setVehicleWheelStates(vehicle, unpack(state.wheels))
	end
	if state.health then
		setElementHealth(vehicle, math.max(250, tonumber(state.health) or 1000))
	end
	if state.plate then
		setVehiclePlateText(vehicle, tostring(state.plate):sub(1, 8))
	end
	setVehicleLocked(vehicle, state.locked == true)
	if state.engine ~= nil then
		setVehicleEngineState(vehicle, state.engine)
	end
	if state.overrideLights then
		setVehicleOverrideLights(vehicle, state.overrideLights)
	end
	if state.taxiLight ~= nil then
		setVehicleTaxiLightOn(vehicle, state.taxiLight)
	end
	if state.landingGear ~= nil then
		setVehicleLandingGearDown(vehicle, state.landingGear)
	end
	if state.damageProof ~= nil then
		setVehicleDamageProof(vehicle, state.damageProof)
	end
	if state.interior then
		setElementInterior(vehicle, state.interior)
	end
	if state.dimension then
		setElementDimension(vehicle, state.dimension)
	end
end

local function spawnVehicleForPlayer(player, row)
	if row.marketListingId then
		notifyPlayer(
			player,
			"Pojazd jest wystawiony na giełdzie i nie można go wyciągnąć.",
			"error"
		)
		return
	end
	for vehicle, ownedRow in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) and ownedRow.id == row.id then
			warpPedIntoVehicle(player, vehicle)
			return
		end
	end

	local state = row.state or {}
	local position = state.position
		or {
			RPG_CONFIG.vehicleSpawn.x,
			RPG_CONFIG.vehicleSpawn.y,
			RPG_CONFIG.vehicleSpawn.z,
		}
	local rotation = state.rotation or { 0, 0, RPG_CONFIG.vehicleSpawn.rotation }
	local vehicle = createVehicle(
		row.model,
		position[1],
		position[2],
		position[3],
		rotation[1] or 0,
		rotation[2] or 0,
		rotation[3] or 0
	)
	if not vehicle then
		notifyPlayer(player, "Nie udało się utworzyć pojazdu.", "error")
		return
	end

	vehicleRows[vehicle] = row
	vehiclesByPlayer[player] = vehiclesByPlayer[player] or {}
	vehiclesByPlayer[player][vehicle] = true
	setTimer(function()
		if isElement(vehicle) then
			restoreVehicle(vehicle, state)
			warpPedIntoVehicle(player, vehicle)
			triggerClientEvent(
				player,
				"rpg:vehicleFuel",
				resourceRoot,
				state.fuel,
				RPG_CONFIG.fuel.capacity,
				RPG_CONFIG.fuel.pricePerLiter
			)
		end
	end, 100, 1)
end

local function updateFuelDisplay(vehicle)
	local row = vehicleRows[vehicle]
	if not row or not isElement(vehicle) then
		return
	end
	local driver = getVehicleOccupant(vehicle, 0)
	if driver and isElement(driver) then
		triggerClientEvent(
			driver,
			"rpg:vehicleFuel",
			resourceRoot,
			tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity,
			RPG_CONFIG.fuel.capacity,
			RPG_CONFIG.fuel.pricePerLiter
		)
	end
end

local function findFuelStation(player)
	for _, station in ipairs(RPG_CONFIG.fuel.stations) do
		if distanceFromPoint(player, station.position) <= 12 then
			return station
		end
	end
	return false
end

addEventHandler("onResourceStart", resourceRoot, function()
	for _, station in ipairs(RPG_CONFIG.fuel.stations) do
		local marker = createMarker(
			station.position[1],
			station.position[2],
			station.position[3] - 1,
			"cylinder",
			2.5,
			245,
			180,
			55,
			165
		)
		createBlip(
			station.position[1],
			station.position[2],
			station.position[3],
			55,
			2,
			245,
			180,
			55
		)
		addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
			if not matchingDimension or not isElement(hit) then
				return
			end
			local driver = hit
			if getElementType(hit) == "vehicle" then
				driver = getVehicleOccupant(hit, 0)
			end
			if not isElement(driver) or getElementType(driver) ~= "player" then
				return
			end
			local vehicle = getPedOccupiedVehicle(driver)
			if
				not isPlayerLoggedIn(driver)
				or not vehicle
				or not getVehicleOwnerForPlayer(driver, vehicle)
			then
				notifyPlayer(driver, "Tankowanie jest dostępne w prywatnym pojeździe.", "error")
				return
			end
			local row = vehicleRows[vehicle]
			triggerClientEvent(
				driver,
				"rpg:vehicleFuel",
				resourceRoot,
				row.state.fuel or RPG_CONFIG.fuel.capacity,
				RPG_CONFIG.fuel.capacity,
				RPG_CONFIG.fuel.pricePerLiter
			)
			triggerClientEvent(driver, "rpg:shopOpened", resourceRoot, "fuel")
		end)
	end
end)

local fuelTick = 0
setTimer(function()
	fuelTick = fuelTick + 1
	for vehicle, row in pairs(vehicleRows) do
		if isElement(vehicle) then
			local fuel = math.max(0, tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity)
			if getVehicleEngineState(vehicle) and fuel > 0 then
				local vx, vy, vz = getElementVelocity(vehicle)
				local speed = math.sqrt(vx * vx + vy * vy + vz * vz) * 180
				local consumed = speed / 3600 * 10 * RPG_CONFIG.fuel.consumptionLitersPer100Km / 100
				fuel = math.max(0, fuel - consumed)
				row.state.fuel = fuel
				if fuel <= 0 then
					setVehicleEngineState(vehicle, false)
					saveOwnedVehicle(vehicle)
				end
				updateFuelDisplay(vehicle)
				if fuelTick % 6 == 0 then
					saveOwnedVehicle(vehicle)
				end
			end
		end
	end
end, 10000, 0)

function saveOwnedVehiclesForPlayer(player, destroy)
	for vehicle in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) then
			saveOwnedVehicle(vehicle)
			if destroy then
				destroyElement(vehicle)
			end
		end
	end
	if destroy then
		vehiclesByPlayer[player] = nil
	end
end

function flushOwnedVehiclesImmediately(player)
	for vehicle in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) then
			local row = vehicleRows[vehicle]
			if row then
				row.state = captureVehicle(vehicle)
				executeQueryImmediately(
					"UPDATE vehicles SET state=? WHERE id=?",
					toJSON(row.state),
					row.id
				)
			end
		end
	end
	return true
end

function getVehicleOwnerForPlayer(player, vehicle)
	return vehiclesByPlayer[player] and vehiclesByPlayer[player][vehicle] == true
end

function isOwnedVehicleSpawnedForPlayer(player, vehicleId)
	for vehicle, row in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) and tonumber(row.id) == tonumber(vehicleId) then
			return true
		end
	end
	return false
end

local function playerIsAtTuningShop(player)
	local position = RPG_CONFIG.shops.tuning.position
	return distanceFromPoint(player, position) <= 12
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "buyVehicle" then
		local model = tonumber(value)
		local account = getAccountForPlayer(player)
		local price = 500000
		if not model or model < 400 or model > 611 or not getVehicleNameFromModel(model) then
			notifyPlayer(player, "Nieprawidłowy model pojazdu.", "error")
			return
		end
		if not account.licenses.B then
			notifyPlayer(player, "Do zakupu auta potrzebujesz prawa jazdy B.", "error")
			return
		end
		if account.moneyCents < price then
			notifyPlayer(player, "Zakup kosztuje 5 000,00 zł.", "error")
			return
		end

		account.moneyCents = account.moneyCents - price
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		local initialState = {
			position = {
				RPG_CONFIG.vehicleSpawn.x,
				RPG_CONFIG.vehicleSpawn.y,
				RPG_CONFIG.vehicleSpawn.z,
			},
			rotation = { 0, 0, 0 },
			health = 1000,
			fuel = RPG_CONFIG.fuel.capacity,
			colors = { 255, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
			paintjob = 3,
			upgrades = {},
			doors = { 0, 0, 0, 0, 0, 0 },
			panels = { 0, 0, 0, 0, 0, 0, 0 },
			lights = { 0, 0, 0, 0 },
			wheels = { 0, 0, 0, 0 },
			locked = false,
		}

		async(function()
			local result, _, vehicleId = awaitQuery(
				"INSERT INTO vehicles (owner_id, model, name, state) VALUES (?, ?, ?, ?)",
				account.id,
				model,
				getVehicleNameFromModel(model),
				toJSON(initialState)
			)
			if result == false then
				account.moneyCents = account.moneyCents + price
				setPlayerMoney(player, math.floor(account.moneyCents / 100))
				notifyPlayer(player, "Błąd zakupu pojazdu.", "error")
				return
			end

			awaitQuery(
				"UPDATE accounts SET money=? WHERE id=?",
				moneyToDatabase(account.moneyCents),
				account.id
			)
			account.vehicles[#account.vehicles + 1] = {
				id = tonumber(vehicleId),
				model = model,
				name = getVehicleNameFromModel(model),
				state = initialState,
				marketListingId = false,
			}
			trackAchievementProgress(player, "vehicle", 1)
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				-price,
				"zakup auta"
			)
			sendPlayerProfile(player)
			notifyPlayer(player, "Pojazd kupiony.", "success")
		end)
		return
	end

	if action == "refuelVehicle" then
		local account = getAccountForPlayer(player)
		local station = findFuelStation(player)
		local vehicle = getPedOccupiedVehicle(player)
		local row = vehicle and vehicleRows[vehicle]
		if
			not station
			or not vehicle
			or getPedOccupiedVehicleSeat(player) ~= 0
			or not getVehicleOwnerForPlayer(player, vehicle)
			or not row
		then
			notifyPlayer(player, "Tankować możesz tylko własny pojazd przy stacji.", "error")
			return
		end
		if not checkRateLimit(player, "refuel", 1200) then
			return
		end
		local liters = tonumber(value)
		if not liters or liters <= 0 or liters > RPG_CONFIG.fuel.capacity then
			notifyPlayer(player, "Podaj poprawną liczbę litrów.", "error")
			return
		end
		liters = math.floor(liters * 10 + 0.5) / 10
		local currentFuel = tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity
		liters = math.min(liters, RPG_CONFIG.fuel.capacity - currentFuel)
		if liters <= 0 then
			notifyPlayer(player, "Zbiornik jest już pełny.", "error")
			return
		end
		local price = math.ceil(liters * RPG_CONFIG.fuel.pricePerLiter)
		async(function()
			local _, affected = awaitQuery(
				"UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
				moneyToDatabase(price),
				account.id,
				moneyToDatabase(price)
			)
			if (tonumber(affected) or 0) < 1 then
				notifyPlayer(player, "Brakuje gotówki na tankowanie.", "error")
				return
			end
			account.moneyCents = account.moneyCents - price
			setPlayerMoney(player, math.floor(account.moneyCents / 100))
			row.state.fuel = math.min(RPG_CONFIG.fuel.capacity, currentFuel + liters)
			saveOwnedVehicle(vehicle)
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				-price,
				"tankowanie"
			)
			updateFuelDisplay(vehicle)
			notifyPlayer(
				player,
				("Zatankowano %.1f l za %s zł."):format(liters, moneyToDatabase(price)),
				"success"
			)
		end)
		return
	end

	if action == "spawnVehicle" then
		local vehicleId = tonumber(value)
		for _, row in ipairs(getVehiclesForPlayer(player)) do
			if row.id == vehicleId then
				spawnVehicleForPlayer(player, row)
				return
			end
		end
		return
	end

	if action == "storeVehicles" then
		if
			distanceFromPoint(player, {
				RPG_CONFIG.vehicleSpawn.x,
				RPG_CONFIG.vehicleSpawn.y,
				RPG_CONFIG.vehicleSpawn.z,
			}) > 20
		then
			notifyPlayer(player, "Podejdź do garażu, aby schować pojazd.", "error")
			return
		end
		saveOwnedVehiclesForPlayer(player, true)
		notifyPlayer(player, "Zapisano i schowano pojazd.", "success")
		return
	end

	if action == "tuneRepair" or action == "tuneUpgrade" or action == "tunePaint" then
		if not playerIsAtTuningShop(player) then
			notifyPlayer(player, "Podejdź do warsztatu tuningowego.", "error")
			return
		end

		local vehicle = getPedOccupiedVehicle(player)
		local account = getAccountForPlayer(player)
		if
			not vehicle
			or not vehicleRows[vehicle]
			or not vehiclesByPlayer[player]
			or not vehiclesByPlayer[player][vehicle]
		then
			notifyPlayer(player, "Wsiądź do własnego prywatnego pojazdu.", "error")
			return
		end

		if action == "tuneRepair" then
			local price = 10000
			if account.moneyCents < price then
				notifyPlayer(player, "Naprawa kosztuje 100,00 zł.", "error")
				return
			end
			account.moneyCents = account.moneyCents - price
			fixVehicle(vehicle)
			setElementHealth(vehicle, 1000)
			setVehicleWheelStates(vehicle, 0, 0, 0, 0)
		elseif action == "tuneUpgrade" then
			local upgrade = tonumber(value)
			local price = 25000
			if not upgrade or not upgradeCatalog[upgrade] then
				notifyPlayer(player, "To ulepszenie nie jest dostępne.", "error")
				return
			end
			if account.moneyCents < price then
				notifyPlayer(player, "Tuning kosztuje 250,00 zł.", "error")
				return
			end
			if not addVehicleUpgrade(vehicle, upgrade) then
				notifyPlayer(player, "Ta część nie pasuje do pojazdu.", "error")
				return
			end
			account.moneyCents = account.moneyCents - price
		else
			local paintjob = tonumber(value)
			local price = 50000
			if not paintjob or paintjob < 0 or paintjob > 2 then
				return
			end
			if account.moneyCents < price then
				notifyPlayer(player, "Lakierowanie kosztuje 500,00 zł.", "error")
				return
			end
			if not setVehiclePaintjob(vehicle, paintjob) then
				notifyPlayer(player, "Ten pojazd nie obsługuje malowania.", "error")
				return
			end
			account.moneyCents = account.moneyCents - price
		end

		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		saveOwnedVehicle(vehicle)
		savePlayerAccount(player)
		sendPlayerProfile(player)
		return
	end
end)

addEventHandler("onVehicleEnter", root, function(player, seat)
	local row = vehicleRows[source]
	if not row or seat ~= 0 then
		return
	end
	local fuel = tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity
	if fuel <= 0 then
		setVehicleEngineState(source, false)
	end
	triggerClientEvent(
		player,
		"rpg:vehicleFuel",
		resourceRoot,
		fuel,
		RPG_CONFIG.fuel.capacity,
		RPG_CONFIG.fuel.pricePerLiter
	)
end)

addEventHandler("onVehicleExit", root, function(player, seat)
	if seat == 0 and vehicleRows[source] then
		saveOwnedVehicle(source)
	end
end)

addEventHandler("onVehicleExplode", root, function()
	if vehicleRows[source] then
		saveOwnedVehicle(source)
	end
end)

addEventHandler("onElementDestroy", root, function()
	if vehicleRows[source] then
		vehicleRows[source] = nil
	end
	for _, vehicles in pairs(vehiclesByPlayer) do
		vehicles[source] = nil
	end
end)
