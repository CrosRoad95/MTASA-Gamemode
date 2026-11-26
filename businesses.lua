local businessBusy = {}
local businessFinanceBusy = {}
local businessTypes = { mechanic = true, transport = true, media = true, racing = true, hospitality = true, other = true }
local businessTypeNames = {
	mechanic = "Warsztat i motoryzacja", transport = "Transport", media = "Media i redakcja",
	racing = "WyĹ›cigi i turnieje", hospitality = "Gastronomia i usĹ‚ugi", other = "Inne",
}
local stationTypes = { shop = true, warehouse = true, workshop = true, depot = true, office = true, fuel_station = true }
local stationTypeNames = { shop = "Sklep", warehouse = "Magazyn", workshop = "Warsztat", depot = "Baza transportu", office = "Biuro", fuel_station = "Stacja paliw" }
local documentTypeNames = { employment = "Umowa o pracÄ™", service = "Umowa o usĹ‚ugÄ™", vehicle = "Umowa pojazdowa", transport = "Zlecenie transportowe", other = "Dokument firmowy" }
local documentTypes = { employment = true, service = true, vehicle = true, transport = true, other = true }
local stationMarkers, stationRows, tradeBusy = {}, {}, {}
local farmMarketBusy = {}
local businessItems = {}
local businessDirectoryCache, businessDirectoryCacheAt
local businessDirectoryLoading = false
local businessDirectoryWaiters = {}
local businessUnpack = unpack or table.unpack
local businessSkillBonusRate = math.max(0, tonumber(RPG_CONFIG.skills.rewardBonusPercentPerLevel) or 0) / 100
local businessSkillBonusRateSql = string.format("%.8f", businessSkillBonusRate):gsub(",", ".")
local businessServiceSkillMultiplierSql = "(1+GREATEST(0,COALESCE((SELECT level FROM account_skill_progress " ..
	"WHERE account_id=player_business_shifts.account_id AND skill_key='business_services' LIMIT 1),1)-1)*" .. businessSkillBonusRateSql .. ")"
local farmStorageItemKeys = { wheat = "wheat", corn = "corn", tomato = "tomato", potato = "potato", strawberry = "strawberry", pumpkin = "pumpkin", carrot = "carrot", onion = "onion", grape = "grape", sunflower = "sunflower", cotton = "cotton" }
local farmSeedItemKeys = { seed_wheat = "wheat", seed_corn = "corn", seed_tomato = "tomato", seed_potato = "potato", seed_strawberry = "strawberry", seed_pumpkin = "pumpkin", seed_carrot = "carrot", seed_onion = "onion", seed_grape = "grape", seed_sunflower = "sunflower", seed_cotton = "cotton" }
-- Farm goods sold through player shops should feed the same city projects as
-- goods handed in at the farm. This closes the harvest -> processing -> retail loop.
local farmCityProjectByItem = {
	wheat = "city_food", corn = "city_food", tomato = "city_food", potato = "city_food", strawberry = "city_food", pumpkin = "city_food", carrot = "city_food", onion = "city_food", grape = "city_food", sunflower = "city_food", cotton = "city_crafts",
	farm_manure = "city_trade", farm_compost = "city_trade", farm_sheep_feed = "city_trade",
	farm_apple = "city_food", farm_orange = "city_food", farm_egg = "city_food", farm_milk = "city_food", farm_wool = "city_crafts",
	farm_bacon = "city_food", farm_goat_milk = "city_food", farm_flour = "city_food", farm_cornmeal = "city_food",
	farm_tomato_juice = "city_food", farm_apple_juice = "city_food", farm_orange_juice = "city_food", farm_bread = "city_food",
	farm_apple_pie = "city_food", farm_orange_jam = "city_food", farm_strawberry_juice = "city_food", farm_potato_crisps = "city_food",
	farm_pumpkin_pie = "city_food", farm_cheesecake = "city_food", farm_cheese = "city_food", farm_butter = "city_food",
	farm_cake = "city_food", farm_cloth = "city_crafts", farm_blanket = "city_crafts",
	farm_omelette = "city_food", farm_pancakes = "city_food", farm_apple_tart = "city_food",
	farm_bacon_melt = "city_food", farm_orange_smoothie = "city_food",
	farm_grape_juice = "city_food", farm_carrot_cake = "city_food", farm_onion_bread = "city_food",
	farm_rabbit_feed = "city_trade", farm_rabbit_fur = "city_crafts", farm_felt_hat = "city_crafts",
	farm_sunflower_oil = "city_food", farm_sunflower_bread = "city_food", farm_cotton_cloth = "city_crafts", farm_cotton_blanket = "city_crafts",
}
local farmItemLabels = {
	wheat = "Pszenica", corn = "Kukurydza", tomato = "Pomidory", potato = "Ziemniaki", strawberry = "Truskawki", pumpkin = "Dynia", carrot = "Marchew", onion = "Cebula", grape = "Winogrona", sunflower = "Slonecznik", cotton = "Bawelna",
	seed_wheat = "Nasiona pszenicy", seed_corn = "Nasiona kukurydzy", seed_tomato = "Nasiona pomidora",
	seed_potato = "Nasiona ziemniaka", seed_strawberry = "Nasiona truskawek", seed_pumpkin = "Nasiona dyni",
	seed_carrot = "Nasiona marchwi", seed_onion = "Nasiona cebuli", seed_grape = "Nasiona winogron", seed_sunflower = "Nasiona slonecznika", seed_cotton = "Nasiona bawelny",
	farm_apple = "Jablka", farm_orange = "Pomarancze", farm_egg = "Jajka", farm_milk = "Mleko",
	farm_wool = "Welna", farm_bacon = "Boczek", farm_goat_milk = "Mleko kozie",
	farm_manure = "Obornik", farm_compost = "Kompost",
	farm_flour = "Maka", farm_cornmeal = "Maka kukurydziana", farm_tomato_juice = "Sok pomidorowy",
	farm_apple_juice = "Sok jablkowy", farm_orange_juice = "Sok pomaranczowy", farm_bread = "Chleb",
	farm_apple_pie = "Szarlotka", farm_orange_jam = "Konfitura pomaranczowa", farm_strawberry_juice = "Sok truskawkowy",
	farm_potato_crisps = "Chipsy ziemniaczane", farm_pumpkin_pie = "Ciasto dyniowe", farm_cheesecake = "Sernik",
	farm_chicken_feed = "Pasza dla drobiu", farm_cow_feed = "Pasza dla bydla", farm_pig_feed = "Pasza dla swin",
	farm_goat_feed = "Pasza dla koz", farm_sheep_feed = "Pasza dla owiec", farm_cheese = "Ser", farm_butter = "Maslo", farm_cake = "Ciasto",
	farm_cloth = "Tkanina", farm_blanket = "Koc",
	farm_grape_juice = "Sok winogronowy", farm_carrot_cake = "Ciasto marchewkowe", farm_onion_bread = "Chleb cebulowy",
	farm_rabbit_feed = "Pasza dla krolikow", farm_rabbit_fur = "Futro krolika", farm_felt_hat = "Czapka filcowa",
	farm_sunflower_oil = "Olej slonecznikowy", farm_sunflower_bread = "Chleb slonecznikowy",
	farm_cotton_cloth = "Tkanina bawelniana", farm_cotton_blanket = "Koc bawelniany",
}
local function hasFarmStorageCapacity(accountId, cropKey, quantity)
	if not cropKey then return true end
	awaitQuery("INSERT IGNORE INTO farm_storage_capacity (account_id) VALUES (?)", accountId)
	local rows = awaitQuery([[SELECT cap.capacity,COALESCE(SUM(st.quantity),0) AS used
		FROM farm_storage_capacity cap LEFT JOIN farm_storage st ON st.account_id=cap.account_id AND st.region_key='blueberry_acres'
		WHERE cap.account_id=? GROUP BY cap.account_id]], accountId)
	local state = rows and rows[1]
	return state ~= nil and (tonumber(state.used) or 0) + quantity <= (tonumber(state.capacity) or 0)
end
local function addBusinessItem(name, label)
	if type(name) == "string" and #name > 0 and #name <= 32 then businessItems[name] = tostring(label or name) end
end
for itemName, label in pairs(farmItemLabels) do addBusinessItem(itemName, label) end
for name, item in pairs(RPG_CONFIG.itemCatalog or {}) do addBusinessItem(name, item.label) end
for name, recipe in pairs(RPG_CONFIG.activities and RPG_CONFIG.activities.crafting and RPG_CONFIG.activities.crafting.recipes or {}) do
	addBusinessItem(name, recipe.label)
	for itemName in pairs(recipe.requires or {}) do addBusinessItem(itemName) end
end
for _, job in pairs(RPG_CONFIG.jobs or {}) do
	if job.itemReward then addBusinessItem(job.itemReward.name, job.itemReward.label) end
end
addBusinessItem("fish", "Ryba")
addBusinessItem("rare_fish", "Rzadka ryba")

local function stationColor(kind)
	local colors = {
		shop = { 79, 198, 144, 220 }, warehouse = { 81, 154, 231, 220 },
		workshop = { 237, 154, 73, 220 }, depot = { 163, 123, 228, 220 }, office = { 210, 196, 105, 220 },
		fuel_station = { 231, 196, 69, 230 },
	}
	return unpack(colors[kind] or { 220, 220, 220, 220 })
end

local function createStationMarker(row)
	local id = tonumber(row.id)
	if not id or isElement(stationMarkers[id]) then return end
	local x, y, z = tonumber(row.x), tonumber(row.y), tonumber(row.z)
	if not x or not y or not z then return end
	local red, green, blue, alpha = stationColor(row.station_type)
	local marker = createMarker(x, y, z - 0.9, "cylinder", 1.5, red, green, blue, alpha)
	if not marker then return end
	setElementInterior(marker, tonumber(row.interior) or 0)
	setElementDimension(marker, tonumber(row.dimension) or 0)
	stationMarkers[id] = marker
	stationRows[id] = {
		id = id, businessId = tonumber(row.business_id), type = tostring(row.station_type),
		name = tostring(row.station_name), x = x, y = y, z = z,
		interior = tonumber(row.interior) or 0, dimension = tonumber(row.dimension) or 0,
		fuelPriceCents = tonumber(row.fuel_price_per_liter_cents) or 650,
		fuelStockLiters = tonumber(row.fuel_stock_liters) or 0,
		fuelCapacityLiters = tonumber(row.fuel_capacity_liters) or 0,
	}
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if not matchingDimension then return end
		local row = stationRows[id]
		local visitor, vehicle = hit, false
		if getElementType(hit) == "vehicle" then
			vehicle = hit
			visitor = getVehicleOccupant(hit, 0)
		end
		if not isElement(visitor) or getElementType(visitor) ~= "player" or not getAccountForPlayer(visitor) then return end
		if getElementInterior(visitor) ~= row.interior or getElementDimension(visitor) ~= row.dimension then return end
		if row.type == "fuel_station" and vehicle then
			if type(getVehicleOwnerForPlayer) ~= "function" or not getVehicleOwnerForPlayer(visitor, vehicle) then
				notifyPlayer(visitor, "Na tej stacji zatankujesz wĹ‚asny pojazd albo pojazd swojej firmy.", "error") return
			end
			local fuel = type(getVehicleFuelForPlayer) == "function" and getVehicleFuelForPlayer(visitor, vehicle) or RPG_CONFIG.fuel.capacity
			triggerClientEvent(visitor, "rpg:vehicleFuel", resourceRoot, fuel, RPG_CONFIG.fuel.capacity, row.fuelPriceCents)
			triggerClientEvent(visitor, "rpg:shopOpened", resourceRoot, "fuel")
			if row.fuelStockLiters <= 0 then notifyPlayer(visitor, "Stacja chwilowo nie ma paliwa.", "info") end
			return
		end
		triggerClientEvent(visitor, "rpg:businessStationOpen", resourceRoot, id)
	end)
end

local function destroyBusinessStations(businessId)
	for stationId, row in pairs(stationRows) do
		if tonumber(row.businessId) == tonumber(businessId) then
			if isElement(stationMarkers[stationId]) then destroyElement(stationMarkers[stationId]) end
			stationMarkers[stationId], stationRows[stationId] = nil, nil
		end
	end
end

whenDatabaseReady(function()
	-- Resource restarts close abandoned shifts and preserve their earned payroll.
	awaitQuery([[UPDATE player_business_shifts SET
		status='closed', active_account_id=NULL, ended_at=NOW(),
		seconds_worked=LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
			(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id)),
		gross_pay_cents=FLOOR(LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
			(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id))*hourly_wage_cents/3600*]] .. businessServiceSkillMultiplierSql .. [[)
		WHERE status='open']])
	awaitQuery([[INSERT IGNORE INTO player_business_payroll_transactions (shift_id,business_id,account_id,amount_cents,status)
		SELECT id,business_id,account_id,gross_pay_cents,'pending' FROM player_business_shifts WHERE status='closed' AND gross_pay_cents>0]])
	awaitQuery("UPDATE player_business_fuel_orders SET status='cancelled' WHERE status='open'")
	local reviewStatsSync = awaitQuery([[INSERT INTO player_business_review_stats (business_id,review_count,rating_total)
		SELECT business_id,COUNT(*),SUM(rating) FROM player_business_service_reviews GROUP BY business_id
		ON DUPLICATE KEY UPDATE review_count=VALUES(review_count),rating_total=VALUES(rating_total)]])
	if reviewStatsSync == false then outputDebugString("[San Andreas RPG] Nie udało się zsynchronizować statystyk ocen firm.", 2) end
	local stockMigration = awaitQuery("SELECT migration_key FROM schema_migrations WHERE migration_key='business_shop_stock_v1' LIMIT 1")
	if not stockMigration or not stockMigration[1] then
		local copied, _, copyId = awaitQuery([[INSERT INTO player_business_location_inventory (location_id,item_name,amount)
			SELECT l.id,i.item_name,i.amount FROM player_business_locations l
			JOIN player_business_inventory i ON i.business_id=l.business_id
			WHERE l.station_type='shop' AND l.status='open' AND i.amount>0
			ON DUPLICATE KEY UPDATE amount=player_business_location_inventory.amount]])
		if copied ~= false then
			local cleared = awaitQuery([[UPDATE player_business_inventory i
				JOIN player_business_locations l ON l.business_id=i.business_id AND l.station_type='shop' AND l.status='open'
				JOIN player_business_location_inventory localStock ON localStock.location_id=l.id AND localStock.item_name=i.item_name
				SET i.amount=0 WHERE i.amount>0]])
			if cleared ~= false then awaitQuery("INSERT IGNORE INTO schema_migrations (migration_key) VALUES ('business_shop_stock_v1')") end
		end
	end
	local rows = awaitQuery([[SELECT l.*,f.price_per_liter_cents AS fuel_price_per_liter_cents,
		f.stock_liters AS fuel_stock_liters,f.capacity_liters AS fuel_capacity_liters
		FROM player_business_locations l
		LEFT JOIN player_business_fuel_stations f ON f.location_id=l.id
		JOIN player_businesses b ON b.id=l.business_id WHERE l.status='open' AND b.status='active']])
	for _, row in ipairs(rows or {}) do createStationMarker(row) end
end)

local function resumeBusinessDirectoryWaiters(waiters, rows, first)
	local last = math.min(#waiters, first + 49)
	for index = first, last do
		local thread = waiters[index]
		if thread and coroutine.status(thread) == "suspended" then
			local ok, err = coroutine.resume(thread, rows)
			if not ok then outputDebugString("[San Andreas RPG] Blad kolejki katalogu firm: " .. tostring(err), 1) end
		end
	end
	if last < #waiters then
		setTimer(function() resumeBusinessDirectoryWaiters(waiters, rows, last + 1) end, 50, 1)
	end
end

local function awaitBusinessDirectory()
	local now = getTickCount()
	local cacheAge = businessDirectoryCacheAt and now - businessDirectoryCacheAt or -1
	if businessDirectoryCache and cacheAge >= 0 and cacheAge < 10000 then
		return businessDirectoryCache
	end
	if businessDirectoryLoading then
		local thread = coroutine.running()
		if not thread then return false end
		businessDirectoryWaiters[#businessDirectoryWaiters + 1] = thread
		return coroutine.yield()
	end

	businessDirectoryLoading = true
	local rows = awaitReadQuery([[SELECT b.id, b.owner_account_id, owner.username AS owner_name, b.name,
		b.business_type, b.description, b.status, b.created_at,
		(SELECT COUNT(*) FROM player_business_members members WHERE members.business_id=b.id) AS member_count,
		COALESCE(ROUND(review_totals.rating_total/NULLIF(review_totals.review_count,0),1),0) AS service_rating,
		COALESCE(review_totals.review_count,0) AS service_review_count
		FROM player_businesses b JOIN accounts owner ON owner.id=b.owner_account_id
		LEFT JOIN player_business_review_stats review_totals ON review_totals.business_id=b.id
		WHERE b.status='active' ORDER BY b.created_at DESC, b.id DESC LIMIT 50]])
	if rows ~= false then
		businessDirectoryCache = rows or {}
		businessDirectoryCacheAt = getTickCount()
	end
	businessDirectoryLoading = false
	local waiters = businessDirectoryWaiters
	businessDirectoryWaiters = {}
	if #waiters > 0 then
		setTimer(function() resumeBusinessDirectoryWaiters(waiters, rows, 1) end, 0, 1)
	end
	return rows
end

local function sendBusinesses(player, stationId)
	if not isElement(player) then return end
	local account = getAccountForPlayer(player)
	if not account then return end
	async(function()
		-- Farm outputs and recipes are seeded by farming.lua at startup. Load them into
		-- the shared business catalog so farms can supply shops and other businesses.
		local farmProducts = awaitReadQuery("SELECT output_item,name FROM farm_products WHERE enabled=1 ORDER BY name")
		for _, product in ipairs(farmProducts or {}) do if not businessItems[product.output_item] then addBusinessItem(product.output_item, product.name) end end
		local rows = awaitBusinessDirectory()
		local personalSql = [[SELECT b.id, b.owner_account_id, owner.username AS owner_name,
			b.name, b.business_type, b.description, b.status, m.member_role, m.joined_at,
			'member' AS relationship
			FROM player_business_members m JOIN player_businesses b ON b.id=m.business_id
			JOIN accounts owner ON owner.id=b.owner_account_id WHERE m.account_id=?]]
		local personalParams = { account.id }
		local applicationPlaceholders = {}
		for _, row in ipairs(rows or {}) do
			local businessId = tonumber(row.id)
			if businessId then
				applicationPlaceholders[#applicationPlaceholders + 1] = "?"
				personalParams[#personalParams + 1] = businessId
			end
		end
		if #applicationPlaceholders > 0 then
			local businessIds = personalParams
			personalParams = { account.id, account.id }
			for index = 2, #businessIds do personalParams[#personalParams + 1] = businessIds[index] end
			personalSql = personalSql .. [[ UNION ALL
				SELECT b.id, b.owner_account_id, owner.username AS owner_name,
				b.name, b.business_type, b.description, b.status, NULL AS member_role, NULL AS joined_at,
				'application' AS relationship
				FROM player_business_applications app
				JOIN player_businesses b ON b.id=app.business_id
				JOIN accounts owner ON owner.id=b.owner_account_id
				WHERE app.applicant_account_id=? AND app.status='pending' AND app.business_id IN (]] ..
				table.concat(applicationPlaceholders, ",") .. ")"
		end
		local personalRows = awaitReadQuery(personalSql, businessUnpack(personalParams, 1, #personalParams))
		local businesses = {}
		local membership
		local myBusinessId
		local pendingApplications = {}
		for _, relationship in ipairs(personalRows or {}) do
			if relationship.relationship == "member" then
				membership = relationship
				myBusinessId = tonumber(relationship.id)
			else
				pendingApplications[tonumber(relationship.id)] = true
			end
		end
		for _, row in ipairs(rows or {}) do
			local businessId = tonumber(row.id)
			businesses[#businesses + 1] = {
				id = businessId, ownerId = tonumber(row.owner_account_id), owner = row.owner_name,
				name = row.name, type = row.business_type, typeName = businessTypeNames[row.business_type] or "Inne",
				description = row.description, memberCount = tonumber(row.member_count) or 0,
				isMember = businessId == myBusinessId, hasApplied = pendingApplications[businessId] == true,
				rating = tonumber(row.service_rating) or 0, reviewCount = tonumber(row.service_review_count) or 0,
			}
		end
		local myBusiness
		if membership then
			local businessId = tonumber(membership.id)
			setBusinessForPlayer(player, { id = businessId, role = membership.member_role })
			local businessPanelQueries = {
				{ sql = [[SELECT m.account_id, acc.username, m.member_role, m.joined_at,
					c.position_title,c.hourly_wage_cents,c.status AS contract_status
				FROM player_business_members m JOIN accounts acc ON acc.id=m.account_id
				LEFT JOIN player_business_employment_contracts c ON c.business_id=m.business_id AND c.account_id=m.account_id
				WHERE m.business_id=? ORDER BY FIELD(m.member_role,'owner','employee'), m.joined_at LIMIT 40]], params = { businessId } },
				{ sql = [[SELECT id,station_type,station_name,x,y,z,interior,dimension
				FROM player_business_locations WHERE business_id=? AND status='open' ORDER BY station_type]], params = { businessId } },
				{ sql = [[SELECT v.id,v.model,v.name,owner.username AS owner_name
				FROM player_business_vehicles bv JOIN vehicles v ON v.id=bv.vehicle_id
				JOIN accounts owner ON owner.id=v.owner_id WHERE bv.business_id=? ORDER BY v.name,v.id LIMIT 50]], params = { businessId } },
			}
			local ownerBusiness = tonumber(membership.owner_account_id) == tonumber(account.id)
			if ownerBusiness then
				businessPanelQueries[#businessPanelQueries + 1] = { sql = [[SELECT a.id, a.applicant_account_id, applicant.username AS applicant_name,
					a.message, a.created_at FROM player_business_applications a
					JOIN accounts applicant ON applicant.id=a.applicant_account_id
					WHERE a.business_id=? AND a.status='pending' ORDER BY a.created_at ASC LIMIT 100]], params = { businessId } }
				businessPanelQueries[#businessPanelQueries + 1] = { sql = [[SELECT v.id,v.model,v.name FROM vehicles v
					LEFT JOIN vehicle_market market ON market.vehicle_id=v.id
					LEFT JOIN organization_vehicles ov ON ov.vehicle_id=v.id
					LEFT JOIN player_business_vehicles bv ON bv.vehicle_id=v.id
					WHERE v.owner_id=? AND market.vehicle_id IS NULL AND ov.vehicle_id IS NULL AND bv.vehicle_id IS NULL
					ORDER BY v.name,v.id LIMIT 100]], params = { account.id } }
			end
			local businessPanelResults = awaitReadQueries(businessPanelQueries) or {}
			local memberRows = businessPanelResults[1] and businessPanelResults[1].rows
			local members = {}
			for _, row in ipairs(memberRows or {}) do
				members[#members + 1] = {
					id = tonumber(row.account_id), name = row.username, role = row.member_role, joinedAt = row.joined_at,
					position = row.contract_status == "active" and row.position_title or "",
					wageCents = row.contract_status == "active" and tonumber(row.hourly_wage_cents) or 0,
				}
			end
			local applications = {}
			if ownerBusiness then
				local applicationRows = businessPanelResults[4] and businessPanelResults[4].rows
				for _, row in ipairs(applicationRows or {}) do
					applications[#applications + 1] = {
						id = tonumber(row.id), applicantId = tonumber(row.applicant_account_id),
						applicant = row.applicant_name, message = row.message, createdAt = row.created_at,
					}
				end
			end
			local locations = businessPanelResults[2] and businessPanelResults[2].rows
			local stationList = {}
			for _, row in ipairs(locations or {}) do
				stationList[#stationList + 1] = {
					id = tonumber(row.id), type = row.station_type, typeName = stationTypeNames[row.station_type] or row.station_type,
					name = row.station_name, x = tonumber(row.x), y = tonumber(row.y), z = tonumber(row.z),
					interior = tonumber(row.interior) or 0, dimension = tonumber(row.dimension) or 0,
				}
			end
			local businessVehicleRows = businessPanelResults[3] and businessPanelResults[3].rows
			local companyVehicles = {}
			local assignedVehicleFlagChanged = false
			for _, row in ipairs(businessVehicleRows or {}) do
				local vehicleId = tonumber(row.id)
				for _, ownedVehicle in ipairs(account.vehicles or {}) do
					if tonumber(ownedVehicle.id) == vehicleId then
						if tonumber(ownedVehicle.businessId) ~= businessId then
							ownedVehicle.businessId = businessId
							assignedVehicleFlagChanged = true
						end
						break
					end
				end
				companyVehicles[#companyVehicles + 1] = {
					id = vehicleId, model = tonumber(row.model), name = row.name, owner = row.owner_name,
					isOut = type(isBusinessVehicleOut) == "function" and isBusinessVehicleOut(vehicleId) or false,
				}
			end
			if assignedVehicleFlagChanged and isElement(player) then sendPlayerProfile(player) end
			local availableVehicleResult = ownerBusiness and businessPanelResults[5]
			local availableVehicles = availableVehicleResult and availableVehicleResult.rows or {}
			myBusiness = {
				id = businessId, ownerId = tonumber(membership.owner_account_id), owner = membership.owner_name,
				name = membership.name, type = membership.business_type,
				typeName = businessTypeNames[membership.business_type] or "Inne",
				description = membership.description, status = membership.status,
				role = membership.member_role, members = members, applications = applications, stations = stationList,
				vehicles = companyVehicles, availableVehicles = availableVehicles,
			}
		else
			setBusinessForPlayer(player, false)
		end
		local selectedStation
		if tonumber(stationId) and stationRows[tonumber(stationId)] and isElement(stationMarkers[tonumber(stationId)]) then
			local stationRow = stationRows[tonumber(stationId)]
			local stationAccessResults = awaitReadQueries({
				{ sql = "SELECT member_role FROM player_business_members WHERE business_id=? AND account_id=? LIMIT 1", params = { stationRow.businessId, account.id } },
				{ sql = [[SELECT b.name,b.status FROM player_businesses b
					JOIN player_business_locations l ON l.business_id=b.id
					WHERE b.id=? AND l.id=? AND b.status='active' AND l.status='open' LIMIT 1]], params = { stationRow.businessId, stationRow.id } },
			}) or {}
			local roleRows = stationAccessResults[1] and stationAccessResults[1].rows
			local role = roleRows and roleRows[1] and roleRows[1].member_role
			local isMember = role ~= nil
			local detailRows = stationAccessResults[2] and stationAccessResults[2].rows
			local detail = detailRows and detailRows[1]
			if detail and distanceFromPoint(player, { stationRow.x, stationRow.y, stationRow.z }) <= 3.5
				and getElementInterior(player) == stationRow.interior and getElementDimension(player) == stationRow.dimension
				and detail.status == "active" then
				local products, stock, history, transportOrders, locationStock, farmMarketOffers = {}, {}, {}, {}, {}, {}
				if isMember then
					local orderRows = awaitReadQuery([[SELECT o.id,o.created_by,o.pickup_location_id,o.destination_location_id,
						o.item_name,o.quantity,o.reward_cents,o.status,o.accepted_by,o.vehicle_id,o.created_at,
						pickup.station_name AS pickup_name,destination.station_name AS destination_name,
						destination.x AS destination_x,destination.y AS destination_y,driver.username AS driver_name
						FROM player_business_transport_orders o
						JOIN player_business_locations pickup ON pickup.id=o.pickup_location_id
						JOIN player_business_locations destination ON destination.id=o.destination_location_id
						LEFT JOIN accounts driver ON driver.id=o.accepted_by
						WHERE o.business_id=? AND (o.status IN ('open','in_transit') OR o.completed_at>=NOW()-INTERVAL 1 DAY)
						ORDER BY FIELD(o.status,'in_transit','open','delivered','cancelled'),o.id DESC LIMIT 40]], stationRow.businessId)
					for _, row in ipairs(orderRows or {}) do
						local orderId, orderStatus = tonumber(row.id), tostring(row.status)
						transportOrders[#transportOrders + 1] = {
							id = orderId, item = row.item_name, itemLabel = businessItems[row.item_name] or row.item_name,
							quantity = tonumber(row.quantity) or 0, rewardCents = tonumber(row.reward_cents) or 0,
							status = orderStatus, pickupId = tonumber(row.pickup_location_id), pickup = row.pickup_name,
							destinationId = tonumber(row.destination_location_id), destination = row.destination_name,
							destinationX = tonumber(row.destination_x), destinationY = tonumber(row.destination_y),
							createdBy = tonumber(row.created_by), acceptedBy = tonumber(row.accepted_by), driver = row.driver_name,
							canPickup = orderStatus == "open" and tonumber(row.pickup_location_id) == stationRow.id,
							canDeliver = orderStatus == "in_transit" and tonumber(row.destination_location_id) == stationRow.id
								and tonumber(row.accepted_by) == tonumber(account.id),
							canCancel = (orderStatus == "open" and (tonumber(row.created_by) == tonumber(account.id) or role == "owner"))
								or (orderStatus == "in_transit" and (tonumber(row.accepted_by) == tonumber(account.id) or role == "owner")),
						}
					end
				end
				local stationPanelQueries, stationQuerySlots = {}, {}
				stationPanelQueries[#stationPanelQueries + 1] = { sql = isMember
					and [[SELECT id,service_name,description,price_cents,enabled FROM player_business_service_catalog
						WHERE location_id=? ORDER BY enabled DESC,service_name,id LIMIT 40]]
					or [[SELECT id,service_name,description,price_cents,enabled FROM player_business_service_catalog
						WHERE location_id=? AND enabled=1 ORDER BY service_name,id LIMIT 40]], params = { stationRow.id } }
				stationQuerySlots.serviceOffers = #stationPanelQueries
				stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT o.id,o.customer_account_id,customer.username AS customer_name,
					o.assigned_account_id,employee.username AS employee_name,o.service_name,o.customer_note,o.price_cents,o.status,o.created_at,
					o.started_at,o.completed_at FROM player_business_service_orders o
					JOIN accounts customer ON customer.id=o.customer_account_id
					LEFT JOIN accounts employee ON employee.id=o.assigned_account_id
					WHERE o.location_id=? AND ((o.customer_account_id=? AND o.created_at>=NOW()-INTERVAL 30 DAY) OR (?=1 AND
					(o.status IN ('requested','in_progress') OR o.created_at>=NOW()-INTERVAL 1 DAY)))
					ORDER BY FIELD(o.status,'requested','in_progress','completed','cancelled','declined'),o.id DESC LIMIT 40]],
					params = { stationRow.id, account.id, isMember and 1 or 0 } }
				stationQuerySlots.serviceOrders = #stationPanelQueries
				stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT e.order_id,e.event_type,e.details,e.created_at,
					COALESCE(a.username,'System') AS actor FROM player_business_service_order_events e
					JOIN player_business_service_orders o ON o.id=e.order_id LEFT JOIN accounts a ON a.id=e.account_id
					WHERE o.location_id=? AND ((?=1 AND (o.status IN ('requested','in_progress') OR o.created_at>=NOW()-INTERVAL 1 DAY))
					OR (o.customer_account_id=? AND o.created_at>=NOW()-INTERVAL 30 DAY))
					ORDER BY e.id DESC LIMIT 120]], params = { stationRow.id, isMember and 1 or 0, account.id } }
				stationQuerySlots.serviceEvents = #stationPanelQueries
				if stationRow.type == "fuel_station" then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT price_per_liter_cents,stock_liters,capacity_liters
						FROM player_business_fuel_stations WHERE location_id=? LIMIT 1]], params = { stationRow.id } }
					stationQuerySlots.fuel = #stationPanelQueries
					if isMember then
						stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT o.id,o.liters,o.unit_cost_cents,o.total_cents,o.created_at,a.username
							FROM player_business_fuel_orders o LEFT JOIN accounts a ON a.id=o.paid_by
							WHERE o.location_id=? AND o.status='received' ORDER BY o.id DESC LIMIT 15]], params = { stationRow.id } }
						stationQuerySlots.fuelOrders = #stationPanelQueries
						stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT t.id,t.liters,t.total_cents,t.created_at,COALESCE(a.username,'Konto usuniÄ™te') AS customer
							FROM player_business_fuel_transactions t LEFT JOIN accounts a ON a.id=t.customer_account_id
							WHERE t.location_id=? ORDER BY t.id DESC LIMIT 15]], params = { stationRow.id } }
						stationQuerySlots.fuelSales = #stationPanelQueries
					end
				end
				if isMember then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = "SELECT item_name,amount FROM player_business_location_inventory WHERE location_id=? AND amount>0 ORDER BY item_name LIMIT 100", params = { stationRow.id } }
					stationQuerySlots.locationStock = #stationPanelQueries
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT id,started_at,hourly_wage_cents,
						(SELECT COUNT(*) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id) AS task_count FROM player_business_shifts
						WHERE business_id=? AND account_id=? AND active_account_id=account_id AND station_id=? AND status='open' LIMIT 1]],
						params = { stationRow.businessId, account.id, stationRow.id } }
					stationQuerySlots.shift = #stationPanelQueries
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT p.id,p.amount_cents,p.account_id,a.username
						FROM player_business_payroll_transactions p JOIN accounts a ON a.id=p.account_id
						WHERE p.business_id=? AND p.status='pending' AND (p.account_id=? OR ?='owner') ORDER BY p.id DESC LIMIT 30]],
						params = { stationRow.businessId, account.id, role or "" } }
					stationQuerySlots.payroll = #stationPanelQueries
					if stationRow.type == "office" then
						stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT s.id,s.started_at,s.ended_at,s.seconds_worked,s.gross_pay_cents,s.status,a.username,
							(SELECT COUNT(*) FROM player_business_shift_tasks t WHERE t.shift_id=s.id) AS task_count FROM player_business_shifts s
							JOIN accounts a ON a.id=s.account_id
							WHERE s.business_id=? AND (s.account_id=? OR ?='owner') AND s.status IN ('closed','paid')
							ORDER BY s.id DESC LIMIT 20]], params = { stationRow.businessId, account.id, role or "" } }
						stationQuerySlots.shiftHistory = #stationPanelQueries
					end
				end
				if stationRow.type == "shop" then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT p.item_name,p.price_cents,p.enabled,COALESCE(s.amount,0) AS stock
						FROM player_business_products p LEFT JOIN player_business_location_inventory s
						ON s.location_id=? AND s.item_name=p.item_name
						WHERE p.business_id=? ORDER BY p.item_name LIMIT 100]], params = { stationRow.id, stationRow.businessId } }
					stationQuerySlots.products = #stationPanelQueries
				end
				if stationRow.type == "warehouse" then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = "SELECT item_name,amount FROM player_business_inventory WHERE business_id=? AND amount>0 ORDER BY item_name LIMIT 100", params = { stationRow.businessId } }
					stationQuerySlots.stock = #stationPanelQueries
					if isMember then
						stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT l.id,l.seller_account_id,a.username AS seller_name,l.item_name,l.remaining_quantity,l.unit_price_cents
							FROM farm_market_listings l JOIN accounts a ON a.id=l.seller_account_id
							WHERE l.status='open' AND l.remaining_quantity>0 ORDER BY l.created_at DESC,l.id DESC LIMIT 30]] }
						stationQuerySlots.farmMarket = #stationPanelQueries
					end
				end
				if isMember then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT t.item_name,t.action,t.amount,t.created_at,a.username FROM player_business_inventory_transactions t
						JOIN accounts a ON a.id=t.account_id WHERE t.business_id=? ORDER BY t.id DESC LIMIT 20]], params = { stationRow.businessId } }
					stationQuerySlots.inventoryHistory = #stationPanelQueries
				end
				if isMember then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT f.balance_cents,
						COALESCE((SELECT SUM(p.amount_cents) FROM player_business_payroll_transactions p
							WHERE p.business_id=f.business_id AND p.status='pending'),0) AS reserved_payroll_cents,
						COALESCE((SELECT SUM(o.reward_cents) FROM player_business_transport_orders o
							WHERE o.business_id=f.business_id AND o.status IN ('open','in_transit')),0) AS reserved_transport_cents
						FROM player_business_finances f WHERE f.business_id=? LIMIT 1]], params = { stationRow.businessId } }
					stationQuerySlots.finance = #stationPanelQueries
				end
				if isMember then
					stationPanelQueries[#stationPanelQueries + 1] = { sql = [[SELECT t.transaction_type,t.amount_cents,t.memo,t.created_at,a.username
						FROM player_business_finance_transactions t LEFT JOIN accounts a ON a.id=t.account_id
						WHERE t.business_id=? ORDER BY t.id DESC LIMIT 20]], params = { stationRow.businessId } }
					stationQuerySlots.financeHistory = #stationPanelQueries
				end
				local stationPanelResults = awaitReadQueries(stationPanelQueries) or {}
				local serviceOffers, serviceOrders = {}, {}
				local serviceOfferResult = stationPanelResults[stationQuerySlots.serviceOffers]
				for _, row in ipairs(serviceOfferResult and serviceOfferResult.rows or {}) do serviceOffers[#serviceOffers + 1] = {
					id = tonumber(row.id), name = row.service_name, description = row.description,
					priceCents = tonumber(row.price_cents) or 0, enabled = tonumber(row.enabled) == 1,
				} end
				local serviceEventMap = {}
				local serviceEventResult = stationPanelResults[stationQuerySlots.serviceEvents]
				for _, row in ipairs(serviceEventResult and serviceEventResult.rows or {}) do
					local eventList = serviceEventMap[tonumber(row.order_id)] or {}
					if #eventList < 4 then
						eventList[#eventList + 1] = { type = row.event_type, details = row.details, actor = row.actor, createdAt = row.created_at }
						serviceEventMap[tonumber(row.order_id)] = eventList
					end
				end
				local serviceOrderResult = stationPanelResults[stationQuerySlots.serviceOrders]
				for _, row in ipairs(serviceOrderResult and serviceOrderResult.rows or {}) do
					local orderStatus = tostring(row.status)
					serviceOrders[#serviceOrders + 1] = {
						id = tonumber(row.id), customerId = tonumber(row.customer_account_id), customer = row.customer_name,
						assignedId = tonumber(row.assigned_account_id), employee = row.employee_name,
						name = row.service_name, note = row.customer_note, priceCents = tonumber(row.price_cents) or 0,
						status = orderStatus, createdAt = row.created_at, startedAt = row.started_at, completedAt = row.completed_at,
						canAccept = isMember and orderStatus == "requested",
						canComplete = isMember and orderStatus == "in_progress" and tonumber(row.assigned_account_id) == tonumber(account.id),
						canCancel = (isMember and (orderStatus == "requested" or tonumber(row.assigned_account_id) == tonumber(account.id) and orderStatus == "in_progress"))
							or (tonumber(row.customer_account_id) == tonumber(account.id) and orderStatus == "requested"),
						events = serviceEventMap[tonumber(row.id)] or {},
					}
				end
				if stationQuerySlots.locationStock then
					local locationStockResult = stationPanelResults[stationQuerySlots.locationStock]
					for _, row in ipairs(locationStockResult and locationStockResult.rows or {}) do
						locationStock[#locationStock + 1] = {
							item = row.item_name, label = businessItems[row.item_name] or row.item_name, amount = tonumber(row.amount) or 0,
						}
					end
				end
				if stationQuerySlots.products then
					local productResult = stationPanelResults[stationQuerySlots.products]
					local productRows = productResult and productResult.rows
					for _, row in ipairs(productRows or {}) do
						products[#products + 1] = {
							item = row.item_name, label = businessItems[row.item_name] or row.item_name,
							priceCents = tonumber(row.price_cents) or 0, stock = tonumber(row.stock) or 0,
							enabled = tonumber(row.enabled) == 1,
						}
					end
				end
				if stationQuerySlots.stock then
					local stockResult = stationPanelResults[stationQuerySlots.stock]
					local stockRows = stockResult and stockResult.rows
					for _, row in ipairs(stockRows or {}) do
						stock[#stock + 1] = { item = row.item_name, label = businessItems[row.item_name] or row.item_name, amount = tonumber(row.amount) or 0 }
					end
				end
				if stationQuerySlots.farmMarket then
					local marketResult = stationPanelResults[stationQuerySlots.farmMarket]
					for _, row in ipairs(marketResult and marketResult.rows or {}) do
						if businessItems[row.item_name] then farmMarketOffers[#farmMarketOffers + 1] = {
							id = tonumber(row.id), sellerId = tonumber(row.seller_account_id), seller = row.seller_name,
							item = row.item_name, label = businessItems[row.item_name], quantity = tonumber(row.remaining_quantity) or 0,
							unitPriceCents = tonumber(row.unit_price_cents) or 0,
						} end
					end
				end
				if stationQuerySlots.inventoryHistory then
					local historyResult = stationPanelResults[stationQuerySlots.inventoryHistory]
					local historyRows = historyResult and historyResult.rows
					for _, row in ipairs(historyRows or {}) do
						history[#history + 1] = { item = businessItems[row.item_name] or row.item_name, action = row.action, amount = tonumber(row.amount), actor = row.username, time = row.created_at }
					end
				end
				local financeResult = stationQuerySlots.finance and stationPanelResults[stationQuerySlots.finance]
				local financeRows = financeResult and financeResult.rows
				local companyBalance = tonumber(financeRows and financeRows[1] and financeRows[1].balance_cents) or 0
				local reservedPayroll = tonumber(financeRows and financeRows[1] and financeRows[1].reserved_payroll_cents) or 0
				local reservedTransport = tonumber(financeRows and financeRows[1] and financeRows[1].reserved_transport_cents) or 0
				local fuelResult = stationQuerySlots.fuel and stationPanelResults[stationQuerySlots.fuel]
				local fuelRows = fuelResult and fuelResult.rows
				local fuel = fuelRows and fuelRows[1]
				local fuelOrderRows = stationQuerySlots.fuelOrders and stationPanelResults[stationQuerySlots.fuelOrders]
				local fuelOrders = {}
				for _, row in ipairs(fuelOrderRows and fuelOrderRows.rows or {}) do fuelOrders[#fuelOrders + 1] = {
					id = tonumber(row.id), liters = tonumber(row.liters) or 0, unitCostCents = tonumber(row.unit_cost_cents) or 0,
					totalCents = tonumber(row.total_cents) or 0, paidBy = row.username or "Konto usuniÄ™te", createdAt = row.created_at,
				} end
				local fuelSalesResult = stationQuerySlots.fuelSales and stationPanelResults[stationQuerySlots.fuelSales]
				local fuelSales = {}
				for _, row in ipairs(fuelSalesResult and fuelSalesResult.rows or {}) do fuelSales[#fuelSales + 1] = {
					customer = row.customer, liters = tonumber(row.liters) or 0,
					totalCents = tonumber(row.total_cents) or 0, createdAt = row.created_at,
				} end
				if stationQuerySlots.financeHistory then
					local financeHistoryResult = stationPanelResults[stationQuerySlots.financeHistory]
					local financeHistory = financeHistoryResult and financeHistoryResult.rows
					for _, row in ipairs(financeHistory or {}) do
						history[#history + 1] = {
							finance = true, action = row.transaction_type, amountCents = tonumber(row.amount_cents),
							memo = row.memo, actor = row.username or "System", time = row.created_at,
						}
					end
				end
				local shiftRows = stationQuerySlots.shift and stationPanelResults[stationQuerySlots.shift] and stationPanelResults[stationQuerySlots.shift].rows
				local payrollRows = stationQuerySlots.payroll and stationPanelResults[stationQuerySlots.payroll] and stationPanelResults[stationQuerySlots.payroll].rows
				local shiftHistoryRows = stationQuerySlots.shiftHistory and stationPanelResults[stationQuerySlots.shiftHistory]
					and stationPanelResults[stationQuerySlots.shiftHistory].rows or {}
				local payroll = {}
				for _, row in ipairs(payrollRows or {}) do payroll[#payroll + 1] = {
					id = tonumber(row.id), accountId = tonumber(row.account_id), employee = row.username, amountCents = tonumber(row.amount_cents) or 0,
				} end
				local shiftHistory = {}
				for _, row in ipairs(shiftHistoryRows) do shiftHistory[#shiftHistory + 1] = {
					id = tonumber(row.id), employee = row.username, startedAt = row.started_at, endedAt = row.ended_at,
					secondsWorked = tonumber(row.seconds_worked) or 0, taskCount = tonumber(row.task_count) or 0,
					amountCents = tonumber(row.gross_pay_cents) or 0, status = tostring(row.status or "closed"),
				} end
				selectedStation = {
					id = stationRow.id, businessId = stationRow.businessId, businessName = detail.name,
					name = stationRow.name, type = stationRow.type, typeName = stationTypeNames[stationRow.type] or stationRow.type,
					isMember = isMember, role = role or false, canManage = role == "owner", products = products, stock = stock, history = history,
					farmMarketOffers = farmMarketOffers,
					transportOrders = transportOrders, locationStock = locationStock,
					serviceOffers = serviceOffers, serviceOrders = serviceOrders,
					activeShift = shiftRows and shiftRows[1] and { id = tonumber(shiftRows[1].id), wageCents = tonumber(shiftRows[1].hourly_wage_cents) or 0,
						taskCount = tonumber(shiftRows[1].task_count) or 0 } or false,
					payroll = payroll,
					shiftHistory = shiftHistory,
					fuelPriceCents = fuel and tonumber(fuel.price_per_liter_cents) or stationRow.fuelPriceCents or 650,
					fuelStockLiters = fuel and tonumber(fuel.stock_liters) or stationRow.fuelStockLiters or 0,
					fuelCapacityLiters = fuel and tonumber(fuel.capacity_liters) or stationRow.fuelCapacityLiters or 0,
					fuelOrders = fuelOrders,
					fuelSales = fuelSales,
					balanceCents = companyBalance,
					availableBalanceCents = math.max(0, companyBalance - reservedPayroll - reservedTransport),
					procurementMaxQuantity = 100 + math.min(4, math.floor(math.max(0, ((type(getPlayerSkillLevel) == "function" and getPlayerSkillLevel(player, "business_procurement")) or 1) - 1) / 10)) * 100,
				}
			else
				notifyPlayer(player, "PodejdĹş do aktywnej stacji tej firmy lub sprawdĹş swoje uprawnienia.", "error")
			end
		end
		local businessId = membership and tonumber(membership.id) or 0
		local legalPanelResults = awaitReadQueries({
			{ sql = [[SELECT i.id,i.business_id,b.name AS business_name,i.issuer_account_id,
			issuer.username AS issuer_name,i.customer_account_id,customer.username AS customer_name,
			i.title,i.details,i.amount_cents,i.due_at,i.status,i.created_at,i.paid_at
			FROM player_business_invoices i JOIN player_businesses b ON b.id=i.business_id
			JOIN accounts issuer ON issuer.id=i.issuer_account_id
			JOIN accounts customer ON customer.id=i.customer_account_id
			WHERE i.customer_account_id=? OR i.issuer_account_id=? OR (? > 0 AND i.business_id=?)
			ORDER BY i.id DESC LIMIT 50]], params = { account.id, account.id, businessId, businessId } },
			{ sql = [[SELECT d.id,d.business_id,b.name AS business_name,d.created_by,
			creator.username AS creator_name,d.recipient_account_id,recipient.username AS recipient_name,
			d.related_vehicle_id,v.name AS vehicle_name,d.document_type,d.title,d.body,d.status,d.created_at,d.responded_at
			FROM player_business_documents d JOIN player_businesses b ON b.id=d.business_id
			JOIN accounts creator ON creator.id=d.created_by JOIN accounts recipient ON recipient.id=d.recipient_account_id
			LEFT JOIN vehicles v ON v.id=d.related_vehicle_id
			WHERE d.recipient_account_id=? OR d.created_by=? OR (? > 0 AND d.business_id=?)
			ORDER BY d.id DESC LIMIT 50]], params = { account.id, account.id, businessId, businessId } },
			{ sql = [[SELECT r.id,r.order_id,r.business_id,b.name AS business_name,r.customer_account_id,
				customer.username AS customer_name,r.rating,r.body,r.created_at,p.body AS reply_body,p.author_account_id AS reply_author_id
				FROM player_business_service_reviews r JOIN player_businesses b ON b.id=r.business_id
				JOIN accounts customer ON customer.id=r.customer_account_id
				LEFT JOIN player_business_service_review_replies p ON p.review_id=r.id
				WHERE r.customer_account_id=? OR (? > 0 AND r.business_id=?) ORDER BY r.id DESC LIMIT 30]],
				params = { account.id, businessId, businessId } },
			{ sql = [[SELECT o.id AS order_id,o.business_id,b.name AS business_name,o.service_name,o.price_cents,o.completed_at
				FROM player_business_service_orders o JOIN player_businesses b ON b.id=o.business_id
				WHERE o.customer_account_id=? AND o.status='completed'
				AND NOT EXISTS (SELECT 1 FROM player_business_members m WHERE m.business_id=o.business_id AND m.account_id=o.customer_account_id)
				AND NOT EXISTS (SELECT 1 FROM player_business_service_reviews r WHERE r.order_id=o.id)
				ORDER BY o.completed_at DESC,o.id DESC LIMIT 20]], params = { account.id } },
		}) or {}
		local invoiceRows = legalPanelResults[1] and legalPanelResults[1].rows
		local invoices = {}
		for _, row in ipairs(invoiceRows or {}) do
			invoices[#invoices + 1] = {
				id = tonumber(row.id), businessId = tonumber(row.business_id), business = row.business_name,
				issuerId = tonumber(row.issuer_account_id), issuer = row.issuer_name,
				customerId = tonumber(row.customer_account_id), customer = row.customer_name,
				title = row.title, details = row.details, amountCents = tonumber(row.amount_cents),
				dueAt = tonumber(row.due_at), status = row.status, createdAt = row.created_at,
				paidAt = row.paid_at, isRecipient = tonumber(row.customer_account_id) == tonumber(account.id),
				isIssuer = tonumber(row.issuer_account_id) == tonumber(account.id), isCompany = businessId > 0 and tonumber(row.business_id) == businessId,
			}
		end
		local documentRows = legalPanelResults[2] and legalPanelResults[2].rows
		local documents = {}
		for _, row in ipairs(documentRows or {}) do
			documents[#documents + 1] = {
				id = tonumber(row.id), businessId = tonumber(row.business_id), business = row.business_name,
				creatorId = tonumber(row.created_by), creator = row.creator_name,
				recipientId = tonumber(row.recipient_account_id), recipient = row.recipient_name,
				vehicleId = tonumber(row.related_vehicle_id), vehicle = row.vehicle_name,
				type = row.document_type, typeName = documentTypeNames[row.document_type] or "Dokument firmowy",
				title = row.title, body = row.body, status = row.status, createdAt = row.created_at,
				respondedAt = row.responded_at, isRecipient = tonumber(row.recipient_account_id) == tonumber(account.id),
				isCreator = tonumber(row.created_by) == tonumber(account.id), isCompany = businessId > 0 and tonumber(row.business_id) == businessId,
			}
		end
		local serviceReviews, reviewByOrder = {}, {}
		for _, row in ipairs(legalPanelResults[3] and legalPanelResults[3].rows or {}) do
			local review = {
				id = tonumber(row.id), orderId = tonumber(row.order_id), businessId = tonumber(row.business_id),
				business = row.business_name, customerId = tonumber(row.customer_account_id), customer = row.customer_name,
				rating = tonumber(row.rating) or 0, body = row.body, createdAt = row.created_at,
				reply = row.reply_body, replyAuthorId = tonumber(row.reply_author_id),
				isCustomer = tonumber(row.customer_account_id) == tonumber(account.id), canReply = membership and membership.member_role == "owner",
			}
			serviceReviews[#serviceReviews + 1] = review
			reviewByOrder[review.orderId] = true
		end
		local reviewCandidates = {}
		for _, row in ipairs(legalPanelResults[4] and legalPanelResults[4].rows or {}) do
			if not reviewByOrder[tonumber(row.order_id)] then reviewCandidates[#reviewCandidates + 1] = {
				orderId = tonumber(row.order_id), businessId = tonumber(row.business_id), business = row.business_name,
				service = row.service_name, priceCents = tonumber(row.price_cents) or 0, completedAt = row.completed_at,
			} end
		end
		triggerClientEvent(player, "rpg:businessesData", resourceRoot, {
			businesses = businesses, myBusiness = myBusiness, station = selectedStation,
			itemCatalog = businessItems, invoices = invoices, documents = documents,
			serviceReviews = serviceReviews, serviceReviewCandidates = reviewCandidates,
			canCreate = myBusiness == nil,
		})
	end)
end

function isBusinessVehicleOut(vehicleId)
	return isElement(businessVehiclesById[tonumber(vehicleId)])
end

function refreshBusinessFleet(businessId)
	for _, memberPlayer in ipairs(getOnlinePlayersByBusinessId(businessId)) do
		if isPlayerLoggedIn(memberPlayer) then sendBusinesses(memberPlayer) end
	end
end

local function trimmed(value)
	return tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function getNearbyStation(player, stationId)
	local id = math.floor(tonumber(stationId) or 0)
	local row = stationRows[id]
	if not row or not isElement(stationMarkers[id]) or not isElement(player) then return false end
	if getElementInterior(player) ~= row.interior or getElementDimension(player) ~= row.dimension
		or distanceFromPoint(player, { row.x, row.y, row.z }) > 3.5 then return false end
	return row
end

function getNearbyBusinessFuelStation(player)
	if not isElement(player) then return false end
	for stationId, row in pairs(stationRows) do
		if row.type == "fuel_station" and isElement(stationMarkers[stationId])
			and getElementInterior(player) == row.interior and getElementDimension(player) == row.dimension
			and distanceFromPoint(player, { row.x, row.y, row.z }) <= 3.5 then return row end
	end
	return false
end

function getNearbyBusinessWorkshop(player)
	if not isElement(player) then return false end
	for stationId, row in pairs(stationRows) do
		if row.type == "workshop" and isElement(stationMarkers[stationId])
			and getElementInterior(player) == row.interior and getElementDimension(player) == row.dimension
			and distanceFromPoint(player, { row.x, row.y, row.z }) <= 3.5 then return row end
	end
	return false
end

local function getBusinessRole(accountId, businessId)
	local rows = awaitQuery("SELECT member_role FROM player_business_members WHERE business_id=? AND account_id=? LIMIT 1", businessId, accountId)
	return rows and rows[1] and rows[1].member_role or false
end

local function addBusinessServiceOrderEvent(orderId, businessId, accountId, eventType, details)
	awaitQuery([[INSERT INTO player_business_service_order_events (order_id,business_id,account_id,event_type,details)
		VALUES (?,?,?,?,?)]], orderId, businessId, accountId, eventType, tostring(details or ""):sub(1, 180))
end

function getActiveWorkshopMechanicLevel(businessId, stationId)
	local rows = awaitReadQuery([[SELECT s.account_id,COALESCE(skill_progress.level,1) AS skill_level
		FROM player_business_shifts s
		LEFT JOIN account_skill_progress skill_progress ON skill_progress.account_id=s.account_id AND skill_progress.skill_key='vehicle_maintenance'
		WHERE s.business_id=? AND s.station_id=? AND s.status='open' AND s.active_account_id=s.account_id
		ORDER BY COALESCE((SELECT SUM(CASE shift_task.task_type
			WHEN 'service_order' THEN 600 WHEN 'transport_delivery' THEN 900
			WHEN 'shop_sale' THEN 60 WHEN 'fuel_sale' THEN 60 WHEN 'farm_purchase' THEN 120 ELSE 0 END)
			FROM player_business_shift_tasks shift_task WHERE shift_task.shift_id=s.id),0) ASC,s.started_at ASC LIMIT 1]],
		businessId, stationId)
	return rows and rows[1] and tonumber(rows[1].skill_level) or 1
end

function recordBusinessShiftTask(accountId, businessId, taskType, referenceId, stationId)
	if taskType ~= "service_order" and taskType ~= "transport_delivery"
		and taskType ~= "shop_sale" and taskType ~= "fuel_sale" and taskType ~= "farm_purchase" then return false end
	if not tonumber(referenceId) then return false end
	local params
	local sql
	if taskType == "shop_sale" or taskType == "fuel_sale" or (taskType == "service_order" and not tonumber(accountId)) then
		if not tonumber(stationId) then return false end
		-- Customer sales and vehicle repairs credit an on-duty employee at that branch.
		sql = [[INSERT IGNORE INTO player_business_shift_tasks
			(shift_id,business_id,account_id,task_type,reference_id)
			SELECT s.id,s.business_id,s.account_id,?,? FROM player_business_shifts s
			WHERE s.business_id=? AND s.station_id=? AND s.active_account_id=s.account_id AND s.status='open'
			ORDER BY COALESCE((SELECT SUM(CASE t.task_type
				WHEN 'service_order' THEN 600 WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60 WHEN 'fuel_sale' THEN 60 WHEN 'farm_purchase' THEN 120
				ELSE 0 END) FROM player_business_shift_tasks t WHERE t.shift_id=s.id),0) ASC,
				s.started_at ASC LIMIT 1]]
		params = { taskType, referenceId, businessId, stationId }
	else
		sql = [[INSERT IGNORE INTO player_business_shift_tasks
			(shift_id,business_id,account_id,task_type,reference_id)
			SELECT s.id,s.business_id,s.account_id,?,? FROM player_business_shifts s
			WHERE s.business_id=? AND s.account_id=? AND s.active_account_id=s.account_id AND s.status='open']]
		params = { taskType, referenceId, businessId, accountId }
		if stationId then sql = sql .. " AND s.station_id=?"; params[#params + 1] = stationId end
		sql = sql .. " LIMIT 1"
	end
	local result, affected = awaitQuery(sql, businessUnpack(params, 1, #params))
	if result ~= false and tonumber(affected or 0) > 0 then
		if taskType == "shop_sale" or taskType == "fuel_sale" then
			local assignedRows
			if taskType == "shop_sale" then
				assignedRows = awaitReadQuery([[SELECT shift_task.account_id,sale_tx.account_id AS customer_account_id
					FROM player_business_shift_tasks shift_task
					JOIN player_business_inventory_transactions sale_tx ON sale_tx.id=shift_task.reference_id
					WHERE shift_task.business_id=? AND shift_task.task_type='shop_sale' AND shift_task.reference_id=? LIMIT 1]],
					businessId, referenceId)
			else
				assignedRows = awaitReadQuery([[SELECT shift_task.account_id,fuel_tx.customer_account_id
					FROM player_business_shift_tasks shift_task
					JOIN player_business_fuel_transactions fuel_tx ON fuel_tx.id=shift_task.reference_id
					WHERE shift_task.business_id=? AND shift_task.task_type='fuel_sale' AND shift_task.reference_id=? LIMIT 1]],
					businessId, referenceId)
			end
			local assigned = assignedRows and assignedRows[1]
			local employeeId = assigned and tonumber(assigned.account_id)
			local employee = employeeId and getOnlinePlayerByAccountId(employeeId)
			if employee and employeeId ~= tonumber(assigned.customer_account_id) then
				if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(employee, "business_services", 5) end
				if type(trackCityProjectProgress) == "function" then trackCityProjectProgress(employee, "city_trade", 1) end
				local jobKey = taskType == "shop_sale" and "shop_clerk" or "fuel_attendant"
				if type(recordWorkJobProgress) == "function" then recordWorkJobProgress(employee, jobKey, 1) end
			end
		elseif taskType == "service_order" and not tonumber(accountId) then
			local assignedRows = awaitReadQuery([[SELECT shift_task.account_id,service_order.owner_id
				FROM player_business_shift_tasks shift_task
				JOIN vehicle_service_orders service_order ON service_order.id=shift_task.reference_id
				WHERE shift_task.business_id=? AND shift_task.task_type='service_order' AND shift_task.reference_id=?
				ORDER BY shift_task.id DESC LIMIT 1]], businessId, referenceId)
			local assigned = assignedRows and assignedRows[1]
			local employeeId = assigned and tonumber(assigned.account_id)
			local employee = employeeId and getOnlinePlayerByAccountId(employeeId)
			if employee and employeeId ~= tonumber(assigned.owner_id) and type(recordWorkJobProgress) == "function" then
				recordWorkJobProgress(employee, "mechanic", 1)
			end
			local employeeId = assignedRows and assignedRows[1] and tonumber(assignedRows[1].account_id)
			local employee = employeeId and getOnlinePlayerByAccountId(employeeId)
			if employee and employeeId ~= tonumber(assigned.owner_id) and type(grantPlayerSkillExperience) == "function" then
				grantPlayerSkillExperience(employee, "business_services", 15)
			end
			if employeeId and employeeId ~= tonumber(assigned.owner_id) then
				if type(grantSkillExperienceToAccount) == "function" then grantSkillExperienceToAccount(employeeId, "vehicle_maintenance", 20) end
			end
		elseif taskType == "service_order" and tonumber(accountId) then
			local employee = getOnlinePlayerByAccountId(accountId)
			if employee then
				if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(employee, "business_services", 25) end
				if type(recordWorkJobProgress) == "function" then recordWorkJobProgress(employee, "service_advisor", 1) end
			end
		end
	end
	return result ~= false
end

local function saveBusinessServiceOffer(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local title, description = trimmed(data.name), trimmed(data.description)
	local price = math.floor(tonumber(data.priceCents) or 0)
	local offerId = math.floor(tonumber(data.id) or 0)
	local enabled = (data.enabled == false or data.enabled == 0 or data.enabled == "0") and 0 or 1
	if not station or #title < 3 or #title > 64 or title:find("[%c<>]")
		or #description < 10 or #description > 300 or price < 100 or price > 100000000 then
		notifyPlayer(player, "SprawdĹş nazwÄ™, opis i cenÄ™ usĹ‚ugi (1â€“1 000 000 zĹ‚).", "error") return
	end
	if getBusinessRole(account.id, station.businessId) ~= "owner" then
		notifyPlayer(player, "OfertÄ™ usĹ‚ugi moĹĽe zmieniaÄ‡ wĹ‚aĹ›ciciel firmy przy jej oddziale.", "error") return
	end
	local result, affected, insertedId
	if offerId > 0 then
		result, affected = awaitQuery([[UPDATE player_business_service_catalog c
			JOIN player_businesses b ON b.id=c.business_id AND b.status='active'
			JOIN player_business_members m ON m.business_id=b.id AND m.account_id=? AND m.member_role='owner'
			JOIN player_business_locations l ON l.id=c.location_id AND l.status='open'
			SET c.service_name=?,c.description=?,c.price_cents=?,c.enabled=?
			WHERE c.id=? AND c.location_id=?]], account.id, title, description, price, enabled, offerId, station.id)
		if result ~= false and tonumber(affected or 0) < 1 then
			local verify = awaitQuery([[SELECT c.id FROM player_business_service_catalog c
				JOIN player_business_members m ON m.business_id=c.business_id AND m.account_id=? AND m.member_role='owner'
				WHERE c.id=? AND c.location_id=? LIMIT 1]], account.id, offerId, station.id)
			if verify and verify[1] then affected = 1 end
		end
	else
		result, _, insertedId = awaitQuery([[INSERT INTO player_business_service_catalog
			(business_id,location_id,service_name,description,price_cents,enabled)
			SELECT b.id,l.id,?,?,?,? FROM player_businesses b
			JOIN player_business_members m ON m.business_id=b.id AND m.account_id=? AND m.member_role='owner'
			JOIN player_business_locations l ON l.id=? AND l.business_id=b.id AND l.status='open'
			WHERE b.id=? AND b.status='active' AND
			(SELECT COUNT(*) FROM player_business_service_catalog existing WHERE existing.location_id=l.id)<40]],
			title, description, price, enabled, account.id, station.id, station.businessId)
	end
	if result == false or offerId > 0 and tonumber(affected or 0) < 1 or offerId == 0 and not tonumber(insertedId) then
		notifyPlayer(player, "Nie udaĹ‚o siÄ™ zapisaÄ‡ oferty. OddziaĹ‚ moĹĽe mieÄ‡ maksymalnie 40 usĹ‚ug.", "error") return
	end
	notifyPlayer(player, "Oferta usĹ‚ugi zostaĹ‚a zapisana.", "success")
end

local function requestBusinessService(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local offerId = math.floor(tonumber(data.offerId) or 0)
	local note = trimmed(data.note)
	if not station or offerId < 1 or #note > 240 then
		notifyPlayer(player, "PodejdĹş do oddziaĹ‚u i sprawdĹş dane zlecenia.", "error") return
	end
	local rows = awaitQuery([[SELECT c.id,c.business_id,c.location_id,c.service_name FROM player_business_service_catalog c
		JOIN player_business_locations l ON l.id=c.location_id AND l.status='open'
		JOIN player_businesses b ON b.id=c.business_id AND b.status='active'
		WHERE c.id=? AND c.location_id=? AND c.enabled=1
		AND NOT EXISTS (SELECT 1 FROM player_business_members mine WHERE mine.business_id=c.business_id AND mine.account_id=?) LIMIT 1]], offerId, station.id, account.id)
	local offer = rows and rows[1]
	if not offer then notifyPlayer(player, "Ta oferta nie jest juĹĽ dostÄ™pna.", "error") return end
	if getBusinessRole(account.id, offer.business_id) then
		notifyPlayer(player, "Nie moĹĽesz skĹ‚adaÄ‡ zleceĹ„ we wĹ‚asnej firmie.", "error") return
	end
	local inserted, _, orderId = awaitQuery([[INSERT INTO player_business_service_orders
		(business_id,location_id,service_id,customer_account_id,service_name,customer_note,price_cents,status)
		SELECT c.business_id,c.location_id,c.id,?,c.service_name,?,c.price_cents,'requested'
		FROM player_business_service_catalog c JOIN player_businesses b ON b.id=c.business_id AND b.status='active'
		JOIN player_business_locations l ON l.id=c.location_id AND l.status='open'
		WHERE c.id=? AND c.location_id=? AND c.enabled=1
		AND NOT EXISTS (SELECT 1 FROM player_business_members mine WHERE mine.business_id=c.business_id AND mine.account_id=?)
		AND (SELECT COUNT(*) FROM player_business_service_orders pending WHERE pending.customer_account_id=?
			AND pending.business_id=c.business_id AND pending.status IN ('requested','in_progress'))<3]],
		account.id, note, offerId, station.id, account.id, account.id)
	if inserted == false or not tonumber(orderId) then notifyPlayer(player, "Nie udaĹ‚o siÄ™ przyjÄ…Ä‡ zamĂłwienia. OdĹ›wieĹĽ ofertÄ™.", "error") return end
	addBusinessServiceOrderEvent(orderId, offer.business_id, account.id, "requested", offer.service_name)
	notifyPlayer(player, "Zlecenie wysĹ‚ane do firmy. ZapĹ‚acisz po wykonaniu usĹ‚ugi.", "success")
	local staffRows = awaitReadQuery("SELECT account_id FROM player_business_members WHERE business_id=? LIMIT 30", offer.business_id)
	for _, staff in ipairs(staffRows or {}) do
		local employee = getOnlinePlayerByAccountId(staff.account_id)
		if employee then
			notifyPlayer(employee, "Nowe zlecenie usĹ‚ugi czeka przy oddziale firmy.", "info")
			sendBusinesses(employee, station.id)
		end
	end
end

local function acceptBusinessServiceOrder(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local orderId = math.floor(tonumber(data.id) or 0)
	if not station or orderId < 1 then return end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "To zlecenie naleĹĽy do innej firmy.", "error") return end
	local activeCount = awaitQuery("SELECT COUNT(*) AS total FROM player_business_service_orders WHERE assigned_account_id=? AND status='in_progress'", account.id)
	if tonumber(activeCount and activeCount[1] and activeCount[1].total or 0) >= 3 then
		notifyPlayer(player, "MoĹĽesz jednoczeĹ›nie obsĹ‚ugiwaÄ‡ maksymalnie 3 usĹ‚ugi.", "error") return
	end
	local _, affected = awaitQuery([[UPDATE player_business_service_orders o
		JOIN player_businesses b ON b.id=o.business_id AND b.status='active'
		JOIN player_business_members m ON m.business_id=b.id AND m.account_id=?
		JOIN player_business_locations l ON l.id=o.location_id AND l.status='open'
		SET o.status='in_progress',o.assigned_account_id=?,o.started_at=CURRENT_TIMESTAMP
		WHERE o.id=? AND o.location_id=? AND o.business_id=? AND o.status='requested']],
		account.id, account.id, orderId, station.id, station.businessId)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Zlecenie zostaĹ‚o juĹĽ obsĹ‚uĹĽone.", "error") return end
	addBusinessServiceOrderEvent(orderId, station.businessId, account.id, "accepted", "")
	local customerRows = awaitQuery("SELECT customer_account_id FROM player_business_service_orders WHERE id=? LIMIT 1", orderId)
	local customer = customerRows and customerRows[1] and getOnlinePlayerByAccountId(customerRows[1].customer_account_id)
	if customer then notifyPlayer(customer, "Pracownik podjÄ…Ĺ‚ Twoje zlecenie usĹ‚ugi.", "info") sendBusinesses(customer, station.id) end
	notifyPlayer(player, "PrzyjÄ™to zlecenie. Po wykonaniu potwierdĹş je przy kliencie.", "success")
end

local function completeBusinessServiceOrder(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local orderId = math.floor(tonumber(data.id) or 0)
	if not station or orderId < 1 then return end
	local rows = awaitQuery([[SELECT customer_account_id,price_cents,service_name FROM player_business_service_orders
		WHERE id=? AND business_id=? AND location_id=? AND assigned_account_id=? AND status='in_progress' LIMIT 1]],
		orderId, station.businessId, station.id, account.id)
	local order = rows and rows[1]
	if not order or getBusinessRole(account.id, station.businessId) == false then
		notifyPlayer(player, "To zlecenie nie jest przypisane do Ciebie.", "error") return
	end
	local customer, customerAccount = getOnlinePlayerByAccountId(order.customer_account_id)
	if not customer or not getNearbyStation(customer, station.id) then
		notifyPlayer(player, "Klient musi byÄ‡ online i czekaÄ‡ przy tym oddziale.", "error") return
	end
	local price = math.floor(tonumber(order.price_cents) or 0)
	local _, affected = awaitQuery([[UPDATE player_business_service_orders o
		JOIN accounts customer ON customer.id=o.customer_account_id
		JOIN player_business_finances f ON f.business_id=o.business_id
		JOIN player_businesses b ON b.id=o.business_id AND b.status='active'
		JOIN player_business_members m ON m.business_id=b.id AND m.account_id=?
		JOIN player_business_locations l ON l.id=o.location_id AND l.status='open'
		SET customer.money=customer.money-?,f.balance_cents=f.balance_cents+?,
			o.status='completed',o.completed_at=CURRENT_TIMESTAMP
		WHERE o.id=? AND o.business_id=? AND o.location_id=? AND o.customer_account_id=?
		AND o.assigned_account_id=? AND o.status='in_progress' AND customer.money>=?]],
		account.id, moneyToDatabase(price), price, orderId, station.businessId, station.id,
		order.customer_account_id, account.id, moneyToDatabase(price))
	if tonumber(affected or 0) < 1 then
		notifyPlayer(player, "Nie udaĹ‚o siÄ™ rozliczyÄ‡ usĹ‚ugi. Klient moĹĽe nie mieÄ‡ wystarczajÄ…cej gotĂłwki.", "error") return
	end
	local balanceRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", order.customer_account_id)
	customerAccount.moneyCents = balanceRows and balanceRows[1]
		and math.max(0, math.floor((tonumber(balanceRows[1].money) or 0) * 100 + 0.5))
		or math.max(0, tonumber(customerAccount.moneyCents) - price)
	setPlayerMoney(customer, math.floor(customerAccount.moneyCents / 100))
	triggerClientEvent(customer, "rpg:moneyUpdated", resourceRoot, customerAccount.moneyCents, -price, "usĹ‚uga firmy")
	awaitQuery([[INSERT INTO player_business_finance_transactions
		(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
		VALUES (?,?,?,'service',?,?)]], station.businessId, account.id, order.customer_account_id,
		price, ("UsĹ‚uga: " .. tostring(order.service_name)):sub(1, 140))
	addBusinessServiceOrderEvent(orderId, station.businessId, account.id, "completed", "")
	recordBusinessShiftTask(account.id, station.businessId, "service_order", orderId)
	if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(player, "business_services", 25) end
	trackCityProjectProgress(player, "city_services", 1)
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "business_service", 1) end
	notifyPlayer(player, "UsĹ‚uga wykonana, opĹ‚ata przekazana na saldo firmy.", "success")
	notifyPlayer(customer, "UsĹ‚uga zostaĹ‚a rozliczona. DziÄ™kujemy za skorzystanie z firmy.", "success")
	sendBusinesses(customer, station.id)
end

local function cancelBusinessServiceOrder(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local orderId = math.floor(tonumber(data.id) or 0)
	if not station or orderId < 1 then return end
	local rows = awaitQuery([[SELECT customer_account_id,assigned_account_id,status FROM player_business_service_orders
		WHERE id=? AND business_id=? AND location_id=? LIMIT 1]], orderId, station.businessId, station.id)
	local order = rows and rows[1]
	if not order then notifyPlayer(player, "Nie znaleziono tego zlecenia.", "error") return end
	local role = getBusinessRole(account.id, station.businessId)
	local customerOwns = tonumber(order.customer_account_id) == tonumber(account.id)
	local canHandle = customerOwns and order.status == "requested"
	if role and (order.status == "requested" or role == "owner" or tonumber(order.assigned_account_id) == tonumber(account.id)) then canHandle = true end
	if not canHandle then notifyPlayer(player, "Nie masz uprawnieĹ„ do anulowania tego zlecenia.", "error") return end
	local nextStatus = role and not customerOwns and order.status == "requested" and "declined" or "cancelled"
	local _, affected = awaitQuery([[UPDATE player_business_service_orders o
		LEFT JOIN player_business_members m ON m.business_id=o.business_id AND m.account_id=?
		SET o.status=? WHERE o.id=? AND o.business_id=? AND o.location_id=? AND
		((o.customer_account_id=? AND o.status='requested') OR
		(m.account_id IS NOT NULL AND (o.status='requested' OR m.member_role='owner' OR o.assigned_account_id=?)))]],
		account.id, nextStatus, orderId, station.businessId, station.id, account.id, account.id)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Zlecenie nie jest juĹĽ aktywne.", "error") return end
	addBusinessServiceOrderEvent(orderId, station.businessId, account.id, nextStatus, "")
	notifyPlayer(player, nextStatus == "declined" and "Zlecenie zostaĹ‚o odrzucone." or "Zlecenie zostaĹ‚o anulowane.", "success")
	local customer = getOnlinePlayerByAccountId(order.customer_account_id)
	if customer then notifyPlayer(customer, "Status zlecenia usĹ‚ugi zostaĹ‚ zmieniony.", "info") sendBusinesses(customer, station.id) end
end

local function setBusinessFuelPrice(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local price = math.floor(tonumber(data.priceCents) or 0)
	if not station or station.type ~= "fuel_station" or price < 100 or price > 2500 then
		notifyPlayer(player, "Ustaw cenÄ™ od 1,00 do 25,00 zĹ‚ za litr przy stacji firmy.", "error") return
	end
	local _, affected = awaitQuery([[UPDATE player_business_fuel_stations f
		JOIN player_businesses b ON b.id=f.business_id AND b.status='active'
		JOIN player_business_members m ON m.business_id=f.business_id AND m.member_role='owner'
		SET f.price_per_liter_cents=? WHERE f.location_id=? AND m.account_id=?]], price, station.id, account.id)
	local verify = awaitQuery([[SELECT f.price_per_liter_cents FROM player_business_fuel_stations f
		JOIN player_business_members m ON m.business_id=f.business_id AND m.member_role='owner'
		WHERE f.location_id=? AND m.account_id=? LIMIT 1]], station.id, account.id)
	if not verify or not verify[1] or tonumber(verify[1].price_per_liter_cents) ~= price then
		notifyPlayer(player, "Tylko wĹ‚aĹ›ciciel aktywnej firmy moĹĽe ustawiÄ‡ cenÄ™.", "error") return
	end
	station.fuelPriceCents = price
	notifyPlayer(player, "Cena paliwa zostaĹ‚a zmieniona. Stacja zarabia na kolejnych tankowaniach.", "success")
end

local function restockBusinessFuel(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local liters = math.floor((tonumber(data.liters) or 0) + 0.5)
	local wholesaleCents = 450
	if not station or station.type ~= "fuel_station" or liters < 100 or liters > 5000 then
		notifyPlayer(player, "ZamĂłw od 100 do 5000 litrĂłw przy stacji firmy.", "error") return
	end
	local totalCents = liters * wholesaleCents
	local inserted, _, orderId = awaitQuery([[INSERT INTO player_business_fuel_orders
		(location_id,business_id,paid_by,liters,unit_cost_cents,total_cents,status)
		SELECT f.location_id,f.business_id,?,?,?,?,'open' FROM player_business_fuel_stations f
		JOIN player_business_locations l ON l.id=f.location_id AND l.status='open'
		JOIN player_businesses b ON b.id=f.business_id AND b.status='active'
		JOIN player_business_members m ON m.business_id=f.business_id AND m.account_id=? AND m.member_role='owner'
		WHERE f.location_id=?]], account.id, liters, wholesaleCents, totalCents, account.id, station.id)
	if inserted == false or not tonumber(orderId) then
		notifyPlayer(player, "Tylko wĹ‚aĹ›ciciel aktywnej firmy moĹĽe zamĂłwiÄ‡ paliwo do stacji.", "error") return
	end
	local _, affected = awaitQuery([[UPDATE accounts a
		JOIN player_business_fuel_orders o ON o.id=? AND o.paid_by=a.id AND o.status='open'
		JOIN player_business_fuel_stations f ON f.location_id=o.location_id
		SET a.money=a.money-?,f.stock_liters=f.stock_liters+o.liters,o.status='received'
		WHERE a.id=? AND a.money>=? AND f.stock_liters+o.liters<=f.capacity_liters]],
		orderId, moneyToDatabase(totalCents), account.id, moneyToDatabase(totalCents))
	if tonumber(affected or 0) < 1 then
		awaitQuery("UPDATE player_business_fuel_orders SET status='cancelled' WHERE id=? AND paid_by=? AND status='open'", orderId, account.id)
		local stockRows = awaitQuery("SELECT stock_liters,capacity_liters FROM player_business_fuel_stations WHERE location_id=? LIMIT 1", station.id)
		local fuel = stockRows and stockRows[1]
		if fuel and tonumber(fuel.stock_liters) + liters > tonumber(fuel.capacity_liters) then
			notifyPlayer(player, "W zbiorniku nie ma miejsca na tyle paliwa.", "error")
		else
			notifyPlayer(player, "Nie udaĹ‚o siÄ™ pobraÄ‡ zapĹ‚aty za dostawÄ™. SprawdĹş gotĂłwkÄ™ i sprĂłbuj ponownie.", "error")
		end
		return
	end
	account.moneyCents = math.max(0, tonumber(account.moneyCents) - totalCents)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	station.fuelStockLiters = (tonumber(station.fuelStockLiters) or 0) + liters
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -totalCents, "dostawa paliwa hurtowego")
	notifyPlayer(player, ("PrzyjÄ™to dostawÄ™ %d l. Koszt: %s zĹ‚."):format(liters, moneyToDatabase(totalCents)), "success")
end

local function publishBusinessInventory(player, account, itemName, amount)
	local inventory = account.inventory or {}
	local nextAmount = math.max(0, (tonumber(inventory[itemName]) or 0) + amount)
	if nextAmount == 0 then inventory[itemName] = nil else inventory[itemName] = nextAmount end
	account.inventory = inventory
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, inventory)
end

local function buyFarmMarketOfferForBusiness(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local listingId = math.floor(tonumber(data.listingId) or 0)
	local quantity = math.floor(tonumber(data.quantity) or 0)
	local skillLevel = (type(getPlayerSkillLevel) == "function" and getPlayerSkillLevel(player, "business_procurement")) or 1
	local maxQuantity = 100 + math.min(4, math.floor(math.max(0, skillLevel - 1) / 10)) * 100
	if not station or station.type ~= "warehouse" or listingId < 1 or quantity < 1 or quantity > maxQuantity then
		notifyPlayer(player, "Zakup hurtowy jest ograniczony aktualnym poziomem umiejetnosci.", "error") return
	end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "Tylko pracownik firmy może kupować do jej magazynu.", "error") return end
	if role == "employee" then
		local shiftRows = awaitReadQuery([[SELECT id FROM player_business_shifts
			WHERE business_id=? AND account_id=? AND active_account_id=account_id AND station_id=? AND status='open' LIMIT 1]],
			station.businessId, account.id, station.id)
		if not shiftRows or not shiftRows[1] then
			notifyPlayer(player, "Pracownik moze robic zakupy hurtowe podczas aktywnej zmiany w tym magazynie.", "error") return
		end
	elseif role ~= "owner" then
		notifyPlayer(player, "Nie masz uprawnien do zakupow hurtowych tej firmy.", "error") return
	end
	local businessId = tonumber(station.businessId)
	if businessFinanceBusy[businessId] then notifyPlayer(player, "Firma rozlicza teraz inna operacje finansowa.", "info") return end
	businessFinanceBusy[businessId] = true
	local lockKey = tostring(station.businessId) .. ":" .. tostring(listingId)
	if farmMarketBusy[lockKey] then businessFinanceBusy[businessId] = nil notifyPlayer(player, 'Listing is already processing.', 'info') return end
	farmMarketBusy[lockKey] = true
	local function finish(message, kind)
		farmMarketBusy[lockKey] = nil
		businessFinanceBusy[businessId] = nil
		if message then notifyPlayer(player, message, kind or "error") end
	end
	local rows = awaitQuery([[SELECT l.id,l.seller_account_id,l.item_name,l.remaining_quantity,l.unit_price_cents
		FROM farm_market_listings l JOIN player_businesses b ON b.id=? AND b.status='active'
		WHERE l.id=? AND l.status='open' AND l.remaining_quantity>0
		AND NOT EXISTS (SELECT 1 FROM player_business_members m WHERE m.business_id=b.id AND m.account_id=l.seller_account_id) LIMIT 1]],
		station.businessId, listingId)
	local listing = rows and rows[1]
	if not listing or not businessItems[listing.item_name] then finish("Ta oferta nie jest już dostępna dla firm.") return end
	local sellerId, available = tonumber(listing.seller_account_id), tonumber(listing.remaining_quantity) or 0
	if quantity > available then finish("W ofercie pozostała mniejsza ilość. Odśwież magazyn.") return end
	local unitPrice = tonumber(listing.unit_price_cents) or 0
	local gross = unitPrice * quantity
	if gross < 1 then finish("Oferta ma nieprawidłową cenę.") return end
	local skillRows = awaitReadQuery("SELECT level FROM account_skill_progress WHERE account_id=? AND skill_key='farm_market' LIMIT 1", sellerId)
	local sellerSkill = tonumber(skillRows and skillRows[1] and skillRows[1].level) or 1
	local feePercent = math.max(3, 5 - math.floor(math.max(0, sellerSkill - 1) / 10) * 0.5)
	local fee = math.floor(gross * feePercent / 100)
	local net = gross - fee
	local _, reserved = awaitQuery([[UPDATE farm_market_listings SET status=IF(remaining_quantity=?,'sold','open'),remaining_quantity=remaining_quantity-?
		WHERE id=? AND status='open' AND remaining_quantity>=?]], quantity, quantity, listingId, quantity)
	if tonumber(reserved or 0) ~= 1 then finish("Inny kupujący zarezerwował te sztuki. Odśwież magazyn.", "info") return end
	local _, debited = awaitQuery([[UPDATE player_business_finances f SET balance_cents=balance_cents-?
		WHERE f.business_id=? AND f.balance_cents>=?+
		COALESCE((SELECT SUM(p.amount_cents) FROM player_business_payroll_transactions p
			WHERE p.business_id=f.business_id AND p.status='pending'),0)+
		COALESCE((SELECT SUM(o.reward_cents) FROM player_business_transport_orders o
			WHERE o.business_id=f.business_id AND o.status IN ('open','in_transit')),0)]],
		gross, station.businessId, gross)
	if tonumber(debited or 0) ~= 1 then
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		finish("Firma nie ma wystarczających środków na ten zakup.") return
	end
	local _, credited = awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(net), sellerId)
	if tonumber(credited or 0) ~= 1 then
		awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents+? WHERE business_id=?", gross, station.businessId)
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		finish("Nie udało się rozliczyć sprzedawcy. Zakup anulowano.") return
	end
	local stockResult = awaitQuery([[INSERT INTO player_business_inventory (business_id,item_name,amount) VALUES (?,?,?)
		ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], station.businessId, listing.item_name, quantity)
	if stockResult == false then
		awaitQuery("UPDATE accounts SET money=GREATEST(0,money-?) WHERE id=?", moneyToDatabase(net), sellerId)
		awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents+? WHERE business_id=?", gross, station.businessId)
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		finish("Nie udało się zapisać dostawy w magazynie firmy. Zakup anulowano.") return
	end
	local _, _, marketTransactionId = awaitQuery([[INSERT INTO farm_market_transactions
		(listing_id,action,seller_account_id,buyer_account_id,item_name,quantity,unit_price_cents,gross_cents,fee_cents)
		VALUES (?,'purchased',?,?,?,?,?,?,?)]], listingId, sellerId, account.id, listing.item_name, quantity, unitPrice, gross, fee)
	if type(recordFarmMarketDemand) == "function" then recordFarmMarketDemand(listing.item_name, quantity) end
	awaitQuery([[INSERT INTO player_business_finance_transactions
		(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
		VALUES (?,?,?,'withdrawal',?,?)]], station.businessId, account.id, sellerId, gross,
		"Zakup hurtowy: " .. businessItems[listing.item_name] .. " x" .. quantity)
	awaitQuery([[INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount)
		VALUES (?,?,?,?,'restock',?)]], station.businessId, station.id, account.id, listing.item_name, quantity)
	local seller = getOnlinePlayerByAccountId(sellerId)
	if seller then
		local sellerAccount = getAccountForPlayer(seller)
		if sellerAccount then
			sellerAccount.moneyCents = (tonumber(sellerAccount.moneyCents) or 0) + net
			setPlayerMoney(seller, math.floor(sellerAccount.moneyCents / 100))
			triggerClientEvent(seller, "rpg:moneyUpdated", resourceRoot, sellerAccount.moneyCents, net, "sprzedaż hurtowa dla firmy")
			notifyPlayer(seller, ("Firma kupiła hurtowo %d szt. %s. Otrzymujesz %s po opłacie %.1f%%."):format(quantity, businessItems[listing.item_name], moneyToDatabase(net), feePercent), "success")
		end
	end
	if type(grantSkillExperienceToAccount) == "function" then
		grantSkillExperienceToAccount(sellerId, "farm_market", math.max(2, math.floor(quantity / 2)))
	elseif seller and type(grantPlayerSkillExperience) == "function" then
		grantPlayerSkillExperience(seller, "farm_market", math.max(2, math.floor(quantity / 2)))
	end
	if type(trackDailyContractProgressForAccount) == "function" then
		trackDailyContractProgressForAccount(sellerId, "farm_trade", 1, seller)
	end
	if tonumber(marketTransactionId) then recordBusinessShiftTask(account.id, station.businessId, "farm_purchase", marketTransactionId, station.id) end
	if type(trackCityProjectProgress) == "function" then trackCityProjectProgress(player, "city_trade", quantity) end
	if type(grantPlayerSkillExperience) == "function" then
		grantPlayerSkillExperience(player, "business_procurement", math.min(50, 5 + math.floor(quantity / 10)))
	end
	finish(("Zakupiono %d szt. %s do magazynu firmy za %s. Opłata rynku: %.1f%%."):format(quantity, businessItems[listing.item_name], moneyToDatabase(gross), feePercent), "success")
end

local function businessInventoryTransfer(player, account, data, action)
	local station = getNearbyStation(player, data.stationId)
	local itemName = tostring(data.item or "")
	local amount = math.floor(tonumber(data.amount) or 0)
	if not station or station.type ~= "warehouse" or not businessItems[itemName] or amount < 1 or amount > 1000 then
		notifyPlayer(player, "Operacja wymaga magazynu firmy, wĹ‚aĹ›ciwego towaru i iloĹ›ci od 1 do 1000.", "error") return
	end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "Tylko pracownik tej firmy moĹĽe obsĹ‚ugiwaÄ‡ jej magazyn.", "error") return end
	local farmCropKey = farmStorageItemKeys[itemName]
	if action ~= "deposit" and farmCropKey and not hasFarmStorageCapacity(account.id, farmCropKey, amount) then
		notifyPlayer(player, "Brak miejsca w silosie. Sprzedaj plony albo rozbuduj magazyn farmy.", "error") return
	end
	if action == "deposit" then
		local _, affected = awaitQuery("UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=? AND amount>=?", amount, account.id, itemName, amount)
		if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Nie masz takiej iloĹ›ci w ekwipunku.", "error") return end
		local farmCropKey = farmStorageItemKeys[itemName]
		if farmCropKey then
			local _, farmAffected = awaitQuery("UPDATE farm_storage SET quantity=quantity-? WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity>=?",
				amount, account.id, farmCropKey, amount)
			if tonumber(farmAffected or 0) ~= 1 then
				awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, itemName, amount)
				notifyPlayer(player, "Plon nie ma odpowiadajacego zapasu w magazynie farmy.", "error") return
			end
		end
		local farmSeedKey = farmSeedItemKeys[itemName]
		if farmSeedKey then
			local _, seedAffected = awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity-? WHERE account_id=? AND crop_key=? AND quantity>=?",
				amount, account.id, farmSeedKey, amount)
			if tonumber(seedAffected or 0) ~= 1 then
				awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, itemName, amount)
				notifyPlayer(player, "Brak stanu nasion do przeniesienia.", "error") return
			end
		end
		awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, itemName)
		local result = awaitQuery([[INSERT INTO player_business_inventory (business_id,item_name,amount) VALUES (?,?,?)
			ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], station.businessId, itemName, amount)
		if result == false then
			awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?)
				ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, itemName, amount)
			if farmCropKey then awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity) VALUES (? ,'blueberry_acres',?,?) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], account.id, farmCropKey, amount) end
			if farmSeedKey then awaitQuery([[INSERT INTO farm_seed_inventory (account_id,crop_key,quantity) VALUES (?,?,?) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], account.id, farmSeedKey, amount) end
			notifyPlayer(player, "Nie udaĹ‚o siÄ™ przyjÄ…Ä‡ towaru do magazynu.", "error") return
		end
		if farmCropKey then
			awaitQuery("INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity) VALUES (?,'blueberry_acres',?,'business_deposit',?)",
				account.id, farmCropKey, amount)
		end
		publishBusinessInventory(player, account, itemName, -amount)
	else
		local _, affected = awaitQuery("UPDATE player_business_inventory SET amount=amount-? WHERE business_id=? AND item_name=? AND amount>=?", amount, station.businessId, itemName, amount)
		if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "W magazynie nie ma takiej iloĹ›ci.", "error") return end
		awaitQuery("DELETE FROM player_business_inventory WHERE business_id=? AND item_name=? AND amount=0", station.businessId, itemName)
		local result = awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?)
			ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, itemName, amount)
		if result == false then
			awaitQuery([[INSERT INTO player_business_inventory (business_id,item_name,amount) VALUES (?,?,?)
				ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], station.businessId, itemName, amount)
			notifyPlayer(player, "Nie udaĹ‚o siÄ™ przenieĹ›Ä‡ towaru do ekwipunku.", "error") return
		end
		if farmStorageItemKeys[itemName] then
			local farmResult = awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity) VALUES (?,'blueberry_acres',?,?) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], account.id, farmStorageItemKeys[itemName], amount)
			if farmResult == false then
				awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-?) WHERE account_id=? AND item_name=?", amount, account.id, itemName)
				awaitQuery([[INSERT INTO player_business_inventory (business_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], station.businessId, itemName, amount)
				notifyPlayer(player, "Nie mozna zapisac plonu w magazynie farmy.", "error") return
			end
		end
		if farmSeedItemKeys[itemName] then
			local seedResult = awaitQuery([[INSERT INTO farm_seed_inventory (account_id,crop_key,quantity) VALUES (?,?,?)
				ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], account.id, farmSeedItemKeys[itemName], amount)
			if seedResult == false then
				awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-?) WHERE account_id=? AND item_name=?", amount, account.id, itemName)
				awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, itemName)
				awaitQuery([[INSERT INTO player_business_inventory (business_id,item_name,amount) VALUES (?,?,?)
					ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], station.businessId, itemName, amount)
				notifyPlayer(player, "Nie udało się zapisać nasion w magazynie farmy. Wycofanie cofnięto.", "error") return
			end
		end
		if farmStorageItemKeys[itemName] then
			awaitQuery("INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity) VALUES (?,'blueberry_acres',?,'business_withdrawal',?)",
				account.id, farmStorageItemKeys[itemName], amount)
		end
		publishBusinessInventory(player, account, itemName, amount)
	end
	awaitQuery("INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount) VALUES (?,?,?,?,?,?)",
		station.businessId, station.id, account.id, itemName, action, amount)
	notifyPlayer(player, action == "deposit" and "Towar przekazany do magazynu." or "Towar odebrany z magazynu.", "success")
end

local function saveBusinessProduct(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local itemName = tostring(data.item or "")
	local priceCents = math.floor(tonumber(data.priceCents) or 0)
	if not station or station.type ~= "shop" or not businessItems[itemName] or priceCents < 1 or priceCents > 100000000 then
		notifyPlayer(player, "Ustaw prawidĹ‚owÄ… pozycjÄ™ i cenÄ™ w firmowym sklepie.", "error") return
	end
	local role = getBusinessRole(account.id, station.businessId)
	if role ~= "owner" then notifyPlayer(player, "Cennik sklepu moĹĽe zmieniÄ‡ wĹ‚aĹ›ciciel firmy.", "error") return end
	local result = awaitQuery([[INSERT INTO player_business_products (business_id,item_name,price_cents,enabled) VALUES (?,?,?,1)
		ON DUPLICATE KEY UPDATE price_cents=VALUES(price_cents),enabled=1]], station.businessId, itemName, priceCents)
	if result == false then notifyPlayer(player, "Nie udaĹ‚o siÄ™ zapisaÄ‡ produktu.", "error") return end
	notifyPlayer(player, "Oferta sklepu zostaĹ‚a zapisana.", "success")
end

local function purchaseBusinessProduct(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local itemName = tostring(data.item or "")
	if not station or station.type ~= "shop" or not businessItems[itemName] then
		notifyPlayer(player, "PodejdĹş do otwartego sklepu firmowego.", "error") return
	end
	local lockKey = tostring(station.businessId) .. ":" .. itemName
	if tradeBusy[lockKey] then return end
	tradeBusy[lockKey] = true
	local memberRole = getBusinessRole(account.id, station.businessId)
	if memberRole then tradeBusy[lockKey] = nil notifyPlayer(player, "Pracownik nie kupuje towaru we wĹ‚asnym sklepie.", "error") return end
	local rows = awaitQuery([[SELECT p.price_cents,COALESCE(s.amount,0) AS stock FROM player_business_products p
		JOIN player_businesses b ON b.id=p.business_id AND b.status='active'
		JOIN player_business_locations l ON l.business_id=b.id AND l.id=? AND l.status='open'
		LEFT JOIN player_business_location_inventory s ON s.location_id=l.id AND s.item_name=p.item_name
		WHERE p.business_id=? AND p.item_name=? AND p.enabled=1 LIMIT 1]], station.id, station.businessId, itemName)
	local product = rows and rows[1]
	local cost = tonumber(product and product.price_cents) or 0
	if not product or tonumber(product.stock) < 1 then tradeBusy[lockKey] = nil notifyPlayer(player, "Tego produktu nie ma obecnie w sklepie.", "error") return end
	local farmCropKey = farmStorageItemKeys[itemName]
	if farmCropKey and not hasFarmStorageCapacity(account.id, farmCropKey, 1) then
		tradeBusy[lockKey] = nil notifyPlayer(player, "Brak miejsca w silosie na ten plon. Rozbuduj magazyn farmy albo zwolnij miejsce.", "error") return
	end
	local _, moneyAffected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(cost), account.id, moneyToDatabase(cost))
	if tonumber(moneyAffected or 0) ~= 1 then tradeBusy[lockKey] = nil notifyPlayer(player, "Nie masz wystarczajÄ…cej gotĂłwki.", "error") return end
	local _, stockAffected = awaitQuery("UPDATE player_business_location_inventory SET amount=amount-1 WHERE location_id=? AND item_name=? AND amount>=1", station.id, itemName)
	if tonumber(stockAffected or 0) ~= 1 then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
		tradeBusy[lockKey] = nil notifyPlayer(player, "Towar zostaĹ‚ wĹ‚aĹ›nie sprzedany. OpĹ‚ata zostaĹ‚a zwrĂłcona.", "error") return
	end
	local financeResult, financeAffected = awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents+? WHERE business_id=?", cost, station.businessId)
	local inventoryResult = awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,1)
		ON DUPLICATE KEY UPDATE amount=amount+1]], account.id, itemName)
	if financeResult == false or tonumber(financeAffected or 0) ~= 1 or inventoryResult == false then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
		awaitQuery("UPDATE player_business_location_inventory SET amount=amount+1 WHERE location_id=? AND item_name=?", station.id, itemName)
		if inventoryResult ~= false then
			awaitQuery("UPDATE inventory_items SET amount=amount-1 WHERE account_id=? AND item_name=?", account.id, itemName)
		end
		if financeResult ~= false and tonumber(financeAffected or 0) == 1 then
			awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents-? WHERE business_id=? AND balance_cents>=?", cost, station.businessId, cost)
		end
		tradeBusy[lockKey] = nil notifyPlayer(player, "Zakup nie zostaĹ‚ zapisany. OpĹ‚ata zostaĹ‚a zwrĂłcona.", "error") return
	end
	if farmCropKey then
		local storageResult = awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity)
			VALUES (?,'blueberry_acres',?,1) ON DUPLICATE KEY UPDATE quantity=quantity+1]], account.id, farmCropKey)
		if storageResult == false then
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
			awaitQuery("UPDATE player_business_location_inventory SET amount=amount+1 WHERE location_id=? AND item_name=?", station.id, itemName)
			awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-1) WHERE account_id=? AND item_name=?", account.id, itemName)
			awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, itemName)
			awaitQuery("UPDATE player_business_finances SET balance_cents=GREATEST(0,balance_cents-?) WHERE business_id=?", cost, station.businessId)
			tradeBusy[lockKey] = nil notifyPlayer(player, "Nie mozna zapisac plonu w silosie. Zakup anulowano.", "error") return
		end
	end
	if farmSeedItemKeys[itemName] then
		local seedResult = awaitQuery([[INSERT INTO farm_seed_inventory (account_id,crop_key,quantity) VALUES (?,?,1)
			ON DUPLICATE KEY UPDATE quantity=quantity+1]], account.id, farmSeedItemKeys[itemName])
		if seedResult == false then
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
			awaitQuery("UPDATE player_business_location_inventory SET amount=amount+1 WHERE location_id=? AND item_name=?", station.id, itemName)
			awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-1) WHERE account_id=? AND item_name=?", account.id, itemName)
			awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, itemName)
			awaitQuery("UPDATE player_business_finances SET balance_cents=GREATEST(0,balance_cents-?) WHERE business_id=?", cost, station.businessId)
			tradeBusy[lockKey] = nil
			notifyPlayer(player, "Nie udało się zapisać nasion w magazynie farmy. Zakup anulowano.", "error") return
		end
	end
	account.moneyCents = math.max(0, tonumber(account.moneyCents) - cost)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	publishBusinessInventory(player, account, itemName, 1)
	awaitQuery("INSERT INTO player_business_finance_transactions (business_id,account_id,transaction_type,amount_cents,memo) VALUES (?,?,'sale',?,?)",
		station.businessId, account.id, cost, "Sklep: " .. (businessItems[itemName] or itemName))
	local _, _, saleTransactionId = awaitQuery("INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount) VALUES (?,?,?,?,'sale',1)",
		station.businessId, station.id, account.id, itemName)
	if tonumber(saleTransactionId) then recordBusinessShiftTask(account.id, station.businessId, "shop_sale", saleTransactionId, station.id) end
	trackCityProjectProgress(player, "city_trade", 1)
	local farmProject = farmCityProjectByItem[itemName]
	if farmProject then
		trackCityProjectProgress(player, farmProject, 1)
		if type(recordFarmMarketDemand) == "function" then recordFarmMarketDemand(itemName, 1) end
	end
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "zakup: " .. (businessItems[itemName] or itemName))
	notifyPlayer(player, "Zakupiono " .. (businessItems[itemName] or itemName) .. ".", "success")
	tradeBusy[lockKey] = nil
end

local function createBusinessStation(player, account, data)
	local kind, name = tostring(data.type or ""), trimmed(data.name)
	if not stationTypes[kind] or #name < 3 or #name > 48 or getPedOccupiedVehicle(player) then
		notifyPlayer(player, "Wybierz rodzaj stacji, nazwÄ™ i ustaw jÄ… pieszo.", "error") return
	end
	local accountPosition = { getElementPosition(player) }
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	if accountPosition[1] ~= accountPosition[1] or accountPosition[2] ~= accountPosition[2] or accountPosition[3] ~= accountPosition[3] then return end
	local membershipRows = awaitQuery([[SELECT b.id,b.owner_account_id,b.status FROM player_business_members m
		JOIN player_businesses b ON b.id=m.business_id WHERE m.account_id=? AND m.member_role='owner' LIMIT 1]], account.id)
	local membership = membershipRows and membershipRows[1]
	if not membership or membership.status ~= "active" then notifyPlayer(player, "Tylko wĹ‚aĹ›ciciel aktywnej firmy moĹĽe dodawaÄ‡ stacje.", "error") return end
	local stationCount = awaitQuery("SELECT id FROM player_business_locations WHERE business_id=? AND station_type=? LIMIT 1", membership.id, kind)
	if stationCount and stationCount[1] then notifyPlayer(player, "Firma ma juĹĽ stacjÄ™ tego rodzaju.", "error") return end
	for _, row in pairs(stationRows) do
		if row.businessId == tonumber(membership.id) and row.interior == interior and row.dimension == dimension
			and getDistanceBetweenPoints3D(accountPosition[1], accountPosition[2], accountPosition[3], row.x, row.y, row.z) < 8 then
			notifyPlayer(player, "Ustaw nowÄ… stacjÄ™ co najmniej 8 metrĂłw od innej stacji tej firmy.", "error") return
		end
	end
	local inserted, _, id = awaitQuery([[INSERT INTO player_business_locations
		(business_id,station_type,station_name,x,y,z,interior,dimension) VALUES (?,?,?,?,?,?,?,?)]],
		membership.id, kind, name, accountPosition[1], accountPosition[2], accountPosition[3], interior, dimension)
	if inserted == false or not tonumber(id) then notifyPlayer(player, "Nie udaĹ‚o siÄ™ utworzyÄ‡ stacji. SprawdĹş, czy nie istnieje juĹĽ taki punkt.", "error") return end
	if kind == "fuel_station" then
		local fuelCreated = awaitQuery("INSERT INTO player_business_fuel_stations (location_id,business_id) VALUES (?,?)", id, membership.id)
		if fuelCreated == false then
			awaitQuery("DELETE FROM player_business_locations WHERE id=? AND business_id=?", id, membership.id)
			notifyPlayer(player, "Nie udaĹ‚o siÄ™ uruchomiÄ‡ zbiornika stacji paliw.", "error") return
		end
	end
	createStationMarker({
		id = id, business_id = membership.id, station_type = kind, station_name = name,
		x = accountPosition[1], y = accountPosition[2], z = accountPosition[3], interior = interior, dimension = dimension,
		fuel_price_per_liter_cents = 650, fuel_stock_liters = 0, fuel_capacity_liters = 20000,
	})
	notifyPlayer(player, "Stacja firmy zostaĹ‚a ustawiona w tym miejscu.", "success")
end

local function createBusinessInvoice(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local title, details, recipientName = trimmed(data.title), trimmed(data.details), trimmed(data.recipient)
	local amountCents = math.floor(tonumber(data.amountCents) or 0)
	local dueDays = math.floor(tonumber(data.dueDays) or 0)
	if not station or (station.type ~= "office" and station.type ~= "shop" and station.type ~= "workshop")
		or #title < 3 or #title > 80 or #details < 10 or #details > 400
		or amountCents < 1 or amountCents > 100000000 or dueDays < 1 or dueDays > 30 or #recipientName < 2 or #recipientName > 24 then
		notifyPlayer(player, "SprawdĹş odbiorcÄ™, opis, kwotÄ™ i termin pĹ‚atnoĹ›ci faktury.", "error") return
	end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "Faktury moĹĽe wystawiaÄ‡ wyĹ‚Ä…cznie pracownik firmy.", "error") return end
	local customers = awaitQuery("SELECT id FROM accounts WHERE LOWER(username)=LOWER(?) LIMIT 1", recipientName)
	local customerId = customers and customers[1] and tonumber(customers[1].id)
	if not customerId or customerId == tonumber(account.id) then notifyPlayer(player, "Nie znaleziono odbiorcy lub wskazano wĹ‚asne konto.", "error") return end
	local inserted, _, invoiceId = awaitQuery([[INSERT INTO player_business_invoices
		(business_id,station_id,issuer_account_id,customer_account_id,title,details,amount_cents,due_at)
		SELECT ?,?,?,?,?,?,?,? FROM player_businesses WHERE id=? AND status='active']],
		station.businessId, station.id, account.id, customerId, title, details, amountCents,
		getRealTime().timestamp + dueDays * 86400, station.businessId)
	if inserted == false or not tonumber(invoiceId) then notifyPlayer(player, "Nie udaĹ‚o siÄ™ wystawiÄ‡ faktury.", "error") return end
	notifyPlayer(player, "Faktura F/" .. tostring(invoiceId) .. " zostaĹ‚a wystawiona.", "success")
	local recipient = getOnlinePlayerByAccountId(customerId)
	if recipient then
		notifyPlayer(recipient, "Otrzymano fakturÄ™ F/" .. tostring(invoiceId) .. " od firmy.", "info")
		sendBusinesses(recipient)
	end
end

local function cancelBusinessInvoice(player, account, invoiceId)
	local rows = awaitQuery("SELECT business_id,issuer_account_id,customer_account_id FROM player_business_invoices WHERE id=? AND status='open' LIMIT 1", invoiceId)
	local invoice = rows and rows[1]
	if not invoice then notifyPlayer(player, "Ta faktura nie jest juĹĽ aktywna.", "error") return end
	local allowed = tonumber(invoice.issuer_account_id) == tonumber(account.id)
	if not allowed then allowed = getBusinessRole(account.id, invoice.business_id) ~= false end
	if not allowed then notifyPlayer(player, "Nie masz uprawnieĹ„ do anulowania tej faktury.", "error") return end
	local _, affected = awaitQuery("UPDATE player_business_invoices SET status='cancelled' WHERE id=? AND status='open'", invoiceId)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Faktura zostaĹ‚a juĹĽ rozliczona.", "error") return end
	notifyPlayer(player, "Faktura zostaĹ‚a anulowana.", "success")
	local customer = getOnlinePlayerByAccountId(invoice.customer_account_id)
	if customer then
		notifyPlayer(customer, "Faktura od firmy zostaĹ‚a anulowana.", "info")
		sendBusinesses(customer)
	end
end

local function payBusinessInvoice(player, account, invoiceId)
	local rows = awaitQuery([[SELECT id,business_id,issuer_account_id,amount_cents FROM player_business_invoices
		WHERE id=? AND customer_account_id=? AND status='open' AND due_at>=? LIMIT 1]], invoiceId, account.id, getRealTime().timestamp)
	local invoice = rows and rows[1]
	if not invoice then notifyPlayer(player, "Nie znaleziono aktywnej faktury do opĹ‚acenia.", "error") return end
	local cost = math.floor(tonumber(invoice.amount_cents) or 0)
	local _, claimAffected = awaitQuery([[UPDATE player_business_invoices SET status='paid',paid_at=CURRENT_TIMESTAMP
		WHERE id=? AND customer_account_id=? AND status='open' AND due_at>=?]], invoiceId, account.id, getRealTime().timestamp)
	if tonumber(claimAffected or 0) ~= 1 then notifyPlayer(player, "Faktura zostaĹ‚a juĹĽ opĹ‚acona lub wygasĹ‚a.", "error") return end
	local _, moneyAffected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(cost), account.id, moneyToDatabase(cost))
	if tonumber(moneyAffected or 0) ~= 1 then
		awaitQuery("UPDATE player_business_invoices SET status='open',paid_at=NULL WHERE id=? AND status='paid'", invoiceId)
		notifyPlayer(player, "Brakuje gotĂłwki na opĹ‚acenie faktury.", "error") return
	end
	local financeResult, financeAffected = awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents+? WHERE business_id=?", cost, invoice.business_id)
	local ledgerResult = false
	if financeResult ~= false and tonumber(financeAffected or 0) == 1 then
		ledgerResult = awaitQuery([[INSERT INTO player_business_finance_transactions
			(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo) VALUES (?,?,?,'invoice',?,?)]],
			invoice.business_id, invoice.issuer_account_id, account.id, cost, "Faktura F/" .. tostring(invoiceId))
	end
	if financeResult == false or tonumber(financeAffected or 0) ~= 1 or ledgerResult == false then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
		if financeResult ~= false and tonumber(financeAffected or 0) == 1 then
			awaitQuery("UPDATE player_business_finances SET balance_cents=balance_cents-? WHERE business_id=? AND balance_cents>=?", cost, invoice.business_id, cost)
		end
		awaitQuery("UPDATE player_business_invoices SET status='open',paid_at=NULL WHERE id=? AND status='paid'", invoiceId)
		notifyPlayer(player, "Nie udaĹ‚o siÄ™ rozliczyÄ‡ faktury. OpĹ‚ata zostaĹ‚a zwrĂłcona.", "error") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - cost)
	if isElement(player) then
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "faktura F/" .. tostring(invoiceId))
		notifyPlayer(player, "Faktura opĹ‚acona. Kwota trafiĹ‚a na konto firmy.", "success")
	end
	local issuer = getOnlinePlayerByAccountId(invoice.issuer_account_id)
	if issuer then
		notifyPlayer(issuer, "Odbiorca opĹ‚aciĹ‚ fakturÄ™ F/" .. tostring(invoiceId) .. ".", "success")
		sendBusinesses(issuer)
	end
end

local function createBusinessDocument(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local recipientName, title, body = trimmed(data.recipient), trimmed(data.title), trimmed(data.body)
	local docType = tostring(data.type or "other")
	local vehicleId = math.floor(tonumber(data.vehicleId) or 0)
	if not station or (station.type ~= "office" and station.type ~= "workshop" and station.type ~= "depot")
		or not documentTypes[docType] or #recipientName < 2 or #recipientName > 24 or #title < 3 or #title > 96 or #body < 20 or #body > 4000
		or docType == "vehicle" and vehicleId <= 0 then
		notifyPlayer(player, "SprawdĹş typ, odbiorcÄ™, tytuĹ‚ i treĹ›Ä‡ dokumentu.", "error") return
	end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "Dokumenty moĹĽe wystawiaÄ‡ pracownik firmy.", "error") return end
	local recipients = awaitQuery("SELECT id FROM accounts WHERE LOWER(username)=LOWER(?) LIMIT 1", recipientName)
	local recipientId = recipients and recipients[1] and tonumber(recipients[1].id)
	if not recipientId or recipientId == tonumber(account.id) then notifyPlayer(player, "Nie znaleziono odbiorcy lub wskazano wĹ‚asne konto.", "error") return end
	if vehicleId > 0 then
		local linked = awaitQuery("SELECT vehicle_id FROM player_business_vehicles WHERE business_id=? AND vehicle_id=? LIMIT 1", station.businessId, vehicleId)
		if not linked or not linked[1] then notifyPlayer(player, "Dokument moĹĽe wskazywaÄ‡ tylko pojazd przypisany do tej firmy.", "error") return end
	end
	local inserted, _, documentId = awaitQuery([[INSERT INTO player_business_documents
		(business_id,created_by,recipient_account_id,related_vehicle_id,document_type,title,body)
		SELECT ?,?,?,NULLIF(?,0),?,?,? FROM player_businesses b JOIN player_business_members m ON m.business_id=b.id
		WHERE b.id=? AND b.status='active' AND m.account_id=?]],
		station.businessId, account.id, recipientId, vehicleId > 0 and vehicleId or 0,
		docType, title, body, station.businessId, account.id)
	if inserted == false or not tonumber(documentId) then notifyPlayer(player, "Nie udaĹ‚o siÄ™ wysĹ‚aÄ‡ dokumentu do podpisu.", "error") return end
	notifyPlayer(player, "Dokument wysĹ‚ano do odbiorcy do podpisu.", "success")
	local recipient = getOnlinePlayerByAccountId(recipientId)
	if recipient then
		notifyPlayer(recipient, "Firma wysĹ‚aĹ‚a Ci dokument do podpisu.", "info")
		sendBusinesses(recipient)
	end
end

local function respondBusinessDocument(player, account, documentId, decision)
	local status = decision == "sign" and "signed" or decision == "reject" and "rejected" or false
	if not status then return end
	local rows = awaitQuery("SELECT created_by FROM player_business_documents WHERE id=? AND recipient_account_id=? AND status='sent' LIMIT 1", documentId, account.id)
	local doc = rows and rows[1]
	if not doc then notifyPlayer(player, "Ten dokument nie oczekuje juĹĽ na TwojÄ… odpowiedĹş.", "error") return end
	local _, affected = awaitQuery("UPDATE player_business_documents SET status=?,responded_at=CURRENT_TIMESTAMP WHERE id=? AND recipient_account_id=? AND status='sent'", status, documentId, account.id)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Dokument zostaĹ‚ juĹĽ obsĹ‚uĹĽony.", "error") return end
	notifyPlayer(player, status == "signed" and "Dokument podpisany." or "Dokument odrzucony.", "success")
	local creator = getOnlinePlayerByAccountId(doc.created_by)
	if creator then
		notifyPlayer(creator, status == "signed" and "Odbiorca podpisaĹ‚ dokument firmy." or "Odbiorca odrzuciĹ‚ dokument firmy.", status == "signed" and "success" or "info")
		sendBusinesses(creator)
	end
end

local function voidBusinessDocument(player, account, documentId)
	local rows = awaitQuery("SELECT business_id,created_by,recipient_account_id FROM player_business_documents WHERE id=? AND status='sent' LIMIT 1", documentId)
	local doc = rows and rows[1]
	if not doc then notifyPlayer(player, "Ten dokument nie moĹĽe byÄ‡ juĹĽ anulowany.", "error") return end
	local allowed = tonumber(doc.created_by) == tonumber(account.id)
	if not allowed then allowed = getBusinessRole(account.id, doc.business_id) == "owner" end
	if not allowed then notifyPlayer(player, "Tylko autor lub wĹ‚aĹ›ciciel moĹĽe wycofaÄ‡ dokument.", "error") return end
	local _, affected = awaitQuery("UPDATE player_business_documents SET status='void',responded_at=CURRENT_TIMESTAMP WHERE id=? AND status='sent'", documentId)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Dokument zostaĹ‚ juĹĽ obsĹ‚uĹĽony.", "error") return end
	notifyPlayer(player, "Dokument wycofany.", "success")
	local recipient = getOnlinePlayerByAccountId(doc.recipient_account_id)
	if recipient then notifyPlayer(recipient, "Nadawca wycofaĹ‚ dokument.", "info") sendBusinesses(recipient) end
end

local function assignBusinessVehicle(player, account, vehicleId)
	vehicleId = math.floor(tonumber(vehicleId) or 0)
	if vehicleId <= 0 or not playerIsAtVehicleGarage(player) then
		notifyPlayer(player, "Przydzielanie floty jest dostÄ™pne przy garaĹĽu.", "error") return
	end
	if vehicleMutationLocks[vehicleId] or isOwnedVehicleSpawnedForPlayer(player, vehicleId) then
		notifyPlayer(player, "Pojazd musi byÄ‡ odstawiony do garaĹĽu.", "error") return
	end
	local owned
	for _, row in ipairs(account.vehicles or {}) do if tonumber(row.id) == vehicleId then owned = row break end end
	if not owned or owned.organizationId or owned.businessId or owned.marketListingId then
		notifyPlayer(player, "Do floty moĹĽna dodaÄ‡ tylko nieuĹĽywany prywatny pojazd wĹ‚aĹ›ciciela firmy.", "error") return
	end
	vehicleMutationLocks[vehicleId] = true
	local currentFleet = awaitQuery("SELECT COUNT(*) AS total FROM player_business_vehicles WHERE business_id=?", account.business and account.business.id or 0)
	if tonumber(currentFleet and currentFleet[1] and currentFleet[1].total or 0) >= 20 then
		vehicleMutationLocks[vehicleId] = nil notifyPlayer(player, "Flota firmy moĹĽe liczyÄ‡ do 20 pojazdĂłw.", "error") return
	end
	local inserted, affected = awaitQuery([[INSERT INTO player_business_vehicles (vehicle_id,business_id,assigned_by)
		SELECT v.id,b.id,? FROM vehicles v JOIN player_businesses b ON b.id=? AND b.owner_account_id=? AND b.status='active'
		JOIN player_business_members m ON m.business_id=b.id AND m.account_id=? AND m.member_role='owner'
		LEFT JOIN vehicle_market market ON market.vehicle_id=v.id
		LEFT JOIN organization_vehicles ov ON ov.vehicle_id=v.id
		LEFT JOIN player_business_vehicles existing ON existing.vehicle_id=v.id
		WHERE v.id=? AND v.owner_id=? AND market.vehicle_id IS NULL AND ov.vehicle_id IS NULL AND existing.vehicle_id IS NULL]],
		account.id, account.business and account.business.id or 0, account.id, account.id, vehicleId, account.id)
	vehicleMutationLocks[vehicleId] = nil
	if inserted == false or tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Nie udaĹ‚o siÄ™ przydzieliÄ‡ pojazdu do firmy.", "error") return end
	owned.businessId = tonumber(account.business.id)
	sendPlayerProfile(player)
	notifyPlayer(player, "Pojazd przypisano do floty firmy.", "success")
	sendBusinesses(player)
end

local function removeBusinessVehicle(player, account, vehicleId)
	vehicleId = math.floor(tonumber(vehicleId) or 0)
	if vehicleId <= 0 or not playerIsAtVehicleGarage(player) then
		notifyPlayer(player, "ZarzÄ…dzanie flotÄ… jest dostÄ™pne przy garaĹĽu.", "error") return
	end
	if vehicleMutationLocks[vehicleId] or type(isBusinessVehicleOut) == "function" and isBusinessVehicleOut(vehicleId) then
		notifyPlayer(player, "Najpierw odstaw firmowy pojazd do garaĹĽu.", "error") return
	end
	vehicleMutationLocks[vehicleId] = true
	local _, affected = awaitQuery([[DELETE bv FROM player_business_vehicles bv
		JOIN player_businesses b ON b.id=bv.business_id AND b.owner_account_id=? AND b.status='active'
		JOIN player_business_members m ON m.business_id=b.id AND m.account_id=? AND m.member_role='owner'
		WHERE bv.vehicle_id=?]], account.id, account.id, vehicleId)
	vehicleMutationLocks[vehicleId] = nil
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Pojazd nie naleĹĽy do floty tej firmy.", "error") return end
	for _, row in ipairs(account.vehicles or {}) do if tonumber(row.id) == vehicleId then row.businessId = false break end end
	sendPlayerProfile(player)
	notifyPlayer(player, "Pojazd usuniÄ™to z floty firmy.", "success")
	sendBusinesses(player)
end

local function createBusinessTransportOrder(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local destinationId = math.floor(tonumber(data.destinationId) or 0)
	local itemName = tostring(data.item or "")
	local quantity = math.floor(tonumber(data.quantity) or 0)
	local rewardCents = math.floor(tonumber(data.rewardCents) or 0)
	if not station or station.type ~= "warehouse" or not businessItems[itemName]
		or destinationId <= 0 or quantity < 1 or quantity > 1000
		or rewardCents < 1000 or rewardCents > 5000000 then
		notifyPlayer(player, "Ustaw magazyn, punkt docelowy, towar, iloĹ›Ä‡ i premiÄ™ za dostawÄ™.", "error") return
	end
	local lockKey = tonumber(station.businessId)
	if businessFinanceBusy[lockKey] then notifyPlayer(player, "Pracownik publikuje juĹĽ inne zlecenie dla tej firmy.", "error") return end
	businessFinanceBusy[lockKey] = true
	local function reject(message)
		businessFinanceBusy[lockKey] = nil
		notifyPlayer(player, message, "error")
	end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then reject("Zlecenia transportowe moĹĽe tworzyÄ‡ pracownik firmy.") return end
	if role ~= "owner" then reject("Tylko wlasciciel moze zatwierdzic premie z kasy firmy.") return end
	local destinations = awaitQuery([[SELECT id,station_type FROM player_business_locations
		WHERE id=? AND business_id=? AND status='open' LIMIT 1]], destinationId, station.businessId)
	local destination = destinations and destinations[1]
	if not destination or destinationId == station.id or destination.station_type == "warehouse" or destination.station_type == "office" then
		reject("Wybierz inny aktywny sklep, warsztat lub bazÄ™ tej firmy.") return
	end
	local stockSlotResult = awaitQuery([[INSERT INTO player_business_location_inventory (location_id,item_name,amount)
		VALUES (?,?,0) ON DUPLICATE KEY UPDATE amount=amount]], destinationId, itemName)
	if stockSlotResult == false then reject("Nie udaĹ‚o siÄ™ przygotowaÄ‡ stanu magazynowego oddziaĹ‚u.") return end
	local financeRows = awaitQuery([[SELECT f.balance_cents-COALESCE(SUM(o.reward_cents),0)-
		COALESCE((SELECT SUM(p.amount_cents) FROM player_business_payroll_transactions p
			WHERE p.business_id=f.business_id AND p.status='pending'),0) AS available_cents
		FROM player_business_finances f LEFT JOIN player_business_transport_orders o
		ON o.business_id=f.business_id AND o.status IN ('open','in_transit')
		WHERE f.business_id=? GROUP BY f.business_id,f.balance_cents]], station.businessId)
	if tonumber(financeRows and financeRows[1] and financeRows[1].available_cents or 0) < rewardCents then
		reject("Firma nie ma wolnych Ĺ›rodkĂłw na tÄ™ premiÄ™ po uwzglÄ™dnieniu innych dostaw.") return
	end
	local stockRows = awaitQuery("SELECT amount FROM player_business_inventory WHERE business_id=? AND item_name=? LIMIT 1", station.businessId, itemName)
	if tonumber(stockRows and stockRows[1] and stockRows[1].amount or 0) < quantity then
		reject("W magazynie jest za maĹ‚o towaru na to zlecenie.") return
	end
	local inserted, _, orderId = awaitQuery([[INSERT INTO player_business_transport_orders
		(business_id,created_by,pickup_location_id,destination_location_id,item_name,quantity,reward_cents)
		SELECT ?,?,?,?,?,?,? FROM player_business_locations pickup
		JOIN player_business_locations destination ON destination.id=? AND destination.business_id=pickup.business_id
		WHERE pickup.id=? AND pickup.business_id=? AND pickup.station_type='warehouse'
		AND pickup.status='open' AND destination.status='open']],
		station.businessId, account.id, station.id, destinationId, itemName, quantity, rewardCents,
		destinationId, station.id, station.businessId)
	if inserted == false or not tonumber(orderId) then
		reject("Nie udaĹ‚o siÄ™ opublikowaÄ‡ zlecenia transportowego.") return
	end
	awaitQuery("INSERT INTO player_business_transport_order_events (order_id,business_id,account_id,event_type,details) VALUES (?,?,?,'created',?)",
		orderId, station.businessId, account.id, (businessItems[itemName] or itemName) .. " x" .. quantity)
	businessFinanceBusy[lockKey] = nil
	notifyPlayer(player, "Zlecenie transportowe opublikowane na tablicy firmy.", "success")
end

local function pickupBusinessTransportOrder(player, account, orderId, stationId)
	local station = getNearbyStation(player, stationId)
	local vehicle = getPedOccupiedVehicle(player)
	local vehicleId = vehicle and getPersistentVehicleId(vehicle)
	if not station or station.type ~= "warehouse" or not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 or not vehicleId then
		notifyPlayer(player, "OdbiĂłr Ĺ‚adunku wymaga aktywnego magazynu i prowadzenia pojazdu firmowego.", "error") return
	end
	local activeOrder = awaitQuery("SELECT id FROM player_business_transport_orders WHERE accepted_by=? AND status='in_transit' LIMIT 1", account.id)
	if activeOrder == false then notifyPlayer(player, "Nie moĹĽna teraz sprawdziÄ‡ aktywnego Ĺ‚adunku. SprĂłbuj ponownie.", "error") return end
	if activeOrder and activeOrder[1] then notifyPlayer(player, "DokoĹ„cz lub zwrĂłÄ‡ bieĹĽÄ…cy Ĺ‚adunek przed przyjÄ™ciem kolejnego.", "error") return end
	local _, affected = awaitQuery([[UPDATE player_business_transport_orders o
		JOIN player_business_inventory i ON i.business_id=o.business_id AND i.item_name=o.item_name
		JOIN player_business_members m ON m.business_id=o.business_id AND m.account_id=?
		JOIN player_business_vehicles bv ON bv.business_id=o.business_id AND bv.vehicle_id=?
		JOIN player_businesses b ON b.id=o.business_id AND b.status='active'
		JOIN player_business_locations pickup ON pickup.id=o.pickup_location_id AND pickup.status='open'
		SET o.status='in_transit',o.accepted_by=?,o.vehicle_id=?,o.picked_up_at=CURRENT_TIMESTAMP,
			i.amount=i.amount-o.quantity
		WHERE o.id=? AND o.business_id=? AND o.pickup_location_id=? AND o.status='open' AND i.amount>=o.quantity]],
		account.id, vehicleId, account.id, vehicleId, orderId, station.businessId, station.id)
	if tonumber(affected or 0) < 1 then
		notifyPlayer(player, "Zlecenie zostaĹ‚o juĹĽ zajÄ™te lub brakuje Ĺ‚adunku w magazynie.", "error") return
	end
	local rows = awaitQuery("SELECT item_name,quantity,destination_location_id FROM player_business_transport_orders WHERE id=? AND accepted_by=? LIMIT 1", orderId, account.id)
	local order = rows and rows[1]
	if order then
		awaitQuery("INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount) VALUES (?,?,?,?,'withdraw',?)",
			station.businessId, station.id, account.id, order.item_name, order.quantity)
		awaitQuery("INSERT INTO player_business_transport_order_events (order_id,business_id,account_id,event_type,details) VALUES (?,?,?,'picked_up',?)",
			orderId, station.businessId, account.id, "Pojazd firmowy ID " .. vehicleId)
		notifyPlayer(player, "Ĺadunek pobrany. Dostarcz go do wskazanego oddziaĹ‚u firmy.", "success")
	end
end

local function deliverBusinessTransportOrder(player, account, orderId, stationId)
	local station = getNearbyStation(player, stationId)
	local vehicle = getPedOccupiedVehicle(player)
	local vehicleId = vehicle and getPersistentVehicleId(vehicle)
	if not station or not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 or not vehicleId then
		notifyPlayer(player, "DostawÄ™ potwierdzisz przy punkcie docelowym, prowadzÄ…c pojazd firmowy.", "error") return
	end
	local orderRows = awaitQuery([[SELECT item_name,quantity,reward_cents FROM player_business_transport_orders
		WHERE id=? AND business_id=? AND destination_location_id=? AND accepted_by=? AND status='in_transit' LIMIT 1]],
		orderId, station.businessId, station.id, account.id)
	local order = orderRows and orderRows[1]
	if not order then notifyPlayer(player, "Nie masz aktywnego Ĺ‚adunku docelowego w tym punkcie.", "error") return end
	local rewardCents = tonumber(order.reward_cents) or 0
	local result, affected = awaitQuery([[UPDATE player_business_transport_orders o
		JOIN player_business_finances f ON f.business_id=o.business_id
		JOIN player_business_members m ON m.business_id=o.business_id AND m.account_id=o.accepted_by
		JOIN player_business_vehicles bv ON bv.business_id=o.business_id AND bv.vehicle_id=?
		JOIN player_business_location_inventory stock ON stock.location_id=o.destination_location_id AND stock.item_name=o.item_name
		JOIN accounts a ON a.id=o.accepted_by
	SET o.status='delivered',o.completed_at=CURRENT_TIMESTAMP,
		f.balance_cents=f.balance_cents-o.reward_cents,a.money=a.money+?,stock.amount=stock.amount+o.quantity
	WHERE o.id=? AND o.business_id=? AND o.destination_location_id=? AND o.accepted_by=?
		AND o.status='in_transit' AND f.balance_cents>=o.reward_cents]],
		vehicleId, moneyToDatabase(rewardCents), orderId, station.businessId, station.id, account.id)
	if result == false or tonumber(affected or 0) < 1 then
		notifyPlayer(player, "Nie moĹĽna rozliczyÄ‡ dostawy. Firma moĹĽe nie mieÄ‡ juĹĽ Ĺ›rodkĂłw na premiÄ™.", "error") return
	end
	account.moneyCents = (tonumber(account.moneyCents) or 0) + rewardCents
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, rewardCents, "dostawa firmowa")
	awaitQuery("INSERT INTO player_business_finance_transactions (business_id,account_id,transaction_type,amount_cents,memo) VALUES (?,?, 'transport', ?,?)",
		station.businessId, account.id, rewardCents, "Premia za zlecenie T/" .. tostring(orderId))
	awaitQuery("INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount) VALUES (?,?,?,?,'restock',?)",
		station.businessId, station.id, account.id, order.item_name, order.quantity)
	awaitQuery("INSERT INTO player_business_transport_order_events (order_id,business_id,account_id,event_type,details) VALUES (?,?,?,'delivered',?)",
		orderId, station.businessId, account.id, (businessItems[order.item_name] or order.item_name) .. " x" .. tostring(order.quantity))
	if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(player, "business_delivery", math.max(10, math.floor(rewardCents / 10000))) end
	recordBusinessShiftTask(account.id, station.businessId, "transport_delivery", orderId)
	trackCityProjectProgress(player, "city_services", 1)
	trackCityProjectProgress(player, "city_trade", tonumber(order.quantity) or 1)
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "business_delivery", 1) end
	notifyPlayer(player, "Dostawa zakoĹ„czona. Premia trafiĹ‚a na Twoje konto.", "success")
end

local function cancelBusinessTransportOrder(player, account, orderId)
	local rows = awaitQuery([[SELECT o.business_id,o.created_by,o.accepted_by,o.pickup_location_id,o.status,o.item_name,o.quantity,b.owner_account_id FROM player_business_transport_orders o
		JOIN player_businesses b ON b.id=o.business_id WHERE o.id=? AND o.status='open' LIMIT 1]], orderId)
	local order = rows and rows[1]
	if not order then
		rows = awaitQuery([[SELECT o.business_id,o.created_by,o.accepted_by,o.pickup_location_id,o.status,o.item_name,o.quantity,b.owner_account_id FROM player_business_transport_orders o
			JOIN player_businesses b ON b.id=o.business_id WHERE o.id=? AND o.status='in_transit' LIMIT 1]], orderId)
		order = rows and rows[1]
	end
	if not order or (tonumber(order.created_by) ~= tonumber(account.id) and tonumber(order.accepted_by) ~= tonumber(account.id)
		and tonumber(order.owner_account_id) ~= tonumber(account.id)) then
		notifyPlayer(player, "Nie masz uprawnieĹ„ do anulowania tego zlecenia.", "error") return
	end
	local result, affected
	if order.status == "in_transit" then
		result, affected = awaitQuery([[UPDATE player_business_transport_orders o
			JOIN player_business_inventory i ON i.business_id=o.business_id AND i.item_name=o.item_name
			JOIN player_businesses b ON b.id=o.business_id
			SET o.status='cancelled',i.amount=i.amount+o.quantity
			WHERE o.id=? AND o.status='in_transit' AND (o.accepted_by=? OR b.owner_account_id=?)]], orderId, account.id, account.id)
	else
		result, affected = awaitQuery("UPDATE player_business_transport_orders SET status='cancelled' WHERE id=? AND status='open'", orderId)
	end
	if result == false or tonumber(affected or 0) < 1 then notifyPlayer(player, "Zlecenie zostaĹ‚o juĹĽ podjÄ™te.", "error") return end
	if order.status == "in_transit" then
		awaitQuery("INSERT INTO player_business_inventory_transactions (business_id,station_id,account_id,item_name,action,amount) VALUES (?,?,?,?,'deposit',?)",
			order.business_id, order.pickup_location_id, account.id, order.item_name, order.quantity)
	end
	local eventType = order.status == "in_transit" and "returned" or "cancelled"
	awaitQuery("INSERT INTO player_business_transport_order_events (order_id,business_id,account_id,event_type) VALUES (?,?,?,?)",
		orderId, order.business_id, account.id, eventType)
	notifyPlayer(player, "Zlecenie anulowane.", "success")
end

local function saveBusinessEmploymentContract(player, account, data)
	local businessId, employeeId = math.floor(tonumber(data.businessId) or 0), math.floor(tonumber(data.employeeId) or 0)
	local position = trimmed(data.position)
	local wage = math.floor((tonumber(data.hourlyWage) or -1) * 100 + 0.5)
	if businessId < 1 or employeeId < 1 or employeeId == tonumber(account.id) or #position < 2 or #position > 32
		or position:find("[%c<>]") or wage < 0 or wage > 500000 then
		notifyPlayer(player, "Podaj stanowisko i stawkÄ™ od 0 do 5000 zĹ‚ za godzinÄ™.", "error") return
	end
	local result = awaitQuery([[INSERT INTO player_business_employment_contracts
		(business_id,account_id,position_title,hourly_wage_cents,hired_by,status,ended_at)
		SELECT m.business_id,m.account_id,?,?,?,'active',NULL FROM player_business_members m
		JOIN player_businesses b ON b.id=m.business_id
		WHERE m.business_id=? AND m.account_id=? AND m.member_role='employee'
		AND b.owner_account_id=? AND b.status='active'
		ON DUPLICATE KEY UPDATE position_title=VALUES(position_title),hourly_wage_cents=VALUES(hourly_wage_cents),
		hired_by=VALUES(hired_by),status='active',ended_at=NULL]],
		position, wage, account.id, businessId, employeeId, account.id)
	local verify = result ~= false and awaitQuery([[SELECT account_id FROM player_business_employment_contracts
		WHERE business_id=? AND account_id=? AND hired_by=? AND status='active' LIMIT 1]], businessId, employeeId, account.id)
	if result == false or not verify or not verify[1] then notifyPlayer(player, "Nie udaĹ‚o siÄ™ zapisaÄ‡ warunkĂłw zatrudnienia.", "error")
	else notifyPlayer(player, "Warunki zatrudnienia zostaĹ‚y zapisane.", "success") end
end

local function handleBusinessShift(player, account, action, data)
	local station = getNearbyStation(player, data.stationId)
	if not station then notifyPlayer(player, "Podejdz do oddzialu firmy, aby obsluzyc zmiane.", "error") return end
	local role = getBusinessRole(account.id, station.businessId)
	if not role then notifyPlayer(player, "Nie nalezysz do tej firmy.", "error") return end
	if action == "clockInBusinessShift" then
		local result, affected = awaitQuery([[INSERT INTO player_business_shifts
			(business_id,account_id,active_account_id,station_id,hourly_wage_cents,status)
			SELECT c.business_id,c.account_id,c.account_id,?,c.hourly_wage_cents,'open'
			FROM player_business_employment_contracts c JOIN player_businesses b ON b.id=c.business_id
			WHERE c.business_id=? AND c.account_id=? AND c.status='active' AND b.status='active'
			AND NOT EXISTS (SELECT 1 FROM player_business_shifts s WHERE s.active_account_id=c.account_id)
			LIMIT 1]], station.id, station.businessId, account.id)
		if result == false or tonumber(affected or 0) < 1 then
			notifyPlayer(player, "Nie masz aktywnej umowy albo masz juz rozpoczeta zmiane.", "error")
		else
			notifyPlayer(player, "Rozpoczeto zmiane. Wykonaj zlecenia i zakoncz ja przy oddziale.", "success")
		end
		return
	end
	local financeLockKey = tonumber(station.businessId)
	if businessFinanceBusy[financeLockKey] then notifyPlayer(player, "Firma rozlicza teraz inna operacje finansowa.", "info") return end
	businessFinanceBusy[financeLockKey] = true
	local result, affected = awaitQuery([[UPDATE player_business_shifts SET status='closed',active_account_id=NULL,ended_at=NOW(),
		seconds_worked=LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
			(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id)),
		gross_pay_cents=FLOOR(LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
			(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id))*hourly_wage_cents/3600*]] .. businessServiceSkillMultiplierSql .. [[)
		WHERE business_id=? AND account_id=? AND status='open']], station.businessId, account.id)
	if result == false or tonumber(affected or 0) < 1 then
		businessFinanceBusy[financeLockKey] = nil
		notifyPlayer(player, "Nie masz aktywnej zmiany.", "error")
		return
	end
	local closedRows = awaitQuery([[SELECT gross_pay_cents FROM player_business_shifts
		WHERE business_id=? AND account_id=? AND status='closed' AND ended_at>=NOW()-INTERVAL 1 MINUTE
		ORDER BY id DESC LIMIT 1]], station.businessId, account.id)
	if not closedRows or not closedRows[1] or (tonumber(closedRows[1].gross_pay_cents) or 0) < 1 then
		businessFinanceBusy[financeLockKey] = nil
		notifyPlayer(player, "Zmiana zamknieta bez wyplaty. Wynagrodzenie nalicza sie za wykonane zlecenia.", "info")
		return
	end
	local payrollResult = awaitQuery([[INSERT IGNORE INTO player_business_payroll_transactions (shift_id,business_id,account_id,amount_cents,status)
		SELECT id,business_id,account_id,gross_pay_cents,'pending' FROM player_business_shifts
		WHERE business_id=? AND account_id=? AND status='closed' AND gross_pay_cents>0 AND ended_at>=NOW()-INTERVAL 1 MINUTE
		ORDER BY id DESC LIMIT 1]], station.businessId, account.id)
	businessFinanceBusy[financeLockKey] = nil
	if payrollResult == false then
		notifyPlayer(player, "Zmiana zostala zamknieta, ale rozliczenie sie nie zapisalo. Powiadom administracje.", "error")
	else
		notifyPlayer(player, "Zmiana zamknieta. Wyplata oczekuje na przekazanie z salda firmy.", "success")
	end
end

local function payBusinessPayroll(player, account, payrollId)
	local rows = awaitQuery([[SELECT p.business_id,p.account_id,p.amount_cents FROM player_business_payroll_transactions p
		JOIN player_business_members m ON m.business_id=p.business_id AND m.account_id=?
		JOIN player_businesses b ON b.id=p.business_id
		WHERE p.id=? AND p.status='pending' AND b.status='active'
		AND (p.account_id=? OR m.member_role='owner') LIMIT 1]], account.id, payrollId, account.id)
	local payroll = rows and rows[1]
	if not payroll then notifyPlayer(player, "Nie masz dostÄ™pu do tej wypĹ‚aty albo zostaĹ‚a juĹĽ rozliczona.", "error") return end
	local financeLockKey = tonumber(payroll.business_id)
	if businessFinanceBusy[financeLockKey] then
		notifyPlayer(player, "Firma rozlicza teraz inna operacje finansowa.", "info")
		return
	end
	businessFinanceBusy[financeLockKey] = true
	local funds = awaitQuery([[SELECT f.balance_cents,
		COALESCE((SELECT SUM(p2.amount_cents) FROM player_business_payroll_transactions p2
			WHERE p2.business_id=f.business_id AND p2.status='pending' AND p2.id<>?),0) AS other_payroll_cents,
		COALESCE((SELECT SUM(o.reward_cents) FROM player_business_transport_orders o
			WHERE o.business_id=f.business_id AND o.status IN ('open','in_transit')),0) AS transport_reserve_cents
		FROM player_business_finances f WHERE f.business_id=? LIMIT 1]], payrollId, payroll.business_id)
	local fund = funds and funds[1]
	local available = fund and (tonumber(fund.balance_cents) or 0)
	local reserved = fund and (tonumber(fund.other_payroll_cents) or 0) + (tonumber(fund.transport_reserve_cents) or 0)
	if not fund or available < (tonumber(payroll.amount_cents) or 0) + reserved then
		businessFinanceBusy[financeLockKey] = nil
		notifyPlayer(player, "Firma zachowuje srodki na inne wyplaty i aktywne dostawy.", "error")
		return
	end
	local _, affected = awaitQuery([[UPDATE player_business_payroll_transactions p
		JOIN player_business_finances f ON f.business_id=p.business_id
		JOIN accounts a ON a.id=p.account_id
		JOIN player_business_shifts s ON s.id=p.shift_id
		JOIN player_business_members m ON m.business_id=p.business_id AND m.account_id=?
		JOIN player_businesses b ON b.id=p.business_id
		SET p.status='paid',p.processed_by=?,p.paid_at=NOW(),
		f.balance_cents=f.balance_cents-p.amount_cents,a.money=a.money+(p.amount_cents/100),s.status='paid'
		WHERE p.id=? AND p.status='pending' AND b.status='active' AND f.balance_cents>=p.amount_cents
		AND (p.account_id=? OR m.member_role='owner')]], account.id, account.id, payrollId, account.id)
	businessFinanceBusy[financeLockKey] = nil
	if tonumber(affected or 0) < 1 then notifyPlayer(player, "Firma nie ma wystarczajÄ…cych Ĺ›rodkĂłw albo wypĹ‚ata zostaĹ‚a juĹĽ obsĹ‚uĹĽona.", "error") return end
	awaitQuery([[INSERT INTO player_business_finance_transactions
		(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
		VALUES (?,?,?,'adjustment',?,'WypĹ‚ata za zmianÄ™')]], payroll.business_id, account.id, payroll.account_id, payroll.amount_cents)
	local employee = getOnlinePlayerByAccountId(payroll.account_id)
	if employee then
		local employeeAccount = getAccountForPlayer(employee)
		if employeeAccount then
			local balanceRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", payroll.account_id)
			if balanceRows and balanceRows[1] then employeeAccount.moneyCents = math.floor((tonumber(balanceRows[1].money) or 0) * 100 + 0.5) end
			setPlayerMoney(employee, math.floor(employeeAccount.moneyCents / 100))
			triggerClientEvent(employee, "rpg:moneyUpdated", resourceRoot, employeeAccount.moneyCents, tonumber(payroll.amount_cents), "wypĹ‚ata za zmianÄ™")
			notifyPlayer(employee, "OtrzymaĹ‚eĹ› wypĹ‚atÄ™ za zmianÄ™.", "success")
		end
	end
	notifyPlayer(player, "WypĹ‚ata zostaĹ‚a przekazana pracownikowi.", "success")
end

local function transferBusinessFunds(player, account, data)
	local station = getNearbyStation(player, data.stationId)
	local amount = math.floor(tonumber(data.amountCents) or 0)
	local direction = data.direction == "deposit" and "deposit" or data.direction == "withdraw" and "withdrawal" or false
	if not station or station.type ~= "office" or not direction or amount < 100 or amount > 100000000 then
		notifyPlayer(player, "OperacjÄ™ zrobisz przy biurze firmy, od 1 do 1 000 000 zĹ‚.", "error") return
	end
	if getBusinessRole(account.id, station.businessId) ~= "owner" then
		notifyPlayer(player, "KasÄ… firmy zarzÄ…dza wĹ‚aĹ›ciciel przy biurze.", "error") return
	end
	local financeLockKey = tonumber(station.businessId)
	if businessFinanceBusy[financeLockKey] then notifyPlayer(player, "Firma rozlicza teraz inna operacje finansowa.", "info") return end
	businessFinanceBusy[financeLockKey] = true
	local _, affected
	if direction == "deposit" then
		_, affected = awaitQuery([[UPDATE accounts a
			JOIN player_business_members m ON m.business_id=? AND m.account_id=a.id AND m.member_role='owner'
			JOIN player_businesses b ON b.id=m.business_id AND b.owner_account_id=a.id AND b.status='active'
			JOIN player_business_finances f ON f.business_id=b.id
			JOIN player_business_locations l ON l.business_id=b.id AND l.id=? AND l.status='open'
			SET a.money=a.money-?,f.balance_cents=f.balance_cents+?
			WHERE a.id=? AND a.money>=?]],
			station.businessId, station.id, moneyToDatabase(amount), amount, account.id, moneyToDatabase(amount))
	else
		_, affected = awaitQuery([[UPDATE player_business_finances f
			JOIN accounts a ON a.id=?
			JOIN player_business_members m ON m.business_id=f.business_id AND m.account_id=a.id AND m.member_role='owner'
			JOIN player_businesses b ON b.id=f.business_id AND b.owner_account_id=a.id AND b.status='active'
			JOIN player_business_locations l ON l.business_id=b.id AND l.id=? AND l.status='open'
			SET f.balance_cents=f.balance_cents-?,a.money=a.money+?
			WHERE f.balance_cents>=?+COALESCE((SELECT SUM(p.amount_cents) FROM player_business_payroll_transactions p
				WHERE p.business_id=f.business_id AND p.status='pending'),0)+
			COALESCE((SELECT SUM(o.reward_cents) FROM player_business_transport_orders o
				WHERE o.business_id=f.business_id AND o.status IN ('open','in_transit')),0)]],
			account.id, station.id, amount, moneyToDatabase(amount), amount)
	end
	if tonumber(affected or 0) < 1 then
		businessFinanceBusy[financeLockKey] = nil
		notifyPlayer(player, direction == 'deposit' and 'Company funds unavailable or payment failed.' or
			'Company balance is reserved for payroll or transport.', 'error') return
	end
	local moneyRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", account.id)
	account.moneyCents = moneyRows and moneyRows[1]
		and math.max(0, math.floor((tonumber(moneyRows[1].money) or 0) * 100 + 0.5))
		or direction == "deposit" and math.max(0, tonumber(account.moneyCents) - amount)
		or (tonumber(account.moneyCents) or 0) + amount
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	awaitQuery([[INSERT INTO player_business_finance_transactions
		(business_id,account_id,transaction_type,amount_cents,memo) VALUES (?,?,?,?,?)]],
		station.businessId, account.id, direction, amount,
		direction == "deposit" and "Owner deposit" or "Owner withdrawal")
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents,
		direction == "deposit" and -amount or amount,
		direction == "deposit" and "wpĹ‚ata do firmy" or "wypĹ‚ata z firmy")
	businessFinanceBusy[financeLockKey] = nil
	notifyPlayer(player, direction == "deposit" and "WpĹ‚ata zwiÄ™kszyĹ‚a kasÄ™ firmy." or "WypĹ‚acono wolny zysk firmy.", "success")
end

local function submitBusinessServiceReview(player, account, data)
	local orderId = math.floor(tonumber(data.orderId) or 0)
	local rating = math.floor(tonumber(data.rating) or 0)
	local body = trimmed(data.body)
	if orderId < 1 or rating < 1 or rating > 5 or #body > 300 then
		notifyPlayer(player, "Wybierz ocenÄ™ od 1 do 5 i wpisz opiniÄ™ do 300 znakĂłw.", "error") return
	end
	local result, _, reviewId = awaitQuery([[INSERT INTO player_business_service_reviews
		(order_id,business_id,customer_account_id,rating,body)
		SELECT o.id,o.business_id,o.customer_account_id,?,? FROM player_business_service_orders o
		JOIN player_businesses b ON b.id=o.business_id AND b.status='active'
		WHERE o.id=? AND o.customer_account_id=? AND o.status='completed'
		AND NOT EXISTS (SELECT 1 FROM player_business_members m WHERE m.business_id=o.business_id AND m.account_id=?)
		AND NOT EXISTS (SELECT 1 FROM player_business_service_reviews existing WHERE existing.order_id=o.id)]],
		rating, body, orderId, account.id, account.id)
	if result == false or not tonumber(reviewId) then
		notifyPlayer(player, "Nie moĹĽna dodaÄ‡ opinii. Zlecenie musi byÄ‡ opĹ‚acone i ocenione tylko raz.", "error") return
	end
	local statsResult = awaitQuery([[INSERT INTO player_business_review_stats (business_id,review_count,rating_total)
		SELECT business_id,1,rating FROM player_business_service_reviews WHERE id=?
		ON DUPLICATE KEY UPDATE review_count=review_count+1,rating_total=rating_total+VALUES(rating_total)]], reviewId)
	if statsResult == false then
		outputDebugString("[San Andreas RPG] Review zapisany, ale statystyka ocen firmy nie zostala zaktualizowana; naprawi ja synchronizacja przy starcie.", 2)
	end
	notifyPlayer(player, "Opinia zostaĹ‚a dodana do profilu firmy.", "success")
end

local function replyBusinessServiceReview(player, account, data)
	local reviewId = math.floor(tonumber(data.reviewId) or 0)
	local body = trimmed(data.body)
	if reviewId < 1 or #body < 3 or #body > 300 then
		notifyPlayer(player, "OdpowiedĹş musi mieÄ‡ od 3 do 300 znakĂłw.", "error") return
	end
	local result, affected = awaitQuery([[INSERT INTO player_business_service_review_replies
		(review_id,business_id,author_account_id,body)
		SELECT r.id,r.business_id,?,? FROM player_business_service_reviews r
		JOIN player_businesses b ON b.id=r.business_id AND b.status='active'
		JOIN player_business_members m ON m.business_id=b.id AND m.account_id=? AND m.member_role='owner'
		WHERE r.id=?
		ON DUPLICATE KEY UPDATE author_account_id=VALUES(author_account_id),body=VALUES(body)]],
		account.id, body, account.id, reviewId)
	if result ~= false and tonumber(affected or 0) < 1 then
		local verify = awaitQuery([[SELECT p.review_id FROM player_business_service_review_replies p
			JOIN player_business_members m ON m.business_id=p.business_id AND m.account_id=? AND m.member_role='owner'
			WHERE p.review_id=? LIMIT 1]], account.id, reviewId)
		if verify and verify[1] then affected = 1 end
	end
	if result == false or tonumber(affected or 0) < 1 then
		notifyPlayer(player, "Nie udaĹ‚o siÄ™ opublikowaÄ‡ odpowiedzi wĹ‚aĹ›ciciela.", "error") return
	end
	notifyPlayer(player, "OdpowiedĹş firmy zostaĹ‚a opublikowana.", "success")
end

local function businessAction(player, action, value)
	local account = getAccountForPlayer(player)
	if not account or businessBusy[player] then return end
	if action == "refreshBusinesses" then
		if checkRateLimit(player, "businessesRefresh", 1500) then sendBusinesses(player, tonumber(value)) end
		return
	end
	if action == "openBusinessStation" then
		if not checkRateLimit(player, "businessStationOpen", 800) then return end
		local station = getNearbyStation(player, value)
		if not station then notifyPlayer(player, "PodejdĹş do oznaczonej stacji firmy.", "error") return end
		sendBusinesses(player, station.id)
		return
	end
	if not checkRateLimit(player, "businessAction", action == "createPlayerBusiness" and 10000 or 1500) then return end
	local data = type(value) == "string" and fromJSON(value) or value
	if action == "transferBusinessFunds" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ operacji finansowej.", "error") return end
		businessBusy[player] = true
		async(function()
			transferBusinessFunds(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, tonumber(data.stationId)) end
		end)
		return
	end
	if action == "submitBusinessServiceReview" or action == "replyBusinessServiceReview" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ opinii.", "error") return end
		businessBusy[player] = true
		async(function()
			if action == "submitBusinessServiceReview" then submitBusinessServiceReview(player, account, data)
			else replyBusinessServiceReview(player, account, data) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player) end
		end)
		return
	end
	if action == "setBusinessFuelPrice" or action == "restockBusinessFuel" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ danych stacji.", "error") return end
		businessBusy[player] = true
		async(function()
			if action == "setBusinessFuelPrice" then setBusinessFuelPrice(player, account, data)
			else restockBusinessFuel(player, account, data) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, tonumber(data.stationId)) end
		end)
		return
	end
	if action == "saveBusinessServiceOffer" or action == "requestBusinessService"
		or action == "acceptBusinessServiceOrder" or action == "completeBusinessServiceOrder" or action == "cancelBusinessServiceOrder"
		or action == "submitBusinessServiceReview" or action == "replyBusinessServiceReview" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ danych usĹ‚ugi.", "error") return end
		businessBusy[player] = true
		async(function()
			if action == "saveBusinessServiceOffer" then saveBusinessServiceOffer(player, account, data)
			elseif action == "requestBusinessService" then requestBusinessService(player, account, data)
			elseif action == "acceptBusinessServiceOrder" then acceptBusinessServiceOrder(player, account, data)
			elseif action == "completeBusinessServiceOrder" then completeBusinessServiceOrder(player, account, data)
			else cancelBusinessServiceOrder(player, account, data) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, tonumber(data.stationId)) end
		end)
		return
	end
	if action == "createBusinessStation" then
		if type(data) ~= "table" then notifyPlayer(player, "Wybierz rodzaj stacji i podaj jej nazwÄ™.", "error") return end
		businessBusy[player] = true
		async(function()
			createBusinessStation(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player) end
		end)
		return
	end
	if action == "depositBusinessStock" or action == "withdrawBusinessStock" then
		if type(data) ~= "table" then businessBusy[player] = true data = { stationId = tonumber(value) } end
		businessBusy[player] = true
		async(function()
			businessInventoryTransfer(player, account, data, action == "depositBusinessStock" and "deposit" or "withdraw")
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "buyBusinessFarmMarketOffer" then
		if type(data) ~= "table" then notifyPlayer(player, "Wybierz ofertę rynku i ilość towaru.", "error") return end
		businessBusy[player] = true
		async(function()
			buyFarmMarketOfferForBusiness(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, tonumber(data.stationId)) end
		end)
		return
	end
	if action == "saveBusinessProduct" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ produktu.", "error") return end
		businessBusy[player] = true
		async(function()
			saveBusinessProduct(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "purchaseBusinessProduct" then
		if type(data) ~= "table" then return end
		businessBusy[player] = true
		async(function()
			purchaseBusinessProduct(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "createBusinessInvoice" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ faktury.", "error") return end
		businessBusy[player] = true
		async(function()
			createBusinessInvoice(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "createBusinessDocument" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ dokumentu.", "error") return end
		businessBusy[player] = true
		async(function()
			createBusinessDocument(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "createBusinessTransportOrder" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ zlecenia transportowego.", "error") return end
		businessBusy[player] = true
		async(function()
			createBusinessTransportOrder(player, account, data)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "pickupBusinessTransportOrder" or action == "deliverBusinessTransportOrder" or action == "cancelBusinessTransportOrder" then
		if type(data) ~= "table" then data = { id = tonumber(value) } end
		local orderId = math.floor(tonumber(data.id) or 0)
		if orderId <= 0 then return end
		businessBusy[player] = true
		async(function()
			if action == "pickupBusinessTransportOrder" then pickupBusinessTransportOrder(player, account, orderId, data.stationId)
			elseif action == "deliverBusinessTransportOrder" then deliverBusinessTransportOrder(player, account, orderId, data.stationId)
			else cancelBusinessTransportOrder(player, account, orderId) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, data.stationId) end
		end)
		return
	end
	if action == "assignBusinessVehicle" or action == "removeBusinessVehicle" then
		local vehicleId = tonumber(type(data) == "table" and data.id or data or value)
		if not vehicleId then notifyPlayer(player, "Wybierz pojazd firmowy.", "error") return end
		businessBusy[player] = true
		async(function()
			if action == "assignBusinessVehicle" then assignBusinessVehicle(player, account, vehicleId)
			else removeBusinessVehicle(player, account, vehicleId) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player) end
		end)
		return
	end
	if action == "createPlayerBusiness" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ formularza firmy.", "error") return end
		local name, description, kind = trimmed(data.name), trimmed(data.description), tostring(data.type or "other")
		if #name < 4 or #name > 48 or #description < 20 or #description > 400 or not businessTypes[kind]
			or name:find("[%c<>]") then
			notifyPlayer(player, "SprawdĹş nazwÄ™ firmy i opis (20â€“400 znakĂłw).", "error") return
		end
		businessBusy[player] = true
		async(function()
			local membership = awaitQuery("SELECT business_id FROM player_business_members WHERE account_id=? LIMIT 1", account.id)
			local owned = awaitQuery("SELECT id FROM player_businesses WHERE owner_account_id=? AND status='active' LIMIT 1", account.id)
			if not isElement(player) then businessBusy[player] = nil return end
			if (membership and membership[1]) or (owned and owned[1]) then
				businessBusy[player] = nil notifyPlayer(player, "MoĹĽesz naleĹĽeÄ‡ tylko do jednej aktywnej firmy.", "error") return
			end
			local inserted, _, businessId = awaitQuery([[INSERT INTO player_businesses
				(owner_account_id,name,business_type,description) VALUES (?,?,?,?)]], account.id, name, kind, description)
			if inserted == false or not tonumber(businessId) then
				businessBusy[player] = nil notifyPlayer(player, "Nie udaĹ‚o siÄ™ utworzyÄ‡ firmy. SprawdĹş, czy nazwa jest wolna.", "error") return
			end
			local memberResult = awaitQuery("INSERT INTO player_business_members (business_id,account_id,member_role) VALUES (?,?, 'owner')", businessId, account.id)
			if memberResult == false then
				businessBusy[player] = nil
				awaitQuery("DELETE FROM player_businesses WHERE id=? AND owner_account_id=?", businessId, account.id)
				notifyPlayer(player, "Nie udaĹ‚o siÄ™ przypisaÄ‡ wĹ‚aĹ›ciciela firmy.", "error") return
			end
			local financeResult = awaitQuery("INSERT INTO player_business_finances (business_id) VALUES (?)", businessId)
			if financeResult == false then
				businessBusy[player] = nil
				awaitQuery("DELETE FROM player_businesses WHERE id=? AND owner_account_id=?", businessId, account.id)
				notifyPlayer(player, "Nie udaĹ‚o siÄ™ utworzyÄ‡ konta firmowego.", "error") return
			end
			businessBusy[player] = nil
			notifyPlayer(player, "Firma zostaĹ‚a dodana do katalogu.", "success")
			sendBusinesses(player)
		end)
		return
	end
	if action == "saveBusinessEmploymentContract" or action == "clockInBusinessShift" or action == "clockOutBusinessShift" then
		if type(data) ~= "table" then notifyPlayer(player, "Nie udaĹ‚o siÄ™ odczytaÄ‡ danych operacji.", "error") return end
		businessBusy[player] = true
		async(function()
			if action == "saveBusinessEmploymentContract" then saveBusinessEmploymentContract(player, account, data)
			else handleBusinessShift(player, account, action, data) end
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player, tonumber(data.stationId)) end
		end)
		return
	end
	if action == "payBusinessPayroll" then
		local payrollId = math.floor(tonumber(type(data) == "table" and data.id or data) or 0)
		if payrollId < 1 then return end
		businessBusy[player] = true
		async(function()
			payBusinessPayroll(player, account, payrollId)
			businessBusy[player] = nil
			if isElement(player) then sendBusinesses(player) end
		end)
		return
	end
	if type(data) ~= "table" then data = { id = tonumber(value) } end
	local targetId = math.floor(tonumber(data.id) or 0)
	if targetId <= 0 then return end
	businessBusy[player] = true
	async(function()
		if action == "applyPlayerBusiness" then
			local message = trimmed(data.message)
			if #message < 10 or #message > 400 then businessBusy[player] = nil notifyPlayer(player, "Napisz podanie liczÄ…ce od 10 do 400 znakĂłw.", "error") return end
			local businessRows = awaitQuery("SELECT id FROM player_businesses WHERE id=? AND status='active' LIMIT 1", targetId)
			local memberRows = awaitQuery("SELECT business_id FROM player_business_members WHERE account_id=? LIMIT 1", account.id)
			local pendingRows = awaitQuery("SELECT id FROM player_business_applications WHERE business_id=? AND applicant_account_id=? AND status='pending' LIMIT 1", targetId, account.id)
			if not isElement(player) then businessBusy[player] = nil return end
			if not businessRows or not businessRows[1] or (memberRows and memberRows[1]) or (pendingRows and pendingRows[1]) then
				businessBusy[player] = nil notifyPlayer(player, "Nie moĹĽna zĹ‚oĹĽyÄ‡ tego podania. SprawdĹş status firmy i swoje zapisy.", "error") return
			end
			local result = awaitQuery("INSERT INTO player_business_applications (business_id,applicant_account_id,message) VALUES (?,?,?)", targetId, account.id, message)
			businessBusy[player] = nil
			if result == false then notifyPlayer(player, "Nie udaĹ‚o siÄ™ wysĹ‚aÄ‡ podania.", "error") else notifyPlayer(player, "Podanie wysĹ‚ane do wĹ‚aĹ›ciciela firmy.", "success") end
		elseif action == "reviewPlayerBusinessApplication" then
			local decision = data.decision == "accept" and "accepted" or data.decision == "reject" and "rejected" or false
			if not decision then businessBusy[player] = nil return end
			local rows = awaitQuery([[SELECT a.id, a.business_id, a.applicant_account_id FROM player_business_applications a
				JOIN player_businesses b ON b.id=a.business_id WHERE a.id=? AND b.owner_account_id=?
				AND b.status='active' AND a.status='pending' LIMIT 1]], targetId, account.id)
			local application = rows and rows[1]
			if not isElement(player) then businessBusy[player] = nil return end
			if not application then businessBusy[player] = nil notifyPlayer(player, "To podanie nie jest juĹĽ dostÄ™pne.", "error") return end
			if decision == "accepted" then
				local membership = awaitQuery("SELECT business_id FROM player_business_members WHERE account_id=? LIMIT 1", application.applicant_account_id)
				local staff = awaitQuery("SELECT COUNT(*) AS total FROM player_business_members WHERE business_id=?", application.business_id)
				if membership and membership[1] then
					businessBusy[player] = nil notifyPlayer(player, "Kandydat naleĹĽy juĹĽ do innej firmy.", "error") return
				end
				if tonumber(staff and staff[1] and staff[1].total or 0) >= 30 then
					businessBusy[player] = nil notifyPlayer(player, "Firma osiÄ…gnÄ™Ĺ‚a limit 30 czĹ‚onkĂłw.", "error") return
				end
				local joined = awaitQuery("INSERT INTO player_business_members (business_id,account_id,member_role) VALUES (?,?, 'employee')", application.business_id, application.applicant_account_id)
				if joined == false then businessBusy[player] = nil notifyPlayer(player, "Nie udaĹ‚o siÄ™ przyjÄ…Ä‡ kandydata.", "error") return end
			end
			awaitQuery("UPDATE player_business_applications SET status=?,reviewed_by=?,reviewed_at=CURRENT_TIMESTAMP WHERE id=? AND status='pending'", decision, account.id, targetId)
			businessBusy[player] = nil
			notifyPlayer(player, decision == "accepted" and "Kandydat doĹ‚Ä…czyĹ‚ do firmy." or "Podanie zostaĹ‚o odrzucone.", "success")
			local applicant = getOnlinePlayerByAccountId(application.applicant_account_id)
			if applicant then
				notifyPlayer(applicant, decision == "accepted" and "PrzyjÄ™to CiÄ™ do firmy." or "Twoje podanie do firmy zostaĹ‚o odrzucone.", decision == "accepted" and "success" or "info")
				sendBusinesses(applicant)
			end
		elseif action == "leavePlayerBusiness" then
			local rows = awaitQuery([[SELECT m.member_role,b.status FROM player_business_members m
				JOIN player_businesses b ON b.id=m.business_id WHERE m.business_id=? AND m.account_id=? LIMIT 1]], targetId, account.id)
			local membership = rows and rows[1]
			if not membership or membership.member_role == "owner" and membership.status == "active" then
				businessBusy[player] = nil notifyPlayer(player, "WĹ‚aĹ›ciciel musi zamknÄ…Ä‡ firmÄ™ przed odejĹ›ciem.", "error") return
			end
			local activeDelivery = awaitQuery([[SELECT id FROM player_business_transport_orders WHERE accepted_by=? AND status='in_transit'
				UNION ALL SELECT id FROM player_business_service_orders WHERE assigned_account_id=? AND status='in_progress' LIMIT 1]], account.id, account.id)
			if activeDelivery and activeDelivery[1] then
				businessBusy[player] = nil notifyPlayer(player, "Najpierw dokoĹ„cz dostawÄ™ lub zlecenie usĹ‚ugi.", "error") return
			end
			local unsettled = awaitQuery([[SELECT id FROM player_business_shifts WHERE business_id=? AND account_id=? AND status='open'
				UNION ALL SELECT id FROM player_business_payroll_transactions WHERE business_id=? AND account_id=? AND status='pending' LIMIT 1]],
				targetId, account.id, targetId, account.id)
			if unsettled and unsettled[1] then
				businessBusy[player] = nil notifyPlayer(player, "ZakoĹ„cz zmianÄ™ i odbierz wypĹ‚atÄ™ przed odejĹ›ciem z firmy.", "error") return
			end
			awaitQuery("DELETE FROM player_business_members WHERE business_id=? AND account_id=? AND member_role='employee'", targetId, account.id)
			awaitQuery("UPDATE player_business_applications SET status='withdrawn',reviewed_at=CURRENT_TIMESTAMP WHERE business_id=? AND applicant_account_id=? AND status='pending'", targetId, account.id)
			businessBusy[player] = nil
			notifyPlayer(player, "OpuĹ›ciĹ‚eĹ› firmÄ™.", "success")
		elseif action == "closePlayerBusiness" then
			local activeOrders = awaitQuery([[SELECT
				(SELECT COUNT(*) FROM player_business_transport_orders WHERE business_id=? AND status IN ('open','in_transit')) +
				(SELECT COUNT(*) FROM player_business_service_orders WHERE business_id=? AND status IN ('requested','in_progress')) AS total]], targetId, targetId)
			local activeOrderCount = tonumber(activeOrders and activeOrders[1] and activeOrders[1].total or 0)
			local fleetRows = awaitQuery("SELECT COUNT(*) AS total FROM player_business_vehicles WHERE business_id=?", targetId)
			local unsettledRows = awaitQuery([[SELECT id FROM player_business_shifts WHERE business_id=? AND status='open'
				UNION ALL SELECT id FROM player_business_payroll_transactions WHERE business_id=? AND status='pending' LIMIT 1]], targetId, targetId)
			if activeOrders == false or fleetRows == false or unsettledRows == false then
				notifyPlayer(player, "Nie moĹĽna teraz sprawdziÄ‡ aktywnoĹ›ci firmy. SprĂłbuj ponownie.", "error")
			elseif unsettledRows and unsettledRows[1] then
				notifyPlayer(player, "Najpierw zakoĹ„cz zmiany i rozlicz oczekujÄ…ce wypĹ‚aty.", "error")
			elseif activeOrderCount > 0 then
				notifyPlayer(player, "Najpierw zakoĹ„cz lub anuluj aktywne zlecenia firmy.", "error")
			elseif tonumber(fleetRows and fleetRows[1] and fleetRows[1].total or 0) > 0 then
				notifyPlayer(player, "Najpierw usuĹ„ wszystkie pojazdy z floty firmy przy garaĹĽu.", "error")
			else
				local result, affected = awaitQuery("UPDATE player_businesses SET status='closed' WHERE id=? AND owner_account_id=? AND status='active'", targetId, account.id)
				if result ~= false and tonumber(affected or 0) == 1 then
					destroyBusinessStations(targetId)
					awaitQuery("DELETE FROM player_business_members WHERE business_id=? AND account_id=? AND member_role='owner'", targetId, account.id)
					awaitQuery("UPDATE player_business_applications SET status='withdrawn',reviewed_by=?,reviewed_at=CURRENT_TIMESTAMP WHERE business_id=? AND status='pending'", account.id, targetId)
					notifyPlayer(player, "Firma zostaĹ‚a zamkniÄ™ta.", "success")
				else
					notifyPlayer(player, "Nie moĹĽna zamknÄ…Ä‡ tej firmy.", "error")
				end
			end
		elseif action == "payBusinessInvoice" then
			payBusinessInvoice(player, account, targetId)
		elseif action == "cancelBusinessInvoice" then
			cancelBusinessInvoice(player, account, targetId)
		elseif action == "signBusinessDocument" then
			respondBusinessDocument(player, account, targetId, "sign")
		elseif action == "rejectBusinessDocument" then
			respondBusinessDocument(player, account, targetId, "reject")
		elseif action == "voidBusinessDocument" then
			voidBusinessDocument(player, account, targetId)
		end
		businessBusy[player] = nil
		if isElement(player) then sendBusinesses(player) end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshBusinesses" or action == "createPlayerBusiness" or action == "applyPlayerBusiness"
		or action == "reviewPlayerBusinessApplication" or action == "leavePlayerBusiness" or action == "closePlayerBusiness"
		or action == "createBusinessStation" or action == "depositBusinessStock" or action == "withdrawBusinessStock"
		or action == "saveBusinessProduct" or action == "purchaseBusinessProduct" or action == "createBusinessInvoice"
		or action == "payBusinessInvoice" or action == "cancelBusinessInvoice" or action == "openBusinessStation"
		or action == "assignBusinessVehicle" or action == "removeBusinessVehicle" or action == "createBusinessDocument"
		or action == "createBusinessTransportOrder" or action == "pickupBusinessTransportOrder"
		or action == "deliverBusinessTransportOrder" or action == "cancelBusinessTransportOrder"
		or action == "signBusinessDocument" or action == "rejectBusinessDocument" or action == "voidBusinessDocument"
		or action == "setBusinessFuelPrice" or action == "restockBusinessFuel"
		or action == "buyBusinessFarmMarketOffer"
		or action == "transferBusinessFunds" or action == "saveBusinessServiceOffer" or action == "requestBusinessService"
		or action == "acceptBusinessServiceOrder" or action == "completeBusinessServiceOrder" or action == "cancelBusinessServiceOrder" then
		businessAction(player, action, value)
	elseif action == "saveBusinessEmploymentContract" or action == "clockInBusinessShift" or action == "clockOutBusinessShift"
		or action == "payBusinessPayroll" then
		businessAction(player, action, value)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	local player, account = source, getAccountForPlayer(source)
	businessBusy[player] = nil
	if account then
		async(function()
			local activeServices = awaitQuery([[SELECT id,business_id,location_id,customer_account_id FROM player_business_service_orders
				WHERE assigned_account_id=? AND status='in_progress' LIMIT 20]], account.id)
			local _, reopened = awaitQuery([[UPDATE player_business_service_orders SET status='requested',assigned_account_id=NULL,started_at=NULL
				WHERE assigned_account_id=? AND status='in_progress']], account.id)
			if tonumber(reopened or 0) > 0 then
				for _, order in ipairs(activeServices or {}) do
					addBusinessServiceOrderEvent(order.id, order.business_id, nil, "reopened", "Assigned employee disconnected")
					local customer = getOnlinePlayerByAccountId(order.customer_account_id)
					if customer then
						notifyPlayer(customer, "Pracownik rozĹ‚Ä…czyĹ‚ siÄ™. Twoje zlecenie wrĂłciĹ‚o do kolejki firmy.", "info")
						sendBusinesses(customer, order.location_id)
					end
				end
			end
			local result = awaitQuery([[UPDATE player_business_shifts SET status='closed',active_account_id=NULL,ended_at=NOW(),
				seconds_worked=LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
					(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id)),
				gross_pay_cents=FLOOR(LEAST(TIMESTAMPDIFF(SECOND,started_at,NOW()),43200,
					(SELECT COALESCE(SUM(CASE t.task_type
				WHEN 'service_order' THEN 600
				WHEN 'transport_delivery' THEN 900
				WHEN 'shop_sale' THEN 60
				WHEN 'fuel_sale' THEN 60
				WHEN 'farm_purchase' THEN 120
				ELSE 0 END),0) FROM player_business_shift_tasks t WHERE t.shift_id=player_business_shifts.id))*hourly_wage_cents/3600*]] .. businessServiceSkillMultiplierSql .. [[)
				WHERE account_id=? AND status='open']], account.id)
			if result ~= false then
				awaitQuery([[INSERT IGNORE INTO player_business_payroll_transactions (shift_id,business_id,account_id,amount_cents,status)
					SELECT id,business_id,account_id,gross_pay_cents,'pending' FROM player_business_shifts
					WHERE account_id=? AND status='closed' AND gross_pay_cents>0 AND ended_at>=NOW()-INTERVAL 1 MINUTE]], account.id)
			end
		end)
	end
end)
