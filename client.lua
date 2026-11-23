local browser, browserElement
local interfaceReady = false
local loggedIn = false
local adminRank = 0
local currentInterface = "closed"
local currentFuel
local fuelCapacity
local dispatchTargetBlip
local wantedTargetBlip

local function execute(script)
	if browser and interfaceReady then
		executeBrowserJavascript(browser, script)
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
	end)
	bindKey("F5", "down", function()
		if not loggedIn then
			triggerServerEvent("rpg:serverAction", resourceRoot, "open")
			setVisible(true)
			currentInterface = "auth"
			return
		end
		if guiGetVisible(browserElement) and currentInterface == "dashboard" then
			setVisible(false)
			currentInterface = "closed"
			return
		end
		setVisible(true)
		currentInterface = "dashboard"
		execute("window.showDashboardView && window.showDashboardView('overview')")
	end)
	bindKey("F1", "down", function()
		if not loggedIn then
			setVisible(true)
			currentInterface = "auth"
			execute("window.showAuth && window.showAuth()")
			return
		end
		if guiGetVisible(browserElement) and currentInterface == "player" then
			setVisible(false)
			currentInterface = "closed"
			return
		end
		setVisible(true)
		currentInterface = "player"
		execute("window.showPlayerPanel && window.showPlayerPanel()")
	end)
	bindKey("p", "down", function()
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
	end)
	bindKey("escape", "down", function()
		if browserElement and guiGetVisible(browserElement) then
			setVisible(false)
			currentInterface = "closed"
		end
	end)
end)

addEvent("rpg:showAuth", true)
addEventHandler("rpg:showAuth", resourceRoot, function()
	setVisible(true)
	currentInterface = "auth"
	execute("window.showAuth && window.showAuth()")
end)

addEvent("rpg:authenticated", true)
addEventHandler("rpg:authenticated", resourceRoot, function(profile)
	loggedIn = true
	adminRank = profile and tonumber(profile.adminRank) or 0
	setVisible(true)
	currentInterface = "dashboard"
	if profile then
		execute("window.showDashboard && window.showDashboard(" .. toJSON(profile) .. ")")
	end
end)

addEvent("rpg:profile", true)
addEventHandler("rpg:profile", resourceRoot, function(profile)
	if type(profile) == "table" then
		loggedIn = true
		adminRank = tonumber(profile.adminRank) or 0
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

addEvent("rpg:marketData", true)
addEventHandler("rpg:marketData", resourceRoot, function(listings)
	execute("window.updateMarket && window.updateMarket(" .. toJSON(listings or {}) .. ")")
end)

addEvent("rpg:activitiesData", true)
addEventHandler("rpg:activitiesData", resourceRoot, function(data)
	execute("window.updateActivities && window.updateActivities(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:achievementsData", true)
addEventHandler("rpg:achievementsData", resourceRoot, function(data)
	execute("window.updateAchievements && window.updateAchievements(" .. toJSON(data or {}) .. ")")
end)

addEvent("rpg:dispatchData", true)
addEventHandler("rpg:dispatchData", resourceRoot, function(calls)
	execute("window.updateDispatch && window.updateDispatch(" .. toJSON(calls or {}) .. ")")
end)

addEvent("rpg:phoneData", true)
addEventHandler("rpg:phoneData", resourceRoot, function(data)
	execute("window.updatePhone && window.updatePhone(" .. toJSON(data or {}) .. ")")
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
	wantedTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 2, 245, 90, 75, 255)
	if wantedTargetBlip then
		outputChatBox("Pozycję poszukiwanego zaznaczono na radarze.", 245, 150, 105)
	end
end)

addEvent("rpg:dispatchWaypoint", true)
addEventHandler("rpg:dispatchWaypoint", resourceRoot, function(x, y, z)
	if dispatchTargetBlip and isElement(dispatchTargetBlip) then
		destroyElement(dispatchTargetBlip)
	end
	dispatchTargetBlip = createBlip(tonumber(x), tonumber(y), tonumber(z), 0, 2, 245, 90, 75, 255)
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

addEventHandler("onClientRender", root, function()
	if
		not currentFuel
		or not isPedInVehicle(localPlayer)
		or getPedOccupiedVehicleSeat(localPlayer) ~= 0
	then
		return
	end
	local sx, sy = guiGetScreenSize()
	local ratio = fuelCapacity and math.max(0, math.min(1, currentFuel / fuelCapacity)) or 0
	local x, y, width, height = sx - 250, sy - 112, 210, 14
	dxDrawRectangle(x, y, width, height, tocolor(12, 19, 27, 190))
	dxDrawRectangle(x, y, width * ratio, height, tocolor(245, 180, 55, 230))
	dxDrawText(
		("Paliwo  %.1f / %.0f l"):format(currentFuel, fuelCapacity or 0),
		x,
		y - 22,
		x + width,
		y,
		tocolor(245, 248, 252, 235),
		1,
		"default-bold",
		"right",
		"bottom"
	)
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
	elseif action == "auth" then
		triggerServerEvent("rpg:authAttempt", resourceRoot, argument, extra1, extra2)
	elseif type(action) == "string" then
		triggerServerEvent("rpg:serverAction", resourceRoot, action, argument)
	end
end)

addEventHandler("onClientBrowserLoadingFailed", root, function()
	outputDebugString("[SanAndreasRPG] Nie udało się załadować interfejsu HTML.", 1)
end)
