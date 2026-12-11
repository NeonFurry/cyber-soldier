-- Серверная часть: 500 HP, неуязвимость и переключаемые способности

local CYBER = Cyber

-- servo_step.wav отсутствует в аддоне; шаги используют servo_step2.wav
resource.AddFile("sound/cyber/servo_loop.wav")
resource.AddFile("sound/cyber/servo_motor.wav")
resource.AddFile("sound/cyber/servo_motor2.wav")
resource.AddFile("sound/cyber/servo_motor3.wav")
resource.AddFile("sound/cyber/dash_swing.wav")
resource.AddFile("sound/cyber/dash_boost.wav")
resource.AddFile("sound/cyber/servo_rev.wav")
resource.AddFile("sound/cyber/servo_step2.wav")

-- Регистрация сетевых сообщений (без этого net.Start падает с unpooled message).
-- Проверка по ID нужна для перезагрузки Lua без рестарта (LuaRefresher и т.п.).
local function addNetString(name)
	if util.NetworkStringToID(name) == 0 then
		util.AddNetworkString(name)
	end
end

addNetString("Cyber_Ability")
addNetString("Cyber_DashCast")
addNetString("Cyber_JModCharge")
addNetString("Cyber_State")
addNetString("Cyber_Scan")
addNetString("Cyber_Upgrades")
addNetString("Cyber_UpgradeBuy")
addNetString("Cyber_UpgradeBuyAll")
addNetString("Cyber_GiveChips")
addNetString("Cyber_Reset")
addNetString("Cyber_SaveToggle")
addNetString("Cyber_Lang")
addNetString("Cyber_ChatToggle")
addNetString("Cyber_Settings")
addNetString("Cyber_ApplySettings")
addNetString("Cyber_Request")
addNetString("Cyber_Havoc")
addNetString("Cyber_ChipGain")
addNetString("Cyber_CrateInfo")
addNetString("Cyber_AdminSet")
addNetString("Cyber_AdminPreset")
addNetString("Cyber_ModelsGet")
addNetString("Cyber_ModelsEdit")
addNetString("Cyber_ModelsSync")
addNetString("Cyber_Respec")
addNetString("Cyber_Overload")
addNetString("Cyber_Hurt")
addNetString("Cyber_Death")
addNetString("Cyber_EmpCast")
addNetString("Cyber_EmpPulse")
addNetString("Cyber_Recycle")
addNetString("Cyber_BuyBuff")
addNetString("Cyber_Hack")

local ABILITY_SHIELD, ABILITY_SCAN = 1, 2
local ABILITY_DASH, ABILITY_EMP = 3, 4
local ABILITY_STEALTH = 5
local BAT = Cyber.Battery or {}

-- Админские ConVar батареи: сохраняются на сервере и реплицируются клиентам.
local function batCVar(name, field, default, min, max, desc)
	local cv = GetConVar(name)
	if not cv then cv = CreateConVar(name, tostring(default), FCVAR_ARCHIVE + FCVAR_REPLICATED, desc) end
	BAT[field] = math.Clamp(cv:GetFloat(), min or 0, max or 1e6)
	return cv
end
batCVar("cyber_bat_max", "Max", BAT.Max or 100, 10, 1000, "Максимум заряда батареи")
batCVar("cyber_bat_regen", "Regen", BAT.Regen or 0, 0, 100, "Реген заряда в секунду (0 = только станция)")
batCVar("cyber_bat_move_drain", "MoveDrain", BAT.MoveDrain or 1.5, 0, 50, "Расход при движении в секунду")
batCVar("cyber_bat_action_drain", "ActionDrain", BAT.ActionDrain or 0.5, 0, 50, "Расход заряда за нанесённый удар")
batCVar("cyber_bat_dash_cost", "DashCost", BAT.DashCost or 18, 0, 200, "Стоимость рывка")
batCVar("cyber_bat_emp_cost", "EmpCost", BAT.EmpCost or 35, 0, 300, "Стоимость ЭМИ")
local drainOffCvar = CreateConVar("cyber_bat_drain_off", "0", FCVAR_ARCHIVE + FCVAR_REPLICATED, "Отключить расход энергии батареи")

local ADMIN_BAT = {
	bat_max = { field = "Max", min = 10, max = 1000 },
	bat_regen = { field = "Regen", min = 0, max = 100 },
	bat_move_drain = { field = "MoveDrain", min = 0, max = 50 },
	bat_action_drain = { field = "ActionDrain", min = 0, max = 50 },
	bat_dash_cost = { field = "DashCost", min = 0, max = 200 },
	bat_emp_cost = { field = "EmpCost", min = 0, max = 300 },
}
local ADMIN_CV = {
	crate_max = { cvar = "cyber_crate_max", min = 0, max = 50 },
	crate_respawn = { cvar = "cyber_crate_respawn", min = 5, max = 600 },
	chips_mult = { cvar = "cyber_chips_mult", min = 1, max = 20 },
}

net.Receive("Cyber_AdminSet", function(_, ply)
	if not IsValid(ply) or not (ply:IsAdmin() or ply:IsSuperAdmin()) then return end
	local key = net.ReadString()
	local value = net.ReadFloat()
	if key == "drain_off" then
		local cv = GetConVar("cyber_bat_drain_off")
		if cv then cv:SetBool(value > 0.5) end
		return
	end
	local b = ADMIN_BAT[key]
	if b then
		value = math.Clamp(value, b.min, b.max)
		BAT[b.field] = value
		local cv = GetConVar("cyber_" .. key)
		if cv then cv:SetFloat(value) end
		return
	end
	local c = ADMIN_CV[key]
	if c then
		value = math.Clamp(value, c.min, c.max)
		local cv = GetConVar(c.cvar)
		if cv then cv:SetFloat(value) end
	end
end)

-- Готовые наборы настроек из админки.
local ADMIN_PRESETS = {
	pvp = {
		bat_max = 100, bat_regen = 0, bat_move_drain = 1.5, bat_action_drain = 0.5,
		bat_dash_cost = 12, bat_emp_cost = 30,
		crate_max = 4, chips_mult = 1, drain_off = 0,
	},
	relaxed = {
		bat_max = 150, bat_regen = 0, bat_move_drain = 1, bat_action_drain = 0.3,
		bat_dash_cost = 8, bat_emp_cost = 20,
		crate_max = 6, chips_mult = 2, drain_off = 1,
	},
	test = {
		bat_max = 300, bat_regen = 0, bat_move_drain = 0.5, bat_action_drain = 0.1,
		bat_dash_cost = 1, bat_emp_cost = 1,
		crate_max = 10, chips_mult = 5, drain_off = 1,
	},
}
net.Receive("Cyber_AdminPreset", function(_, ply)
	if not IsValid(ply) or not (ply:IsAdmin() or ply:IsSuperAdmin()) then return end
	local name = net.ReadString()
	local preset = ADMIN_PRESETS[name]
	if not preset then return end
	for key, value in pairs(preset) do
		if key == "drain_off" then
			local cv = GetConVar("cyber_bat_drain_off")
			if cv then cv:SetBool(value ~= 0) end
		elseif ADMIN_BAT[key] then
			local b = ADMIN_BAT[key]
			value = math.Clamp(value, b.min, b.max)
			BAT[b.field] = value
			local cv = GetConVar("cyber_" .. key)
			if cv then cv:SetFloat(value) end
		elseif ADMIN_CV[key] then
			local c = ADMIN_CV[key]
			local cv = GetConVar(c.cvar)
			if cv then cv:SetFloat(math.Clamp(value, c.min, c.max)) end
		end
	end
	local fmt = (Cyber.L and Cyber.L("admin_preset_done", ply.CyberLang)) or "Preset: %s"
	ply:ChatPrint("[CYBER] " .. string.format(fmt, string.upper(name)))
end)

-- ── Прокачка ──
local UP_ORDER = Cyber.Upgrades.Order
local upgradeData = {}

-- Имя файла из ника: пробелы -> _, запрещённые для файлов символы вырезаются
local function safeNick(nick)
	local n = string.gsub(nick or "", "[\\/:*?\"<>|%c]", "")
	n = string.gsub(n, "%s+", "_")
	if n == "" then n = "player" end
	return n
end

local function safeSteamID(ply)
	local id = ply:SteamID() or ""
	id = string.gsub(id, "[\\/:*?\"<>|%c]", "_")
	if id == "" then id = tostring(ply:SteamID64() or "0") end
	return id
end

local function fileFor(ply)
	return "cyber/" .. safeSteamID(ply) .. ".json"
end

local function legacyFileFor(ply)
	return "cyber/" .. safeNick(ply:Nick()) .. ".json"
end

local function loadPlayer(ply)
	local id = ply:SteamID64()
	if not id or upgradeData[id] ~= nil then return end

	local raw = file.Read(fileFor(ply), "DATA")
	if not raw then raw = file.Read(legacyFileFor(ply), "DATA") end
	local d
	if raw then d = util.JSONToTable(raw) end
	-- битый основной файл — пробуем резервную копию
	if not istable(d) then
		local bak = file.Read(fileFor(ply) .. ".bak", "DATA")
		if bak then d = util.JSONToTable(bak) end
	end
	if not istable(d) then d = { points = 0, save = true } end

	-- Миграция: если версии нет, это старый сейв — привести к текущей структуре
	d.version = d.version or 1
	d.points = tonumber(d.points) or 0

	upgradeData[id] = d
end

local function atomicWrite(path, json)
	file.CreateDir("cyber")
	-- Прямая запись вместо tmp+rename: file.Rename в GLua на Windows
	-- часто молча не срабатывает, и файл не создаётся вообще.
	-- Перед записью сохраняем предыдущую версию как .bak на случай порчи файла.
	if file.Exists(path, "DATA") then
		local old = file.Read(path, "DATA")
		if old then file.Write(path .. ".bak", old) end
	end
	file.Write(path, json)
	return file.Exists(path, "DATA")
end

local function savePlayer(ply)
	local id = ply:SteamID64()
	local d = id and upgradeData[id]
	if not istable(d) then return end

	file.CreateDir("cyber")
	local saveData
	if d.save == false then
		saveData = { save = false, version = 1 }
	else
		saveData = table.Copy(d)
		saveData.version = d.version or 1
		saveData.points = tonumber(d.points) or 0
	end
	atomicWrite(fileFor(ply), util.TableToJSON(saveData, true))
end

hook.Add("PlayerInitialSpawn", "Cyber_LoadData", function(ply)
	loadPlayer(ply)

	local d = upgradeData[ply:SteamID64()]
	if istable(d) and istable(d.cfg) then
		net.Start("Cyber_ApplySettings")
		net.WriteTable(d.cfg)
		net.Send(ply)
	end
end)

local function udata(ply)
	loadPlayer(ply)
	local id = ply:SteamID64()
	local d = upgradeData[id]
	if not istable(d) then
		d = { points = 0, save = true }
		upgradeData[id] = d
	end
	return d
end

local function notify(ply, text)
	if IsValid(ply) and ply.CyberChat then
		ply:ChatPrint("[CYBER] " .. text)
	end
end

local function L(ply, key, ...)
	local s = Cyber.L(key, IsValid(ply) and ply.CyberLang or nil)
	if select("#", ...) > 0 then s = string.format(s, ...) end
	return s
end

local function upgradeMax(key)
	return math.max(1, math.min((Cyber.Upgrades.MaxLevels and Cyber.Upgrades.MaxLevels[key]) or Cyber.Upgrades.MaxLevel, Cyber.Upgrades.MaxLevel))
end

local function ulevel(ply, key)
	if not (IsValid(ply) and ply:IsPlayer()) then return 0 end
	return math.Clamp(tonumber(udata(ply)[key]) or 0, 0, upgradeMax(key))
end

-- Ветка БАТАРЕЯ: +ёмкость и -расход заряда.
local function batMaxFor(ply)
	return (BAT.Max or 100) * (1 + (BAT.CapacityPerLevel or 0.15) * ulevel(ply, "battery"))
end

local function batDrainScale(ply)
	return math.max(0.4, 1 - (BAT.DrainPerLevel or 0.08) * ulevel(ply, "battery"))
end

-- Полное отключение расхода из админки F3.
local function energyFree()
	return drainOffCvar:GetBool()
end

local function spendEnergy(ply, amount)
	if energyFree() then return end
	ply.CyberBat = math.max(0, (ply.CyberBat or 0) - amount * batDrainScale(ply))
end

local function sendUpgrades(ply)
	if not IsValid(ply) then return end
	local d = udata(ply)
	local t = { points = d.points or 0 }
	for _, key in ipairs(UP_ORDER) do
		t[key] = ulevel(ply, key)
	end
	net.Start("Cyber_Upgrades")
	net.WriteTable(t)
	net.Send(ply)
end

local function grantChips(ply, n)
	if not IsValid(ply) or not ply:IsPlayer() or not n or n <= 0 then return end

	local d = udata(ply)
	d.points = (d.points or 0) + n
	savePlayer(ply)
	sendUpgrades(ply)

	net.Start("Cyber_ChipGain")
	net.WriteUInt(math.min(n, 255), 8)
	net.Send(ply)
end
-- Немедленно применяет купленные улучшения к игроку в кибер-режиме
local function applyUpgrades(ply)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end

	local hp = CYBER.Health + ulevel(ply, "health") * 75
	if ply:GetMaxHealth() ~= hp then
		ply:SetMaxHealth(hp)
		ply:SetHealth(hp)
	end

	local armor = 100 + ulevel(ply, "armor") * 20
	if ply:GetMaxArmor() ~= armor then
		ply:SetMaxArmor(armor)
		ply:SetArmor(armor)
	end
end

local function cdScale(ply)
local lvl = ulevel(ply, "cooldown")
	local mx = upgradeMax("cooldown")
	return math.max(0.35, 1 - lvl / mx)
end

local function sendState(ply)
	if not IsValid(ply) then return end
	net.Start("Cyber_State")
	net.WriteBool(ply.CyberShieldOn == true)
	net.WriteFloat(math.max(0, (ply.CyberShieldCd or 0) - CurTime()))
net.WriteBool(ply.CyberScanOn == true)
	net.WriteFloat(math.max(0, (ply.CyberScanCd or 0) - CurTime()))
	net.WriteFloat(math.max(0, (ply.CyberDashCd or 0) - CurTime()))
	net.WriteFloat(math.max(0, (ply.CyberEmpCd or 0) - CurTime()))
	net.WriteBool(ply.CyberStealthOn == true)
	net.WriteFloat(math.max(0, (ply.CyberStealthCd or 0) - CurTime()))
	net.Send(ply)
end

-- Отношения по фракциям ZBase (zbase/npc_base/sv_internal.lua, NPC:DecideRelationship)
local function zbaseRelationship(npc, ply)
	local my, their = npc.ZBaseFaction, ply.ZBaseFaction
	if not my then return nil end
	if my == "neutral" or their == "neutral" then return 0 end
	if my == "none" then return 1 end
	if their and my == their then return 0 end
	if their and npc.ZBaseFactionsExtra and npc.ZBaseFactionsExtra[their] then return 0 end
	if their and ply.ZBaseFactionsExtra and ply.ZBaseFactionsExtra[my] then return 0 end
	return 1
end

-- Дружественен ли NPC владельцу взломанного устройства
local function npcFriendlyTo(npc, ply)
	-- сначала реальное отношение (ZBase выставляет его при спавне/смене фракции)
	local ok, d = pcall(function() return npc:Disposition(ply) end)
	if ok and d then return d ~= 1 and d ~= 5 end   -- не D_HT / D_ER
	local zb = zbaseRelationship(npc, ply)
	if zb ~= nil then return zb == 0 end
	local okE, e = pcall(function() return npc:GetEnemy() end)
	return not (okE and e == ply)
end

-- Кого реально атакует NPC: сам юнит или подавительная точка ZBase на нём
local function enemyVictim(npc)
	local e = npc.GetEnemy and npc:GetEnemy()
	if not IsValid(e) then return nil, nil end
	if e.Is_ZBase_SuppressionBullseye and IsValid(e.EntityToSuppress) then
		return e.EntityToSuppress, e
	end
	return e, nil
end

-- Полный сброс боя: цель, память, расписание, движение
local function dropCombat(npc, tgt, bullseye)
	pcall(function()
		if IsValid(bullseye) then SafeRemoveEntity(bullseye) end
		npc:SetEnemy(NULL)
		if npc.ClearEnemyMemory then npc:ClearEnemyMemory(tgt) end
		npc:SetNPCState(NPC_STATE_IDLE)
		npc:SetSchedule(SCHED_IDLE_STAND)
		npc:StopMoving()
	end)
end

-- Собирает и отправляет метки сканирования. Когда скан выключен — отправляет пустой список.
local function sendScan(ply)
	local found = {}

	if ply.CyberScanOn and ply:Alive() then
		local origin = ply:GetPos()
		local range = CYBER.Abilities.Scan.Range * (1 + 0.15 * ulevel(ply, "scan"))
		-- станции зарядки показываем только когда заряд низкий: это подсказка,
		-- куда идти, а не постоянная метка
		local maxB = batMaxFor(ply)
		local curB = tonumber(ply.CyberBat) or maxB
		local showChargers = curB <= maxB * (BAT.ScanChargeThreshold or 0.3)
		for _, ent in ipairs(ents.FindInSphere(origin, range)) do
			local mdl = ent:GetModel()
			if ent ~= ply and mdl and mdl ~= "" and not (ent:IsWeapon() and ent:GetOwner() == ply) then
				local ok = true
				if ent:IsPlayer() then
					ok = ent:Alive()
					if ok and ent ~= ply then
						local slvl = ulevel(ent, "stealth")
						local mul = 1 - math.min(0.6, (CYBER.StealthPerLevel or 0.12) * slvl)
						if ent.CyberStealthOn then mul = mul * (CYBER.Abilities.Stealth.DetectionMul or 0.35) end
						local detect = range * mul
						ok = origin:DistToSqr(ent:GetPos()) <= detect * detect
					end
				elseif ent:IsNPC() or ent:IsNextBot() then
					ok = ent:Health() > 0
				elseif isfunction(ent.GetNW2Bool) and ent:GetNW2Bool("cyber_crate", false) then
					-- наши ящики показываем всегда, даже без физики
					ok = true
				elseif ent:GetClass() == "ent_jack_gmod_ezpowerbank" then
					ok = true
				elseif ent:GetClass() == "cyber_charger" then
					ok = showChargers
				else
					-- только динамические физические пропы, без декора карты
					local phys = ent.GetPhysicsObject and ent:GetPhysicsObject()
					ok = phys ~= nil and phys:IsValid()
					if ok and string.sub(ent:GetClass(), 1, 12) == "prop_dynamic" then
						ok = false
					end
					if ok and not CYBER.ScanWorldProps and ent.CreatedByMap and ent:CreatedByMap() then
						ok = false
					end
				end
				if ok then
					found[#found + 1] = { ent = ent, dist = origin:DistToSqr(ent:GetPos()) }
				end
			end
		end
		table.sort(found, function(a, b) return a.dist < b.dist end)
	end

	local n = math.min(#found, 200)

	net.Start("Cyber_Scan")
	net.WriteUInt(n, 8)
	for i = 1, n do
local ent = found[i].ent
		net.WriteEntity(ent)
		-- 0 игрок, 1 NPC, 2 проп, 3 энергоящик (чипы), 4 энергобанк JMod
		local cat = ent:IsPlayer() and 0 or ((ent:IsNPC() or ent:IsNextBot()) and 1 or 2)
		if isfunction(ent.GetNW2Bool) and ent:GetNW2Bool("cyber_crate", false) then
			cat = (ent:GetNW2Bool("cyber_crate_rare", false) and 5 or 3)
		elseif ent:GetClass() == "ent_jack_gmod_ezpowerbank" or ent:GetClass() == "cyber_charger" then cat = 4 end
		net.WriteUInt(cat, 3)

		-- 0 друг, 1 враг, 2 нейтральный
		local rel = 2
		if ent:IsPlayer() then
			rel = (ent:Team() ~= 0 and ent:Team() == ply:Team()) and 0 or 1
		elseif ent:IsNPC() or ent:IsNextBot() then
			-- взломанное мной устройство — всегда друг
			if isfunction(ent.GetNW2Bool) and ent:GetNW2Bool("cyber_hacked", false)
				and ent.GetNW2Entity and ent:GetNW2Entity("cyber_hacked_owner") == ply then
				rel = 0
			else
				local zb = zbaseRelationship(ent, ply)
				if zb ~= nil then rel = zb end
				local ok, d = zb == nil and pcall(function() return ent:Disposition(ply) end)
				if ok and d then
					if d == 1 or d == 5 then rel = 1        -- D_HT / D_ER
					elseif d == 2 or d == 4 then rel = 0    -- D_FR / D_LI
					else rel = 2 end
				end
				if rel == 2 then
					-- NextBot/ZBase часто не отдают Disposition: считаем другом, пока не атакуют нас
					local okE, enemy = pcall(function() return ent:GetEnemy() end)
					if okE and IsValid(enemy) then
						rel = (enemy == ply) and 1 or 2
					else
						rel = 0
					end
				end
			end
		end
		net.WriteUInt(rel, 2)

		local scanName
		if ent:IsPlayer() then
			scanName = ent:Nick()
		elseif isfunction(ent.GetNW2Bool) and ent:GetNW2Bool("cyber_crate", false) then
			scanName = ent:GetNW2Bool("cyber_crate_rare", false) and "РЕДКИЙ ЯЩИК" or "ЭНЕРГОЯЩИК"
		elseif ent:GetClass() == "ent_jack_gmod_ezpowerbank" or ent:GetClass() == "cyber_charger" then
			scanName = "ЗАРЯДКА"
		else
			scanName = string.upper((ent:GetClass():gsub("^npc_", "")))
		end
		net.WriteString(scanName)
	end
	net.Send(ply)
end

-- Партикл-эффект как у Emitter (например, "sparks"). Живёт коротко и сам удаляется.
local function particleBurst(effect, pos, life)
	local ps = ents.Create("info_particle_system")
	if not IsValid(ps) then return end
	ps:SetKeyValue("effect_name", effect or "sparks")
	ps:SetPos(pos)
	ps:Spawn()
	ps:Activate()
	timer.Simple(life or 1.2, function()
		if IsValid(ps) then SafeRemoveEntity(ps) end
	end)
	return ps
end

-- Штатные искры: партикл-система "sparks" (как у Emitter).
local function emitSparks(pos, scale)
	particleBurst("sparks", pos, 1.2)
end

local function setShield(ply, on)
	ply.CyberShieldOn = on
	ply:SetNW2Bool("cyber_shielded", on)
	if on then emitSparks(ply:GetPos() + Vector(0, 0, 50), 1.5) end
end

local function apply(ply, active)
	local wasActive = ply:GetNW2Bool("cyber_active", false)
	ply:SetNW2Bool("cyber_active", active)

	if active then
		if not wasActive then
			local mxb = batMaxFor(ply)
			ply.CyberBat = mxb
			ply.CyberLowPower = false
			ply:SetNW2Float("cyber_battery", ply.CyberBat)
			ply:SetNW2Float("cyber_battery_max", mxb)
		end
		if not ply.CyberBaseRun then
			ply.CyberBaseRun = math.max(ply:GetRunSpeed(), 1)
			ply.CyberBaseWalk = math.max(ply:GetWalkSpeed(), 1)
			ply.CyberBaseJump = math.max(ply:GetJumpPower(), 1)
		end
		local lowMul = ply.CyberLowPower and (BAT.LowPowerSpeed or 0.4) or 1
		local smul = (ply.CyberStealthOn and (Cyber.Abilities.Stealth.SpeedMul or 0.8) or 1) * lowMul
		if ply.CyberEmpty then
			-- на нуле заряда: только медленный шаг, без бега и прыжка
			local slow = ply.CyberBaseWalk * 0.55
			ply:SetRunSpeed(math.floor(slow))
			ply:SetWalkSpeed(math.floor(slow))
			ply:SetJumpPower(0)
		else
			local sp = (1 + 0.03 * ulevel(ply, "speed")) * smul
				* (((ply.CyberBuffUntil or 0) > CurTime()) and 1.15 or 1)
			ply:SetRunSpeed(math.floor(ply.CyberBaseRun * Cyber.Speed.Run * sp))
			ply:SetWalkSpeed(math.floor(ply.CyberBaseWalk * Cyber.Speed.Walk * sp))
			ply:SetJumpPower(math.floor(ply.CyberBaseJump * Cyber.Speed.Jump))
		end

		local hp = CYBER.Health + ulevel(ply, "health") * 75
		if ply:GetMaxHealth() ~= hp then
			ply:SetMaxHealth(hp)
			ply:SetHealth(hp)
		end

		local armor = 100 + ulevel(ply, "armor") * 20
		if ply:GetMaxArmor() ~= armor then
			ply:SetMaxArmor(armor)
			ply:SetArmor(armor)
		end
	else
		if ply.CyberBaseRun then
			ply:SetRunSpeed(ply.CyberBaseRun)
			ply:SetWalkSpeed(ply.CyberBaseWalk)
			ply:SetJumpPower(ply.CyberBaseJump)
			ply.CyberBaseRun = nil
			ply.CyberBaseWalk = nil
			ply.CyberBaseJump = nil
		end

		if ply:GetMaxHealth() ~= 100 then
			ply:SetMaxHealth(100)
			ply:SetHealth(math.min(ply:Health(), 100))
		end
		ply.CyberStealthOn = false
		ply.CyberLowPower = false
		ply.CyberEmpty = false
		ply.CyberBat = 0
		ply:SetNW2Float("cyber_battery", 0)
		ply:SetNW2Bool("cyber_charging", false)
		ply:SetNW2Bool("cyber_empty", false)
		ply:SetNW2Bool("cyber_generator", false)
		if ply.CyberShieldOn or ply.CyberScanOn then
			setShield(ply, false)
			ply.CyberScanOn = false
			sendScan(ply)
			sendState(ply)
		end
	end
end

-- Батарея: расход от действий и способностей; восполнение регеном и генератором.
timer.Create("Cyber_Battery", 0.5, 0, function()
	local dt = 0.5
	for _, ply in ipairs(player.GetAll()) do
		if not IsValid(ply) or not ply:GetNW2Bool("cyber_active", false) then continue end
		local maxB = batMaxFor(ply)
		local bat = tonumber(ply.CyberBat) or maxB
		local drain = 0
		if ply.CyberShieldOn then drain = drain + (BAT.ShieldDrain or 10) end
		if ply.CyberScanOn then drain = drain + (BAT.ScanDrain or 5) end
		if ply.CyberStealthOn then drain = drain + (BAT.StealthDrain or 6) end
		local spd = ply:GetVelocity():Length2D()
		local walkSpd = math.max(100, ply:GetWalkSpeed() or 150)
		local running = spd > walkSpd * 1.15
		if spd > 20 then drain = drain + (BAT.MoveDrain or 1) end
		if running then drain = drain + (BAT.RunDrain or 2.5) end
		drain = drain * batDrainScale(ply)
		-- на максимуме ветки БАТАРЕЯ работают генераторы: подзарядка только при движении
		local generator = ulevel(ply, "battery") >= upgradeMax("battery")
		ply:SetNW2Bool("cyber_generator", generator)
		local gen = generator and spd > 20
		-- пассивный реген из админки (BAT.Regen) и генератор
		local supply = (BAT.Regen or 0) + (gen and (BAT.GeneratorRegen or 1.5) or 0)
		if energyFree() then
			bat = maxB
		else
			bat = bat + (supply - drain) * dt
		end
		-- эффект "sparks" при работе генератора
		if gen and math.random() < 0.25 then
			particleBurst("sparks", ply:GetPos() + Vector(0, 0, 18), 0.8)
		end
		bat = math.Clamp(bat, 0, maxB)
		ply.CyberBat = bat
		ply:SetNW2Float("cyber_battery", bat)
		ply:SetNW2Float("cyber_battery_max", maxB)

		local low = bat < (BAT.LowPower or 10)
		local lowChanged = low ~= (ply.CyberLowPower == true)
		ply.CyberLowPower = low
		local empty = bat <= maxB * 0.01 -- 0% на HUD = пустая батарея
		local emptyChanged = empty ~= (ply.CyberEmpty == true)
		ply.CyberEmpty = empty
		ply:SetNW2Bool("cyber_empty", empty)

		local needApply = false
		if empty and (ply.CyberShieldOn or ply.CyberScanOn or ply.CyberStealthOn) then
			if ply.CyberShieldOn then setShield(ply, false) end
			if ply.CyberScanOn then ply.CyberScanOn = false; sendScan(ply) end
			ply.CyberStealthOn = false
			sendState(ply)
			needApply = true
		end
		if emptyChanged then
			needApply = true
			notify(ply, L(ply, empty and "battery_empty" or "battery_restored"))
		elseif lowChanged then
			needApply = true
			if low then notify(ply, L(ply, "battery_low")) end
		end
		if needApply then apply(ply, true) end
	end
end)

local function refresh(ply)
	if not IsValid(ply) then return end
	local model = string.lower(ply:GetModel() or "")
	apply(ply, ply:Alive() and CYBER.Models[model] == true)
end

-- Опрос раз в секунду ловит смену модели любым способом (меню, плагин, SetModel).
timer.Create("Cyber_Refresh", 1, 0, function()
	for _, ply in ipairs(player.GetAll()) do
		refresh(ply)
	end
end)

hook.Add("PlayerSpawn", "Cyber_Refresh", refresh)
hook.Add("PlayerDeath", "Cyber_Refresh", refresh)

-- ── Модели, включающие кибер-режим (правятся из админки, хранятся в DATA) ──
-- Файл нужен, чтобы правки из F3 переживали рестарт сервера; сам конфиг
-- (Cyber.Models) остаётся значениями по умолчанию для «СБРОС К КОНФИГУ».
local MODELS_FILE = "cyber_models.txt"
local modelList = {}
-- ключи всегда в нижнем регистре: compare в refresh идёт по lower(GetModel)
local modelDefaults = {}
for path in pairs(CYBER.Models or {}) do modelDefaults[string.lower(path)] = true end

local function sortedModels()
	local t = {}
	for path in pairs(CYBER.Models or {}) do t[#t + 1] = path end
	table.sort(t)
	return t
end

local function saveModels()
	modelList = sortedModels()
	-- завершающий перевод строки: пустой список должен создать файл, иначе
	-- после рестарта подхватятся модели из конфига
	file.Write(MODELS_FILE, table.concat(modelList, "\n") .. "\n")
end

local function sendModels(ply)
	modelList = sortedModels()
	net.Start("Cyber_ModelsSync")
	net.WriteTable(modelList)
	if IsValid(ply) then net.Send(ply) else net.Broadcast() end
end

local function normModel(path)
	path = string.Trim(tostring(path or "")):lower()
	if path == "" or not string.find(path, ".mdl", 1, true) then return nil end
	return path
end

local function loadModels()
	-- нет файла — работают значения из конфига; пустой файл = все модели убрали
	if not file.Exists(MODELS_FILE, "DATA") then
		CYBER.Models = table.Copy(modelDefaults)
		return
	end
	local raw = file.Read(MODELS_FILE, "DATA") or ""
	local t = {}
	for line in string.gmatch(raw, "[^\r\n]+") do
		local path = normModel(line)
		if path then t[path] = true end
	end
	CYBER.Models = t
end
loadModels()

local function canEditModels(ply)
	return IsValid(ply) and ply:IsPlayer() and (ply:IsAdmin() or ply:IsSuperAdmin())
end

net.Receive("Cyber_ModelsGet", function(_, ply)
	if IsValid(ply) then sendModels(ply) end
end)

net.Receive("Cyber_ModelsEdit", function(_, ply)
	if not canEditModels(ply) then return end
	local action = net.ReadString()
	local path = normModel(net.ReadString())
	if action == "add" then
		if not path then return end
		CYBER.Models = CYBER.Models or {}
		CYBER.Models[path] = true
	elseif action == "remove" then
		if not path then return end
		CYBER.Models = CYBER.Models or {}
		CYBER.Models[path] = nil
	elseif action == "reset" then
		local t = {}
		for p in pairs(modelDefaults) do t[p] = true end
		CYBER.Models = t
	else
		return
	end
	saveModels()
	sendModels(nil)
	-- смена списка сразу пересчитывает режим у всех, без ожидания таймера
	for _, p in ipairs(player.GetAll()) do
		if IsValid(p) then refresh(p) end
	end
end)

concommand.Add("cyber_models_add", function(ply, _, args)
	if IsValid(ply) and not canEditModels(ply) then return end
	local path = normModel(args[1])
	if not path then
		if IsValid(ply) then ply:ChatPrint("[CYBER] " .. L(ply, "adm_models_bad")) end
		return
	end
	CYBER.Models = CYBER.Models or {}
	CYBER.Models[path] = true
	saveModels() sendModels(nil)
	for _, p in ipairs(player.GetAll()) do if IsValid(p) then refresh(p) end end
end)

concommand.Add("cyber_models_remove", function(ply, _, args)
	if IsValid(ply) and not canEditModels(ply) then return end
	local path = normModel(args[1])
	if not path then return end
	CYBER.Models = CYBER.Models or {}
	CYBER.Models[path] = nil
	saveModels() sendModels(nil)
	for _, p in ipairs(player.GetAll()) do if IsValid(p) then refresh(p) end end
end)

concommand.Add("cyber_models_reset", function(ply)
	if IsValid(ply) and not canEditModels(ply) then return end
	local t = {}
	for p in pairs(modelDefaults) do t[p] = true end
	CYBER.Models = t
	saveModels() sendModels(nil)
	for _, p in ipairs(player.GetAll()) do if IsValid(p) then refresh(p) end end
end)

concommand.Add("cyber_models_list", function(ply)
	local list = sortedModels()
	local out = "[CYBER] models: " .. table.concat(list, ", ")
	if IsValid(ply) then ply:ChatPrint(out) else print(out) end
end)



-- На нуле заряда бег (Shift) отключён полностью, вместе с анимацией
hook.Add("StartCommand", "Cyber_BlockSprintEmpty", function(ply, cmd)
	if IsValid(ply) and ply.CyberEmpty then
		local btns = cmd:GetButtons()
		if bit.band(btns, IN_SPEED) ~= 0 then
			cmd:SetButtons(bit.band(btns, bit.bnot(IN_SPEED)))
		end
	end
end)

hook.Add("EntityTakeDamage", "Cyber_Damage", function(target, dmg)
	local ok, err = pcall(function()
		if not target:IsPlayer() or not target:GetNW2Bool("cyber_active", false) then return end

		-- i-frames во время рывка: весь входящий урон игнорируется
		if (target.CyberIFrameEnd or 0) > CurTime() then
			dmg:SetDamage(0)
			return
		end

		-- Направленный индикатор + тип урона (2 = взрыв, 1 = пули/режущий, 0 = прочее)
		local att = dmg:GetAttacker()
		local dt = dmg:GetDamageType()
		local kind = 0
		if bit.band(dt, DMG_BLAST) ~= 0 then
			kind = 2
		elseif bit.band(dt, DMG_BULLET) ~= 0 or bit.band(dt, DMG_BUCKSHOT) ~= 0 or bit.band(dt, DMG_SLASH) ~= 0 or bit.band(dt, DMG_CLUB) ~= 0 then
			kind = 1
		end
		local ent
		if IsValid(att) and att ~= target then
			ent = att:IsPlayer() and att or att:GetParent()
		end
		if IsValid(ent) or kind == 2 then
			net.Start("Cyber_Hurt")
			-- Флаг вместо WriteEntity(NULL): аддоны вроде sapbot/ZBase
			-- оборачивают WriteEntity и падают на NULL.
			local hasEnt = IsValid(ent)
			net.WriteBool(hasEnt)
			if hasEnt then net.WriteEntity(ent) end
			net.WriteUInt(kind, 2)
			net.WriteFloat(math.min(dmg:GetDamage(), 1000))
			net.Send(target)
		end

		-- Щит — процентное снижение всего входящего урона, растёт с уровнем resistance
		if target.CyberShieldOn then
			local lvl = ulevel(target, "resist")
			-- на максимальном уровне щит блокирует весь урон
			local block = (lvl >= upgradeMax("resist")) and 100
				or (Cyber.ShieldBlock.Base + Cyber.ShieldBlock.PerLevel * lvl)

			local dealt = dmg:GetDamage()
			local att = dmg:GetAttacker()
			dmg:ScaleDamage(math.max(0, 1 - block / 100))

			-- Отражение: на макс. уровне ЗАЩИТЫ половина, ниже — слабее
			if IsValid(att) and att ~= target and dealt > 0 then
				local ref = (block >= 100) and (Cyber.ShieldReflect or 0.5)
					or (0.1 + 0.25 * (lvl / math.max(1, upgradeMax("resist"))))
				local rdmg = DamageInfo()
				rdmg:SetDamage(dealt * ref)
				rdmg:SetDamageType(DMG_SHOCK)
				rdmg:SetAttacker(target)
				rdmg:SetInflictor(target)
				att:TakeDamageInfo(rdmg)
			end
			return
		end

		local resist = Cyber.DamageBlock.Base + Cyber.DamageBlock.PerLevel * ulevel(target, "resist")
		local dtype = dmg:GetDamageType()
		for _, flag in ipairs(CYBER.BlockedDamage) do
			if bit.band(dtype, flag) ~= 0 then
				dmg:ScaleDamage(math.max(0, 1 - resist / 100))
				return
			end
		end
	end)
	if not ok and IsValid(target) and target:IsPlayer() then
		ErrorNoHalt("[CYBER] EntityTakeDamage hook error: " .. tostring(err) .. "\n")
	end
end)

-- Пока скан включён, метки обновляются с заданной периодичностью
local function scanTick()
	for _, ply in ipairs(player.GetAll()) do
		if ply.CyberScanOn then
			if ply:Alive() then
				sendScan(ply)
			else
				ply.CyberScanOn = false
				sendState(ply)
			end
		end
	end
end
timer.Create("Cyber_ScanTick", (CYBER.ScanTickInterval or 1), 0, scanTick)

net.Receive("Cyber_Ability", function(_, ply)
	local id = net.ReadUInt(4)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end

	-- босс может временно заглушить способности
	if (ply.CyberSuppressedUntil or 0) > CurTime() then
		notify(ply, L(ply, "suppressed"))
		return
	end

local now = CurTime()
	local reqBranch = id == ABILITY_SHIELD and "shield" or id == ABILITY_SCAN and "scan"
		or id == ABILITY_EMP and "emp"
		or id == ABILITY_STEALTH and "stealth"
	if reqBranch and reqBranch ~= "scan" and ulevel(ply, reqBranch) < 1 then return end

	if id == ABILITY_SHIELD then
		if ply.CyberShieldOn then
			setShield(ply, false)
			ply.CyberShieldCd = now + CYBER.Abilities.Shield.Cooldown * cdScale(ply)
		elseif (ply.CyberShieldCd or 0) <= now then
			if (ply.CyberBat or (BAT.Max or 100)) < (BAT.MinToStart or 15) then
				notify(ply, L(ply, "no_battery"))
			else
				setShield(ply, true)
				spendEnergy(ply, BAT.ShieldCost or 10)
			end
		end
elseif id == ABILITY_SCAN then
		-- антиспам: не переключать чаще, чем раз в ToggleDelay
		if (now - (ply.CyberScanToggle or 0)) < (CYBER.Abilities.Scan.ToggleDelay or 0.2) then return end
		ply.CyberScanToggle = now
		if ply.CyberScanOn then
			ply.CyberScanOn = false
			ply.CyberScanCd = now + CYBER.Abilities.Scan.Cooldown * cdScale(ply)
			sendScan(ply)
		elseif (ply.CyberScanCd or 0) <= now then
			if (ply.CyberBat or (BAT.Max or 100)) < (BAT.MinToStart or 15) then
				notify(ply, L(ply, "no_battery"))
			else
				ply.CyberScanOn = true
				spendEnergy(ply, BAT.ScanCost or 5)
				sendScan(ply)
			end
		end
elseif id == ABILITY_DASH then
		if (ply.CyberBat or 0) < (BAT.DashCost or 18) then
			notify(ply, L(ply, "no_battery"))
		elseif (ply.CyberDashCd or 0) <= now and not ply.CyberDashing then
			local dash = CYBER.Abilities.Dash
			local dashMax = math.min(dash.MaxDist or 914, 914) *0.6 -- 3 м вместо5
			-- рывок без прокачки: сила и неуязвимость всегда базовые
			local powScale = 1
			local iframes = dash.IFrames
			local vel = ply:GetVelocity()
			local aim = ply:GetAimVector()
			local aimFwd = Vector(aim.x, aim.y, 0):GetNormalized()
			if aimFwd == Vector(0, 0, 0) then aimFwd = Vector(1, 0, 0) end
			-- направление берём из зажатых клавиш, а не из скорости: в воздухе скорость
			-- ещё «старая», и рывок вправо улетал вперёд
			local kf = (ply:KeyDown(IN_FORWARD) and 1 or 0) - (ply:KeyDown(IN_BACK) and 1 or 0)
			local ks = (ply:KeyDown(IN_MOVERIGHT) and 1 or 0) - (ply:KeyDown(IN_MOVELEFT) and 1 or 0)
			local fwd
			if kf ~= 0 or ks ~= 0 then
				local eye = ply:EyeAngles()
				eye.p, eye.r = 0, 0
				fwd = eye:Forward() * kf + eye:Right() * ks
				fwd.z = 0
				fwd:Normalize()
			else
				-- клавиш нет: по горизонтальной скорости, иначе по взгляду
				local mv = Vector(vel.x, vel.y, 0)
				fwd = mv:Length() > 50 and mv:GetNormalized() or aimFwd
			end
			-- рывок только для перемещения и уклонения: урона не наносит
			local dashVel = fwd * dash.Power * powScale
			-- рывок строго горизонтальный: направление только W/A/S/D (влево/вправо/вперёд/назад),
			-- вертикаль прыжка/падения не сохраняем и не добавляем, иначе в воздухе уносит вверх
			dashVel.z = 0
			ply.CyberDashVel = dashVel
			ply.CyberDashStart = ply:GetPos()
			ply.CyberDashMax = dashMax
			ply:SetNW2Bool("cyber_dashing", true) -- клиент играет noclip-анимацию рывка
			-- позу держим чуть дольше самого рывка (0.16 с в третьем лице не видно)
			timer.Simple(0.3, function()
				if IsValid(ply) and not ply.CyberDashVel then ply:SetNW2Bool("cyber_dashing", false) end
			end)
			ply:SetGroundEntity(NULL)
			-- вертикаль обнуляем: рывок едет по горизонтали, прыжок на него не влияет
			ply:SetVelocity(Vector(dashVel.x, dashVel.y, 0))
			ply.CyberDashCd = now + dash.Cooldown * cdScale(ply)
			ply.CyberDashEnd = now + dash.Length
			ply.CyberIFrameEnd = now + iframes
			spendEnergy(ply, BAT.DashCost or 12)
			-- направление рывка относительно взгляда: 0 — вперёд, +pi/2 — влево
			local rel = math.atan2(fwd.y, fwd.x) - math.atan2(aimFwd.y, aimFwd.x)
			rel = math.atan2(math.sin(rel), math.cos(rel))
			net.Start("Cyber_DashCast")
			net.WriteFloat(rel)
			net.Send(ply)
			-- искры за спиной на протяжении рывка
			emitSparks(ply:GetPos() + Vector(0, 0, 20), 2)
			for i = 1, 4 do
				timer.Simple(i * 0.04, function()
					if IsValid(ply) and ply:Alive() then emitSparks(ply:GetPos() + Vector(0, 0, 20), 1.5) end
				end)
			end
		end
	elseif id == ABILITY_EMP then
		if (ply.CyberBat or 0) < (BAT.EmpCost or 35) then
			notify(ply, L(ply, "no_battery"))
		elseif (ply.CyberEmpCd or 0) <= now then
			local emp = CYBER.Abilities.EMP
			local elvl = ulevel(ply, "emp")
			ply.CyberEmpCd = now + emp.Cooldown * cdScale(ply)
			spendEnergy(ply, BAT.EmpCost or 30)
			local origin = ply:GetPos()
			local range = emp.Range * (1 + (elvl - 1) * (CYBER.Abilities.EmpRangePerLevel or 0))
			local techDmg = 50 + (elvl - 1) * (CYBER.Abilities.EmpDamagePerLevel or 0)
			local empUntil = now + emp.Duration
			for _, ent in ipairs(ents.FindInSphere(origin, range)) do
				if ent:IsPlayer() then
					if ent ~= ply and ent:Alive() and ent:GetNW2Bool("cyber_active", false) then
						ent:SetNW2Float("cyber_emp", empUntil)
					end
				else
					local cls = ent:GetClass()
					local isTurret = string.find(cls, "turret") or string.find(cls, "sentry")
					local isTech = isTurret or string.find(cls, "rollermine") or ent:IsVehicle()
						or cls == "prop_vehicle_jeep"
					if isTech and IsValid(ent) then
						if isTurret and ent:IsNPC() and ent:Health() > 0 then
							-- турели Альянса ЭМИ ломает насовсем, а не просто царапает
							ent:TakeDamage(math.max(techDmg, ent:Health() + 25), ply)
							if IsValid(ent) and ent:Health() > 0 then ent:Kill() end
						else
							ent:TakeDamage(techDmg, ply)
						end
					end
				end
			end
			util.BlastDamage(ply, ply, origin, range, 0)
			ply:EmitSound("ambient/energy/spark1.wav", 100, 80)
			-- эффект "sparks" как у Emitter: центральная вспышка и искры по радиусу
			particleBurst("sparks", origin + Vector(0, 0, 30), 1.6)
			for i = 1, 6 do
				local ang = (i / 6) * math.pi * 2
				local p = origin + Vector(math.cos(ang) * range * 0.7, math.sin(ang) * range * 0.7, 24)
				particleBurst("sparks", p, 1.2)
			end
			net.Start("Cyber_EmpCast")
			net.Send(ply)
			-- ближайшие игроки видят сам импульс (без уведомления «ЭМИ активирован»)
			for _, p in ipairs(player.GetAll()) do
				if p ~= ply and IsValid(p) and p:GetPos():DistToSqr(origin) <= (range + 600) * (range + 600) then
					net.Start("Cyber_EmpPulse")
					net.WriteVector(origin)
					net.WriteFloat(range)
					net.Send(p)
				end
			end
		end
	elseif id == ABILITY_STEALTH then
		if ply.CyberStealthOn then
			ply.CyberStealthOn = false
			ply.CyberStealthCd = now + CYBER.Abilities.Stealth.Cooldown * cdScale(ply)
			notify(ply, L(ply, "stealth_off"))
			apply(ply, true)
		elseif (ply.CyberStealthCd or 0) <= now then
			if (ply.CyberBat or (BAT.Max or 100)) < (BAT.MinToStart or 15) then
				notify(ply, L(ply, "no_battery"))
			else
				ply.CyberStealthOn = true
				spendEnergy(ply, BAT.StealthCost or 8)
				notify(ply, L(ply, "stealth_on"))
				apply(ply, true)
			end
		end
	end

	sendState(ply)
end)

-- ── Прокачка: синхронизация, покупка, начисление чипов ──
hook.Add("PlayerSpawn", "Cyber_Upgrades", function(ply)
	sendUpgrades(ply)
	applyUpgrades(ply)
end)

-- Урон кибер-солдата растёт с улучшением AMPLIFIER; критический удар удваивает урон
hook.Add("EntityTakeDamage", "Cyber_DamageBonus", function(_, dmg)
	local att = dmg:GetAttacker()
	if IsValid(att) and att:IsPlayer() and att:GetNW2Bool("cyber_active", false) then
		local lvl = ulevel(att, "damage")
		if lvl > 0 then dmg:ScaleDamage(1 + 0.08 * lvl) end
		local crit = ulevel(att, "crit")
		if crit > 0 and math.random() < crit * 0.03 then
			dmg:ScaleDamage(2)
		end
		if att.CyberBat then spendEnergy(att, BAT.ActionDrain or 0.4) end
	end
end)

-- Вампиризм: часть фактически нанесённого урона возвращается здоровьем
hook.Add("PostEntityTakeDamage", "Cyber_Lifesteal", function(ent, dmg, took)
	if not took then return end
	if not (ent:IsPlayer() or ent:IsNPC()) then return end
	local att = dmg:GetAttacker()
	if not IsValid(att) or att == ent or not att:IsPlayer() or not att:Alive() then return end
	if not att:GetNW2Bool("cyber_active", false) then return end
	local lvl = ulevel(att, "lifesteal")
	if lvl <= 0 then return end
	local heal = math.floor(dmg:GetDamage() * 0.03 * lvl)
	if heal > 0 and att:Health() < att:GetMaxHealth() then
		att:SetHealth(math.min(att:GetMaxHealth(), att:Health() + heal))
	end
end)

-- Защита от спавн-кампа: короткая неуязвимость после респавна.
local SPAWN_PROTECT = tonumber(Cyber.SpawnProtectTime) or 0
if SPAWN_PROTECT > 0 then
	hook.Add("PlayerSpawn", "Cyber_SpawnProtect", function(ply)
		ply.CyberSpawnProtectEnd = CurTime() + SPAWN_PROTECT
	end)
	hook.Add("EntityTakeDamage", "Cyber_SpawnProtect", function(target, dmg)
		if target:IsPlayer() and (target.CyberSpawnProtectEnd or 0) > CurTime() then
			dmg:SetDamage(0)
		end
	end)
end

-- Регенерация здоровья: +1 HP в секунду за уровень REPAIR
timer.Create("Cyber_Regen", 1, 0, function()
	for _, ply in ipairs(player.GetAll()) do
		if ply:Alive() and ply:GetNW2Bool("cyber_active", false) then
			local lvl = ulevel(ply, "regen")
			if lvl > 0 and ply:Health() < ply:GetMaxHealth() then
				ply:SetHealth(math.min(ply:Health() + lvl * 0.7, ply:GetMaxHealth()))
			end
		end
	end
end)

local function awardPoints(attacker, victim)
	if not IsValid(attacker) or not attacker:IsPlayer() or attacker == victim then return end
end

hook.Add("PlayerDeath", "Cyber_Points", function(victim, _, attacker) awardPoints(attacker, victim) end)
hook.Add("OnNPCKilled", "Cyber_Points", function(npc, attacker) awardPoints(attacker, npc) end)

-- Тип последнего урона: по нему на экране смерти показываем причину.
local DMG_FLAGS = {
	crush = 1, bullet = 2, burn = 8, vehicle = 16, fall = 32, blast = 64,
	club = 128, shock = 256, sonic = 512, energybeam = 1024, drown = 16384,
	nervogas = 65536, poison = 131072, radiation = 262144, acid = 1048576,
	slowburn = 2097152, plasma = 16777216, blast_surface = 134217728, buckshot = 536870912,
}
hook.Add("EntityTakeDamage", "Cyber_LastDamage", function(ent, dmginfo)
	if IsValid(ent) and ent:IsPlayer() and dmginfo:GetDamage() > 0 then
		ent.CyberLastDmg = dmginfo:GetDamageType() or 0
	end
end)

-- Амортизаторы: урон от падения снижается, на максимуме — полностью
hook.Add("EntityTakeDamage", "Cyber_ShockAbsorbers", function(target, dmg)
	if not IsValid(target) or not target:IsPlayer() then return end
	if bit.band(dmg:GetDamageType(), DMG_FALL) == 0 then return end
	local lvl = ulevel(target, "shock")
	if lvl <= 0 then return end
	local mul = 1 - math.min(1, lvl / math.max(1, upgradeMax("shock")))
	if mul <= 0 then
		-- на максимуме гасим падение целиком: при нулевом уроне движок всё равно играл стон
		target.CyberLastDmg = DMG_FALL
		return true
	end
	dmg:ScaleDamage(mul)
end)

-- Амортизаторы: убираем «шлепок» приземления. Звук удара о землю играет движок
-- в обработчике приземления, поэтому гасим его и считаем урон сами.
hook.Add("OnPlayerHitGround", "Cyber_ShockLanding", function(ply, inWater, onFloater, speed)
	if not IsValid(ply) or inWater then return end
	local lvl = ulevel(ply, "shock")
	if lvl <= 0 then return end
	local mul = 1 - math.min(1, lvl / math.max(1, upgradeMax("shock")))
	ply.CyberLastDmg = DMG_FALL
	if speed > 580 then
		local hp = ply:Health() - (speed - 580) * 0.1 * mul
		if hp <= 0 then ply:Kill() else ply:SetHealth(hp) end
	end
	return true
end)

local function deathCauseKey(ply)
	local dt = ply.CyberLastDmg or 0
	local function has(k) return bit.band(dt, DMG_FLAGS[k]) ~= 0 end
	if has("fall") then return "fall" end
	if has("blast") or has("blast_surface") then return "explosion" end
	if has("burn") or has("slowburn") then return "fire" end
	if has("drown") then return "drown" end
	if has("poison") or has("nervogas") or has("acid") or has("radiation") then return "poison" end
	if has("shock") or has("energybeam") or has("plasma") then return "energy" end
	if has("vehicle") then return "vehicle" end
	if has("crush") then return "crush" end
	if has("club") then return "club" end
	if has("bullet") or has("buckshot") then return "bullet" end
	if has("sonic") then return "sonic" end
	return "unknown"
end

-- Экран смерти: сообщаем клиенту причину смерти.
hook.Add("PlayerDeath", "Cyber_DeathSend", function(victim)
	if not IsValid(victim) then return end
	net.Start("Cyber_Death")
	net.WriteString(deathCauseKey(victim))
	net.Send(victim)
end)

net.Receive("Cyber_UpgradeBuy", function(_, ply)
	local key = net.ReadString()
	if not IsValid(ply) then return end

	local valid = false
	for _, k in ipairs(UP_ORDER) do
		if k == key then
			valid = true
			break
		end
	end
	if not valid then
		notify(ply, L(ply, "unknown_upgrade"))
		return
	end

	local d = udata(ply)
	local cur = ulevel(ply, key)

	if cur >= upgradeMax(key) then
		notify(ply, L(ply, "max_level", key))
		return
	end

local cost = Cyber.Upgrades.UpgradeCosts[cur + 1] or (cur + 1)
	if (d.points or 0) < cost then
		notify(ply, L(ply, "not_enough_chips", cost))
		return
	end

	local oldBatMax = batMaxFor(ply)
	d.points = d.points - cost
	d[key] = cur + 1
	-- покупка БАТАРЕИ сразу добавляет прирост ёмкости к текущему заряду
	if key == "battery" and ply.CyberBat then
		local newBatMax = batMaxFor(ply)
		ply.CyberBat = math.min(newBatMax, ply.CyberBat + (newBatMax - oldBatMax))
		ply:SetNW2Float("cyber_battery", ply.CyberBat)
		ply:SetNW2Float("cyber_battery_max", newBatMax)
	end
	if key == "battery" and cur + 1 >= upgradeMax("battery") then
		notify(ply, L(ply, "battery_generator_on"))
	end
	savePlayer(ply)
	applyUpgrades(ply)
sendUpgrades(ply)
	notify(ply, L(ply, "buy_done", key, cur + 1))
end)

-- Купить максимум доступных уровней за все имеющиеся чипы для выбранной ветки
-- Купить максимум доступных уровней во ВСЕХ ветках, пока хватает чипов
net.Receive("Cyber_UpgradeBuyAll", function(_, ply)
	if not IsValid(ply) then return end

	local mode = net.ReadString()
	local d = udata(ply)
	local order = Cyber.Upgrades.BuyPriority or UP_ORDER
	local costs = Cyber.Upgrades.UpgradeCosts or {}
	local boughtAny = false
	-- Гарантированно покупаем хотя бы 1 уровень сканера, если его ещё нет.
	if (d.scan or 0) < 1 and (d.points or 0) >= (costs[1] or 1) then
		d.points = d.points - (costs[1] or 1)
		d.scan = 1
		boughtAny = true
	end
	-- Гарантированно покупаем хотя бы 1 уровень регенерации, если её ещё нет.
	if (d.regen or 0) < 1 and (d.points or 0) >= (costs[1] or 1) then
		d.points = d.points - (costs[1] or 1)
		d.regen = 1
		boughtAny = true
	end
	if mode == "even" then
		-- Равномерно: каждый шаг покупаем самый дешёвый следующий уровень среди всех веток.
		local changed = true
		while changed do
			changed = false
			local bestKey, bestCost
			for _, key in ipairs(order) do
				local lvl = d[key] or 0
				if lvl < upgradeMax(key) then
					local cost = costs[lvl + 1] or (lvl + 1)
					if (d.points or 0) >= cost and (not bestCost or cost < bestCost) then
						bestKey, bestCost = key, cost
					end
				end
			end
			if bestKey then
				d.points = d.points - bestCost
				d[bestKey] = (d[bestKey] or 0) + 1
				boughtAny = true
				changed = true
			end
		end
	else
		-- По приоритету: добиваем ветки по порядку, пока хватает чипов.
		for _, key in ipairs(order) do
			local mx = upgradeMax(key)
			while (d[key] or 0) < mx do
				local lvl = (d[key] or 0) + 1
				local cost = costs[lvl] or lvl
				if (d.points or 0) < cost then break end
				d.points = d.points - cost
				d[key] = lvl
				boughtAny = true
			end
		end
	end
	if boughtAny then
		savePlayer(ply)
		applyUpgrades(ply)
		sendUpgrades(ply)
		notify(ply, L(ply, "buy_all_done", d.points))
	end
end)

-- Только для серверной консоли: выдать чипы всем
concommand.Add("cyber_grant", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	local n = tonumber(args[1] or "")
	if not n or n <= 0 then return end
	for _, p in ipairs(player.GetAll()) do
		local d = udata(p)
		d.points = (d.points or 0) + n
		savePlayer(p)
		sendUpgrades(p)
	end
end)

-- Админская выдача чипов из консоли игрока: cyber_give <ник> <кол-во>
net.Receive("Cyber_GiveChips", function(_, ply)
	if not IsValid(ply) or not (ply:IsAdmin() or ply:IsSuperAdmin()) then return end

	local target = net.ReadString()
	local amount = net.ReadUInt(10)
	if amount <= 0 then return end

	local lower = string.lower(target)
	local found = {}
	for _, p in ipairs(player.GetAll()) do
		if string.find(string.lower(p:Nick()), lower, 1, true) then
			found[#found + 1] = p
		end
	end

	if #found == 0 then
		notify(ply, L(ply, "player_not_found", target))
		return
	end

	for _, p in ipairs(found) do
		local d = udata(p)
		d.points = (d.points or 0) + amount
		savePlayer(p)
		sendUpgrades(p)
		notify(p, L(p, "chips_from", amount, ply:Nick()))
	end
notify(ply, L(ply, "given_chips", amount, #found))
end)

-- ── Энергопропы: источник чипов. Собираются по карте и перерабатываются на чипы. ──
local crateProps = {}
local CRATE_MODEL = "models/props_wasteland/controlroom_filecabinet001a.mdl"

-- Убирает записи об уже не существующих ящиках (движок мог удалить их сам).
local function pruneCrates()
	for idx, cr in pairs(crateProps) do
		if not IsValid(cr) then crateProps[idx] = nil end
	end
end

-- Админские настройки экономики ящиков (меняются в рантайме).
local crateMaxCvar = CreateConVar("cyber_crate_max", tostring(CYBER.ChipSources.CrateMax or 4), FCVAR_ARCHIVE + FCVAR_REPLICATED, "Максимум энергоящиков на карте")
local crateRespawnCvar = CreateConVar("cyber_crate_respawn", tostring(CYBER.ChipSources.CrateRespawn or 30), FCVAR_ARCHIVE + FCVAR_REPLICATED, "Секунд между попытками спавна ящика")
local chipsMultCvar = CreateConVar("cyber_chips_mult", "1", FCVAR_ARCHIVE + FCVAR_REPLICATED, "Множитель чипов из энергоящика")

-- Лимит ящиков задаёт админский конвар; конфиг — только значение по умолчанию
-- (0 = отключить ящики совсем, тогда HUD пишет «отключены»).
local function crateCap()
	return crateMaxCvar:GetInt()
end

-- Убирает ящики сверх лимита и осиротевшие записи.
local function trimCrates(cap)
	local n = 0
	for idx, cr in pairs(crateProps) do
		if not IsValid(cr) then
			crateProps[idx] = nil
		else
			n = n + 1
			if n > cap then
				SafeRemoveEntity(cr)
				crateProps[idx] = nil
			end
		end
	end
end

-- Находит поверхность под точкой; вода отбрасывается.
local function findGround(pos, maxDrop)
	local tr = util.TraceLine({ start = pos + Vector(0, 0, 64), endpos = pos - Vector(0, 0, maxDrop or 1000), mask = MASK_SOLID })
	if not tr.Hit or tr.HitSky then return nil end
	local g = tr.HitPos + Vector(0, 0, 20)
	if bit.band(util.PointContents(g), CONTENTS_WATER) ~= 0 then return nil end
	return g
end

local function crateTooClose(pos)
	for _, cr in pairs(crateProps) do
		if IsValid(cr) and cr:GetPos():DistToSqr(pos) <= 700 * 700 then return true end
	end
	return false
end

local function isNearSpawn(pos, dist)
	dist = dist or (CYBER.ChipSources.CrateMinSpawnDist or 500)
	for _, cls in ipairs({ "info_player_start", "info_player_teamspawn", "info_player_deathmatch" }) do
		for _, ent in ipairs(ents.FindByClass(cls)) do
			if IsValid(ent) and ent:GetPos():DistToSqr(pos) <= dist * dist then return true end
		end
	end
	return false
end

-- Границы проходимой зоны по навмешу (иначе nil). Нужны, чтобы не спавнить за картой.
local function getPlayableBounds()
	local areas = nil
	local ok1, r1 = pcall(navmesh.GetAllAreas)
	if ok1 and type(r1) == "table" then areas = r1 end
	if not areas then
		local ok2, r2 = pcall(navmesh.GetAll)
		if ok2 and type(r2) == "table" then areas = r2 end
	end
	if not areas or #areas == 0 then return nil end
	local mn, mx
	for _, a in ipairs(areas) do
		if isfunction(a.GetCenter) then
			local c = a:GetCenter()
			if not mn then
				mn, mx = Vector(c.x, c.y, c.z), Vector(c.x, c.y, c.z)
			else
				mn = Vector(math.min(mn.x, c.x), math.min(mn.y, c.y), math.min(mn.z, c.z))
				mx = Vector(math.max(mx.x, c.x), math.max(mx.y, c.y), math.max(mx.z, c.z))
			end
		end
	end
	return mn, mx
end

local function insideBounds(p, mn, mx, margin)
	margin = margin or 300
	return p.x >= mn.x - margin and p.x <= mx.x + margin
		and p.y >= mn.y - margin and p.y <= mx.y + margin
end

local function spawnCrate()
	local cap = crateCap()
	trimCrates(cap)
	if cap <= 0 or table.Count(crateProps) >= cap then return end
	local bmin, bmax = getPlayableBounds()
	local base
	-- 1) рядом со случайным живым игроком — ящик гарантированно достижим
	local alives = {}
	for _, p in ipairs(player.GetAll()) do
		if IsValid(p) and p:Alive() then alives[#alives + 1] = p end
	end
	local tries = 0
	while not base and tries < 20 and #alives > 0 do
		local p = alives[math.random(#alives)]
		local ang = math.random() * math.pi * 2
		local dist = math.random(CYBER.ChipSources.CrateMinDist or 800, CYBER.ChipSources.CrateMaxDist or 2500)
		local cand = p:GetPos() + Vector(math.cos(ang) * dist, math.sin(ang) * dist, 0)
		local g = findGround(cand)
		if g and (not bmin or insideBounds(g, bmin, bmax)) and not crateTooClose(g) then base = g end
		tries = tries + 1
	end
	-- 2) центры областей навмеша (заведомо проходимые)
	if not base then
		local areas = nil
		local ok1, r1 = pcall(navmesh.GetAllAreas)
		if ok1 and type(r1) == "table" then areas = r1 end
		if not areas then
			local ok2, r2 = pcall(navmesh.GetAll)
			if ok2 and type(r2) == "table" then areas = r2 end
		end
		local spots = {}
		if areas and #areas > 0 then
			for _, a in ipairs(areas) do
				if isfunction(a.GetCenter) and not (isfunction(a.IsUnderwater) and a:IsUnderwater()) then
					local c = a:GetCenter()
					if not isNearSpawn(c) and not crateTooClose(c) then spots[#spots + 1] = c end
				end
			end
		end
		if #spots > 0 then base = spots[math.random(#spots)] end
	end
	-- 3) случайные точки строго внутри границ навмеша
	if not base and bmin then
		local guard = 0
		while not base and guard < 120 do
			local p = Vector(math.random(bmin.x, bmax.x), math.random(bmin.y, bmax.y), bmax.z + 1000)
			local g = findGround(p, (bmax.z - bmin.z) + 2000)
			if g and not isNearSpawn(g) and not crateTooClose(g) then base = g end
			guard = guard + 1
		end
	end
	-- 4) вокруг точек спавна — это гарантированно в пределах карты
	if not base then
		local spawns = {}
		for _, cls in ipairs({ "info_player_start", "info_player_teamspawn", "info_player_deathmatch" }) do
			for _, ent in ipairs(ents.FindByClass(cls)) do
				if IsValid(ent) then spawns[#spawns + 1] = ent:GetPos() end
			end
		end
		if #spawns > 0 then
			local sp = spawns[math.random(#spawns)]
			for _ = 1, 12 do
				local ang = math.random() * math.pi * 2
				local d = math.random(300, 1500)
				local g = findGround(sp + Vector(math.cos(ang) * d, math.sin(ang) * d, 200))
				if g and not crateTooClose(g) then base = g break end
			end
			if not base then base = sp + Vector(0, 0, 40) end
		end
	end
	if not base then return end
	local crate = ents.Create("prop_physics")
	if not IsValid(crate) then return end
	local rare = math.random() < (CYBER.ChipSources.RareChance or 0.2)
	crate:SetModel(rare and (CYBER.ChipSources.RareModel or CRATE_MODEL) or CRATE_MODEL)
	crate:SetPos(base + Vector(math.random(-60, 60), math.random(-60, 60), 60))
	crate:Spawn()
	crate:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
	crate:SetNW2Bool("cyber_crate", true)
	crate:SetNW2Bool("cyber_crate_rare", rare)
	local cidx = crate:EntIndex()
	crateProps[cidx] = crate
	-- надёжное удаление по истечении срока жизни ящика
	timer.Simple(CYBER.ChipSources.CrateDespawn or 20, function()
		if IsValid(crate) then SafeRemoveEntity(crate) end
		crateProps[cidx] = nil
	end)
end

local function restartCrateTimer()
	timer.Remove("Cyber_CrateSpawn")
	timer.Create("Cyber_CrateSpawn", math.max(5, crateRespawnCvar:GetInt()), 0, spawnCrate)
end
restartCrateTimer()
cvars.AddChangeCallback("cyber_crate_respawn", restartCrateTimer, "Cyber_CrateRespawn")
-- снизили лимит — лишние ящики убираются сразу, а не через цикл спавна
cvars.AddChangeCallback("cyber_crate_max", function()
	timer.Simple(0, function() trimCrates(crateCap()) end)
end, "Cyber_CrateMax")

-- Сколько ящиков на карте и когда появится следующий — для HUD сканера.
timer.Create("Cyber_CrateInfo", 1, 0, function()
	pruneCrates()
	local count = math.Clamp(table.Count(crateProps), 0, 255)
	local nextIn = math.max(0, timer.TimeLeft("Cyber_CrateSpawn") or 0)
	for _, p in ipairs(player.GetAll()) do
		if IsValid(p) and p:GetNW2Bool("cyber_active", false) then
			net.Start("Cyber_CrateInfo")
			net.WriteUInt(count, 8)
			net.WriteFloat(nextIn)
			net.Send(p)
		end
	end
end)

function hasValidCrateNear(ply)
	if not IsValid(ply) then return false end
	local pos = ply:GetPos()
	local r = CYBER.ChipSources.SearchRadius or 150
	for idx, cr in pairs(crateProps) do
		if IsValid(cr) and cr:GetPos():DistToSqr(pos) <= r * r then return true end
	end
	return false
end

net.Receive("Cyber_Recycle", function(_, ply)
	if not IsValid(ply) or not ply:Alive() then return end
	if not ply:GetNW2Bool("cyber_active", false) then return end
	local src = CYBER.ChipSources
	local cd = src.CrateCooldown or 5
	if (ply.CyberRecycleCd or 0) > CurTime() then
		notify(ply, L(ply, "recycle_cd", math.ceil(ply.CyberRecycleCd - CurTime())))
		return
	end
	if not hasValidCrateNear(ply) then
		notify(ply, L(ply, "recycle_none"))
		return
	end
	ply.CyberRecycleCd = CurTime() + cd
	local closest
	local best = math.huge
	local pos = ply:GetPos()
	for idx, cr in pairs(crateProps) do
		if IsValid(cr) then
			local d = cr:GetPos():DistToSqr(pos)
			if d < best then best = d; closest = cr end
		end
	end
	local rareBonus = (IsValid(closest) and closest:GetNW2Bool("cyber_crate_rare", false))
		and (src.RareMult or 3) or 1
	local gain = math.floor(((src.ChipsPerCrate or 2) + ulevel(ply, "crates"))
		* math.max(1, chipsMultCvar:GetInt()) * rareBonus)
	grantChips(ply, gain)
	ply:EmitSound("buttons/button15.wav", 80, 100)
	if IsValid(closest) then
		SafeRemoveEntity(closest)
		crateProps[closest:EntIndex()] = nil
	end
	notify(ply, L(ply, "recycle_done", gain))
end)

-- Трата чипов на разовые баффы.
local BUFFS = {
	energy = { cost = 3 },
	speed = { cost = 5, dur = 20 },
}
net.Receive("Cyber_BuyBuff", function(_, ply)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end
	local kind = net.ReadString()
	local b = BUFFS[kind]
	if not b then return end
	local d = udata(ply)
	if (d.points or 0) < b.cost then
		notify(ply, L(ply, "buff_no_chips", b.cost))
		return
	end
	d.points = d.points - b.cost
	if kind == "energy" then
		local mx = batMaxFor(ply)
		ply.CyberBat = math.min(mx, (ply.CyberBat or 0) + mx * 0.5)
		ply:SetNW2Float("cyber_battery", ply.CyberBat)
	else
		ply.CyberBuffUntil = CurTime() + (b.dur or 20)
		apply(ply, true)
	end
	savePlayer(ply)
	sendUpgrades(ply)
	notify(ply, L(ply, "buff_bought", L(ply, "buff_" .. kind)))
end)

-- Взлом техники: устройство считает взломщика другом и атакует Combine.
local hackedNPCs = {}
local COMBINE_DEVICES = {
	npc_combine_s = true, npc_metropolice = true, npc_cscanner = true, npc_clawscanner = true,
	npc_manhack = true, npc_turret_floor = true, npc_turret_ceiling = true,
	npc_turret_ground = true, npc_strider = true, npc_hunter = true, npc_sentry = true,
}
local function nearestCombineFor(npc, owner)
	local best, bd
	for _, other in ipairs(ents.GetAll()) do
		if other ~= npc and IsValid(other) and other:Health() > 0
			and (COMBINE_DEVICES[other:GetClass()] or string.find(other:GetClass(), "hunter", 1, true)) and not hackedNPCs[other]
			and not (IsValid(owner) and npcFriendlyTo(other, owner)) then
			local d = other:GetPos():DistToSqr(npc:GetPos())
			if not bd or d < bd then best, bd = other, d end
		end
	end
	return best, bd
end
local function refreshHacked(npc)
	local owner = hackedNPCs[npc]
	if not IsValid(owner) then return end
	npc:AddEntityRelationship(owner, D_LI, 999)
	-- взломанные устройства не воюют друг с другом
	for other in pairs(hackedNPCs) do
		if other ~= npc and IsValid(other) then npc:AddEntityRelationship(other, D_LI, 999) end
	end
	local victim, bull = enemyVictim(npc)
	if IsValid(victim) and hackedNPCs[victim] then dropCombat(npc, victim, bull) end
	-- только дружественные владельцу NPC не должны выбирать устройство целью
	for _, other in ipairs(ents.FindInSphere(npc:GetPos(), 2500)) do
		if other ~= npc and IsValid(other) and (other:IsNPC() or other:IsNextBot())
			and not hackedNPCs[other] and npcFriendlyTo(other, owner) then
			pcall(function() npc:AddEntityRelationship(other, D_LI, 999) end)
			pcall(function() other:AddEntityRelationship(npc, D_LI, 999) end)
			if other.GetEnemy then
				local ov, ob = enemyVictim(other)
				if ov == npc then dropCombat(other, npc, ob) end
			end
			local nv, nb = enemyVictim(npc)
			if nv == other then dropCombat(npc, other, nb) end
		end
	end
	local target, d2 = nearestCombineFor(npc, owner)
	if IsValid(target) and d2 and d2 < 2500 * 2500 then
		npc:AddEntityRelationship(target, D_HT, 999)
		pcall(function() npc:SetEnemy(target) end)
	else
		pcall(function() npc:SetEnemy(NULL) end)
	end
end
net.Receive("Cyber_Hack", function(_, ply)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end
	local cfg = Cyber.Hack or {}
	local cost = cfg.Cost or 10
	if (ply.CyberBat or 0) < cost then
		notify(ply, L(ply, "no_battery"))
		return
	end
	local range = cfg.Range or 4000
	local eye = ply:EyePos()
	-- трассируем коробкой: на большой дистанции NPC уже не попадает точно в точку прицела
	local tr = util.TraceHull({
		start = eye,
		endpos = eye + ply:GetAimVector() * range,
		mins = Vector(-24, -24, -24),
		maxs = Vector(24, 24, 24),
		filter = ply,
		mask = MASK_SHOT,
	})
	local ent = tr.Entity
	if not IsValid(ent) or not Cyber.CanHackClass(ent:GetClass()) then
		notify(ply, L(ply, "hack_none"))
		return
	end
	if eye:DistToSqr(ent:GetPos()) > range * range then
		notify(ply, L(ply, "hack_none"))
		return
	end
	if ent:GetNW2Bool("cyber_hacked", false) then
		notify(ply, L(ply, "hack_already"))
		return
	end
	spendEnergy(ply, cost)
	ent:SetNW2Bool("cyber_hacked", true)
	ent:SetNW2Entity("cyber_hacked_owner", ply)
	-- для систем отношений ZBase: устройство встаёт на фракцию владельца
	if ply.ZBaseFaction then ent.ZBaseFaction = ply.ZBaseFaction end
	ent:SetColor(Color(80, 255, 200))
	hackedNPCs[ent] = ply
	refreshHacked(ent)
	ply:EmitSound("ambient/energy/spark1.wav", 80, 120)
	notify(ply, L(ply, "hack_done"))
end)
-- Подключение к JMod-устройству из его меню: забираем заряд в кибер-батарею
net.Receive("Cyber_JModCharge", function(_, ply)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end
	local ent = net.ReadEntity()
	if not IsValid(ent) then return end
	if string.find(ent:GetClass(), "ent_jack_gmod", 1, true) ~= 1 then return end
	if not isfunction(ent.GetElectricity) or not isfunction(ent.SetElectricity) then return end
	local cfg = Cyber.JMod or {}
	if ply:EyePos():DistToSqr(ent:GetPos()) > (cfg.Range or 400) ^ 2 then return end
	local have = tonumber(ent:GetElectricity()) or 0
	local maxB = batMaxFor(ply)
	local haveB = tonumber(ply.CyberBat) or 0
	local give = math.min(have, maxB - haveB)
	if give <= 0 then
		notify(ply, L(ply, have <= 0 and "jm_no_power" or "no_battery"))
		return
	end
	ent:SetElectricity(have - give)
	ply.CyberBat = haveB + give
	ply:SetNW2Float("cyber_battery", ply.CyberBat)
	ply:SetNW2Float("cyber_battery_max", maxB)
	notify(ply, L(ply, "jm_charged") .. math.floor(give))
end)

timer.Create("Cyber_HackedThink", 1, 0, function()
	for npc in pairs(hackedNPCs) do
		if not IsValid(npc) then hackedNPCs[npc] = nil
		else refreshHacked(npc) end
	end
end)

-- Турели и охотники перебивают цель каждый свой think, поэтому гасим вражду чаще
timer.Create("Cyber_HackedPacify", 0.2, 0, function()
	for npc in pairs(hackedNPCs) do
		if IsValid(npc) then
			local v, b = enemyVictim(npc)
			if IsValid(v) and hackedNPCs[v] then dropCombat(npc, v, b) end
			-- дружественные NPC рядом не должны держать взломанного в цели
			local owner = hackedNPCs[npc]
			if IsValid(owner) then
				for _, other in ipairs(ents.FindInSphere(npc:GetPos(), 700)) do
					if other ~= npc and IsValid(other) and (other:IsNPC() or other:IsNextBot())
						and not hackedNPCs[other] and npcFriendlyTo(other, owner) then
						local ov, ob = enemyVictim(other)
						if ov == npc then dropCombat(other, npc, ob) end
					end
				end
			end
		end
	end
end)

-- Полный сброс своих улучшений с возвратом потраченных чипов: cyber_reset
net.Receive("Cyber_Reset", function(_, ply)
	if not IsValid(ply) then return end

	local d = udata(ply)
	local had = false

	for _, key in ipairs(UP_ORDER) do
local lvl = math.Clamp(tonumber(d[key]) or 0, 0, upgradeMax(key))
		if lvl > 0 then
			had = true
			d[key] = 0
		end
	end

	local chips = tonumber(d.points) or 0
	if not had and chips <= 0 then
		notify(ply, L(ply, "no_upgrades"))
		return
	end

	d.points = 0
	savePlayer(ply)
	applyUpgrades(ply)
	sendUpgrades(ply)
	notify(ply, L(ply, "reset_done"))
end)

-- Перегрев: сбросить кулдауны щита и скана за чипы
net.Receive("Cyber_Overload", function(_, ply)
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then return end

	local cost = CYBER.Overload.Cost or 3
	local maxFreq = (CYBER.Overload.MaxFreq or 5)
	local now = CurTime()
	if (ply.CyberOverloadLast or 0) > now - maxFreq then
		notify(ply, L(ply, "overload_freq"))
		return
	end

	local d = udata(ply)
	if (d.points or 0) < cost then
		notify(ply, L(ply, "overload_chips", cost))
		return
	end

	ply.CyberShieldCd = 0
	ply.CyberScanCd = 0
	ply.CyberOverloadLast = now
	d.points = d.points - cost
	savePlayer(ply)
	sendUpgrades(ply)
	sendState(ply)
	notify(ply, L(ply, "overload_done"))
end)

-- Сброс одной ветки с возвратом потраченных на неё чипов
net.Receive("Cyber_Respec", function(_, ply)
	if not IsValid(ply) then return end
	local key = net.ReadString()

	local valid = false
	for _, k in ipairs(UP_ORDER) do
		if k == key then
			valid = true
			break
		end
	end
	if not valid then return end

	local d = udata(ply)
	local lvl = math.Clamp(tonumber(d[key]) or 0, 0, upgradeMax(key))
	if lvl <= 0 then
		notify(ply, L(ply, "no_upgrades"))
		return
	end

	local refund = lvl * (lvl + 1) / 2
	d[key] = 0
	d.points = (d.points or 0) + refund
	if key == "shield" and ply.CyberShieldOn then setShield(ply, false) end
	if key == "scan" and ply.CyberScanOn then
		ply.CyberScanOn = false
		sendScan(ply)
	end
	if key == "stealth" and ply.CyberStealthOn then
		ply.CyberStealthOn = false
		apply(ply, true)
	end
	savePlayer(ply)
	applyUpgrades(ply)
	sendUpgrades(ply)
	sendState(ply)
	notify(ply, L(ply, "respec_done", refund))
end)

-- Переключатель сохранения прокачки (настройка клиента)
net.Receive("Cyber_SaveToggle", function(_, ply)
	if not IsValid(ply) then return end
	local on = net.ReadBool()
	local d = udata(ply)
	d.save = on
	savePlayer(ply)
	notify(ply, L(ply, on and "saving_on" or "saving_off"))
end)

-- Язык интерфейса приходит с клиента
net.Receive("Cyber_Lang", function(_, ply)
	local lang = net.ReadString()
	if IsValid(ply) and (lang == "ru" or lang == "en") then
		ply.CyberLang = lang
	end
end)

-- Переключатель сообщений в чат (по умолчанию выключены)
net.Receive("Cyber_ChatToggle", function(_, ply)
	if IsValid(ply) then
		ply.CyberChat = net.ReadBool()
	end
end)

-- Клиентские настройки сохраняются в файл игрока по SteamID
net.Receive("Cyber_Settings", function(_, ply)
	if not IsValid(ply) then return end

	local cfg = net.ReadTable()
	if not istable(cfg) then return end

	local d = udata(ply)
	d.cfg = cfg
	savePlayer(ply)
end)

-- Клиент после рефреша скриптов просит своё состояние заново
net.Receive("Cyber_Request", function(_, ply)
	if IsValid(ply) then sendUpgrades(ply) end
end)
-- Бесконечные патроны для arccw_apex_havoc в кибер-режиме (переключатель в F3)
net.Receive("Cyber_Havoc", function(_, ply)
	if IsValid(ply) then
		ply.CyberHavocAmmo = net.ReadBool()
	end
end)

-- Рывок держит скорость на склонах: каждый кадр снимаем «заземление» и обновляем импульс
hook.Add("Think", "Cyber_DashSustain", function()
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply.CyberDashVel then
			local maxd = ply.CyberDashMax or 787
			local reached = ply.CyberDashStart and ply:GetPos():DistToSqr(ply.CyberDashStart) >= maxd * maxd
			if (ply.CyberDashEnd or 0) > CurTime() and ply:Alive() and not reached then
				ply:SetGroundEntity(NULL)
				-- держим только горизонталь рывка: вертикаль держим на нуле,
				-- чтобы прыжок/падение не уводили рывок вверх или вниз
				ply:SetVelocity(Vector(ply.CyberDashVel.x, ply.CyberDashVel.y, 0))
			else
				-- гасим остаточный импульс, иначе после рывка уносит по инерции
				if ply:Alive() then ply:SetVelocity(ply:GetVelocity() * 0.1) end
				ply.CyberDashVel = nil
				ply.CyberDashStart = nil
				ply.CyberDashMax = nil
			end
		end
	end
end)

-- Поза рывка: серверный CalcMainActivity — клиентский результат в третьем лице не виден
hook.Add("CalcMainActivity", "Cyber_DashAnim", function(ply, vel)
	if IsValid(ply) and ply:GetNW2Bool("cyber_dashing", false) and not ply:InVehicle() then
		local seq = ply:SelectWeightedSequence(ACT_MP_SWIM)
		if seq and seq ~= -1 then return ACT_MP_SWIM, -1 end
	end
end)

hook.Add("Think", "Cyber_HavocAmmo", function()
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetNW2Bool("cyber_active", false)
			and ply.CyberHavocAmmo ~= false then

			local wep = ply:GetActiveWeapon()
			if IsValid(wep) and wep:GetClass() == "arccw_apex_havoc" then
				local maxClip = wep:GetMaxClip1()
				if maxClip and maxClip > 0 and wep:Clip1() < maxClip then
					wep:SetClip1(maxClip)
				end
			end
		end
	end
end)

-- Гарантия: даже если чужой ИИ всё равно стреляет, урон между своими не проходит
hook.Add("EntityTakeDamage", "Cyber_HackedFriendlyFire", function(target, dmg)
	local att = dmg:GetAttacker()
	if not IsValid(target) or not IsValid(att) or att:IsPlayer() then return end
	local vt, at = hackedNPCs[target], hackedNPCs[att]
	if not (vt or at) then return end
	if vt and at then return true end
	-- входящий урон по взломанному от дружественного NPC не проходит
	if vt and npcFriendlyTo(att, vt) then return true end
end)
-- Сервоприводы: шаг кибер-солдата раздаёт сервер — его слышат все в радиусе,
-- включая владельца. Клиент свою копию шага не играет (см. client.lua), поэтому
-- дубля нет; тон зависит от поверхности под ногами.
local SERVO_STEP = "cyber/servo_step2.wav"

local function servoStepPitch(ply)
	local pitch = 96 + math.Clamp(ply:GetVelocity():Length2D() / 450, 0, 1) * 8
	local tr = util.TraceLine({
		start = ply:GetPos() + Vector(0, 0, 8),
		endpos = ply:GetPos() - Vector(0, 0, 24),
		mask = MASK_SOLID,
		filter = ply,
	})
	if tr.Hit and tr.HitSurface then
		local nm = string.lower(tr.HitSurface:GetName() or "")
		if string.find(nm, "metal") or string.find(nm, "concrete") or string.find(nm, "tile") or string.find(nm, "glass") then
			return 108
		elseif string.find(nm, "wood") or string.find(nm, "carpet") or string.find(nm, "cloth") then
			return 98
		elseif string.find(nm, "grass") or string.find(nm, "dirt") or string.find(nm, "sand") or string.find(nm, "mud") then
			return 86
		end
	end
	return pitch
end

hook.Add("PlayerFootstep", "Cyber_ServoSteps", function(ply)
	if not IsValid(ply) or not ply:GetNW2Bool("cyber_active", false) then return end
	-- в стелсе и noclip шагов нет: штатный звук всё равно гасим
	if not (ply.CyberStealthOn or ply:GetMoveType() == MOVETYPE_NOCLIP) then
		-- Entity:EmitSound: (файл, уровень, тон, громкость). Слышат все в радиусе,
		-- включая владельца; клиент свою копию шага больше не играет.
		ply:EmitSound(SERVO_STEP, 70, servoStepPitch(ply), 0.45)
	end
	return true
end)

-- API для модулей: локальные функции ядра иначе не видны из modules/.
Cyber.API = Cyber.API or {}
Cyber.API.Notify = notify
Cyber.API.GrantChips = grantChips
Cyber.API.SendUpgrades = sendUpgrades
