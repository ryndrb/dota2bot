local X = {}
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local bot = GetBot()

local minute = 0
local second = 0

local bBottle = false

local nRuneList = {
	RUNE_BOUNTY_1,
	RUNE_BOUNTY_2,
	RUNE_POWERUP_1,
	RUNE_POWERUP_2,
}

local botHP, botMP, botPos, botActiveMode, botActiveModeDesire, botAssignedLane
local nAllyHeroes, nEnemyHeroes

local WRLocationRadiant = Vector(-8082.532227,   753.486938, 0.000000)
local WRLocationDire 	= Vector( 8176.761719, -1160.568237, 0.000000)

local nShrineOfWisdomTime = 0
local nShrineOfWisdomTeam = TEAM_RADIANT

function GetDesire()
	local desire = GetDesireRaw()
	local activeMode = bot:GetActiveMode()
	local activeModeDesire = bot:GetActiveModeDesire()
	if  activeMode ~= BOT_MODE_RUNE
	and activeModeDesire > 0
    and desire > 0
    and math.abs(desire - activeModeDesire) < 0.000001
	then
		desire = desire - 0.05
	end
	return desire
end

function GetDesireRaw()
	X.InitRune()

	minute = math.floor(DotaTime() / 60)
	second = DotaTime() % 60

	if (DotaTime() > 2 * 60 and DotaTime() < 6 * 60 and GetUnitToLocationDistance(bot, GetRuneSpawnLocation(RUNE_POWERUP_2)) < 150) then
		return BOT_MODE_DESIRE_NONE
	end

	if bot.rune and bot.rune.location and GetUnitToLocationDistance(bot, bot.rune.location) > 1200 and #J.GetEnemiesAroundAncient(2800) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

	bBottle = bot:FindItemSlot('item_bottle') >= 0
	botHP = J.GetHP(bot)
	botMP = J.GetMP(bot)
	botPos = J.GetPosition(bot)
	botActiveMode = bot:GetActiveMode()
	botActiveModeDesire = bot:GetActiveModeDesire()
	botAssignedLane = bot:GetAssignedLane()
	local botVisionRangeCurrent = bot:GetCurrentVisionRange()
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	local hAncient = GetAncient(GetTeam())

    if bot:IsInvulnerable() and botHP > 0.9 and bot:DistanceFromFountain() < 500 then
        return BOT_MODE_DESIRE_ABSOLUTE
    end

	-- Wisdom Rune
	if bot:GetLevel() < 30 then
		nShrineOfWisdomTime = X.GetCurrentWisdomTime()

		X.UpdateWisdom()

		if  DotaTime() >= 7 * 60
		and not J.IsMeepoClone(bot)
		and not bot:HasModifier('modifier_arc_warden_tempest_double')
		and bot.rune
		and bot.rune.wisdom
		and bot.rune.wisdom[nShrineOfWisdomTime]
		then
			local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]

			if DotaTime() < wisdom.time + 3.5 then
				if not bot:WasRecentlyDamagedByAnyHero(3.0) then
					return BOT_MODE_DESIRE_ABSOLUTE
				end
			end

			local nEnemyTowers = bot:GetNearbyTowers(700, true)
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
			if (#nEnemyTowers > 0 and bot:WasRecentlyDamagedByTower(1.0) and J.GetHP(bot) < 0.3)
			or (#nInRangeEnemy > 0 and not J.IsRealInvisible(bot))
			then
				return 0
			end

			nShrineOfWisdomTeam = X.GetShrineOfWisdomTeam()

			if nShrineOfWisdomTeam then
				local bChecked  = wisdom.spot[nShrineOfWisdomTeam].status
				local vLocation = wisdom.spot[nShrineOfWisdomTeam].location
				if bChecked == false then
					if bot == X.GetWisdomAlly(vLocation) then
						return X.GetWisdomDesire(vLocation)
					end
				end
			end
		end
	end

	if (DotaTime() > -10 and bot:GetCurrentActionType() == BOT_ACTION_TYPE_IDLE and X.IsNearAvailableRune(bot, 350)) then
		return BOT_MODE_DESIRE_NONE
	end

	if bot.rune and bot.rune.normal then
		local nProximityRadius = 1600
		local nInRangeEnemy = J.GetEnemiesNearLoc(hAncient:GetLocation(), 3000)
		if not J.IsEarlyGame() and #nInRangeEnemy > 0 then nProximityRadius = nProximityRadius / 2 end

		local rune = bot.rune.normal

		rune.location, rune.distance = X.GetBestRune()

		if DotaTime() < 0 and not bot:WasRecentlyDamagedByAnyHero(10.0) then
			if #nEnemyHeroes <= 1 then
				return BOT_MODE_DESIRE_MODERATE
			end
		end

		if  rune.location ~= -1 then
			rune.type = GetRuneType(rune.location) -- bugged; some types are returning -1; can't personalize
			rune.status = GetRuneStatus(rune.location)

			local vRuneLocation = GetRuneSpawnLocation(rune.location)
			local fTimeToReach = rune.distance / bot:GetCurrentMovementSpeed()

			if rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2 then
				if rune.status == RUNE_STATUS_AVAILABLE then
					if rune.distance < botVisionRangeCurrent * 1.25 and #nEnemyHeroes == 0 then
						return BOT_MODE_DESIRE_ABSOLUTE * 1.1
					end

					if rune.distance < nProximityRadius * 1.5 then
						return BOT_MODE_DESIRE_VERYHIGH
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN then
					if rune.distance < nProximityRadius then
						return X.GetScaledDesire(
									BOT_MODE_DESIRE_MODERATE,
									BOT_MODE_DESIRE_VERYHIGH,
									rune.distance,
									nProximityRadius,
									botVisionRangeCurrent / 2
								)
					end
				end
			else
				if botAssignedLane == LANE_MID and DotaTime() > 10 and DotaTime() < 5.5 * 60 and rune.distance > 700 then
					if not bBottle then return BOT_MODE_DESIRE_NONE end
				end

				if rune.status == RUNE_STATUS_AVAILABLE then
					if rune.distance < botVisionRangeCurrent * 1.5 and #nEnemyHeroes == 0 then
						return BOT_MODE_DESIRE_ABSOLUTE * 1.1
					end

					if bBottle or (not J.IsEarlyGame() and botPos <= 3) then
						if rune.distance < nProximityRadius * 2 then
							return BOT_MODE_DESIRE_VERYHIGH
						end
					else
						if botVisionRangeCurrent * 1.5 then
							return BOT_MODE_DESIRE_VERYHIGH
						end
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and DotaTime() > 113 then
					local distThres = (DotaTime() < 6 * 60) and 1600 or 2800
					if rune.distance < distThres then
						return X.GetScaledDesire(
									BOT_MODE_DESIRE_MODERATE,
									BOT_MODE_DESIRE_VERYHIGH,
									rune.distance,
									distThres,
									botVisionRangeCurrent / 2
								)
					end
				elseif rune.status == RUNE_STATUS_MISSING and X.IsTeamMustSaveRune(rune.location) and DotaTime() > 60 and (minute % 2 == 1 and second > 50) then
					local distThres = nProximityRadius + 400
					if rune.distance < distThres then
						return X.GetScaledDesire(
									BOT_MODE_DESIRE_MODERATE,
									BOT_MODE_DESIRE_VERYHIGH,
									rune.distance,
									distThres,
									botVisionRangeCurrent / 2
								)
					end
				end
			end
		end
	end

	return BOT_MODE_DESIRE_NONE
end

local Bottle = nil
function OnStart()
	local nSlot = bot:FindItemSlot('item_bottle')
	if bot:GetItemSlotType(nSlot) == ITEM_SLOT_TYPE_MAIN then
		Bottle = bot:GetItemInSlot(nSlot)
	end
end

function OnEnd()
	Bottle = nil
end

local fNextMovementTime = -math.huge
function Think()
	if bot:IsInvulnerable() and bot:DistanceFromFountain() < 500 then
		bot:Action_MoveToLocation(bot:GetLocation() + RandomVector(500))
		return
	end

	if J.CanNotUseAction(bot) then
		return
	end

	-- Wisdom Rune
	if nShrineOfWisdomTeam and DotaTime() >= 7 * 60 then
		local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]

		if wisdom then
			local vLocation = wisdom.spot[nShrineOfWisdomTeam].location + RandomVector(200)
			local nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 1600)

			if wisdom.spot[nShrineOfWisdomTeam].status == false then
				for _, enemyHero in pairs(nInRangeEnemy) do
					if J.IsValidHero(enemyHero)
					and (  (not enemyHero:IsBot())
						or (GetUnitToLocationDistance(enemyHero, vLocation) + 400 < GetUnitToLocationDistance(bot, vLocation)))
					then
						wisdom.spot[nShrineOfWisdomTeam].status = true
					end
				end

				if GetUnitToLocationDistance(bot, vLocation) < 250 then
					if  wisdom.spot[nShrineOfWisdomTeam].status == false then
						wisdom.time = DotaTime()
					end

					wisdom.spot[nShrineOfWisdomTeam].status = true
				end

				bot.rune.location = vLocation
				bot:Action_MoveDirectly(vLocation)
				return
			else
				--
				nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 300)
				if GetUnitToLocationDistance(bot, vLocation) < 300 and #nInRangeEnemy > 0 then
					wisdom.spot[nShrineOfWisdomTeam].status = false
					wisdom.time = DotaTime()
				end
			end

			if DotaTime() < wisdom.time + 3.5 then
				local botLocation, botAttackRange = bot:GetLocation(), bot:GetAttackRange()
				local nLocationAoE_Heroes = bot:FindAoELocation(true, true, botLocation, 0, botAttackRange, 0, 0)
				local nLocationAoE_Creeps = bot:FindAoELocation(true, false, botLocation, 0, botAttackRange, 0, 0)
				if nLocationAoE_Heroes.count > 0 or nLocationAoE_Creeps.count > 0 then
					if bot:GetAnimActivity() ~= ACTIVITY_IDLE then
						return
					end
					bot:Action_AttackMove(vLocation)
					return
				end

				bot:Action_ClearActions(false)
				return
			end
		end
	end

	if DotaTime() < 0 then
		if J.IsModeTurbo() and DotaTime() < -50 then
			return
		end

		local vLocation = nil

		if DotaTime() < -10 then
			vLocation = X.GetGoOutLocation()
			if GetUnitToLocationDistance(bot, vLocation) > 300 then
				bot:Action_MoveToLocation(vLocation)
				return
			else
				if DotaTime() >= fNextMovementTime then
					bot:Action_MoveToLocation(vLocation + RandomVector(150))
					fNextMovementTime = DotaTime() + RandomFloat(1, 3)
					return
				end
			end

			return
		end

        if GetTeam() == TEAM_RADIANT then
			vLocation = botAssignedLane == LANE_BOT and GetRuneSpawnLocation(RUNE_BOUNTY_2) or GetRuneSpawnLocation(RUNE_POWERUP_1)
		else
			vLocation = botAssignedLane == LANE_TOP and GetRuneSpawnLocation(RUNE_BOUNTY_1) or GetRuneSpawnLocation(RUNE_POWERUP_2)
		end

		if vLocation then
			bot:Action_MoveToLocation(vLocation + RandomVector(50))
			return
		end
	end

	if bot.rune and bot.rune.normal then
		local rune = bot.rune.normal
		local vRuneLocation = GetRuneSpawnLocation(rune.location)

		if rune.status == RUNE_STATUS_AVAILABLE then
			if Bottle and J.CanCastAbility(Bottle) and rune.distance < 1200 and not J.IsMeepoClone(bot) then
				local nCharges = Bottle:GetCurrentCharges()
				if nCharges > 0 and (botHP ~= 1 or botMP ~= 1) then
					bot:Action_UseAbility(Bottle)
					return
				end
			end

			bot.rune.location = vRuneLocation

			if GetUnitToLocationDistance(bot, vRuneLocation) > 140 then
				bot:Action_MoveToLocation(vRuneLocation)
				return
			end

			bot:Action_PickUpRune(rune.location)
			return
		else
			bot.rune.location = vRuneLocation
			if DotaTime() >= fNextMovementTime then
				bot:Action_MoveToLocation(J.GetRandomLocationWithinDist(vRuneLocation, 80, 200))
				fNextMovementTime = DotaTime() + RandomFloat(1, 3)
				return
			end
		end
	end
end

function X.InitRune()
	if  bot.rune == nil then
		bot.rune = {
			normal = {
				time = 0,
				type = nil,
				location = nil,
				distance = 0,
				status = RUNE_STATUS_MISSING,
			},
			wisdom = {},
			location = nil,
		}
	elseif bot.rune.wisdom == nil then
		bot.rune.wisdom = {}
	end
end

function X.IsSuitableToPickRune()
    if X.IsNearRune(bot, 550) then return true end

	local vRuneLocation = GetRuneSpawnLocation(bot.rune.normal.location)
	local nInRangeAlly = J.GetAlliesNearLoc(vRuneLocation, 1200)
	local nInRangeEnemy = J.GetEnemiesNearLoc(vRuneLocation, 1200)

	if (J.IsRetreating(bot) and botActiveModeDesire > BOT_MODE_DESIRE_HIGH)
    or (#nEnemyHeroes >= 1 and #J.GetHeroesTargetingUnit(nEnemyHeroes, bot) > 0)
    or (bot:WasRecentlyDamagedByAnyHero(5.0) and J.IsRetreating(bot))
    or (GetUnitToUnitDistance(bot, GetAncient(GetTeam())) < 2500 and DotaTime() > 0)
    or GetUnitToUnitDistance(bot, GetAncient(GetOpposingTeam())) < 4000
    or bot:HasModifier('modifier_item_shadow_amulet_fade')
	then
		return false
	end

	return true
end

function X.IsNearRune(hUnit, nRadius)
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)
		if GetUnitToLocationDistance(hUnit, vRuneLocation) <= nRadius then
			return true
		end
	end

	return false
end

function X.IsUnitAroundLocation(vLoc, nRadius)
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and J.GetDistance(vLoc, dInfo.location) <= nRadius and dInfo.time_since_seen < 1.0 then
					return true
				end
			end
		end
	end
	return false
end

function X.GetBestRune()
    local targetRune = -1
	local targetRuneDistance = math.huge
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)

		if  X.IsTheClosestAlly(bot, rune)
        and not X.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and not X.IsMissing(rune)
		and not X.IsEnemyPickRune(rune)
        then
			if (rune == RUNE_BOUNTY_1 or rune == RUNE_BOUNTY_2)
			or (J.IsCore(bot) or not J.IsThereCoreNearby(1200))
			then
				local dist = GetUnitToLocationDistance(bot, vRuneLocation)
				if (rune == RUNE_BOUNTY_1 or rune == RUNE_BOUNTY_2) then
					dist = dist + 500
				end

				if dist < targetRuneDistance then
					targetRune = rune
					targetRuneDistance = dist
				end
			end
        end
	end

	return targetRune, targetRuneDistance
end

function X.IsTherePosition(nPos, nRuneLoc, nRadius)
	local vRuneLocation = GetRuneSpawnLocation(nRuneLoc)
	for i = 1, 5 do
        local member = GetTeamMember(i)
        if J.IsValidHero(member) and J.GetPosition(member) == nPos and bot ~= member then
			local dist1 = GetUnitToLocationDistance(bot, vRuneLocation)
			local dist2 = GetUnitToLocationDistance(member, vRuneLocation)
            if dist1 <= nRadius and dist2 <= nRadius then
				return true
			end
        end
    end

	return false
end

-- When using Danger Ping ('X' in map)
local pingTimeDelta = 15
function X.IsPingedByHumanPlayer(vLocation, nRadius)
    for i = 1, 5 do
        local member = GetTeamMember(i)
        if  J.IsValidHero(member)
		and not member:IsBot()
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		then
            local ping = member:GetMostRecentPing()
            if ping then
                if  not ping.normal_ping
                and J.GetDistance(ping.location, vLocation) <= 800
                and GameTime() - ping.time < pingTimeDelta
                then
                    return true
                end
            end
        end
    end

	return false
end

function X.IsPowerRune(nRuneLoc)
    local nRuneType = GetRuneType(nRuneLoc)

    if nRuneType == RUNE_DOUBLEDAMAGE
    or nRuneType == RUNE_HASTE
    or nRuneType == RUNE_ILLUSION
    or nRuneType == RUNE_INVISIBILITY
    or nRuneType == RUNE_REGENERATION
    or nRuneType == RUNE_ARCANE
	or nRuneType == RUNE_SHIELD
    then
        return true
    end

	return false
end

function X.IsMissing(nRune)
	if second < 52 and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end

    return false
end

function X.IsEnemyPickRune(nRune)
	local vRuneLocation = GetRuneSpawnLocation(nRune)

	for _, enemy in pairs(nEnemyHeroes) do
        if  J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and not enemy:HasModifier('modifier_teleporting')
        then
			local nInRangeAlly = J.GetAlliesNearLoc(vRuneLocation, 800)
			local nInRangeEnemy = J.GetEnemiesNearLoc(vRuneLocation, 800)
			local enemyDist = GetUnitToLocationDistance(enemy, vRuneLocation)
			if enemyDist <= 1000 and enemyDist < GetUnitToLocationDistance(bot, vRuneLocation) and #nInRangeEnemy >= #nInRangeAlly then
				return true
			end
        end
	end

	return false
end

function X.IsTheClosestAlly(hUnit, nRune)
	local vLocation = GetRuneSpawnLocation(nRune)

	local targetAlly = hUnit
	local targetAllyDistance = GetUnitToLocationDistance(hUnit, vLocation)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) then
			local memberDistance = GetUnitToLocationDistance(member, vLocation)

			if nRune == RUNE_BOUNTY_1 or nRune == RUNE_BOUNTY_2 then
				if J.IsCore(member) then
					memberDistance = memberDistance * 1.5
				end
			else
				if J.IsCore(member) then
					memberDistance = memberDistance * 0.7
				end
			end

			if memberDistance < targetAllyDistance then
				targetAlly = member
				targetAllyDistance = memberDistance
			end
		end
	end

	return targetAlly == hUnit
end

function X.IsThereAllyWithBottle(vLocation, nRadius)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if  J.IsValidHero(member)
		and member ~= bot
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		and member:FindItemSlot('item_bottle') >= 0
		then
			return true
		end
	end

	return false
end

function X.GetScaledDesire(fBase, fMax, nCurrDist, nMaxDist, nMinDist)
    return fBase + math.floor(RemapValClamped(nCurrDist, nMaxDist, nMinDist, 0, fMax - fBase) * 40) / 40
end

local vLocation = nil
function X.GetGoOutLocation()
	if vLocation then return vLocation end

	if GetTeam() == TEAM_RADIANT then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(526.370239, -3893.405762, 256.000000), Vector(1999.415894, -4838.790039, 256.000000) }
			vLocation = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(-3456.702637, 649.725403, 256.000000), Vector(-1945.830322, 60.404663, 128.000000) }
			vLocation = locs[RandomInt(1, #locs)]
		end
	elseif GetTeam() == TEAM_DIRE then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(-1051.021973, 3384.059082, 256.000000), Vector(-2415.422119, 4641.448242, 256.000000) }
			vLocation = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(2734.819580, -1155.105225, 256.000000), Vector(1142.979614, -337.891663, 128.000000) }
			vLocation = locs[RandomInt(1, #locs)]
		end
	end

	return vLocation
end

function X.IsTeamMustSaveRune(nRune)
	if GetTeam() == TEAM_DIRE then
		return nRune == RUNE_POWERUP_2
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_1)
	else
		return nRune == RUNE_POWERUP_1
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_2)
	end
end

function X.IsNearAvailableRune(hUnit, nRadius)
	for _, rune in pairs(nRuneList) do
		if GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE and GetUnitToLocationDistance(hUnit, GetRuneSpawnLocation(rune)) <= nRadius then
			return true
		end
	end

	return false
end

-- Wisdom
function X.UpdateWisdom()
	-- todo: see if a human has been at a spot within time, so don't go there and waste time
	if nShrineOfWisdomTime >= 7 and nShrineOfWisdomTime % 7 == 0 and bot.rune then
		for i = 1, 5 do
			local member = GetTeamMember(i)
			-- init
			if member and member == bot then
				if  bot.rune.wisdom[nShrineOfWisdomTime] == nil then
					bot.rune.wisdom[nShrineOfWisdomTime] = {
						spot = {
							[TEAM_RADIANT] = { status = false, location = WRLocationRadiant },
							[TEAM_DIRE] = { status = false, location = WRLocationDire },
						},
						time = 0,
					}
				end

				if member.rune then member.rune.wisdom = bot.rune.wisdom end
			end

			-- update
			if  member
			and member.rune
			and member.rune.wisdom
			and member.rune.wisdom[nShrineOfWisdomTime]
			and bot.rune
			and bot.rune.wisdom
			and bot.rune.wisdom[nShrineOfWisdomTime]
			then
				for _, team in pairs({TEAM_RADIANT, TEAM_DIRE}) do
					if member.rune.wisdom[nShrineOfWisdomTime].spot[team].status == true then
						bot.rune.wisdom[nShrineOfWisdomTime].spot[team].status = true
					end
				end
			end
		end
	end
end

local nMinuteLast = 0
function X.GetCurrentWisdomTime()
	local nMinuteCurr = math.floor(DotaTime() / 60)
	if nMinuteCurr > nMinuteLast and nMinuteCurr % 7 == 0 then
		nMinuteLast = nMinuteCurr
	end

	return nMinuteLast
end

function X.GetWisdomAlly(vLocation)
	local target = nil
	local targetDistance = math.huge
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and not J.IsDoingTormentor(member) then
			local memberDistance = GetUnitToLocationDistance(member, vLocation)
			if memberDistance < targetDistance then
				target = member
				targetDistance = memberDistance
			end
		end
	end

	return target
end

function X.GetWisdomDesire(vLocation)
	local distance = GetUnitToLocationDistance(bot, vLocation)

	if (J.IsDefending(bot) and distance > 1600)
	or (J.IsInTeamFight(bot, 1600) and distance > 400)
	then
		return 0
	end

	return distance <= 4800 and BOT_MODE_DESIRE_VERYHIGH or BOT_MODE_DESIRE_NONE
end

function X.GetShrineOfWisdomTeam()
	local dist1 = GetUnitToLocationDistance(bot, WRLocationRadiant)
	local dist2 = GetUnitToLocationDistance(bot, WRLocationDire)

	if GetTeam() == TEAM_RADIANT then
		if dist1 < dist2 then
			return TEAM_RADIANT
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_BOT_1) -- don't feed
			if hTower == nil or not hTower:IsAlive() or dist2 <= 1600 then
				return TEAM_DIRE
			end
		end
	elseif GetTeam() == TEAM_DIRE then
		if dist1 > dist2 then
			return TEAM_DIRE
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_TOP_1) -- don't feed
			if hTower == nil or not hTower:IsAlive() or dist1 <= 1600 then
				return TEAM_RADIANT
			end
		end
	end

	return nil
end
