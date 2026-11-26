vehicleRows = {}
local vehiclesByPlayer = {}
local vehiclePlayers = {}
local organizationVehiclesById = {}
local businessVehiclesById = {}
local organizationVehicleStoreTimers = {}
local organizationFleetBusy = vehicleMutationLocks
local vehicleServiceBusy = {}
local dirtyVehicleSnapshots = {}
local vehicleSnapshotVersions = {}
local vehicleSnapshotFlushBusy = false
local refreshOrganizationFleet
local upgradeCatalog = {}
for _, upgradeId in ipairs(RPG_CONFIG.tuning.upgradeCatalog) do
	upgradeCatalog[tonumber(upgradeId)] = true
end

local function captureVehicle(vehicle)
	local x, y, z = getElementPosition(vehicle)
	local rx, ry, rz = getElementRotation(vehicle)
	local doors, panels, lights, upgrades = {}, {}, {}, {}

	for index = 0, RPG_CONFIG.gameplay.vehicle.doorCount - 1 do
		doors[#doors + 1] = getVehicleDoorState(vehicle, index)
	end
	for index = 0, RPG_CONFIG.gameplay.vehicle.panelCount - 1 do
		panels[#panels + 1] = getVehiclePanelState(vehicle, index)
	end
	for index = 0, RPG_CONFIG.gameplay.vehicle.lightCount - 1 do
		lights[#lights + 1] = getVehicleLightState(vehicle, index)
	end
	for slot = 0, RPG_CONFIG.gameplay.vehicle.upgradeSlotMax do
		local upgrade = getVehicleUpgradeOnSlot(vehicle, slot)
		if upgrade then
			upgrades[#upgrades + 1] = upgrade
		end
	end

	local wheels = { getVehicleWheelStates(vehicle) }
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
		wheels = wheels,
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

local function makeVehicleSnapshot(vehicleId, state)
	vehicleId = tonumber(vehicleId)
	if not vehicleId then return false end
	local version = (vehicleSnapshotVersions[vehicleId] or 0) + 1
	vehicleSnapshotVersions[vehicleId] = version
	return { id = vehicleId, state = toJSON(state), version = version }
end

local function restoreVehicleSnapshotIfCurrent(snapshot)
	if vehicleSnapshotVersions[snapshot.id] == snapshot.version and not dirtyVehicleSnapshots[snapshot.id] then
		dirtyVehicleSnapshots[snapshot.id] = snapshot
	end
end

local function persistVehicleSnapshot(row, state)
	local snapshot = makeVehicleSnapshot(row.id, state)
	if not snapshot then return end
	dirtyVehicleSnapshots[snapshot.id] = snapshot
	async(function()
		local result = awaitQuery("UPDATE vehicles SET state=? WHERE id=?", snapshot.state, snapshot.id)
		if result ~= false then
			if dirtyVehicleSnapshots[snapshot.id] == snapshot then dirtyVehicleSnapshots[snapshot.id] = nil end
		else
			outputDebugString("[San Andreas RPG] Zapis stanu pojazdu nie powiódł się; stan pozostaje w kolejce.", 2)
		end
	end)
end

function saveOwnedVehicle(vehicle)
	local row = vehicleRows[vehicle]
	if not row or not isElement(vehicle) then return false end
	row.state = captureVehicle(vehicle)
	persistVehicleSnapshot(row, row.state)
	return true
end

local function markVehicleSnapshotDirty(vehicle)
	local row = vehicleRows[vehicle]
	if not row or not isElement(vehicle) then return false end
	row.state = captureVehicle(vehicle)
	local snapshot = makeVehicleSnapshot(row.id, row.state)
	if snapshot then dirtyVehicleSnapshots[snapshot.id] = snapshot end
	return true
end

local function buildVehicleSnapshotBatch(batch)
	local cases, ids, params = {}, {}, {}
	for _, row in ipairs(batch) do
		cases[#cases + 1] = "WHEN ? THEN ?"
		params[#params + 1] = row.id
		params[#params + 1] = row.state
		ids[#ids + 1] = "?"
		params[#params + 1] = row.id
	end
	return "UPDATE vehicles SET state=CASE id " .. table.concat(cases, " ") ..
		" ELSE state END WHERE id IN (" .. table.concat(ids, ",") .. ")", params
end

local function flushDirtyVehicleSnapshots(immediate)
	if vehicleSnapshotFlushBusy and not immediate then return false end
	local batch = {}
	for vehicleId, row in pairs(dirtyVehicleSnapshots) do
		batch[#batch + 1] = row
		dirtyVehicleSnapshots[vehicleId] = nil
		if #batch >= 100 then break end
	end
	if #batch == 0 then return false end
	local sql, params = buildVehicleSnapshotBatch(batch)
	if immediate then
		if not executeQueryImmediately(sql, unpack(params)) then
			for _, row in ipairs(batch) do restoreVehicleSnapshotIfCurrent(row) end
			return false
		end
		return true
	end
	vehicleSnapshotFlushBusy = true
	async(function()
		local result = awaitQuery(sql, unpack(params))
		vehicleSnapshotFlushBusy = false
		if result == false then
			for _, row in ipairs(batch) do
				restoreVehicleSnapshotIfCurrent(row)
			end
			outputDebugString("[San Andreas RPG] Zbiorczy zapis paliwa pojazdów nie powiódł się; ponowi go kolejny cykl.", 2)
		elseif next(dirtyVehicleSnapshots) then
			setTimer(function() flushDirtyVehicleSnapshots(false) end, 0, 1)
		end
	end)
	return true
end

function isPrivateVehicleEligibleForImpound(vehicle, owner)
	local row = vehicleRows[vehicle]
	return row ~= nil and not row.organizationId and not row.businessId and not row.marketListingId
		and getOwnedVehicleIdForPlayer(owner, vehicle) ~= false
end

function impoundPrivateVehicle(vehicle, owner)
	if not isPrivateVehicleEligibleForImpound(vehicle, owner) then return false end
	local row = vehicleRows[vehicle]
	for _, occupant in pairs(getVehicleOccupants(vehicle) or {}) do
		removePedFromVehicle(occupant)
	end
	local state = captureVehicle(vehicle)
	state.position = { RPG_CONFIG.vehicleSpawn.x, RPG_CONFIG.vehicleSpawn.y, RPG_CONFIG.vehicleSpawn.z }
	state.rotation = { 0, 0, RPG_CONFIG.vehicleSpawn.rotation }
	state.interior = 0
	state.dimension = 0
	state.locked = true
	state.engine = false
	row.state = state
	persistVehicleSnapshot(row, state)
	destroyElement(vehicle)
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
		setElementHealth(
			vehicle,
			math.max(
				RPG_CONFIG.gameplay.vehicle.minimumRestoredHealth,
				tonumber(state.health) or RPG_CONFIG.gameplay.vehicle.maximumHealth
			)
		)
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

local function scheduleOrganizationVehicleStore(vehicle, row)
	local vehicleId = tonumber(row.id)
	local oldTimer = organizationVehicleStoreTimers[vehicleId]
	if oldTimer and isTimer(oldTimer) then killTimer(oldTimer) end
	organizationVehicleStoreTimers[vehicleId] = setTimer(function()
		organizationVehicleStoreTimers[vehicleId] = nil
		if not isElement(vehicle) or next(getVehicleOccupants(vehicle) or {}) or organizationFleetBusy[vehicleId] then return end
		organizationFleetBusy[vehicleId] = true
		saveOwnedVehicle(vehicle)
		organizationVehiclesById[vehicleId] = nil
		businessVehiclesById[vehicleId] = nil
		destroyElement(vehicle)
		organizationFleetBusy[vehicleId] = nil
		if row.organizationId and refreshOrganizationFleet then refreshOrganizationFleet(row.organizationId)
		elseif row.businessId and type(refreshBusinessFleet) == "function" then refreshBusinessFleet(row.businessId) end
	end, RPG_CONFIG.organization.fleetAutoStoreMs, 1)
end

local function findOrganizationGaragePosition()
	local garage = RPG_CONFIG.vehicleSpawn
	local offsets = {
		{ 0, 0 }, { 4, 0 }, { -4, 0 }, { 0, 5 }, { 0, -5 },
		{ 4, 5 }, { -4, 5 }, { 4, -5 }, { -4, -5 },
	}
	for _, offset in ipairs(offsets) do
		local x, y, z = garage.x + offset[1], garage.y + offset[2], garage.z
		local occupied = false
		local nearbyVehicles = getElementsWithinRange(x, y, z, 4, "vehicle", 0, 0)
		for _, vehicle in ipairs(nearbyVehicles or {}) do
			local vx, vy, vz = getElementPosition(vehicle)
			if getDistanceBetweenPoints3D(x, y, z, vx, vy, vz) < 4 then
				occupied = true
				break
			end
		end
		if not occupied then return { x, y, z } end
	end
	return false
end

local function spawnVehicleForPlayer(player, row)
	if row.marketListingId then
		notifyPlayer(
			player,
			"Pojazd jest wystawiony na giełdzie i nie można go wyciągnąć.",
			"error"
		)
		return false
	end
	if row.organizationId or row.businessId then
		local existing = row.organizationId and organizationVehiclesById[tonumber(row.id)] or businessVehiclesById[tonumber(row.id)]
		if isElement(existing) then
			notifyPlayer(player, "Pojazd organizacji jest już wyciągnięty.", "error")
			return false
		end
	end
	for vehicle, ownedRow in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) and ownedRow.id == row.id then
			warpPedIntoVehicle(player, vehicle)
			return true
		end
	end

	local state = row.state or {}
	local position
	if row.organizationId or row.businessId then
		position = findOrganizationGaragePosition()
		if not position then
			notifyPlayer(player, "Brak wolnego miejsca w garażu organizacji.", "error")
			return false
		end
	else
		position = state.position or {
			RPG_CONFIG.vehicleSpawn.x,
			RPG_CONFIG.vehicleSpawn.y,
			RPG_CONFIG.vehicleSpawn.z,
		}
	end
	if row.organizationId or row.businessId then
		state.interior = 0
		state.dimension = 0
	end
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
		return false
	end

	vehicleRows[vehicle] = row
	if row.organizationId or row.businessId then
		if row.organizationId then organizationVehiclesById[tonumber(row.id)] = vehicle
		else businessVehiclesById[tonumber(row.id)] = vehicle end
		scheduleOrganizationVehicleStore(vehicle, row)
	else
		vehiclesByPlayer[player] = vehiclesByPlayer[player] or {}
		vehiclesByPlayer[player][vehicle] = true
		vehiclePlayers[vehicle] = player
	end
	setTimer(function()
		if isElement(vehicle) then
			restoreVehicle(vehicle, state)
			if isElement(player) then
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
		end
	end, RPG_CONFIG.gameplay.vehicle.defaultSpawnDelayMs, 1)
	return true
end

local function updateFuelDisplay(vehicle)
	local row = vehicleRows[vehicle]
	if not row or not isElement(vehicle) then
		return
	end
	local driver = getVehicleOccupant(vehicle, 0)
	if driver and isElement(driver) then
		local fuelStation = type(getNearbyBusinessFuelStation) == "function" and getNearbyBusinessFuelStation(driver)
		triggerClientEvent(
			driver,
			"rpg:vehicleFuel",
			resourceRoot,
			tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity,
			RPG_CONFIG.fuel.capacity,
			fuelStation and tonumber(fuelStation.fuelPriceCents) or RPG_CONFIG.fuel.pricePerLiter
		)
	end
end

local function findFuelStation(player)
	for _, station in ipairs(RPG_CONFIG.fuel.stations) do
		if distanceFromPoint(player, station.position) <= RPG_CONFIG.gameplay.distances.shop then
			return station
		end
	end
	return false
end

local function findVehicleToLock(player)
	local occupied = getPedOccupiedVehicle(player)
	if occupied and getVehicleOwnerForPlayer(player, occupied) then
		return occupied
	end

	local nearestVehicle
	local nearestDistance = RPG_CONFIG.gameplay.distances.vehicleLock
	for vehicle in pairs(vehicleRows) do
		if
			isElement(vehicle)
			and getVehicleOwnerForPlayer(player, vehicle)
			and getElementInterior(vehicle) == getElementInterior(player)
			and getElementDimension(vehicle) == getElementDimension(player)
		then
			local px, py, pz = getElementPosition(player)
			local vx, vy, vz = getElementPosition(vehicle)
			local distance = getDistanceBetweenPoints3D(px, py, pz, vx, vy, vz)
			if distance <= nearestDistance then
				nearestDistance = distance
				nearestVehicle = vehicle
			end
		end
	end
	return nearestVehicle
end

addEventHandler("onResourceStart", resourceRoot, function()
	for _, station in ipairs(RPG_CONFIG.fuel.stations) do
		local style = RPG_CONFIG.presentation.markers.fuelStation
		local marker = createMarker(
			station.position[1],
			station.position[2],
			station.position[3] - 1,
			"cylinder",
			style.radius,
			style.color[1],
			style.color[2],
			style.color[3],
			style.alpha
		)
		createBlip(
			station.position[1],
			station.position[2],
			station.position[3],
			style.blipIcon,
			style.blipSize,
			style.color[1],
			style.color[2],
			style.color[3],
			255,
			0,
			style.blipDistance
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
				notifyPlayer(driver, "Tankowanie jest dostępne w Twoim lub organizacyjnym pojeździe.", "error")
				return
			end
			local fuel = getVehicleFuelForPlayer(driver, vehicle)
			if not fuel then notifyPlayer(driver, "Nie mozna odczytac paliwa tego pojazdu.", "error") return end
			triggerClientEvent(
				driver,
				"rpg:vehicleFuel",
				resourceRoot,
				fuel,
				RPG_CONFIG.fuel.capacity,
				RPG_CONFIG.fuel.pricePerLiter
			)
			triggerClientEvent(driver, "rpg:shopOpened", resourceRoot, "fuel")
		end)
	end
end)

-- Fuel is only consumed by vehicles that currently have a driver. Keeping this
-- small working set avoids walking every spawned private and business vehicle
-- on every fuel tick when most of the fleet is parked.
local fuelVehicles = {}
local fuelTick = 0
setTimer(function()
	fuelTick = fuelTick + 1
	for vehicle in pairs(fuelVehicles) do
		if isElement(vehicle) then
			local row = vehicleRows[vehicle]
			if not row or not getVehicleOccupant(vehicle, 0) then
				fuelVehicles[vehicle] = nil
			else
				local fuel = math.max(0, tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity)
				if getVehicleEngineState(vehicle) and fuel > 0 then
					local vx, vy, vz = getElementVelocity(vehicle)
					local speed = math.sqrt(vx * vx + vy * vy + vz * vz)
						* RPG_CONFIG.gameplay.vehicle.speedConversion
					local consumed = speed / RPG_CONFIG.gameplay.vehicle.secondsPerHour
						* (RPG_CONFIG.gameplay.vehicle.fuelTickMs / 1000)
						* RPG_CONFIG.fuel.consumptionLitersPer100Km
						/ RPG_CONFIG.gameplay.vehicle.distancePerHundredKm
					fuel = math.max(0, fuel - consumed)
					row.state.fuel = fuel
					if fuel <= 0 then
						setVehicleEngineState(vehicle, false)
						markVehicleSnapshotDirty(vehicle)
					end
					updateFuelDisplay(vehicle)
					if fuel > 0 and fuelTick % RPG_CONFIG.gameplay.vehicle.fuelSaveEveryTicks == 0 then
						markVehicleSnapshotDirty(vehicle)
					end
				end
			end
		else
			fuelVehicles[vehicle] = nil
		end
	end
	if fuelTick % RPG_CONFIG.gameplay.vehicle.fuelSaveEveryTicks == 0 then
		flushDirtyVehicleSnapshots(false)
	end
end, RPG_CONFIG.gameplay.vehicle.fuelTickMs, 0)

function saveOwnedVehiclesForPlayer(player, destroy)
	local updates, vehicleIds = {}, {}
	for vehicle in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) then
			local row = vehicleRows[vehicle]
			if row then
				row.state = captureVehicle(vehicle)
				local snapshot = makeVehicleSnapshot(row.id, row.state)
				if snapshot then
					dirtyVehicleSnapshots[snapshot.id] = nil
					updates[#updates + 1] = snapshot
					vehicleIds[#vehicleIds + 1] = snapshot.id
				end
			end
			if destroy then
				destroyElement(vehicle)
			end
		end
	end
	if #updates > 0 then
		local cases, params = {}, {}
		for _, update in ipairs(updates) do
			cases[#cases + 1] = "WHEN ? THEN ?"
			params[#params + 1] = update.id
			params[#params + 1] = update.state
		end
		local idPlaceholders = {}
		for _, vehicleId in ipairs(vehicleIds) do
			idPlaceholders[#idPlaceholders + 1] = "?"
			params[#params + 1] = vehicleId
		end
		async(function()
			local result = awaitQuery(
				"UPDATE vehicles SET state=CASE id " .. table.concat(cases, " ") ..
					" ELSE state END WHERE id IN (" .. table.concat(idPlaceholders, ",") .. ")",
				unpack(params)
			)
			if result == false then
				for _, update in ipairs(updates) do restoreVehicleSnapshotIfCurrent(update) end
				outputDebugString("[San Andreas RPG] Zapis pojazdów po wyjściu nie powiódł się; stan pozostaje w kolejce.", 2)
			end
		end)
	end
	if destroy then
		vehiclesByPlayer[player] = nil
	end
end

function queueOwnedVehiclesForQuit(player)
	local queued = 0
	for vehicle in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) then
			local row = vehicleRows[vehicle]
			if row then
				row.state = captureVehicle(vehicle)
				local snapshot = makeVehicleSnapshot(row.id, row.state)
				if snapshot then
					dirtyVehicleSnapshots[snapshot.id] = snapshot
					queued = queued + 1
				end
			end
			destroyElement(vehicle)
		end
	end
	vehiclesByPlayer[player] = nil
	if queued > 0 then flushDirtyVehicleSnapshots(false) end
	return queued
end

function saveOwnedVehiclesForPlayers(players)
	local updates = {}
	for _, player in ipairs(players or {}) do
		for vehicle in pairs(vehiclesByPlayer[player] or {}) do
			if isElement(vehicle) then
				local row = vehicleRows[vehicle]
				if row then
					row.state = captureVehicle(vehicle)
					local snapshot = makeVehicleSnapshot(row.id, row.state)
					if snapshot then
						dirtyVehicleSnapshots[snapshot.id] = nil
						updates[#updates + 1] = snapshot
					end
				end
			end
		end
	end
	for first = 1, #updates, 100 do
		local cases, ids, caseParams, idParams = {}, {}, {}, {}
		for index = first, math.min(#updates, first + 99) do
			local update = updates[index]
			cases[#cases + 1] = "WHEN ? THEN ?"
			caseParams[#caseParams + 1] = update.id
			caseParams[#caseParams + 1] = update.state
			ids[#ids + 1] = "?"
			idParams[#idParams + 1] = update.id
		end
		local params = caseParams
		for _, vehicleId in ipairs(idParams) do params[#params + 1] = vehicleId end
		local sql = "UPDATE vehicles SET state=CASE id " .. table.concat(cases, " ") ..
			" ELSE state END WHERE id IN (" .. table.concat(ids, ",") .. ")"
		async(function()
			local result = awaitQuery(sql, unpack(params))
			if result == false then
				for index = first, math.min(#updates, first + 99) do
					restoreVehicleSnapshotIfCurrent(updates[index])
				end
				outputDebugString("[San Andreas RPG] Zbiorczy zapis pojazdów nie powiódł się; ponowi go kolejny autosave.", 2)
			end
		end)
	end
	return #updates
end

function flushOwnedVehiclesImmediately(player)
	for vehicle in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) then
			local row = vehicleRows[vehicle]
			if row then
				row.state = captureVehicle(vehicle)
				local snapshot = makeVehicleSnapshot(row.id, row.state)
				if snapshot then dirtyVehicleSnapshots[snapshot.id] = nil end
				local result = executeQueryImmediately(
					"UPDATE vehicles SET state=? WHERE id=?",
					snapshot and snapshot.state or toJSON(row.state),
					snapshot and snapshot.id or row.id
				)
				if not result and snapshot then restoreVehicleSnapshotIfCurrent(snapshot) end
			end
		end
	end
	return true
end

function getVehicleOwnerForPlayer(player, vehicle)
	if vehiclesByPlayer[player] and vehiclesByPlayer[player][vehicle] == true then
		return true
	end
	local row = vehicleRows[vehicle]
	if not row and type(isFarmVehicleForPlayer) == "function" and isFarmVehicleForPlayer(player, vehicle) then return true end
	if row and row.businessId then
		local businessAccount = getAccountForPlayer(player)
		return businessAccount and businessAccount.business
			and tonumber(businessAccount.business.id) == tonumber(row.businessId) or false
	end
	local account = row and row.organizationId and getAccountForPlayer(player)
	return account and account.organization
		and tonumber(account.organization.id) == tonumber(row.organizationId)
		or false
end

function getVehicleFuelForPlayer(player, vehicle)
	local row = vehicleRows[vehicle]
	if not row and type(getFarmVehicleFuelForPlayer) == "function" then
		return getFarmVehicleFuelForPlayer(player, vehicle)
	end
	if not row or not getVehicleOwnerForPlayer(player, vehicle) then return false end
	return tonumber(row.state and row.state.fuel) or RPG_CONFIG.fuel.capacity
end

function isOwnedVehicleSpawnedForPlayer(player, vehicleId)
	for vehicle, row in pairs(vehiclesByPlayer[player] or {}) do
		if isElement(vehicle) and tonumber(row.id) == tonumber(vehicleId) then
			return true
		end
	end
	return false
end

function getOwnedVehicleIdForPlayer(player, vehicle)
	local row = vehiclesByPlayer[player] and vehiclesByPlayer[player][vehicle]
	return row and tonumber(row.id) or false
end

function getPersistentVehicleId(vehicle)
	local row = vehicleRows[vehicle]
	return row and tonumber(row.id) or false
end

function revokeOrganizationVehicleAccess(player, organizationId)
	if not isElement(player) then return end
	local occupied = getPedOccupiedVehicle(player)
	local row = occupied and vehicleRows[occupied]
	if row and row.organizationId and tonumber(row.organizationId) == tonumber(organizationId) then
		removePedFromVehicle(player)
		notifyPlayer(player, "Utraciłeś dostęp do pojazdu organizacji.", "error")
	end
end

local function playerIsAtTuningShop(player)
	local position = RPG_CONFIG.shops.tuning.position
	return distanceFromPoint(player, position) <= RPG_CONFIG.gameplay.distances.tuningShop
end

function playerIsAtVehicleGarage(player)
	return distanceFromPoint(player, {
		RPG_CONFIG.vehicleSpawn.x,
		RPG_CONFIG.vehicleSpawn.y,
		RPG_CONFIG.vehicleSpawn.z,
	}) <= RPG_CONFIG.gameplay.distances.garageStore
end

local function sendVehicleServiceHistory(player, bypassCooldown)
	local account = getAccountForPlayer(player)
	if not account or (not bypassCooldown and not checkRateLimit(player, "vehicleServiceHistory", 1200)) then return end
	async(function()
		local rows = awaitQuery([[SELECT o.id, v.name AS vehicle_name, c.display_name, o.status,
			o.health_before, o.health_after, o.cost_cents, o.created_at, o.completed_at,
			(SELECT GROUP_CONCAT(CONCAT(i.item_key,':',i.total_cost_cents) ORDER BY i.id SEPARATOR ',')
				FROM vehicle_service_order_items i WHERE i.service_order_id=o.id) AS line_items
			FROM vehicle_service_orders o
			JOIN vehicles v ON v.id=o.vehicle_id
			JOIN vehicle_service_catalog c ON c.service_key=o.service_key
			WHERE o.owner_id=? ORDER BY o.id DESC LIMIT 20]], account.id)
		if isElement(player) then
			triggerClientEvent(player, "rpg:vehicleServiceHistory", resourceRoot, rows or {})
		end
	end)
end

local function cancelVehicleServiceOrder(orderId)
	if orderId then
		awaitQuery("UPDATE vehicle_service_orders SET status='cancelled' WHERE id=? AND status='pending'", orderId)
	end
end

local function repairCurrentVehicleAtMechanic(player)
	local account = getAccountForPlayer(player)
	local businessWorkshop = type(getNearbyBusinessWorkshop) == "function" and getNearbyBusinessWorkshop(player) or false
	local vehicle = getPedOccupiedVehicle(player)
	local vehicleId = vehicle and getOwnedVehicleIdForPlayer(player, vehicle)
	local playerX, playerY, playerZ = getElementPosition(player)
	local vehicleX, vehicleY, vehicleZ
	if vehicle then vehicleX, vehicleY, vehicleZ = getElementPosition(vehicle) end
	if not account or not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 or not vehicleId
		or (not businessWorkshop and not playerIsAtTuningShop(player))
		or not vehicleX
		or getDistanceBetweenPoints3D(playerX, playerY, playerZ, vehicleX, vehicleY, vehicleZ) > 8
	then
		notifyPlayer(player, "Wjedź własnym autem do stanowiska mechanika i zajmij miejsce kierowcy.", "error")
		return
	end
	vehicleId = tonumber(vehicleId)
	if vehicleServiceBusy[vehicleId] then
		notifyPlayer(player, "To auto jest już obsługiwane przez mechanika.", "info")
		return
	end
	local healthBefore = math.max(0, math.min(1000, math.floor(getElementHealth(vehicle))))
	if healthBefore >= 1000 then
		notifyPlayer(player, "Silnik nie wymaga naprawy.", "info")
		return
	end
	vehicleServiceBusy[vehicleId] = true
	async(function()
		local serviceKey = tostring(RPG_CONFIG.vehicleService.engineRepair.serviceKey or "engine_repair")
		local catalog = awaitQuery(
			[[SELECT display_name,base_price_cents,price_per_damage_point_cents,maximum_price_cents
				FROM vehicle_service_catalog WHERE service_key=? AND enabled=1 LIMIT 1]],
			serviceKey
		)
		local service = catalog and catalog[1]
		local currentWorkshop = type(getNearbyBusinessWorkshop) == "function" and getNearbyBusinessWorkshop(player) or false
		local atRepairLocation = businessWorkshop
			and currentWorkshop and tonumber(currentWorkshop.id) == tonumber(businessWorkshop.id)
			or not businessWorkshop and playerIsAtTuningShop(player)
		if not service or not isElement(player) or not isElement(vehicle)
			or getPedOccupiedVehicle(player) ~= vehicle or not atRepairLocation
		then
			vehicleServiceBusy[vehicleId] = nil
			if isElement(player) then notifyPlayer(player, "Usługa nie jest teraz dostępna.", "error") end
			return
		end
		healthBefore = math.max(0, math.min(1000, math.floor(getElementHealth(vehicle))))
		if healthBefore >= 1000 then
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Silnik nie wymaga naprawy.", "info")
			return
		end
		local maximumCost = math.max(0, tonumber(service.maximum_price_cents) or 0)
		local baseCost = math.min(maximumCost, math.max(0, tonumber(service.base_price_cents) or 0))
		local partsCost = math.min(maximumCost - baseCost,
			math.max(0, (1000 - healthBefore) * (tonumber(service.price_per_damage_point_cents) or 0)))
		local cost = baseCost + partsCost
		local mechanicLevel = businessWorkshop and type(getActiveWorkshopMechanicLevel) == "function"
			and getActiveWorkshopMechanicLevel(businessWorkshop.businessId, businessWorkshop.id) or 1
		local discountPerLevel = math.max(0, tonumber(RPG_CONFIG.vehicleService.mechanicDiscountPercentPerLevel) or 0)
		local maximumMechanicDiscount = math.max(0, tonumber(RPG_CONFIG.vehicleService.maximumMechanicDiscountPercent) or 0)
		local laborDiscountPercent = math.min(maximumMechanicDiscount, math.max(0, mechanicLevel - 1) * discountPerLevel)
		local laborDiscount = math.min(baseCost, math.floor(baseCost * laborDiscountPercent / 100))
		baseCost = baseCost - laborDiscount
		cost = baseCost + partsCost
		if cost < 1 then
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Cena serwisu jest nieprawidłowa; zgłoś to administracji.", "error")
			return
		end
		local originalState = captureVehicle(vehicle)
		local newState = captureVehicle(vehicle)
		newState.health = 1000
		local orderResult, _, orderId = awaitQuery(
			[[INSERT INTO vehicle_service_orders
				(vehicle_id,owner_id,service_key,status,health_before,health_after,cost_cents)
				VALUES (?,?,?,'pending',?,?,?)]],
			vehicleId, account.id, serviceKey, healthBefore, 1000, cost
		)
		if orderResult == false then
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Nie udało się utworzyć zlecenia serwisowego.", "error")
			return
		end
		local itemParams = {
			{ orderId, "labor", 1, baseCost, baseCost },
		}
		if partsCost > 0 then itemParams[#itemParams + 1] = { orderId, "engine_parts", 1, partsCost, partsCost } end
		local itemValues, itemQueryParams = {}, {}
		for _, item in ipairs(itemParams) do
			itemValues[#itemValues + 1] = "(?,?,?,?,?)"
			for _, value in ipairs(item) do itemQueryParams[#itemQueryParams + 1] = value end
		end
		local itemResult = awaitQuery(
			"INSERT INTO vehicle_service_order_items (service_order_id,item_key,quantity,unit_cost_cents,total_cost_cents) VALUES " ..
				table.concat(itemValues, ","),
			unpack(itemQueryParams)
		)
		if itemResult == false then
			cancelVehicleServiceOrder(orderId)
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Nie udało się zapisać części zlecenia.", "error")
			return
		end
		local _, affected = awaitQuery(
			"UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
			moneyToDatabase(cost), account.id, moneyToDatabase(cost)
		)
		if (tonumber(affected) or 0) < 1 then
			cancelVehicleServiceOrder(orderId)
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Nie masz wystarczającej gotówki na serwis.", "error")
			return
		end
		local stateResult, stateAffected = awaitQuery(
			"UPDATE vehicles SET state=? WHERE id=? AND owner_id=?",
			toJSON(newState), vehicleId, account.id
		)
		if stateResult == false or (tonumber(stateAffected) or 0) < 1 then
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
			cancelVehicleServiceOrder(orderId)
			vehicleServiceBusy[vehicleId] = nil
			notifyPlayer(player, "Serwis nie został wykonany; opłata została zwrócona.", "error")
			return
		end
		account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - cost)
		if isElement(player) then setPlayerMoney(player, math.floor(account.moneyCents / 100)) end
		if isElement(vehicle) then setElementHealth(vehicle, 1000) end
		local vehicleRow = vehicleRows[vehicle]
		if vehicleRow then vehicleRow.state = newState end
		if businessWorkshop then
			local currentWorkshop = type(getNearbyBusinessWorkshop) == "function" and getNearbyBusinessWorkshop(player) or false
			local workshopAffected = 0
			if currentWorkshop and tonumber(currentWorkshop.id) == tonumber(businessWorkshop.id) then
				local _, affected = awaitQuery([[UPDATE player_business_finances f
					JOIN player_businesses b ON b.id=f.business_id AND b.status='active'
					JOIN player_business_locations l ON l.business_id=b.id AND l.id=? AND l.station_type='workshop' AND l.status='open'
					SET f.balance_cents=f.balance_cents+? WHERE f.business_id=?]],
					businessWorkshop.id, cost, businessWorkshop.businessId)
				workshopAffected = tonumber(affected) or 0
			end
			if tonumber(workshopAffected or 0) < 1 then
				awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
				awaitQuery("UPDATE vehicles SET state=? WHERE id=? AND owner_id=?", toJSON(originalState), vehicleId, account.id)
				awaitQuery("UPDATE vehicle_service_orders SET status='cancelled' WHERE id=? AND status='pending'", orderId)
				if isElement(vehicle) then setElementHealth(vehicle, healthBefore) end
				if vehicleRow then vehicleRow.state = originalState end
				account.moneyCents = (tonumber(account.moneyCents) or 0) + cost
				if isElement(player) then setPlayerMoney(player, math.floor(account.moneyCents / 100)) end
				vehicleServiceBusy[vehicleId] = nil
				if isElement(player) then notifyPlayer(player, "Warsztat jest niedostepny; oplata zostala zwrocona, a naprawa cofnieta.", "error") end
				return
			end
			awaitQuery([[INSERT INTO player_business_finance_transactions
				(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
				VALUES (?,?,?,'sale',?,'Naprawa pojazdu w warsztacie')]],
				businessWorkshop.businessId, account.id, account.id, cost)
			if type(recordBusinessShiftTask) == "function" then
				recordBusinessShiftTask(false, businessWorkshop.businessId, "service_order", orderId, businessWorkshop.id)
			end
			if type(trackCityProjectProgress) == "function" then trackCityProjectProgress(player, "city_services", 1) end
		end
		awaitQuery("UPDATE vehicle_service_orders SET status='completed',completed_at=CURRENT_TIMESTAMP WHERE id=?", orderId)
		vehicleServiceBusy[vehicleId] = nil
		if isElement(player) then
			triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, service.display_name)
			notifyPlayer(player, ("%s zakończony. Koszt: %s zł."):format(service.display_name,
				moneyToDatabase(cost)), "success")
			sendVehicleServiceHistory(player, true)
		end
	end)
end

local function sendOrganizationFleetData(player)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization then
		if isElement(player) then
			triggerClientEvent(player, "rpg:organizationFleetData", resourceRoot, { vehicles = {}, availableVehicles = {}, canManage = false })
		end
		return
	end
	async(function()
		local members = awaitQuery(
			"SELECT member_rank FROM organization_members WHERE organization_id=? AND account_id=? LIMIT 1",
			organization.id,
			account.id
		)
		if not isElement(player) then return end
		if not members or not members[1] then
			triggerClientEvent(player, "rpg:organizationFleetData", resourceRoot, { vehicles = {}, availableVehicles = {}, canManage = false })
			return
		end
		local rows = awaitQuery(
			[[SELECT v.id, v.model, v.name, owner.username AS owner_name
				FROM organization_vehicles ov
				JOIN vehicles v ON v.id=ov.vehicle_id
				JOIN accounts owner ON owner.id=v.owner_id
				JOIN organization_members viewer ON viewer.organization_id=ov.organization_id AND viewer.account_id=?
				WHERE ov.organization_id=? ORDER BY v.name, v.id]],
			account.id,
			organization.id
		)
		local available = {}
		if members[1].member_rank == "leader" then
			available = awaitQuery(
				[[SELECT v.id, v.model, v.name FROM vehicles v
					JOIN organization_members leader ON leader.organization_id=? AND leader.account_id=? AND leader.member_rank='leader'
					LEFT JOIN vehicle_market market ON market.vehicle_id=v.id
					LEFT JOIN organization_vehicles ov ON ov.vehicle_id=v.id
					WHERE v.owner_id=? AND market.vehicle_id IS NULL AND ov.vehicle_id IS NULL ORDER BY v.name, v.id]],
				organization.id,
				account.id,
				account.id
			) or {}
		end
		if not isElement(player) then return end
		local vehicles = {}
		for _, row in ipairs(rows or {}) do
			local vehicleId = tonumber(row.id)
			vehicles[#vehicles + 1] = {
				id = vehicleId,
				model = tonumber(row.model),
				name = row.name,
				ownerName = row.owner_name,
				isOut = isElement(organizationVehiclesById[vehicleId]),
			}
		end
		triggerClientEvent(player, "rpg:organizationFleetData", resourceRoot, {
			vehicles = vehicles,
			availableVehicles = available,
			canManage = members[1].member_rank == "leader",
		})
	end)
end

refreshOrganizationFleet = function(organizationId)
	for _, memberPlayer in ipairs(getOnlinePlayersByOrganizationId(organizationId)) do
		sendOrganizationFleetData(memberPlayer)
	end
end

local function assignOrganizationVehicle(player, value)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	local vehicleId = tonumber(value)
	if not account or not organization or organization.rank ~= "leader" or not vehicleId or vehicleId ~= math.floor(vehicleId) then
		notifyPlayer(player, "Tylko lider może dodawać własne pojazdy do floty.", "error")
		return
	end
	if not playerIsAtVehicleGarage(player) then
		notifyPlayer(player, "Zarządzanie flotą jest dostępne przy garażu.", "error")
		return
	end
	if organizationFleetBusy[vehicleId] or not checkRateLimit(player, "organizationFleet", RPG_CONFIG.organization.managementCooldownMs) then return end
	local ownedVehicle
	for _, row in ipairs(account.vehicles or {}) do
		if tonumber(row.id) == vehicleId then ownedVehicle = row break end
	end
	if not ownedVehicle or ownedVehicle.organizationId or ownedVehicle.marketListingId or isOwnedVehicleSpawnedForPlayer(player, vehicleId) then
		notifyPlayer(player, "Tego pojazdu nie można teraz dodać do floty.", "error")
		return
	end
	organizationFleetBusy[vehicleId] = true
	async(function()
		local result, affected = awaitQuery(
			[[INSERT INTO organization_vehicles (vehicle_id, organization_id, assigned_by)
				SELECT v.id, ?, ? FROM vehicles v
				JOIN organization_members leader ON leader.organization_id=? AND leader.account_id=? AND leader.member_rank='leader'
				LEFT JOIN vehicle_market market ON market.vehicle_id=v.id
			WHERE v.id=? AND v.owner_id=? AND market.vehicle_id IS NULL]],
			organization.id,
			account.id,
			organization.id,
			account.id,
			vehicleId,
			account.id
		)
		organizationFleetBusy[vehicleId] = nil
		if result == false or (tonumber(affected) or 0) < 1 then
			if isElement(player) then notifyPlayer(player, "Nie udało się dodać pojazdu do floty.", "error") end
			return
		end
		ownedVehicle.organizationId = tonumber(organization.id)
		if isElement(player) then
			sendPlayerProfile(player)
			notifyPlayer(player, "Pojazd dołączył do floty organizacji.", "success")
		end
		refreshOrganizationFleet(organization.id)
	end)
end

local function removeOrganizationVehicle(player, value)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	local vehicleId = tonumber(value)
	if not account or not organization or organization.rank ~= "leader" or not vehicleId or vehicleId ~= math.floor(vehicleId) then
		notifyPlayer(player, "Tylko lider może usuwać pojazdy z floty.", "error")
		return
	end
	if not playerIsAtVehicleGarage(player) then
		notifyPlayer(player, "Zarządzanie flotą jest dostępne przy garażu.", "error")
		return
	end
	if organizationVehiclesById[vehicleId] and isElement(organizationVehiclesById[vehicleId]) then
		notifyPlayer(player, "Najpierw odstaw pojazd organizacyjny w garażu.", "error")
		return
	end
	if organizationFleetBusy[vehicleId] or not checkRateLimit(player, "organizationFleet", RPG_CONFIG.organization.managementCooldownMs) then return end
	organizationFleetBusy[vehicleId] = true
	async(function()
		local _, affected = awaitQuery(
			[[DELETE ov FROM organization_vehicles ov
				JOIN organization_members leader ON leader.organization_id=ov.organization_id
					AND leader.account_id=? AND leader.member_rank='leader'
				WHERE ov.organization_id=? AND ov.vehicle_id=?]],
			account.id,
			organization.id,
			vehicleId
		)
		organizationFleetBusy[vehicleId] = nil
		if (tonumber(affected) or 0) < 1 then
			if isElement(player) then notifyPlayer(player, "Pojazd nie należy do tej floty.", "error") end
			return
		end
		local ownerRows = awaitQuery("SELECT owner_id FROM vehicles WHERE id=? LIMIT 1", vehicleId)
		local ownerPlayer, owner = false, false
		if ownerRows and ownerRows[1] then
			ownerPlayer, owner = getOnlinePlayerByAccountId(ownerRows[1].owner_id)
		end
		for _, row in ipairs(owner and owner.vehicles or {}) do
			if tonumber(row.id) == vehicleId then
				row.organizationId = false
				sendPlayerProfile(ownerPlayer)
				break
			end
		end
		if isElement(player) then notifyPlayer(player, "Pojazd usunięto z floty.", "success") end
		refreshOrganizationFleet(organization.id)
	end)
end

local function spawnOrganizationVehicle(player, value)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	local vehicleId = tonumber(value)
	if not account or not organization or not vehicleId or vehicleId ~= math.floor(vehicleId) then return end
	if not account.licenses.B then
		notifyPlayer(player, "Do jazdy pojazdem organizacji potrzebujesz prawa jazdy B.", "error")
		return
	end
	if not playerIsAtVehicleGarage(player) then
		notifyPlayer(player, "Pojazdy organizacyjne wyciągniesz przy garażu.", "error")
		return
	end
	if organizationFleetBusy[vehicleId] then return end
	if isElement(organizationVehiclesById[vehicleId]) then
		notifyPlayer(player, "Pojazd organizacji jest już wyciągnięty.", "error")
		return
	end
	organizationFleetBusy[vehicleId] = true
	async(function()
		local rows = awaitQuery(
			[[SELECT v.id, v.model, v.name, v.state, ov.organization_id
				FROM organization_vehicles ov JOIN vehicles v ON v.id=ov.vehicle_id
				JOIN organization_members m ON m.organization_id=ov.organization_id AND m.account_id=?
				WHERE ov.organization_id=? AND ov.vehicle_id=? LIMIT 1]],
			account.id,
			organization.id,
			vehicleId
		)
		if not isElement(player) or not rows or not rows[1] or isElement(organizationVehiclesById[vehicleId]) then
			organizationFleetBusy[vehicleId] = nil
			if isElement(player) then notifyPlayer(player, "Nie można wyciągnąć tego pojazdu organizacji.", "error") end
			return
		end
		local row = rows[1]
		row.id = tonumber(row.id)
		row.model = tonumber(row.model)
		row.organizationId = tonumber(row.organization_id)
		row.state = fromJSON(row.state) or {}
		spawnVehicleForPlayer(player, row)
		organizationFleetBusy[vehicleId] = nil
		refreshOrganizationFleet(organization.id)
	end)
end

local function spawnBusinessVehicle(player, value)
	local account = getAccountForPlayer(player)
	local vehicleId = tonumber(value)
	if not account or not vehicleId or vehicleId ~= math.floor(vehicleId) then return end
	if not account.licenses.B then notifyPlayer(player, "Do jazdy pojazdem firmy potrzebujesz prawa jazdy B.", "error") return end
	if not playerIsAtVehicleGarage(player) then notifyPlayer(player, "Pojazdy firmowe wyciągniesz przy garażu.", "error") return end
	if vehicleMutationLocks[vehicleId] or isElement(businessVehiclesById[vehicleId]) then return end
	vehicleMutationLocks[vehicleId] = true
	async(function()
		local rows = awaitQuery([[SELECT b.id AS business_id,m.member_role,v.id,v.model,v.name,v.state,b.name AS business_name
			FROM player_business_vehicles bv JOIN vehicles v ON v.id=bv.vehicle_id
			JOIN player_businesses b ON b.id=bv.business_id AND b.status='active'
			JOIN player_business_members m ON m.business_id=b.id AND m.account_id=?
			WHERE bv.business_id=(SELECT business_id FROM player_business_members WHERE account_id=? LIMIT 1)
			AND bv.vehicle_id=? LIMIT 1]], account.id, account.id, vehicleId)
		local row = rows and rows[1]
		if not isElement(player) or not row or isElement(businessVehiclesById[vehicleId]) then
			vehicleMutationLocks[vehicleId] = nil
			if isElement(player) then notifyPlayer(player, "Nie można wyciągnąć tego pojazdu firmy.", "error") end
			return
		end
		row.id, row.model, row.businessId = tonumber(row.id), tonumber(row.model), tonumber(row.business_id)
		row.state = fromJSON(row.state) or {}
		setBusinessForPlayer(player, { id = row.businessId, role = row.member_role })
		spawnVehicleForPlayer(player, row)
		vehicleMutationLocks[vehicleId] = nil
		if type(refreshBusinessFleet) == "function" then refreshBusinessFleet(row.businessId) end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "requestVehicleServiceHistory" then
		sendVehicleServiceHistory(player)
		return
	elseif action == "repairCurrentVehicle" then
		if not checkRateLimit(player, "vehicleMechanicRepair", 3000) then return end
		repairCurrentVehicleAtMechanic(player)
		return
	elseif action == "requestOrganizationFleet" then
		if not checkRateLimit(player, "organizationFleetRefresh", 1000) then return end
		sendOrganizationFleetData(player)
		return
	elseif action == "assignOrganizationVehicle" then
		assignOrganizationVehicle(player, value)
		return
	elseif action == "removeOrganizationVehicle" then
		removeOrganizationVehicle(player, value)
		return
	elseif action == "spawnOrganizationVehicle" then
		spawnOrganizationVehicle(player, value)
		return
	elseif action == "spawnBusinessVehicle" then
		spawnBusinessVehicle(player, value)
		return
	end

	if action == "buyVehicle" then
		local model = tonumber(value)
		local account = getAccountForPlayer(player)
		local price = RPG_CONFIG.vehicleDealer.purchasePrice
		if not model or model < RPG_CONFIG.vehicleDealer.minModel
			or model > RPG_CONFIG.vehicleDealer.maxModel
			or not getVehicleNameFromModel(model)
		then
			notifyPlayer(player, "Nieprawidłowy model pojazdu.", "error")
			return
		end
		if not account.licenses.B then
			notifyPlayer(player, "Do zakupu auta potrzebujesz prawa jazdy B.", "error")
			return
		end
		if account.moneyCents < price then
			notifyPlayer(player, ("Zakup kosztuje %s zł."):format(moneyToDatabase(price)), "error")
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
			health = RPG_CONFIG.gameplay.vehicle.maximumHealth,
			fuel = RPG_CONFIG.fuel.capacity,
			colors = RPG_CONFIG.gameplay.vehicle.defaultColors,
			paintjob = RPG_CONFIG.gameplay.vehicle.defaultPaintjob,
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
		local businessFuelStation = type(getNearbyBusinessFuelStation) == "function" and getNearbyBusinessFuelStation(player)
		local station = businessFuelStation or findFuelStation(player)
		local vehicle = getPedOccupiedVehicle(player)
		local row = vehicle and vehicleRows[vehicle]
		local farmVehicle = vehicle and type(getFarmVehicleForPlayer) == "function" and getFarmVehicleForPlayer(player, vehicle)
		if
			not station
			or not vehicle
			or getPedOccupiedVehicleSeat(player) ~= 0
			or not getVehicleOwnerForPlayer(player, vehicle)
		then
			notifyPlayer(player, "Tankować możesz tylko własny lub organizacyjny pojazd przy stacji.", "error")
			return
		end
		if not checkRateLimit(player, "refuel", RPG_CONFIG.gameplay.cooldownsMs.fuel) then
			return
		end
		local liters = tonumber(value)
		if not liters or liters <= 0 or liters > RPG_CONFIG.fuel.capacity then
			notifyPlayer(player, "Podaj poprawną liczbę litrów.", "error")
			return
		end
		local precision = RPG_CONFIG.gameplay.vehicle.fuelPrecisionTenths
		liters = math.floor(liters * precision + 0.5) / precision
		if farmVehicle then
			local pricePerLiter = businessFuelStation and tonumber(businessFuelStation.fuelPriceCents) or RPG_CONFIG.fuel.pricePerLiter
			async(function()
				refuelFarmVehicleFromStation(player, vehicle, liters, businessFuelStation, pricePerLiter)
			end)
			return
		end
		if not row then
			notifyPlayer(player, "Tankowac mozesz tylko wlasny lub organizacyjny pojazd przy stacji.", "error")
			return
		end
		local currentFuel = tonumber(row.state.fuel) or RPG_CONFIG.fuel.capacity
		liters = math.min(liters, RPG_CONFIG.fuel.capacity - currentFuel)
		if liters <= 0 then
			notifyPlayer(player, "Zbiornik jest już pełny.", "error")
			return
		end
		local pricePerLiter = businessFuelStation and tonumber(businessFuelStation.fuelPriceCents) or RPG_CONFIG.fuel.pricePerLiter
		local price = math.ceil(liters * pricePerLiter)
		async(function()
			local _, affected
			if businessFuelStation then
				_, affected = awaitQuery([[UPDATE accounts a
					JOIN player_business_fuel_stations fs ON fs.location_id=?
					JOIN player_business_locations l ON l.id=fs.location_id AND l.status='open'
					JOIN player_businesses b ON b.id=fs.business_id AND b.status='active'
					JOIN player_business_finances f ON f.business_id=b.id
					SET a.money=a.money-?,fs.stock_liters=fs.stock_liters-?,f.balance_cents=f.balance_cents+?
					WHERE a.id=? AND a.money>=? AND fs.stock_liters>=?]],
					businessFuelStation.id, moneyToDatabase(price), liters, price, account.id, moneyToDatabase(price), liters)
			else
				_, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
					moneyToDatabase(price), account.id, moneyToDatabase(price))
			end
			if (tonumber(affected) or 0) < 1 then
				if businessFuelStation then
					local stockRows = awaitQuery("SELECT stock_liters FROM player_business_fuel_stations WHERE location_id=? LIMIT 1", businessFuelStation.id)
					if tonumber(stockRows and stockRows[1] and stockRows[1].stock_liters or 0) < liters then
						notifyPlayer(player, "Stacja nie ma wystarczajacej ilosci paliwa.", "error")
					else notifyPlayer(player, "Brakuje gotowki na tankowanie.", "error") end
					return
				end
				notifyPlayer(player, "Brakuje gotówki na tankowanie.", "error")
				return
			end
			if businessFuelStation then
				local _, _, fuelTransactionId = awaitQuery([[INSERT INTO player_business_fuel_transactions
					(location_id,business_id,customer_account_id,vehicle_id,liters,unit_price_cents,total_cents)
					VALUES (?,?,?,?,?,?,?)]], businessFuelStation.id, businessFuelStation.businessId, account.id, row.id, liters, pricePerLiter, price)
				if tonumber(fuelTransactionId) and type(recordBusinessShiftTask) == "function" then
					recordBusinessShiftTask(account.id, businessFuelStation.businessId, "fuel_sale", fuelTransactionId, businessFuelStation.id)
				end
				awaitQuery([[INSERT INTO player_business_finance_transactions
					(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
					VALUES (?,NULL,?,'sale',?,'Business fuel sale')]], businessFuelStation.businessId, account.id, price)
				businessFuelStation.fuelStockLiters = math.max(0, (tonumber(businessFuelStation.fuelStockLiters) or 0) - liters)
			end
			account.moneyCents = account.moneyCents - price
			setPlayerMoney(player, math.floor(account.moneyCents / 100))
			row.state.fuel = math.min(RPG_CONFIG.fuel.capacity, currentFuel + liters)
			saveOwnedVehicle(vehicle)
			trackAchievementProgress(player, "refuel", 1)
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
				if row.organizationId then
					notifyPlayer(player, "Pojazd organizacji wyciągniesz z panelu floty.", "error")
					return
				end
				if organizationFleetBusy[vehicleId] then
					notifyPlayer(player, "Pojazd jest właśnie przenoszony do floty.", "error")
					return
				end
				organizationFleetBusy[vehicleId] = true
				spawnVehicleForPlayer(player, row)
				organizationFleetBusy[vehicleId] = nil
				return
			end
		end
		return
	end

	if action == "toggleVehicleLock" then
		if not checkRateLimit(player, "toggleVehicleLock", RPG_CONFIG.gameplay.cooldownsMs.vehicleLock) then
			return
		end
		local vehicle = findVehicleToLock(player)
		if not vehicle then
			notifyPlayer(player, "Podejdź do swojego auta, aby użyć kluczyka.", "error")
			return
		end
		local locked = not isVehicleLocked(vehicle)
		setVehicleLocked(vehicle, locked)
		saveOwnedVehicle(vehicle)
		notifyPlayer(player, locked and "Zamknięto pojazd." or "Otworzono pojazd.", "success")
		return
	end

	if action == "storeVehicles" then
		if
			distanceFromPoint(player, {
				RPG_CONFIG.vehicleSpawn.x,
				RPG_CONFIG.vehicleSpawn.y,
				RPG_CONFIG.vehicleSpawn.z,
		}) > RPG_CONFIG.gameplay.distances.garageStore
		then
			notifyPlayer(player, "Podejdź do garażu, aby schować pojazd.", "error")
			return
		end
		saveOwnedVehiclesForPlayer(player, true)
		local account = getAccountForPlayer(player)
		local organization = account and account.organization
		local business = account and account.business
		local storedOrganizationVehicles = 0
		local storedBusinessVehicles = 0
		if organization then
			for vehicleId, vehicle in pairs(organizationVehiclesById) do
				local row = isElement(vehicle) and vehicleRows[vehicle]
				if row and tonumber(row.organizationId) == tonumber(organization.id) and not next(getVehicleOccupants(vehicle) or {}) then
					if not organizationFleetBusy[vehicleId] then
						organizationFleetBusy[vehicleId] = true
						saveOwnedVehicle(vehicle)
						organizationVehiclesById[vehicleId] = nil
						organizationFleetBusy[vehicleId] = nil
						destroyElement(vehicle)
						storedOrganizationVehicles = storedOrganizationVehicles + 1
					end
				end
			end
			refreshOrganizationFleet(organization.id)
		end
		if business and business.id then
			for vehicleId, vehicle in pairs(businessVehiclesById) do
				local row = isElement(vehicle) and vehicleRows[vehicle]
				if row and tonumber(row.businessId) == tonumber(business.id) and not next(getVehicleOccupants(vehicle) or {}) then
					if not organizationFleetBusy[vehicleId] then
						organizationFleetBusy[vehicleId] = true
						saveOwnedVehicle(vehicle)
						businessVehiclesById[vehicleId] = nil
						organizationFleetBusy[vehicleId] = nil
						destroyElement(vehicle)
						storedBusinessVehicles = storedBusinessVehicles + 1
					end
				end
			end
			if type(refreshBusinessFleet) == "function" then refreshBusinessFleet(business.id) end
		end
		notifyPlayer(player, ("Stored private vehicles, %d organization vehicles and %d business vehicles."):format(storedOrganizationVehicles, storedBusinessVehicles), "success")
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
			local price = RPG_CONFIG.tuning.repairPrice
			if account.moneyCents < price then
				notifyPlayer(player, ("Naprawa kosztuje %s zł."):format(moneyToDatabase(price)), "error")
				return
			end
			account.moneyCents = account.moneyCents - price
			fixVehicle(vehicle)
			setElementHealth(vehicle, RPG_CONFIG.gameplay.vehicle.maximumHealth)
			setVehicleWheelStates(vehicle, 0, 0, 0, 0)
		elseif action == "tuneUpgrade" then
			local upgrade = tonumber(value)
			local price = RPG_CONFIG.tuning.upgradePrice
			if not upgrade or not upgradeCatalog[upgrade] then
				notifyPlayer(player, "To ulepszenie nie jest dostępne.", "error")
				return
			end
			if account.moneyCents < price then
				notifyPlayer(player, ("Tuning kosztuje %s zł."):format(moneyToDatabase(price)), "error")
				return
			end
			if not addVehicleUpgrade(vehicle, upgrade) then
				notifyPlayer(player, "Ta część nie pasuje do pojazdu.", "error")
				return
			end
			account.moneyCents = account.moneyCents - price
		else
			local paintjob = tonumber(value)
			local price = RPG_CONFIG.tuning.paintPrice
			if not paintjob or paintjob < 0 or paintjob > RPG_CONFIG.gameplay.vehicle.maximumPaintjob then
				return
			end
			if account.moneyCents < price then
				notifyPlayer(player, ("Lakierowanie kosztuje %s zł."):format(moneyToDatabase(price)), "error")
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
		trackAchievementProgress(player, "tuning", 1)
		sendPlayerProfile(player)
		return
	end
end)

addEventHandler("onVehicleStartEnter", root, function(player)
	local row = vehicleRows[source]
	if row and row.businessId and not getVehicleOwnerForPlayer(player, source) then
		cancelEvent()
		notifyPlayer(player, "Pojazdy firmowe są dostępne tylko dla członków firmy. Otwórz F6 → Firmy graczy, aby odświeżyć dostęp.", "error")
		return
	end
	if row and row.organizationId and not getVehicleOwnerForPlayer(player, source) then
		cancelEvent()
		notifyPlayer(player, "Pojazdy organizacyjne są dostępne tylko dla członków organizacji.", "error")
		return
	end
	local account = row and row.organizationId and getAccountForPlayer(player)
	if row and row.organizationId and not (account and account.licenses and account.licenses.B) then
		cancelEvent()
		notifyPlayer(player, "Do jazdy pojazdem organizacji potrzebujesz prawa jazdy B.", "error")
		return
	end
	local businessAccount = row and row.businessId and getAccountForPlayer(player)
	if row and row.businessId and not (businessAccount and businessAccount.licenses and businessAccount.licenses.B) then
		cancelEvent()
		notifyPlayer(player, "Do jazdy pojazdem firmy potrzebujesz prawa jazdy B.", "error")
		return
	end
	if row and isVehicleLocked(source) and not getVehicleOwnerForPlayer(player, source) then
		cancelEvent()
		notifyPlayer(player, "Ten pojazd jest zamknięty.", "error")
	end
end)

addEventHandler("onVehicleEnter", root, function(player, seat)
	local row = vehicleRows[source]
	if row and seat == 0 then fuelVehicles[source] = true end
	if row and (row.organizationId or row.businessId) then
		local timer = organizationVehicleStoreTimers[tonumber(row.id)]
		if timer and isTimer(timer) then killTimer(timer) end
		organizationVehicleStoreTimers[tonumber(row.id)] = nil
	end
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
	local row = vehicleRows[source]
	if row then
		if seat == 0 then
			fuelVehicles[source] = nil
			saveOwnedVehicle(source)
		end
		if (row.organizationId or row.businessId) and not getVehicleOccupant(source, 0) then
			scheduleOrganizationVehicleStore(source, row)
		end
	end
end)

addEventHandler("onVehicleExplode", root, function()
	if vehicleRows[source] then
		saveOwnedVehicle(source)
	end
end)

addEventHandler("onElementDestroy", root, function()
	local row = vehicleRows[source]
	if row then
		vehicleRows[source] = nil
		fuelVehicles[source] = nil
		if row.organizationId or row.businessId then
			local vehicleId = tonumber(row.id)
			organizationVehiclesById[vehicleId] = nil
			businessVehiclesById[vehicleId] = nil
			local timer = organizationVehicleStoreTimers[vehicleId]
			if timer and isTimer(timer) then killTimer(timer) end
			organizationVehicleStoreTimers[vehicleId] = nil
		end
	end
	local owner = vehiclePlayers[source]
	if owner and vehiclesByPlayer[owner] then vehiclesByPlayer[owner][source] = nil end
	vehiclePlayers[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for vehicle, row in pairs(vehicleRows) do
		if isElement(vehicle) then
			row.state = captureVehicle(vehicle)
			local snapshot = makeVehicleSnapshot(row.id, row.state)
			if snapshot then dirtyVehicleSnapshots[snapshot.id] = snapshot end
		end
	end
	while next(dirtyVehicleSnapshots) do
		if not flushDirtyVehicleSnapshots(true) then break end
	end
end)
