local browser, browserElement
local interfaceReady = false
local loggedIn = false
local adminRank = 0
local currentInterface = "closed"
local closeKey = "escape"
local configuredKeyBindings = {}
local configureKeyBindings
local currentFuel
local fuelCapacity
local marketVehiclePreview = false
local startMarketVehiclePreview
local stopMarketVehiclePreview
local dispatchTargetBlip
local wantedTargetBlip
local fireIncidentTargetBlip
local playerEventTargetBlip
local crimeTargetBlip
local farmProductOrderTargetBlip
local jobTargetBlip
local activePlayerRace
local activePlayerRaceMarker
local activePlayerRaceBlip
local activePlayerDerby
local activePlayerDerbyRadarArea
local fireIncidentBlips = {}
local fireVisualPatches = {}
local primaryHudColor = { 54, 137, 231 }
local secondaryHudColor = { 155, 122, 246 }
local needsHud = { hunger = 100, thirst = 100 }
local hudConfig = {
	needsLeft = 36,
	needsWidth = 190,
	needsHeight = 12,
	needsBarGap = 25,
	needsBottomOffset = 80,
	needsTextOffsetY = 18,
	fuelRightOffset = 250,
	fuelBottomOffset = 112,
	fuelWidth = 210,
	fuelHeight = 14,
	backgroundColor = { 12, 19, 27, 190 },
	textColor = { 245, 248, 252, 235 },
	fillAlpha = 235,
	fuelFillAlpha = 230,
	font = "default-bold",
	textScale = 1,
	labels = { hunger = "Głód", thirst = "Pragnienie", fuel = "Paliwo" },
}
local blipConfig = {
	wantedTarget = { icon = 0, size = 2, color = { 245, 90, 75, 255 } },
	dispatchTarget = { icon = 0, size = 2, color = { 75, 175, 245, 255 } },
}

local function applyHudTheme(profile)
	local colors = profile and profile.themeColors
	local hex = colors and tostring(colors.primary or ""):match("^#(%x%x%x%x%x%x)$")
	if hex then
		primaryHudColor = {
			tonumber(hex:sub(1, 2), 16),
			tonumber(hex:sub(3, 4), 16),
			tonumber(hex:sub(5, 6), 16),
		}
	end
	local secondaryHex = colors and tostring(colors.secondary or ""):match("^#(%x%x%x%x%x%x)$")
	if secondaryHex then
		secondaryHudColor = {
			tonumber(secondaryHex:sub(1, 2), 16),
			tonumber(secondaryHex:sub(3, 4), 16),
			tonumber(secondaryHex:sub(5, 6), 16),
		}
	end
	if profile and type(profile.needs) == "table" then
		needsHud.hunger = tonumber(profile.needs.hunger) or needsHud.hunger
		needsHud.thirst = tonumber(profile.needs.thirst) or needsHud.thirst
	end
end

local function execute(script)
	if browser and interfaceReady then
		executeBrowserJavascript(browser, script)
	end
end

local function requestVehicleLock()
	if loggedIn then
		triggerServerEvent("rpg:serverAction", resourceRoot, "toggleVehicleLock")
	end
end

local function setVisible(state)
	if not browserElement then
		return
	end
	guiSetVisible(browserElement, state)
	showCursor(state)
	if state then
		guiSetInputMode("no_binds_when_editing")
		triggerServerEvent("rpg:serverAction", resourceRoot, "open")
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local sx, sy = guiGetScreenSize()
	local w, h = math.min(1180, sx - 40), math.min(760, sy - 40)
	browserElement = guiCreateBrowser((sx - w) / 2, (sy - h) / 2, w, h, true, true, false)
	browser = guiGetBrowser(browserElement)
	addEventHandler("onClientBrowserCreated", browser, function()
		loadBrowserURL(source, "http://mta/local/ui/index.html")
	end)
	addEventHandler("onClientBrowserDocumentReady", browser, function()
		interfaceReady = true
		guiSetVisible(browserElement, false)
		triggerServerEvent("rpg:serverAction", resourceRoot, "serverInfo")
	end)
	local function openInterface(name, script)
		if not loggedIn then
			setVisible(true)
			currentInterface = "auth"
			execute("window.showAuth && window.showAuth()")
			return
		end
		if guiGetVisible(browserElement) and currentInterface == name then
			setVisible(false)
			currentInterface = "closed"
			return
		end
		setVisible(true)
		currentInterface = name
		execute(script)
	end
	local function adminPanel()
		if not loggedIn then
			setVisible(true)
			currentInterface = "auth"
			execute("window.showAuth && window.showAuth()")
			return
		end
		if adminRank < 1 then
			outputChatBox("Nie masz dostępu do panelu administratora.", 255, 115, 125)
			return
		end
		if guiGetVisible(browserElement) and currentInterface == "admin" then
			setVisible(false)
			currentInterface = "closed"
			return
		end
		setVisible(true)
		currentInterface = "admin"
		execute("window.showAdminPanel && window.showAdminPanel()")
	end
	local functionsByControl = {
		help = function() openInterface("help", "window.showHelp && window.showHelp()") end,
		inventory = function() openInterface("inventory", "window.showDashboardView && window.showDashboardView('inventory')") end,
		jobs = function() openInterface("jobs", "window.showDashboardView && window.showDashboardView('jobs')") end,
		vehicles = function() openInterface("vehicles", "window.showDashboardView && window.showDashboardView('vehicles')") end,
		player = function() openInterface("player", "window.showPlayerPanel && window.showPlayerPanel()") end,
		dashboard = function() openInterface("dashboard", "window.showDashboardView && window.showDashboardView('overview')") end,
		phone = function() openInterface("phone", "window.showDashboardView && window.showDashboardView('phone')") end,
		admin = adminPanel,
		vehicleLock = requestVehicleLock,
	}
	configureKeyBindings = function(controls)
		for _, entry in ipairs(configuredKeyBindings) do
			unbindKey(entry.key, "down", entry.callback)
		end
		configuredKeyBindings = {}
		controls = type(controls) == "table" and controls or {}
		for controlName, callback in pairs(functionsByControl) do
			local key = tostring(controls[controlName] or "")
			if key ~= "" then
				key = key:lower()
				if bindKey(key, "down", callback) then
					configuredKeyBindings[#configuredKeyBindings + 1] = { key = key, callback = callback }
				end
			end
		end
		closeKey = tostring(controls.close or "escape"):lower()
	end
end)

addEventHandler("onClientKey", root, function(key, pressed)
	if marketVehiclePreview and pressed then
		if key == closeKey then
			stopMarketVehiclePreview(true)
			cancelEvent()
		elseif key == "arrow_l" then
			marketVehiclePreview.angle = marketVehiclePreview.angle - 12
			cancelEvent()
		elseif key == "arrow_r" then
			marketVehiclePreview.angle = marketVehiclePreview.angle + 12
			cancelEvent()
		elseif key == "mouse_wheel_up" then
			marketVehiclePreview.distance = math.max(5, marketVehiclePreview.distance - 1)
			cancelEvent()
		elseif key == "mouse_wheel_down" then
			marketVehiclePreview.distance = math.min(14, marketVehiclePreview.distance + 1)
			cancelEvent()
		end
		return
	end
	if pressed and key == closeKey and browserElement and guiGetVisible(browserElement) then
		setVisible(false)
		currentInterface = "closed"
		cancelEvent()
	end
end)

addEvent("rpg:showAuth", true)
addEventHandler("rpg:showAuth", resourceRoot, function(serverName)
	setVisible(true)
	currentInterface = "auth"
	if serverName then
		execute("window.setServerName && window.setServerName(" .. toJSON(serverName) .. ")")
	end
	execute("window.showAuth && window.showAuth()")
end)

addEvent("rpg:serverInfo", true)
addEventHandler("rpg:serverInfo", resourceRoot, function(serverName, controls, presentation, ui, accountSettings, phoneSettings, theme, roleplaySettings, crimeSettings, propertyRentalSettings)
	hudConfig = presentation and presentation.hud or hudConfig
	blipConfig = presentation and presentation.blips or blipConfig
	execute("window.setServerName && window.setServerName(" .. toJSON(serverName) .. ")")
	if configureKeyBindings then
		configureKeyBindings(controls)
	end
	if presentation and presentation.browser and browserElement then
		local sx, sy = guiGetScreenSize()
		local width = math.min(tonumber(presentation.browser.maxWidth) or sx, sx - (tonumber(presentation.browser.screenMargin) or 0))
		local height = math.min(tonumber(presentation.browser.maxHeight) or sy, sy - (tonumber(presentation.browser.screenMargin) or 0))
		guiSetSize(browserElement, width, height, false)
		guiSetPosition(browserElement, (sx - width) / 2, (sy - height) / 2, false)
	end
	execute(
		"window.applyServerUi && window.applyServerUi("
			.. toJSON(ui or {})
			.. ","
			.. toJSON(accountSettings or {})
			.. ","
			.. toJSON(presentation or {})
			.. ","
			.. toJSON(theme or {})
			.. ")"
	)
	execute("window.applyPhoneConfig && window.applyPhoneConfig(" .. toJSON(phoneSettings or {}) .. ")")
	execute("window.applyRoleplayConfig && window.applyRoleplayConfig(" .. toJSON(roleplaySettings or {}) .. ")")
	execute("window.applyCrimeConfig && window.applyCrimeConfig(" .. toJSON(crimeSettings or {}) .. ")")
	execute("window.applyPropertyRentalConfig && window.applyPropertyRentalConfig(" .. toJSON(propertyRentalSettings or {}) .. ")")
end)

addEvent("rpg:authenticated", true)
addEventHandler("rpg:authenticated", resourceRoot, function(profile)
	loggedIn = true
	triggerServerEvent("rpg:serverAction", resourceRoot, "requestFireIncidents")
	applyHudTheme(profile)
	adminRank = profile and tonumber(profile.adminRank) or 0
	setVisible(true)
	currentInterface = "dashboard"
	if profile then
		execute("window.showDashboard && window.showDashboard(" .. toJSON(profile) .. ")")
	end
end)

local function removeFireVisual(id)
	id = tostring(id or "")
	local position = fireVisualPatches[id]
	if position then
		extinguishFire(position.x, position.y, position.z, 4)
		fireVisualPatches[id] = nil
	end
end

local function addFireVisual(patch)
	local id = tostring(type(patch) == "table" and patch.id or "")
	if id == "" or fireVisualPatches[id] then return end
	local position = {
		x = tonumber(patch.x), y = tonumber(patch.y), z = tonumber(patch.z),
		size = tonumber(patch.size) or 1.8,
	}
	if position.x and position.y and position.z and createFire(position.x, position.y, position.z, position.size) then
		position.lastCreated = getTickCount()
		fireVisualPatches[id] = position
	end
end

local function updateFireVisuals(rows)
	local desired = {}
	for _, patch in ipairs(type(rows) == "table" and rows or {}) do
		local id = tostring(patch.id or "")
		if id ~= "" then desired[id] = true end
	end
	for id, position in pairs(fireVisualPatches) do
		if not desired[id] then
			removeFireVisual(id)
		end
	end
	for _, patch in ipairs(type(rows) == "table" and rows or {}) do
		addFireVisual(patch)
	end
end

local function clearFireIncidentBlips()
	for _, blip in ipairs(fireIncidentBlips) do
		if isElement(blip) then destroyElement(blip) end
	end
	fireIncidentBlips = {}
end

addEvent("rpg:fireWorld", true)
addEventHandler("rpg:fireWorld", resourceRoot, updateFireVisuals)

addEvent("rpg:fireWorldDelta", true)
addEventHandler("rpg:fireWorldDelta", resourceRoot, function(added, removed)
	for _, id in ipairs(type(removed) == "table" and removed or {}) do removeFireVisual(id) end
	for _, patch in ipairs(type(added) == "table" and added or {}) do addFireVisual(patch) end
end)

addEvent("rpg:fireIncidents", true)
addEventHandler("rpg:fireIncidents", resourceRoot, function(incidents, available)
	clearFireIncidentBlips()
	if available and type(incidents) == "table" then
		for _, incident in ipairs(incidents) do
			local blip = createBlip(tonumber(incident.x), tonumber(incident.y), tonumber(incident.z), 0, 2, 255, 95, 55, 235, 0, 500)
			if blip then fireIncidentBlips[#fireIncidentBlips + 1] = blip end
		end
	end
	execute("window.updateFireIncidents && window.updateFireIncidents(" .. toJSON(available and incidents or {}) .. ")")
end)

setTimer(function()
	local now = getTickCount()
	for id, position in pairs(fireVisualPatches) do
		if now - (position.lastCreated or 0) >= 20000 then
			extinguishFire(position.x, position.y, position.z, 4)
			if createFire(position.x, position.y, position.z, position.size) then
				position.lastCreated = now
			end
		end
	end
end, 5000, 0)

addEvent("rpg:fireWaypoint", true)
addEventHandler("rpg:fireWaypoint", resourceRoot, function(x, y, z)
	if fireIncidentTargetBlip and isElement(fireIncidentTargetBlip) then destroyElement(fireIncidentTargetBlip) end
	fireIncidentTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 3, 255, 85, 35, 255)
	outputChatBox("Miejsce pożaru zaznaczono na radarze.", 255, 145, 80)
end)

addEvent("rpg:playerEventWaypoint", true)
addEventHandler("rpg:playerEventWaypoint", resourceRoot, function(x, y, z, interior, dimension, title)
	if playerEventTargetBlip and isElement(playerEventTargetBlip) then destroyElement(playerEventTargetBlip) end
	playerEventTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 3, 69, 172, 242, 255)
	if playerEventTargetBlip then
		setElementInterior(playerEventTargetBlip, tonumber(interior) or 0)
		setElementDimension(playerEventTargetBlip, tonumber(dimension) or 0)
		outputChatBox("Zaznaczono punkt zbiórki wydarzenia: " .. tostring(title or "wydarzenie"), 90, 185, 255)
	end
end)

addEvent("rpg:parkingPanelOpen", true)
addEventHandler("rpg:parkingPanelOpen", resourceRoot, function()
	if not loggedIn then return end
	setVisible(true)
	currentInterface = "dashboard"
	execute("window.showDashboardView && window.showDashboardView('parking')")
	triggerServerEvent("rpg:serverAction", resourceRoot, "requestParkingPanel")
end)

addEvent("rpg:parkingPanelData", true)
addEventHandler("rpg:parkingPanelData", resourceRoot, function(data)
	execute("window.updateParkingPanel && window.updateParkingPanel(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:vehicleServiceHistory", true)
addEventHandler("rpg:vehicleServiceHistory", resourceRoot, function(rows)
	execute("window.updateVehicleServiceHistory && window.updateVehicleServiceHistory(" .. toJSON(rows or {}) .. ")")
end)

addEvent("rpg:parkingInspectionResult", true)
addEventHandler("rpg:parkingInspectionResult", resourceRoot, function(success, message)
	execute("window.setParkingInspectionResult && window.setParkingInspectionResult(" .. toJSON(success == true) .. "," .. toJSON(tostring(message or "")) .. ")")
end)

addEvent("rpg:organizationInviteData", true)
addEventHandler("rpg:organizationInviteData", resourceRoot, function(invites)
	execute("window.updateOrganizationInvites && window.updateOrganizationInvites(" .. toJSON(invites or {}) .. ")")
end)

addEvent("rpg:playerEventsData", true)
addEventHandler("rpg:playerEventsData", resourceRoot, function(rows)
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updatePlayerEvents(" .. toJSON(rows or {}, true) .. ")")
end)

addEvent("rpg:playerQuizQuestion", true)
addEventHandler("rpg:playerQuizQuestion", resourceRoot, function(data)
	if not isElement(browser) or not interfaceReady then return end
	setVisible(true)
	currentInterface = "dashboard"
	execute("window.showDashboardView && window.showDashboardView('playerEvents');window.showPlayerQuizQuestion && window.showPlayerQuizQuestion(" .. toJSON(data or {}, true) .. ")")
end)

addEvent("rpg:playerQuizAnswerResult", true)
addEventHandler("rpg:playerQuizAnswerResult", resourceRoot, function(correct, score, round)
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updatePlayerQuizAnswerResult && window.updatePlayerQuizAnswerResult(" .. toJSON(correct == true) .. "," .. toJSON(tonumber(score) or 0) .. "," .. toJSON(tonumber(round) or 0) .. ")")
end)

addEvent("rpg:playerQuizComplete", true)
addEventHandler("rpg:playerQuizComplete", resourceRoot, function(eventId, score, position, reward)
	if not isElement(browser) or not interfaceReady then return end
	setVisible(true)
	currentInterface = "dashboard"
	execute("window.showDashboardView && window.showDashboardView('playerEvents');window.finishPlayerQuiz && window.finishPlayerQuiz(" .. table.concat({ toJSON(tonumber(eventId) or 0), toJSON(tonumber(score) or 0), toJSON(tonumber(position) or 0), toJSON(tonumber(reward) or 0) }, ",") .. ")")
end)

local function clearPlayerRaceNavigation()
	if activePlayerRaceMarker and isElement(activePlayerRaceMarker) then destroyElement(activePlayerRaceMarker) end
	if activePlayerRaceBlip and isElement(activePlayerRaceBlip) then destroyElement(activePlayerRaceBlip) end
	activePlayerRaceMarker = nil
	activePlayerRaceBlip = nil
end

addEvent("rpg:playerRaceStart", true)
addEventHandler("rpg:playerRaceStart", resourceRoot, function(data)
	clearPlayerRaceNavigation()
	if type(data) ~= "table" then activePlayerRace = nil return end
	if browserElement and guiGetVisible(browserElement) then
		setVisible(false)
		currentInterface = "closed"
	end
	activePlayerRace = {
		eventId = tonumber(data.eventId), title = tostring(data.title or "Wyścig graczy"),
		startedTick = getTickCount(), maximumMs = math.max(120, tonumber(data.maximumSeconds) or 900) * 1000,
		checkpointRadius = math.max(6, tonumber(data.checkpointRadius) or 14), total = tonumber(data.total) or 0,
		index = 0, finished = false,
	}
	outputChatBox("Wystartował wyścig: " .. activePlayerRace.title .. ". Jedź za punktem kontrolnym.", 70, 185, 255)
end)

addEvent("rpg:playerRaceStatus", true)
addEventHandler("rpg:playerRaceStatus", resourceRoot, function(eventId, status, position, elapsedMs)
	if tostring(status) == "cancelled" and activePlayerRace and activePlayerRace.eventId == tonumber(eventId) then
		clearPlayerRaceNavigation()
		activePlayerRace = nil
		outputChatBox("Organizator odwołał wyścig.", 245, 165, 100)
	end
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updatePlayerEventRaceStatus && window.updatePlayerEventRaceStatus(" .. table.concat({
		toJSON(tonumber(eventId) or 0), toJSON(tostring(status or "registration")),
		toJSON(tonumber(position) or 0), toJSON(tonumber(elapsedMs) or 0),
	}, ",") .. ")")
end)

addEvent("rpg:playerRaceCheckpoint", true)
addEventHandler("rpg:playerRaceCheckpoint", resourceRoot, function(data)
	if not activePlayerRace or type(data) ~= "table" or tonumber(data.eventId) ~= activePlayerRace.eventId then return end
	clearPlayerRaceNavigation()
	if data.finished then
		activePlayerRace.finished = true
		activePlayerRace.index = activePlayerRace.total
		return
	end
	local point = data.position
	local x, y, z = point and tonumber(point.x), point and tonumber(point.y), point and tonumber(point.z)
	if not x or not y or not z then return end
	activePlayerRace.index = tonumber(data.index) or activePlayerRace.index
	activePlayerRaceMarker = createMarker(x, y, z - 0.8, "checkpoint", 5, 45, 165, 255, 175)
	activePlayerRaceBlip = createBlip(x, y, z, 0, 2, 45, 165, 255, 220)
end)

addEvent("rpg:playerRaceStandings", true)
addEventHandler("rpg:playerRaceStandings", resourceRoot, function(data)
	if not activePlayerRace or type(data) ~= "table" or tonumber(data.eventId) ~= activePlayerRace.eventId then return end
	activePlayerRace.place = math.max(0, tonumber(data.place) or 0)
	activePlayerRace.totalRacers = math.max(0, tonumber(data.total) or 0)
	activePlayerRace.standings = type(data.leaders) == "table" and data.leaders or {}
end)

addEventHandler("onClientMarkerHit", root, function(hitElement, matchingDimension)
	if source ~= activePlayerRaceMarker or not activePlayerRace or not matchingDimension then return end
	local vehicle = getPedOccupiedVehicle(localPlayer)
	if hitElement ~= localPlayer and hitElement ~= vehicle then return end
	if not vehicle or getPedOccupiedVehicleSeat(localPlayer) ~= 0 then return end
	local checkpoint = activePlayerRace.index
	clearPlayerRaceNavigation()
	triggerServerEvent("rpg:serverAction", resourceRoot, "reachPlayerEventRaceCheckpoint", {
		eventId = activePlayerRace.eventId, checkpoint = checkpoint,
	})
end)

addEventHandler("onClientRender", root, function()
	if not activePlayerRace then return end
	local screenWidth, screenHeight = guiGetScreenSize()
	local remaining = math.max(0, math.ceil((activePlayerRace.maximumMs - (getTickCount() - activePlayerRace.startedTick)) / 1000))
	local placeLabel = activePlayerRace.place and activePlayerRace.place > 0
		and (" · miejsce %d/%d"):format(activePlayerRace.place, activePlayerRace.totalRacers or 0) or ""
	local label = activePlayerRace.finished and ("META · oczekiwanie na klasyfikację" .. placeLabel) or
		("WYŚCIG · punkt %d/%d · limit %d s"):format(activePlayerRace.index, activePlayerRace.total, remaining) .. placeLabel
	local width, height = 420, 42
	local left = (screenWidth - width) / 2
	dxDrawRectangle(left, 22, width, height, tocolor(8, 14, 22, 205))
	dxDrawText(label, left + 12, 22, left + width - 12, 22 + height, tocolor(240, 246, 255, 255), 1, "default-bold", "center", "center", true)
	local leaders = activePlayerRace.standings or {}
	if #leaders > 0 then
		local boxWidth = 250
		local boxHeight = 30 + #leaders * 22
		local boxLeft = screenWidth - boxWidth - 24
		local boxTop = 80
		dxDrawRectangle(boxLeft, boxTop, boxWidth, boxHeight, tocolor(8, 14, 22, 205))
		dxDrawText("KLASYFIKACJA", boxLeft + 10, boxTop + 6, boxLeft + boxWidth - 10, boxTop + 24, tocolor(150, 190, 235, 255), 1, "default-bold", "left", "center")
		for index, row in ipairs(leaders) do
			local result = row.finished and ("META · %.1f s"):format((tonumber(row.elapsedMs) or 0) / 1000)
				or ("Checkpoint %d/%d"):format(tonumber(row.checkpoints) or 0, activePlayerRace.total)
			local line = ("%d. %s · %s"):format(tonumber(row.place) or index, tostring(row.name or "Kierowca"), result)
			dxDrawText(line, boxLeft + 10, boxTop + 26 + (index - 1) * 22, boxLeft + boxWidth - 10, boxTop + 46 + (index - 1) * 22,
				index == activePlayerRace.place and tocolor(125, 225, 165, 255) or tocolor(235, 240, 248, 245), 0.9, "default", "left", "center", true)
		end
	end
end)

local function clearPlayerDerbyHud()
	if activePlayerDerbyRadarArea and isElement(activePlayerDerbyRadarArea) then destroyElement(activePlayerDerbyRadarArea) end
	activePlayerDerbyRadarArea = nil
	activePlayerDerby = nil
end

addEvent("rpg:playerDerbyStart", true)
addEventHandler("rpg:playerDerbyStart", resourceRoot, function(data)
	clearPlayerDerbyHud()
	if type(data) ~= "table" or type(data.center) ~= "table" then return end
	local center, radius = data.center, math.max(50, tonumber(data.radius) or 120)
	activePlayerDerby = { eventId = tonumber(data.eventId), startedTick = getTickCount(), maximumMs = math.max(120, tonumber(data.maximumSeconds) or 300) * 1000,
		radius = radius, alive = 0, total = 0, place = 0, status = "alive", leaders = {} }
	activePlayerDerbyRadarArea = createRadarArea(tonumber(center.x) - radius, tonumber(center.y) - radius, radius * 2, radius * 2, 235, 90, 65, 95)
	outputChatBox("Derby wystartowały. Zostań w pojeździe i wewnątrz zaznaczonej areny.", 255, 170, 110)
end)

addEvent("rpg:playerDerbyStatus", true)
addEventHandler("rpg:playerDerbyStatus", resourceRoot, function(data)
	if not activePlayerDerby or type(data) ~= "table" or tonumber(data.eventId) ~= activePlayerDerby.eventId then return end
	activePlayerDerby.alive = tonumber(data.alive) or 0
	activePlayerDerby.total = tonumber(data.total) or 0
	activePlayerDerby.remaining = tonumber(data.remaining) or 0
	activePlayerDerby.place = tonumber(data.place) or 0
	activePlayerDerby.status = tostring(data.status or "alive")
	activePlayerDerby.leaders = type(data.leaders) == "table" and data.leaders or {}
end)

addEvent("rpg:playerDerbyEliminated", true)
addEventHandler("rpg:playerDerbyEliminated", resourceRoot, function(eventId, reason)
	if not activePlayerDerby or activePlayerDerby.eventId ~= tonumber(eventId) then return end
	activePlayerDerby.status = "eliminated"
	outputChatBox("Eliminacja: " .. tostring(reason or "auto uszkodzone") .. ". Pozostań, by obserwować finał.", 245, 155, 115)
end)

addEvent("rpg:playerDerbyComplete", true)
addEventHandler("rpg:playerDerbyComplete", resourceRoot, function(eventId, position, reward)
	if not activePlayerDerby or activePlayerDerby.eventId ~= tonumber(eventId) then return end
	if isElement(browser) and interfaceReady then
		execute("window.updatePlayerEventDerbyStatus && window.updatePlayerEventDerbyStatus(" .. table.concat({ toJSON(tonumber(eventId) or 0), toJSON("completed"), toJSON(tonumber(position) or 0) }, ",") .. ")")
	end
	outputChatBox(("Derby zakończone · miejsce %d · nagroda %d,%02d zł."):format(tonumber(position) or 0,
		math.floor((tonumber(reward) or 0) / 100), (tonumber(reward) or 0) % 100), 110, 225, 160)
	clearPlayerDerbyHud()
end)

addEvent("rpg:playerDerbyStop", true)
addEventHandler("rpg:playerDerbyStop", resourceRoot, function(eventId, position, status)
	if activePlayerDerby and activePlayerDerby.eventId == tonumber(eventId) then clearPlayerDerbyHud() end
	if isElement(browser) and interfaceReady then
		execute("window.updatePlayerEventDerbyStatus && window.updatePlayerEventDerbyStatus(" .. table.concat({ toJSON(tonumber(eventId) or 0), toJSON(tostring(status or "completed")), toJSON(tonumber(position) or 0) }, ",") .. ")")
	end
end)

addEventHandler("onClientRender", root, function()
	if not activePlayerDerby then return end
	local derby = activePlayerDerby
	local width = 360
	local screenWidth = guiGetScreenSize()
	local x = (screenWidth - width) / 2
	local left = derby.status == "alive" and ("POZOSTAŁO AUT: %d/%d"):format(derby.alive, derby.total) or "ODPADŁEŚ · OBSERWUJ FINAŁ"
	local line = left .. (derby.place > 0 and (" · MIEJSCE %d"):format(derby.place) or "") .. (derby.remaining and (" · %d s"):format(derby.remaining) or "")
	dxDrawRectangle(x, 22, width, 40, tocolor(12, 18, 24, 210))
	dxDrawText(line, x + 10, 22, x + width - 10, 62, tocolor(255, 235, 220, 255), 1, "default-bold", "center", "center", true)
end)

addEvent("rpg:playerRaceComplete", true)
addEventHandler("rpg:playerRaceComplete", resourceRoot, function(eventId, position, elapsedMs, reward)
	if not activePlayerRace or activePlayerRace.eventId ~= tonumber(eventId) then return end
	clearPlayerRaceNavigation()
	if tonumber(position) and tonumber(position) > 0 then
		local seconds = (tonumber(elapsedMs) or 0) / 1000
		local rewardCents = math.max(0, tonumber(reward) or 0)
		outputChatBox(("Wyścig ukończony · miejsce %d · czas %.2f s · nagroda %d,%02d zł."):format(
			tonumber(position), seconds, math.floor(rewardCents / 100), rewardCents % 100), 110, 225, 160)
	else
		outputChatBox("Wyścig zakończony. Nie ukończyłeś trasy.", 245, 165, 100)
	end
	activePlayerRace = nil
end)

addEvent("rpg:crimeStatus", true)
addEventHandler("rpg:crimeStatus", resourceRoot, function(rows)
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updateCrimeStatus && window.updateCrimeStatus(" .. toJSON(rows or {}, true) .. ")")
end)

addEvent("rpg:crimeWaypoint", true)
addEventHandler("rpg:crimeWaypoint", resourceRoot, function(x, y, z, storeName)
	if crimeTargetBlip and isElement(crimeTargetBlip) then destroyElement(crimeTargetBlip) end
	crimeTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 17, 3, 255, 85, 35, 255)
	if crimeTargetBlip then
		outputChatBox("Punkt " .. tostring(storeName or "sklepu 24/7") .. " zaznaczono na radarze.", 255, 145, 80)
	end
end)

addEvent("rpg:communitySuggestionsData", true)
addEventHandler("rpg:communitySuggestionsData", resourceRoot, function(data)
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updateCommunitySuggestions(" .. toJSON(data or {}, true) .. ")")
end)

addEvent("rpg:businessesData", true)
addEventHandler("rpg:businessesData", resourceRoot, function(data)
	if not isElement(browser) or not interfaceReady then return end
	execute("window.updateBusinesses(" .. toJSON(data or {}, true) .. ")")
end)

addEvent("rpg:businessStationOpen", true)
addEventHandler("rpg:businessStationOpen", resourceRoot, function(stationId)
	if not isElement(browserElement) or not interfaceReady or not loggedIn then return end
	setVisible(true)
	currentInterface = "businesses"
	execute("window.showDashboardView('businesses')")
	triggerServerEvent("rpg:serverAction", resourceRoot, "openBusinessStation", tonumber(stationId))
end)

addEvent("rpg:organizationInvitationNotice", true)
addEventHandler("rpg:organizationInvitationNotice", resourceRoot, function(organizationName)
	execute("window.notify && window.notify(" .. toJSON("Nowe zaproszenie do organizacji: " .. tostring(organizationName or "") .. ". Sprawdź F6 → Organizacja.") .. ",\"success\")")
end)

addEvent("rpg:organizationChatData", true)
addEventHandler("rpg:organizationChatData", resourceRoot, function(data)
	execute("window.updateOrganizationChat && window.updateOrganizationChat(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:organizationChatMessage", true)
addEventHandler("rpg:organizationChatMessage", resourceRoot, function(message)
	execute("window.appendOrganizationChatMessage && window.appendOrganizationChatMessage(" .. toJSON(message or {}) .. ")")
end)

addEvent("rpg:organizationTreasuryData", true)
addEventHandler("rpg:organizationTreasuryData", resourceRoot, function(data)
	execute("window.updateOrganizationTreasury && window.updateOrganizationTreasury(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:organizationRosterData", true)
addEventHandler("rpg:organizationRosterData", resourceRoot, function(data)
	execute("window.updateOrganizationRoster && window.updateOrganizationRoster(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:organizationFleetData", true)
addEventHandler("rpg:organizationFleetData", resourceRoot, function(data)
	execute("window.updateOrganizationFleet && window.updateOrganizationFleet(" .. toJSON(data or {}) .. ")")
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, position in pairs(fireVisualPatches) do
		extinguishFire(position.x, position.y, position.z, 4)
	end
	clearFireIncidentBlips()
	if fireIncidentTargetBlip and isElement(fireIncidentTargetBlip) then destroyElement(fireIncidentTargetBlip) end
	if playerEventTargetBlip and isElement(playerEventTargetBlip) then destroyElement(playerEventTargetBlip) end
end)

addEvent("rpg:profile", true)
addEventHandler("rpg:profile", resourceRoot, function(profile)
	if type(profile) == "table" then
		loggedIn = true
		applyHudTheme(profile)
		if profile.adminRank ~= nil then adminRank = tonumber(profile.adminRank) or 0 end
		if adminRank < 1 and currentInterface == "admin" then
			currentInterface = "dashboard"
			execute("window.showDashboardView && window.showDashboardView('overview')")
		end
		execute("window.updateProfile && window.updateProfile(" .. toJSON(profile) .. ")")
	end
end)

addEvent("rpg:authResult", true)
addEventHandler("rpg:authResult", resourceRoot, function(success, message)
	execute(
		"window.authResult && window.authResult("
			.. toJSON(success == true)
			.. ","
			.. toJSON(tostring(message or ""))
			.. ")"
	)
end)

addEvent("rpg:notify", true)
addEventHandler("rpg:notify", resourceRoot, function(message, kind)
	execute(
		"window.notify && window.notify("
			.. toJSON(tostring(message))
			.. ","
			.. toJSON(tostring(kind or "info"))
			.. ")"
	)
end)

addEvent("rpg:moneyUpdated", true)
addEventHandler("rpg:moneyUpdated", resourceRoot, function(balance, delta, reason)
	execute(
		"window.moneyUpdated && window.moneyUpdated("
			.. toJSON(tonumber(balance) or 0)
			.. ","
			.. toJSON(tonumber(delta) or 0)
			.. ","
			.. toJSON(tostring(reason or ""))
			.. ")"
	)
end)

addEvent("rpg:inventoryUpdated", true)
addEventHandler("rpg:inventoryUpdated", resourceRoot, function(inventory)
	execute("window.inventoryUpdated && window.inventoryUpdated(" .. toJSON(inventory or {}) .. ")")
end)

addEvent("rpg:socialData", true)
addEventHandler("rpg:socialData", resourceRoot, function(data)
	execute("window.updateSocial && window.updateSocial(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:propertyStorageData", true)
addEventHandler("rpg:propertyStorageData", resourceRoot, function(data)
	execute("window.updatePropertyStorage && window.updatePropertyStorage(" .. toJSON(data or false) .. ")")
end)

addEvent("rpg:marketData", true)
addEventHandler("rpg:marketData", resourceRoot, function(listings)
	execute("window.updateMarket && window.updateMarket(" .. toJSON(listings or {}) .. ")")
end)

addEvent("rpg:activitiesData", true)
addEventHandler("rpg:activitiesData", resourceRoot, function(data)
	execute("window.updateActivities && window.updateActivities(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:farmingData", true)
addEventHandler("rpg:farmingData", resourceRoot, function(data)
	execute("window.updateFarming && window.updateFarming(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:farmProductOrderWaypoint", true)
addEventHandler("rpg:farmProductOrderWaypoint", resourceRoot, function(x, y, z, destinationName)
	if farmProductOrderTargetBlip and isElement(farmProductOrderTargetBlip) then destroyElement(farmProductOrderTargetBlip) end
	farmProductOrderTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 3, 235, 185, 75, 255)
	if farmProductOrderTargetBlip then
		setElementInterior(farmProductOrderTargetBlip, 0)
		setElementDimension(farmProductOrderTargetBlip, 0)
		outputChatBox("Trasa dostawy: " .. tostring(destinationName or "punkt odbioru"), 235, 185, 75)
	end
end)

addEvent("rpg:clearFarmProductOrderWaypoint", true)
addEventHandler("rpg:clearFarmProductOrderWaypoint", resourceRoot, function()
	if farmProductOrderTargetBlip and isElement(farmProductOrderTargetBlip) then destroyElement(farmProductOrderTargetBlip) end
	farmProductOrderTargetBlip = nil
end)

addEvent("rpg:farmingPlotOpen", true)
addEventHandler("rpg:farmingPlotOpen", resourceRoot, function()
	execute("window.navigate && window.navigate('farming')")
end)

addEvent("rpg:achievementsData", true)
addEventHandler("rpg:achievementsData", resourceRoot, function(data)
	execute("window.updateAchievements && window.updateAchievements(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:achievementProgress", true)
addEventHandler("rpg:achievementProgress", resourceRoot, function(key, amount, goal)
	execute("window.updateAchievementProgress && window.updateAchievementProgress(" ..
		toJSON(tostring(key or "")) .. "," .. math.max(0, tonumber(amount) or 0) .. "," .. math.max(1, tonumber(goal) or 1) .. ")")
end)

addEvent("rpg:dailyContractsData", true)
addEventHandler("rpg:dailyContractsData", resourceRoot, function(date, contracts)
	execute("window.updateDailyContracts && window.updateDailyContracts(" .. toJSON(date) .. "," .. toJSON(contracts or {}) .. ")")
end)

addEvent("rpg:cityProjectsData", true)
addEventHandler("rpg:cityProjectsData", resourceRoot, function(period, projects)
	execute("window.updateCityProjects && window.updateCityProjects(" .. toJSON(period) .. "," .. toJSON(projects or {}, true) .. ")")
end)

addEvent("rpg:dailyContractProgress", true)
addEventHandler("rpg:dailyContractProgress", resourceRoot, function(date, key, amount, goal)
	execute("window.updateDailyContractProgress && window.updateDailyContractProgress(" ..
		toJSON(date) .. "," .. toJSON(tostring(key or "")) .. "," .. math.max(0, tonumber(amount) or 0) .. "," ..
		math.max(1, tonumber(goal) or 1) .. ")")
end)

addEvent("rpg:runtimeMetricsData", true)
addEventHandler("rpg:runtimeMetricsData", resourceRoot, function(data, history)
	execute("window.updateRuntimeMetrics && window.updateRuntimeMetrics(" .. toJSON(data or {}) .. "," .. toJSON(history or {}) .. ")")
end)

addEvent("rpg:jobRecordsData", true)
addEventHandler("rpg:jobRecordsData", resourceRoot, function(skills, runs, leaderboard, rewards, periodEndsAt)
	execute("window.updateJobRecords && window.updateJobRecords(" .. toJSON(skills or {}) .. "," .. toJSON(runs or {}) .. "," .. toJSON(leaderboard or {}) .. "," .. toJSON(rewards or {}) .. "," .. toJSON(periodEndsAt or "") .. ")")
end)

addEvent("rpg:jobWaypoint", true)
addEventHandler("rpg:jobWaypoint", resourceRoot, function(x, y, z, title)
	if jobTargetBlip and isElement(jobTargetBlip) then destroyElement(jobTargetBlip) end
	jobTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 3, 85, 190, 135, 255)
	if jobTargetBlip then outputChatBox("Punkt pracy zaznaczono na radarze: " .. tostring(title or "praca"), 85, 205, 145) end
end)

addEvent("rpg:skillProgress", true)
addEventHandler("rpg:skillProgress", resourceRoot, function(skillKey, progress)
	execute("window.updateSkillProgress && window.updateSkillProgress(" .. toJSON(skillKey) .. "," .. toJSON(progress or {}) .. ")")
end)

addEvent("rpg:adminFactionData", true)
addEventHandler("rpg:adminFactionData", resourceRoot, function(data)
	execute("window.updateAdminFactions && window.updateAdminFactions(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:dispatchData", true)
addEventHandler("rpg:dispatchData", resourceRoot, function(calls)
	execute("window.updateDispatch && window.updateDispatch(" .. toJSON(calls or {}) .. ")")
end)

addEvent("rpg:phoneData", true)
addEventHandler("rpg:phoneData", resourceRoot, function(data)
	execute("window.updatePhone && window.updatePhone(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:bankTransactions", true)
addEventHandler("rpg:bankTransactions", resourceRoot, function(rows)
	execute("window.updateBankTransactions && window.updateBankTransactions(" .. toJSON(rows or {}) .. ")")
end)

addEvent("rpg:bankSavings", true)
addEventHandler("rpg:bankSavings", resourceRoot, function(data)
	execute("window.updateBankSavings && window.updateBankSavings(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:lawData", true)
addEventHandler("rpg:lawData", resourceRoot, function(rows)
	execute("window.updateLaw && window.updateLaw(" .. toJSON(rows or {}) .. ")")
end)

addEvent("rpg:lawWaypoint", true)
addEventHandler("rpg:lawWaypoint", resourceRoot, function(x, y, z)
	if wantedTargetBlip and isElement(wantedTargetBlip) then
		destroyElement(wantedTargetBlip)
	end
	local style = blipConfig.wantedTarget
	wantedTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), style.icon, style.size, style.color[1], style.color[2], style.color[3], style.color[4])
	if wantedTargetBlip then
		outputChatBox("Pozycję poszukiwanego zaznaczono na radarze.", 245, 150, 105)
	end
end)

addEvent("rpg:dispatchWaypoint", true)
addEventHandler("rpg:dispatchWaypoint", resourceRoot, function(x, y, z)
	if dispatchTargetBlip and isElement(dispatchTargetBlip) then
		destroyElement(dispatchTargetBlip)
	end
	local style = blipConfig.dispatchTarget
	dispatchTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), style.icon, style.size, style.color[1], style.color[2], style.color[3], style.color[4])
	if dispatchTargetBlip then
		outputChatBox("Miejsce zgłoszenia zaznaczono na radarze.", 245, 150, 105)
	end
end)

addEvent("rpg:clearDispatchWaypoint", true)
addEventHandler("rpg:clearDispatchWaypoint", resourceRoot, function()
	if dispatchTargetBlip and isElement(dispatchTargetBlip) then
		destroyElement(dispatchTargetBlip)
	end
	dispatchTargetBlip = nil
end)

addEvent("rpg:vehicleFuel", true)
addEventHandler("rpg:vehicleFuel", resourceRoot, function(fuel, capacity, pricePerLiter)
	currentFuel = tonumber(fuel)
	fuelCapacity = tonumber(capacity)
	execute(
		"window.updateFuel && window.updateFuel("
			.. toJSON(currentFuel or 0)
			.. ","
			.. toJSON(fuelCapacity or 0)
			.. ","
			.. toJSON(tonumber(pricePerLiter) or 0)
			.. ")"
	)
end)

addEventHandler("onClientPlayerVehicleExit", localPlayer, function()
	currentFuel = nil
	fuelCapacity = nil
end)

local function drawNeedBar(label, value, color, y)
	local x, width, height = hudConfig.needsLeft, hudConfig.needsWidth, hudConfig.needsHeight
	local ratio = math.max(0, math.min(1, (tonumber(value) or 0) / 100))
	local background = hudConfig.backgroundColor
	local text = hudConfig.textColor
	dxDrawRectangle(x, y, width, height, tocolor(background[1], background[2], background[3], background[4]))
	dxDrawRectangle(x, y, width * ratio, height, tocolor(color[1], color[2], color[3], hudConfig.fillAlpha))
	dxDrawText(label .. "  " .. math.floor(value) .. "%", x, y - hudConfig.needsTextOffsetY, x + width, y, tocolor(text[1], text[2], text[3], text[4]), hudConfig.textScale, hudConfig.font, "left", "bottom")
end

addEventHandler("onClientRender", root, function()
	local sx, sy = guiGetScreenSize()
	if marketVehiclePreview then
		local vehicle = marketVehiclePreview.vehicle
		if not isElement(vehicle) then
			stopMarketVehiclePreview(false)
			return
		end
		local x, y, z = getElementPosition(vehicle)
		local angle = math.rad(marketVehiclePreview.angle)
		local distance = marketVehiclePreview.distance
		setCameraMatrix(x + math.cos(angle) * distance, y + math.sin(angle) * distance, z + 2.5,
			x, y, z + 0.8, 0, 55)
		dxDrawRectangle(sx * 0.2, sy - 76, sx * 0.6, 48, tocolor(7, 13, 22, 205), true)
		dxDrawText("PODGLAD 3D  |  ESC: powrot  |  strzalki: obrot  |  scroll: zoom",
			sx * 0.2, sy - 76, sx * 0.8, sy - 28, tocolor(245, 248, 252, 245), 1, "default-bold", "center", "center", false, false, true)
		return
	end
	if loggedIn then
		drawNeedBar(hudConfig.labels.hunger, needsHud.hunger, primaryHudColor, sy - hudConfig.needsBottomOffset)
		drawNeedBar(hudConfig.labels.thirst, needsHud.thirst, secondaryHudColor, sy - hudConfig.needsBottomOffset + hudConfig.needsBarGap)
	end
	if not currentFuel or not isPedInVehicle(localPlayer) or getPedOccupiedVehicleSeat(localPlayer) ~= 0 then
		return
	end
	local ratio = fuelCapacity and math.max(0, math.min(1, currentFuel / fuelCapacity)) or 0
	local x, y, width, height = sx - hudConfig.fuelRightOffset, sy - hudConfig.fuelBottomOffset, hudConfig.fuelWidth, hudConfig.fuelHeight
	local background = hudConfig.backgroundColor
	local text = hudConfig.textColor
	dxDrawRectangle(x, y, width, height, tocolor(background[1], background[2], background[3], background[4]))
	dxDrawRectangle(
		x,
		y,
		width * ratio,
		height,
		tocolor(primaryHudColor[1], primaryHudColor[2], primaryHudColor[3], hudConfig.fuelFillAlpha)
	)
	dxDrawText(
		("Paliwo  %.1f / %.0f l"):format(currentFuel, fuelCapacity or 0),
		x,
		y - 22,
		x + width,
		y,
		tocolor(text[1], text[2], text[3], text[4]),
		hudConfig.textScale,
		hudConfig.font,
		"right",
		"bottom"
	)
end)

addEvent("rpg:needsData", true)
addEventHandler("rpg:needsData", resourceRoot, function(hunger, thirst)
	needsHud.hunger = math.max(0, math.min(100, tonumber(hunger) or 0))
	needsHud.thirst = math.max(0, math.min(100, tonumber(thirst) or 0))
	execute("window.needsUpdated && window.needsUpdated(" .. toJSON(needsHud.hunger) .. "," .. toJSON(needsHud.thirst) .. ")")
end)

addEvent("rpg:factionTargets", true)
addEventHandler("rpg:factionTargets", resourceRoot, function(rows)
	execute("window.updateFactionTargets && window.updateFactionTargets(" .. toJSON(type(rows) == "table" and rows or {}) .. ")")
end)

addEvent("rpg:factionServiceData", true)
addEventHandler("rpg:factionServiceData", resourceRoot, function(data)
	execute("window.updateFactionServiceData && window.updateFactionServiceData(" .. toJSON(data or false) .. ")")
end)

addEvent("rpg:shopOpened", true)
addEventHandler("rpg:shopOpened", resourceRoot, function(shop)
	setVisible(true)
	currentInterface = "dashboard"
	execute("window.openShop && window.openShop(" .. toJSON(tostring(shop)) .. ")")
end)

addEvent("rpg:toggle", true)
addEventHandler("rpg:toggle", resourceRoot, function(state)
	setVisible(state == true)
	if state ~= true then
		currentInterface = "closed"
	end
end)

addEvent("rpg:uiAction", true)
addEventHandler("rpg:uiAction", root, function(action, argument, extra1, extra2)
	if action == "close" then
		setVisible(false)
		currentInterface = "closed"
	elseif action == "previewMarketVehicle" then
		startMarketVehiclePreview(argument)
	elseif action == "auth" then
		triggerServerEvent("rpg:authAttempt", resourceRoot, argument, extra1, extra2)
	elseif type(action) == "string" then
		triggerServerEvent("rpg:serverAction", resourceRoot, action, argument)
	end
end)

startMarketVehiclePreview = function(modelId)
	if marketVehiclePreview then stopMarketVehiclePreview(false) end
	modelId = math.floor(tonumber(modelId) or 0)
	if not loggedIn or modelId < 400 or modelId > 611 or not getVehicleNameFromModel(modelId) then
		return false
	end
	local x, y, z = getElementPosition(localPlayer)
	local rotation = getPedRotation(localPlayer)
	local radians = math.rad(rotation)
	local vehicle = createVehicle(modelId, x - math.sin(radians) * 9, y + math.cos(radians) * 9, z + 1, 0, 0, rotation)
	if not vehicle then
		outputChatBox("Nie udalo sie uruchomic podgladu tego pojazdu.", 255, 125, 125)
		return false
	end
	setElementInterior(vehicle, getElementInterior(localPlayer))
	setElementDimension(vehicle, getElementDimension(localPlayer))
	setElementFrozen(vehicle, true)
	setElementCollisionsEnabled(vehicle, false)
	setVehicleDamageProof(vehicle, true)
	setVehicleEngineState(vehicle, false)
	marketVehiclePreview = {
		vehicle = vehicle,
		cameraTarget = getCameraTarget(),
		cameraMatrix = { getCameraMatrix() },
		cameraInterior = getCameraInterior(),
		angle = rotation + 220,
		distance = 8,
	}
	setCameraInterior(getElementInterior(localPlayer))
	setVisible(false)
	currentInterface = "marketPreview"
	return true
end

stopMarketVehiclePreview = function(returnToMarket)
	local preview = marketVehiclePreview
	if not preview then return false end
	marketVehiclePreview = false
	if isElement(preview.vehicle) then destroyElement(preview.vehicle) end
	if isElement(preview.cameraTarget) then
		setCameraTarget(preview.cameraTarget)
	elseif preview.cameraMatrix and #preview.cameraMatrix >= 6 then
		setCameraMatrix(unpack(preview.cameraMatrix))
	else
		setCameraTarget(localPlayer)
	end
	if preview.cameraInterior then setCameraInterior(preview.cameraInterior) end
	if returnToMarket and loggedIn and browserElement then
		setVisible(true)
		currentInterface = "dashboard"
		execute("window.showDashboardView && window.showDashboardView('vehicleMarket')")
	else
		currentInterface = "closed"
	end
	return true
end

addEventHandler("onClientPlayerWasted", localPlayer, function()
	stopMarketVehiclePreview(false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	stopMarketVehiclePreview(false)
end)

addEventHandler("onClientBrowserLoadingFailed", root, function()
	outputDebugString("[RPG UI] Nie udało się załadować interfejsu HTML.", 1)
end)
