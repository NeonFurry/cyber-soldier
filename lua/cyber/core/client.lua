-- Клиентская часть Cyber OS: HUD, способности, прокачка, меню, загрузка, ночное видение
local ACCENT = Color(0, 240, 255)
local VIOLET = Color(150, 110, 255)
local RED = Color(255, 80, 90)
local GREY = Color(200, 200, 210)
local shownHP, shownArmor = 0, 0
local lastHealth, hitFlashUntil = 0, 0
local fontScale = 0
local shieldOn, shieldCd, scanOn, scanCd = false, 0, false, 0
local dashCd, empCd = 0, 0
local stealthOn, stealthCd = false, 0
local empCastUntil, empCastOrigin = 0, Vector(0, 0, 0)
local empCastRange = 0
local scanTargets = {}
local chipGainUntil, chipGainNum = 0, 0
local crateCount, crateNextTo = 0, 0
local upgrades = { points = 0 }
local toggleMenu
local bootStart, bootUntil = 0, 0
local nvOn = false
local nvLight
local nvRetry = 0
-- Ночное видение целиком настраивается конварами: засветка зависит от карты
-- и настроек HDR, подбирать удобнее вживую.
local nvCfg = Cyber.NV or {}
CreateClientConVar("cyber_nv_brightness", tostring(nvCfg.Brightness or 0.1), true, false)
CreateClientConVar("cyber_nv_fov", tostring(nvCfg.FOV or 120), true, false)
CreateClientConVar("cyber_nv_range", tostring(nvCfg.FarZ or 8000), true, false)
CreateClientConVar("cyber_nv_ambient", tostring(nvCfg.Ambient or 10), true, false)
CreateClientConVar("cyber_nv_tint", tostring(nvCfg.Tint or 22), true, false)
local nvCache = {}

local function nvApply(light)
	local b = math.Clamp(GetConVar("cyber_nv_brightness"):GetFloat(), 0.02, 4)
	local f = math.Clamp(GetConVar("cyber_nv_fov"):GetFloat(), 20, 170)
	local r = math.Clamp(GetConVar("cyber_nv_range"):GetFloat(), 200, 12000)
	if nvCache.b ~= b then light:SetBrightness(b); nvCache.b = b end
	if nvCache.f ~= f then light:SetFOV(f); nvCache.f = f end
	if nvCache.r ~= r then light:SetFarZ(r); nvCache.r = r end
end

-- Возврат к значениям из config.lua, если ручная подстройка зашла в тупик.
concommand.Add("cyber_nv_reset", function()
	local d = { brightness = nvCfg.Brightness or 0.1, fov = nvCfg.FOV or 120,
		range = nvCfg.FarZ or 8000, ambient = nvCfg.Ambient or 10, tint = nvCfg.Tint or 22 }
	for k, v in pairs(d) do
		RunConsoleCommand("cyber_nv_" .. k, tostring(v))
	end
	print("[cyber] ночное видение: значения из config.lua")
end)
-- У ProjectedTexture нет SetName, поэтому «свой» свет по имени не найти.
-- При перезагрузке Lua сущность остаётся в мире; штатно её гасит ShutDown,
-- а если скрипт перезагружали в обход него — есть команда cyber_nv_clear.
hook.Add("ShutDown", "Cyber_NVGOff", function()
	if IsValid(nvLight) then nvLight:Remove() end
	nvLight = nil
end)
concommand.Add("cyber_nv_clear", function()
	local n = 0
	for _, e in ipairs(ents.FindByClass("projectedtexture")) do
		if IsValid(e) then e:Remove(); n = n + 1 end
	end
	print("[cyber] удалено проекционных источников: " .. n)
end)
local arcwBarsOff = false
local arcwMinimalOff = false
local function setNV(on)
	nvOn = on
	if not on then
	
	if IsValid(nvLight) then nvLight:Remove() 
end
	
	nvLight = nil
	
	return
	end
	if IsValid(nvLight) then 
return 
end
	local ok, light = pcall(ProjectedTexture)
	if not ok or not IsValid(light) then 
return 
end
	light:SetTexture("effects/flashlight001")
	light:SetColor(Color(150, 255, 170))
	light:SetEnableShadows(false)
	nvCache = {}
	nvApply(light)
	nvLight = light
end
local hudScaleCvar = CreateClientConVar("cyber_hud_scale", "1", true, false)
local paletteCvar = CreateClientConVar("cyber_hud_palette", "default", true, false)
local function hudScale()
	return math.Clamp(hudScaleCvar:GetFloat(), 0.8, 1.25)
end
local function paletteContrast()
	return paletteCvar:GetString() == "contrast"
end
local PALETTES = {
	default = { accent = { 0, 240, 255 }, violet = { 150, 110, 255 }, red = { 255, 80, 90 } },
	contrast = { accent = { 80, 170, 255 }, violet = { 210, 130, 255 }, red = { 255, 150, 40 } },
}
local function applyPalette()
	local p = PALETTES[paletteCvar:GetString()] or PALETTES.default
	ACCENT.r, ACCENT.g, ACCENT.b = p.accent[1], p.accent[2], p.accent[3]
	VIOLET.r, VIOLET.g, VIOLET.b = p.violet[1], p.violet[2], p.violet[3]
	RED.r, RED.g, RED.b = p.red[1], p.red[2], p.red[3]
end
applyPalette()
cvars.AddChangeCallback("cyber_hud_palette", applyPalette, "Cyber_Palette")

local function ensureFonts()
	local base = math.Clamp(ScrH() / 1080, 0.7, 2)
	local hs = math.Clamp(hudScaleCvar:GetFloat(), 0.8, 1.25)
	local s = base * hs
	local key = math.Round(ScrH() / 10) .. "_" .. math.Round(hs * 100)
	if fontScale == key then 
return 
end
	fontScale = key
	surface.CreateFont("CyberHUD_Value", { font = "Consolas", size = math.max(math.Round(30 * s), 24), weight = 800 })
	surface.CreateFont("CyberHUD_Label", { font = "Consolas", size = math.max(math.Round(15 * s), 14), weight = 600 })
	surface.CreateFont("CyberHUD_Big", { font = "Consolas", size = math.max(math.Round(46 * s), 36), weight = 800 })
	surface.CreateFont("CyberHUD_Tiny", { font = "Consolas", size = math.max(math.Round(12 * s), 13), weight = 500 })
	surface.CreateFont("CyberHUD_Chip", { font = "Consolas", size = math.max(math.Round(16 * s), 15), weight = 700 })
	surface.CreateFont("CyberDeath_Cause", { font = "Consolas", size = math.max(math.Round(26 * s), 20), weight = 800 })
	surface.CreateFont("CyberMenu_Name", { font = "Segoe UI", size = math.max(math.Round(21 * base), 19), weight = 800 })
	surface.CreateFont("CyberMenu_Small", { font = "Segoe UI", size = math.max(math.Round(16 * base), 15), weight = 500 })
	surface.CreateFont("CyberMenu_Section", { font = "Segoe UI", size = math.max(math.Round(15 * base), 14), weight = 800 })
end
local function isCyber(ply)
	return IsValid(ply) and ply:GetNW2Bool("cyber_active", false)
end-- ── Язык ──
local langCvar = 
CreateClientConVar("cyber_lang", Cyber.DefaultLang or "en", true, false)
local function L(key, ...)
	local s = Cyber.L(key, langCvar:GetString())
	if select("#", ...) > 0 then s = string.format(s, ...) 
end
	return s
end
local function formatMeters(units)
	local m = (units or 0) * 0.0254
	if m < 10 then 
return string.format("%.1f %s", m, L("meters")) 
end
	return string.format("%.0f %s", m, L("meters"))
end
local function infoOf(key)
	local info = (Cyber.Upgrades.Info and Cyber.Upgrades.Info[key]) or {}
	local lang = langCvar:GetString()
	local name = info.Name and (info.Name[lang] or info.Name.en) or string.upper(key)
	local desc = info.Desc and (info.Desc[lang] or info.Desc.en) or ""
	return name, desc
end
local function pushLang()
	net.Start("Cyber_Lang")
	net.WriteString(langCvar:GetString())
	net.SendToServer()
end
timer.Simple(2, pushLang)
cvars.AddChangeCallback("cyber_lang", pushLang, "Cyber_PushLang")-- ── Чат, клавиши ──
local chatCvar = 
CreateClientConVar("cyber_chat", "0", true, false)
local menuKeyCvar = 
CreateClientConVar("cyber_menu_key", tostring(KEY_F3), true, false)
local keyScanCvar = 
CreateClientConVar("cyber_key_scan", tostring(KEY_F), true, false)
local keyShieldCvar = 
CreateClientConVar("cyber_key_shield", tostring(KEY_M), true, false)
local keyDashCvar = 
CreateClientConVar("cyber_key_dash", tostring(KEY_X), true, false)
local keyEmpCvar = 
CreateClientConVar("cyber_key_emp", tostring(KEY_Y), true, false)
local keyStealthCvar = 
CreateClientConVar("cyber_key_stealth", tostring(KEY_C), true, false)
local keyNvgCvar = 
CreateClientConVar("cyber_key_nvg", tostring(KEY_N), true, false)
local keyHackCvar = CreateClientConVar("cyber_key_hack", tostring(KEY_H), true, false)
local keyCaptureTarget = nil
local function keyName(cvar)
	local code = tonumber(cvar:GetString()) or 0
	return string.upper(input.GetKeyName(code) or "?")
end
-- Клавиши и кнопки мыши: MOUSE_LEFT..MOUSE_5 (107..111) проверяются иначе
local function keyDown(code)
	code = tonumber(code)
	if not code then return false end
	if code >= 107 and code <= 111 then return input.IsMouseDown(code) end
	return input.IsKeyDown(code)
end
hook.Add("GUIMousePressed", "Cyber_KeyCapture", function(code)
	if not keyCaptureTarget then return end
	if code < 108 or code > 111 then return end
	local target = keyCaptureTarget
	keyCaptureTarget = nil
	RunConsoleCommand(target:GetName(), tostring(code))
	return true
end)
-- Надёжный опрос мыши: VGUI не всегда отдаёт Mouse4/Mouse5 в GUIMousePressed
hook.Add("Think", "Cyber_KeyCaptureMouse", function()
	if not keyCaptureTarget then return end
	if not IsValid(Cyber.Menu) then keyCaptureTarget = nil return end
	for code = 108, 111 do
		if input.IsMouseDown(code) then
			local target = keyCaptureTarget
			keyCaptureTarget = nil
			RunConsoleCommand(target:GetName(), tostring(code))
			return
		end
	end
end)
local function pushChat()
	net.Start("Cyber_ChatToggle")
	net.WriteBool(chatCvar:GetBool())
	net.SendToServer()
end
timer.Simple(2, pushChat)
cvars.AddChangeCallback("cyber_chat", pushChat, "Cyber_PushChat")
local function notify(msg)
	if chatCvar:GetBool() then
	
	chat.AddText(Color(0, 240, 255), "[CYBER] ", color_white, msg)
	end
end-- ── Способности ──
local ABILITY_SHIELD, ABILITY_SCAN = 1, 2
local ABILITY_DASH, ABILITY_EMP = 3, 4
local ABILITY_STEALTH = 5
local function sendAbility(id)
	if isCyber(LocalPlayer()) then
	
	net.Start("Cyber_Ability")
	
	net.WriteUInt(id, 4)
	
	net.SendToServer()
	end
end
local function inputFree()
	if vgui.CursorVisible() then 
return false 
end
	local focus = vgui.GetKeyboardFocus()
	if IsValid(focus) and focus.GetText ~= nil then 
return false 
end
	-- не перехватываем клавиши, пока открыто колесо THE FINALS Multi-Device
	local ply = LocalPlayer()
	local wep = IsValid(ply) and ply:GetActiveWeapon()
	if IsValid(wep) and isfunction(wep.GetMenuOpen) then
	
	local ok, open = pcall(wep.GetMenuOpen, wep)
	
	if ok and open then 
return false 
end
	end
	return true
end
local prevF, prevM, prevF3, prevN = false, false, false, false
local prevDash, prevEmp = false, false
local prevStealth = false
local dashFxAt, dashRel = -1e9, 0
net.Receive("Cyber_DashCast", function()
	dashRel = net.ReadFloat()
	dashFxAt = CurTime()
	-- звук рывка у самого игрока: играем на клиенте, без задержки сети
	local ply = LocalPlayer()
	if IsValid(ply) then
		ply:EmitSound("cyber/dash_swing.wav", 78, math.random(98, 104), 0.85)
	end
end)
-- ── Вид от первого лица при рывке ──
-- dashRel приходит с сервера относительно взгляда: 0 — вперёд, +pi/2 — влево.
-- Влево/вправо кренятся и камера, и вьюмодель; вперёд/назад — только лёгкая просадка.
local DASH_FX_TIME = 0.6
local DASH_FX_RISE = 0.12

-- Плавная кривая: быстрый, но мягкий подъём и длинный спад.
-- Раньше k = (1 - t)^2 давал максимум сразу в первом кадре, отсюда резкость.
local function dashCurve(t)
	if t <= 0 then return 0 end
	if t < DASH_FX_RISE then
		local u = t / DASH_FX_RISE
		return u * u * (3 - 2 * u)
	end
	local u = (t - DASH_FX_RISE) / (DASH_FX_TIME - DASH_FX_RISE)
	return math.max(0, 1 - u) ^ 2
end

local function dashFx()
	if dashFxAt < 0 then return nil end
	local t = CurTime() - dashFxAt
	if t < 0 or t > DASH_FX_TIME then return nil end
	return dashCurve(t), math.sin(dashRel), math.cos(dashRel)
end

-- Enhanced ThirdPerson (workshop 2593095865) возвращает свой CalcView,
-- и при включённом thirdperson_etp наш view перебивал его: камера не отъезжала.
local function thirdPersonActive()
	local cv = GetConVar("thirdperson_etp")
	return cv ~= nil and cv:GetBool()
end

hook.Add("CalcView", "Cyber_DashCam", function(ply, pos, angles, fov)
	if not IsValid(ply) or ply ~= LocalPlayer() then return end
	if thirdPersonActive() or ply:InVehicle() then return end
	local k, side, fwd = dashFx()
	if not k then return end
	local view = {}
	view.origin = pos
	-- положительный roll кренит вид вправо; влево отзывается отрицательным
	view.angles = Angle(angles.p - fwd * 1.5 * k, angles.y, angles.r - side * 8 * k)
	view.fov = fov + 5 * k
	return view
end)

hook.Add("CalcViewModelView", "Cyber_DashVM", function(_, _, _, _, pos, ang)
	local ply = LocalPlayer()
	if not IsValid(ply) or thirdPersonActive() then return end
	local k, side, fwd = dashFx()
	if not k then return end
	-- модель уводится в сторону рывка, слегка проседает и кренится
	local off = ang:Right() * (-side * 5 * k) + ang:Up() * (-2.5 * k) + ang:Forward() * (-fwd * 2 * k)
	return pos + off, Angle(ang.p, ang.y, ang.r - side * 11 * k)
end)

-- Размытие и цветокоррекция рывка. Рисуем в RenderScreenspaceEffects:
-- HUD появляется позже, поэтому интерфейс не выгорает.
local blurMat
hook.Add("RenderScreenspaceEffects", "Cyber_DashBlur", function()
	local k, side, fwd = dashFx()
	if not k or k < 0.015 then return end

	blurMat = blurMat or Material("pp/blurscreen")
	local w, h = ScrW(), ScrH()

	if blurMat then
		render.UpdateScreenEffectTexture()
		surface.SetMaterial(blurMat)

		-- основной направленный смаз вдоль рывка (сильный)
		local dx = -side * w * 0.085 * k
		local dy = fwd * h * 0.075 * k
		local pad = 60

		surface.SetDrawColor(255, 255, 255, math.floor(150 * k))
		for i = 1, 7 do
			local f = i / 7
			surface.DrawTexturedRect(-dx * f - pad, -dy * f - pad, w + pad * 2, h + pad * 2)
		end

		-- хроматическая аберрация: красный и синий слои со встречным сдвигом
		surface.SetDrawColor(255, 0, 0, math.floor(46 * k))
		for i = 1, 4 do
			local f = i / 4
			local ox = -side * w * 0.012 * k - dx * f
			local oy = fwd * h * 0.010 * k - dy * f
			surface.DrawTexturedRect(ox - pad, oy - pad, w + pad * 2, h + pad * 2)
		end
		surface.SetDrawColor(0, 90, 255, math.floor(46 * k))
		for i = 1, 4 do
			local f = i / 4
			local ox = side * w * 0.012 * k - dx * f
			local oy = -fwd * h * 0.010 * k - dy * f
			surface.DrawTexturedRect(ox - pad, oy - pad, w + pad * 2, h + pad * 2)
		end
	end

	-- усиленный motion blur
	DrawMotionBlur(0.8 + 1.2 * k, math.Clamp(0.9 + 1.3 * k, 0, 1), 0.1)

	-- насыщенная засветка по движению
	DrawColorModify({
		["$pp_colour_addr"] = 0.015 * k,
		["$pp_colour_addg"] = 0.06 * k,
		["$pp_colour_addb"] = 0.10 * k,
		["$pp_colour_brightness"] = 0.05 * k,
		["$pp_colour_contrast"] = 1 + 0.18 * k,
		["$pp_colour_colour"] = 1 + 0.16 * k,
	})
end)

-- Световой след рывка: штрихи уходят наружу по направлению движения,
-- как будто экран смазывает поток.
hook.Add("HUDPaint", "Cyber_DashLines", function()
	local k, side, fwd = dashFx()
	if not k or k < 0.02 then return end

	local w, h = ScrW(), ScrH()
	local cx, cy = w * 0.5, h * 0.5
	local diag = math.sqrt(w * w + h * h) * 0.5
	local base = math.atan2(-side, fwd)
	local sweep = (CurTime() * 2.6) % 1

	for pass = 1, 3 do
		local count = pass == 1 and 40 or (pass == 2 and 20 or 10)
		local alpha = math.floor((pass == 1 and 80 or (pass == 2 and 46 or 150)) * k)
		if pass == 3 then
			surface.SetDrawColor(225, 246, 255, alpha)
		else
			surface.SetDrawColor(140, 225, 255, alpha)
		end
		for i = 0, count - 1 do
			local a = (i / count) * math.pi * 2 + base
			local seed = math.sin(i * 2.37 + pass)
			local start = 0.30 + 0.10 * seed + sweep * 0.20
			local r0 = diag * start
			local r1 = r0 + diag * (0.10 + 0.34 * k) * (1 + 0.45 * seed)
			surface.DrawLine(cx + math.cos(a) * r0, cy + math.sin(a) * r0,
				cx + math.cos(a) * r1, cy + math.sin(a) * r1)
		end
	end

	-- мягкое свечение по кромкам
	surface.SetDrawColor(70, 210, 255, math.floor(26 * k))
	surface.DrawRect(0, 0, w, 3)
	surface.DrawRect(0, h - 3, w, 3)
	surface.DrawRect(0, 0, 3, h)
	surface.DrawRect(w - 3, 0, 3, h)
end)

-- Поза рывка как в Yesclip: во время рывка играем «плавательную» (noclip) анимацию.
hook.Add("CalcMainActivity", "Cyber_DashAnim", function(ply, vel)
	if IsValid(ply) and ply:GetNW2Bool("cyber_dashing", false) and not ply:InVehicle() then
		return ACT_MP_SWIM, -1
	end
end)
-- Третье лицо: ставим позу прямо перед отрисовкой игрока.
-- Хук UpdateAnimation не используем: Glue Library перехватывает все такие
-- хуки и печатает "[Glue] Hook '…' reordered" при каждой перезагрузке.
hook.Add("PrePlayerDraw", "Cyber_DashAnim3P", function(ply)
	if not IsValid(ply) or not ply:GetNW2Bool("cyber_dashing", false) or ply:InVehicle() then return end
	local seq = ply:SelectWeightedSequence(ACT_MP_SWIM)
	if seq and seq ~= -1 then
		ply:SetSequence(seq)
		ply:SetCycle((CurTime() * 0.9) % 1)
	end
end)
-- Амортизаторы: свой «шлепок» приземления не слушаем (сервер гасит его остальным)
hook.Add("OnPlayerHitGround", "Cyber_ShockLanding", function(ply, inWater, onFloater, speed)
	if ply ~= LocalPlayer() then return end
	if (upgrades.shock or 0) > 0 then return true end
end)
-- На нуле заряда Shift не даёт бег и не проигрывает анимацию
hook.Add("StartCommand", "Cyber_BlockSprintEmpty", function(ply, cmd)
	if IsValid(ply) and ply == LocalPlayer() and ply:GetNW2Bool("cyber_empty", false) then
		local btns = cmd:GetButtons()
		if bit.band(btns, IN_SPEED) ~= 0 then
			cmd:SetButtons(bit.band(btns, bit.bnot(IN_SPEED)))
		end
	end
end)
-- ArcCW смотрит KeyDown уже в предсказании, поэтому дублируем в CreateMove
hook.Add("CreateMove", "Cyber_BlockSprintEmptyMove", function(cmd)
	local ply = LocalPlayer()
	if IsValid(ply) and ply:GetNW2Bool("cyber_empty", false) then
		cmd:RemoveKey(IN_SPEED)
	end
end)
-- ArcCW решает спринт по InSprint: при 0% принудительно выключаем его у оружия
hook.Add("Think", "Cyber_ArcCWNoSprint", function()
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:GetNW2Bool("cyber_empty", false) then return end
	local wep = ply:GetActiveWeapon()
	if not IsValid(wep) or wep.CyberNoSprint or not isfunction(wep.InSprint) then return end
	wep.CyberNoSprint = true
	local base = wep.InSprint
	wep.InSprint = function(self)
		if IsValid(ply) and ply:GetNW2Bool("cyber_empty", false) then return false end
		return base(self)
	end
end)
hook.Add("Think", "Cyber_Abilities", function()
	local menuKey = tonumber(menuKeyCvar:GetString()) or KEY_F3
	local f3 = keyDown(menuKey)
	local f = keyDown(tonumber(keyScanCvar:GetString()) or KEY_F)
	local m = keyDown(tonumber(keyShieldCvar:GetString()) or KEY_M)
	local x = keyDown(tonumber(keyDashCvar:GetString()) or KEY_X)
	local y = keyDown(tonumber(keyEmpCvar:GetString()) or KEY_Y)
	local s = keyDown(tonumber(keyStealthCvar:GetString()) or KEY_C)
	local n = keyDown(tonumber(keyNvgCvar:GetString()) or KEY_N)
	if f3 and not prevF3 then
	
	local focus = vgui.GetKeyboardFocus()
	
	if not (IsValid(focus) and focus.GetText ~= nil) then toggleMenu() 
end
	end
	prevF3 = f3
	if not inputFree() then
	
	prevF, prevM, prevN = f, m, n
	prevStealth = s
	
	return
	end
	if f and not prevF then sendAbility(ABILITY_SCAN) 
end
	if m and not prevM then sendAbility(ABILITY_SHIELD) 
end
	if x and not prevDash then sendAbility(ABILITY_DASH) 
end
	if y and not prevEmp then sendAbility(ABILITY_EMP) 
end
	if s and not prevStealth then sendAbility(ABILITY_STEALTH) 
end
	local ply = LocalPlayer()
	if n and not prevN and IsValid(ply) and ply:Alive() and isCyber(ply) then
		if ply:GetNW2Bool("cyber_empty", false) then
			-- нет заряда: ПНВ недоступен
		else
			setNV(not nvOn)
		end
	end
	prevF, prevM, prevN = f, m, n
	prevDash = x
	prevEmp = y
	prevStealth = s
end)
concommand.Add("cyber_scan", function() sendAbility(ABILITY_SCAN) 
end)
concommand.Add("cyber_shield", function() sendAbility(ABILITY_SHIELD) 
end)
concommand.Add("cyber_dash", function() sendAbility(ABILITY_DASH) 
end)
concommand.Add("cyber_emp", function() sendAbility(ABILITY_EMP) 
end)
concommand.Add("cyber_stealth", function() sendAbility(ABILITY_STEALTH) 
end)
local function sendRecycle()
	net.Start("Cyber_Recycle")
	net.SendToServer()
end
concommand.Add("cyber_recycle", function() sendRecycle() 
end)
local prevE = false
hook.Add("Think", "Cyber_RecycleThink", function()
	if not inputFree() then
		prevE = input.IsKeyDown(KEY_E)
		return
	end
	local e = input.IsKeyDown(KEY_E)
	if e and not prevE then sendRecycle() end
	prevE = e
end)
-- Резервный триггер: срабатывает при реальном использовании (E / +use)
hook.Add("PlayerBindPress", "Cyber_RecycleUse", function(_, bind, pressed)
	if not pressed then return end
	if bind == "+use" or bind == "impulse 100" then
		if inputFree() then sendRecycle() end
	end
end)
local function sendHack()
	net.Start("Cyber_Hack")
	net.SendToServer()
end
concommand.Add("cyber_hack", sendHack)
local prevHack = false
hook.Add("Think", "Cyber_HackKey", function()
	local key = tonumber(keyHackCvar:GetString()) or KEY_H
	local h = keyDown(key)
	if inputFree() and h and not prevHack then sendHack() end
	prevHack = h
end)
hook.Add("PlayerBindPress", "Cyber_BlockFlashlight", function(_, bind, pressed)
	if pressed and bind == "impulse 100" and isCyber(LocalPlayer()) then
	
	return true
	end
-- Кнопка «Подключиться» в меню JMod «Modify Connections»
timer.Create("Cyber_JModMenu", 0.4, 0, function()
	local ply = LocalPlayer()
	if not IsValid(ply) or not isCyber(ply) then return end
	for _, f in ipairs(vgui.GetWorldPanel():GetChildren()) do
		if IsValid(f) and f.GetTitle and not f.CyberChargeBtn then
			local idx = string.match(f:GetTitle() or "", "^Modify Connections %[(%d+)%]$")
			if idx then
				local ent = Entity(tonumber(idx))
				if IsValid(ent) and isfunction(ent.GetElectricity) then
					local btn = vgui.Create("DButton", f)
					btn:SetText(L("jm_connect"))
					btn:SetHeight(22)
					btn:Dock(BOTTOM)
					btn:DockPadding(2, 2, 2, 2)
					btn.CyberChargeBtn = true
					f.CyberChargeBtn = btn
					btn.DoClick = function()
						if not IsValid(ent) then return end
						net.Start("Cyber_JModCharge")
						net.WriteEntity(ent)
						net.SendToServer()
					end
				end
			end
		end
	end
end)

end)-- Сервоприводы: звук шага синхронизирован с движением модели
concommand.Add("cyber_servo_debug", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then 
return 
end
	print(string.format(
	
	"[CYBER] speed=%.1f cycle=%.3f seq=%s rate=%.3f ground=%s cyber=%s",
	
	ply:GetVelocity():Length2D(),
	
	ply:GetCycle(),
	
	tostring(ply:GetSequence()),
	
	(ply.GetPlaybackRate and ply:GetPlaybackRate()) or -1,
	
	tostring(ply:IsOnGround()),
	
	tostring(isCyber(ply))
	))
end)
concommand.Add("cyber_servo_test", function()
	local ply = LocalPlayer()
	if IsValid(ply) then
	
	ply:EmitSound("cyber/servo_step2.wav", 52, 100, 0.06)
	end
end)
-- Шаги сервоприводов играются на клиенте по фазе анимации: звук попадает в
-- момент касания стопы, не зависит от пинга и не дублируется сервером.
-- Штатный шаг гасим для всех кибер-игроков, иначе будет два звука подряд.
hook.Add("PlayerFootstep", "Cyber_ServoSteps", function(ply)
	if not IsValid(ply) or not isCyber(ply) then
		return
	end
	return true
end)

local STEP_WAV = "cyber/servo_step2.wav"
local stepState = {}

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

-- Фазы цикла, на которых стопа касается земли; запасной путь — по дистанции,
-- если анимацию двигает сторонняя библиотека и GetCycle не меняется.
hook.Add("Think", "Cyber_ServoStepsAnim", function()
	local now = CurTime()
	for _, ply in ipairs(player.GetAll()) do
		if not IsValid(ply) then
			stepState[ply] = nil
		else
			local s = stepState[ply]
			if not s then
				s = { seq = -1, cycle = 0, dist = 0, t = now }
				stepState[ply] = s
			end
			local speed = ply:GetVelocity():Length2D()
			local dt = math.Clamp(now - s.t, 0, 0.1)
			s.t = now
			local silent = (ply == LocalPlayer() and stealthOn)
				or ply:GetNW2Bool("cyber_stealth", false)
				or ply:GetMoveType() == MOVETYPE_NOCLIP
			if not (isCyber(ply) and ply:Alive() and ply:IsOnGround() and speed > 20 and not silent) then
				s.seq = -1
			else
				local seq, cyc = ply:GetSequence(), ply:GetCycle()
				local stepped = false
				if seq ~= s.seq then
					s.seq, s.cycle, s.dist = seq, cyc, 0
				elseif cyc ~= s.cycle then
					local prev = s.cycle
					s.cycle, s.dist = cyc, 0
					for _, ph in ipairs(Cyber.StepPhases or { 0.25, 0.75 }) do
						if ph >= 1 then
							if cyc < prev - 0.5 then stepped = true end
						elseif prev < ph and cyc >= ph then
							stepped = true
						end
					end
				else
					s.dist = s.dist + speed * dt
					if s.dist >= (Cyber.StepLength or 90) then
						s.dist, stepped = 0, true
					end
				end
				if stepped then
					ply:EmitSound(STEP_WAV, 70, servoStepPitch(ply), 0.45)
				end
			end
		end
	end
end)

-- Гул сервомотора слышит только владелец: он привязан к управлению, не к шагу.
local nextMotorHum = 0
hook.Add("Think", "Cyber_ServoWalk", function()
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() or not isCyber(ply) then return end
	if stealthOn or ply:GetMoveType() == MOVETYPE_NOCLIP or not ply:IsOnGround() then return end
	local speed = ply:GetVelocity():Length2D()
	if speed > 30 and CurTime() >= nextMotorHum then
		nextMotorHum = CurTime() + 1.29
		ply:EmitSound("cyber/servo_motor3.wav", 58, 98 + math.Clamp(speed / 450, 0, 1) * 6, 0.03)
	end
end)
net.Receive("Cyber_State", function()
	local now = CurTime()
	shieldOn = net.ReadBool()
	shieldCd = now + net.ReadFloat()
	local prevScan = scanOn
	scanOn = net.ReadBool()
	if scanOn ~= prevScan then
		surface.PlaySound(scanOn and "buttons/button9.wav" or "buttons/button8.wav")
	end
	scanCd = now + net.ReadFloat()
	dashCd = now + net.ReadFloat()
	empCd = now + net.ReadFloat()
	stealthOn = net.ReadBool()
	stealthCd = now + net.ReadFloat()
end)
net.Receive("Cyber_EmpCast", function()
	notify(L("emp_used"))
	local ply = LocalPlayer()
	if IsValid(ply) then
		empCastUntil = CurTime() + 0.9
		empCastOrigin = ply:GetPos() + Vector(0, 0, 40)
		local lvl = math.max(1, tonumber(upgrades.emp) or 1)
		empCastRange = Cyber.Abilities.EMP.Range * (1 + (lvl - 1) * (Cyber.Abilities.EmpRangePerLevel or 0))
	end
end)
net.Receive("Cyber_EmpPulse", function()
	empCastOrigin = net.ReadVector()
	empCastRange = net.ReadFloat()
	empCastUntil = CurTime() + 0.9
end)
net.Receive("Cyber_Upgrades", function()
	local t = net.ReadTable()
	if istable(t) then upgrades = t end
end)
net.Receive("Cyber_Scan", function()
	local count = net.ReadUInt(8)
	local expires = CurTime() + 2
	scanTargets = {}
	for _ = 1, count do
	
	local ent = net.ReadEntity()
	
	local cat = net.ReadUInt(3)
	
	local rel = net.ReadUInt(2)
	
	local name = net.ReadString()
	
	if IsValid(ent) then
	
	
	scanTargets[#scanTargets + 1] = { ent = ent, cat = cat, rel = rel, name = name, expires = expires }
	
	end
	end
end)
net.Receive("Cyber_ChipGain", function()
	chipGainNum = net.ReadUInt(8)
	chipGainUntil = CurTime() + 1.6
	surface.PlaySound("buttons/button15.wav")
end)
net.Receive("Cyber_CrateInfo", function()
	crateCount = net.ReadUInt(8)
	crateNextTo = CurTime() + net.ReadFloat()
end)
-- Список моделей кибер-режима приходит с сервера (правится в F3 → АДМИН)
CyberModels = CyberModels or {}
net.Receive("Cyber_ModelsSync", function()
	local t = net.ReadTable()
	CyberModels = istable(t) and t or {}
	if Cyber_ModelsRefresh then Cyber_ModelsRefresh() end
end)
local hurtDirUntil, hurtDirEnt = 0, nil
local hurtKind, blastUntil = 0, 0
net.Receive("Cyber_Hurt", function()
	local ent = net.ReadBool() and net.ReadEntity() or NULL
	local kind = net.ReadUInt(2)
	local amount = net.ReadFloat()
	if IsValid(ent) then
		hurtDirEnt = ent
		hurtDirUntil = CurTime() + 0.6
	end
	hurtKind = kind
	if kind == 2 then
		-- взрыв: длинная сильная вспышка-глитч
		blastUntil = CurTime() + 1.1
		hitFlashUntil = math.max(hitFlashUntil, CurTime() + 1.1)
	elseif kind == 1 then
		hitFlashUntil = math.max(hitFlashUntil, CurTime() + 0.4)
	end
end)-- После рефреша скриптов клиент не получает состояние сам — просим заново
local function requestUpgrades()
	net.Start("Cyber_Request")
	net.SendToServer()
end
timer.Simple(1, requestUpgrades)
timer.Simple(3, requestUpgrades)
hook.Add("InitPostEntity", "Cyber_RequestUpgrades", requestUpgrades)
hook.Add("PlayerSpawn", "Cyber_RequestUpgradesSpawn", requestUpgrades)-- ── Консольные команды ──
concommand.Add("cyber_upgrade", function(_, _, args)
	local key = string.lower(args[1] or "")
	if key == "" then
	
	local lines = { L("chips") .. ": " .. (upgrades.points or 0) }
	
	for _, k in ipairs(Cyber.Upgrades.Order) do
	
	
	local lvl = upgrades[k] or 0
	
	
	lines[#lines + 1] = string.format("%s %d/%d (%s %d)", k, lvl, branchMax(k), L("price"), (Cyber.Upgrades.UpgradeCosts or {})[lvl + 1] or (lvl + 1))
	
	end
	
	notify(table.concat(lines, " | "))
	
	return
	end
	net.Start("Cyber_UpgradeBuy")
	net.WriteString(key)
	net.SendToServer()
end)
concommand.Add("cyber_give", function(_, _, args)
	local target = args[1]
	local amount = math.floor(tonumber(args[2] or "") or 0)
	if not target or amount <= 0 then
	
	notify(L("hint_give"))
	
	return
	end
	net.Start("Cyber_GiveChips")
	net.WriteString(target)
	net.WriteUInt(math.Clamp(amount, 1, 1000), 10)
	net.SendToServer()
end)
concommand.Add("cyber_reset", function()
	net.Start("Cyber_Reset")
	net.SendToServer()
end)
concommand.Add("cyber_respec", function(_, _, args)
	local key = args[1]
	if not key then notify(L("hint_respec")) return end
	net.Start("Cyber_Respec")
	net.WriteString(key)
	net.SendToServer()
end)
concommand.Add("cyber_overload", function()
	net.Start("Cyber_Overload")
	net.SendToServer()
end)
-- Открыть меню F3 из консоли: cyber_menu
concommand.Add("cyber_menu", function()
	if isfunction(toggleMenu) then toggleMenu() end
end)
-- Список моделей кибер-режима (также обновляется в F3 → АДМИН)
concommand.Add("cyber_models", function()
	net.Start("Cyber_ModelsGet")
	net.SendToServer()
end)
-- ── Фильтр скана ──
local filterCvar = 
CreateClientConVar("cyber_scan_filter", "all", true, false)
local saveCvar = 
CreateClientConVar("cyber_save_progress", "1", true, false)
local bootCvar = 
CreateClientConVar("cyber_boot_screen", "1", true, false)
local havocCvar = 
CreateClientConVar("cyber_havoc_ammo", "1", true, false)
local hideDefaultCvar = CreateClientConVar("cyber_hide_default_hud", "1", true, false)
local baseHudCvar = 
CreateClientConVar("cyber_hide_base_hud", "1", true, false)
local jmodCvar = 
CreateClientConVar("cyber_jmod_hud", "1", true, false)
local buyModeCvar = 
CreateClientConVar("cyber_buy_mode", "priority", true, false)
local function pushSaveSetting()
	net.Start("Cyber_SaveToggle")
	net.WriteBool(saveCvar:GetBool())
	net.SendToServer()
end
timer.Simple(2, pushSaveSetting)
local function pushHavoc()
	net.Start("Cyber_Havoc")
	net.WriteBool(havocCvar:GetBool())
	net.SendToServer()
end
timer.Simple(2, pushHavoc)
cvars.AddChangeCallback("cyber_havoc_ammo", pushHavoc, "Cyber_PushHavoc")
local FILTERS = { all = true, players = true, npcs = true, props = true }
local function catVisible(cat)
	local f = filterCvar:GetString()
	if f == "all" then 
return true 
end
	if f == "players" then 
return cat == 0 
end
if f == "npcs" then 
	return cat == 1 
end
	return cat == 2 or cat == 3 or cat == 4 or cat == 5
end
local function saveSettings()
	file.CreateDir("cyber")
	file.Write("cyber/settings.json", util.TableToJSON({ filter = filterCvar:GetString() }, true))
end
local function loadSettings()
	local raw = file.Read("cyber/settings.json", "DATA")
	if not raw then 
return 
end
	local data = util.JSONToTable(raw)
	if istable(data) and FILTERS[data.filter] then
	
	RunConsoleCommand("cyber_scan_filter", data.filter)
	end
end
cvars.AddChangeCallback("cyber_scan_filter", saveSettings, "Cyber_SaveSettings")loadSettings()-- ── Все настройки сохраняются на сервере по SteamID ──
local applyingSettings = false
local SETTING_CVARS = {
	"cyber_lang", "cyber_chat", "cyber_save_progress", "cyber_boot_screen",
	"cyber_scan_filter", "cyber_menu_key",
	"cyber_key_scan", "cyber_key_shield", "cyber_key_nvg", "cyber_havoc_ammo", "cyber_hide_base_hud", "cyber_hide_default_hud", "cyber_jmod_hud", "cyber_buy_mode", "cyber_key_stealth",}
local function pushSettings()
	if applyingSettings then 
return 
end
	local t = {}
	for _, name in ipairs(SETTING_CVARS) do
	
	local cvar = GetConVar(name)
	
	if cvar then t[name] = cvar:GetString() 
end
	end
	net.Start("Cyber_Settings")
	net.WriteTable(t)
	net.SendToServer()
end
local function queueSettings()
	timer.Create("Cyber_PushSettings", 1, 1, pushSettings)
end
for _, name in ipairs(SETTING_CVARS) do
	cvars.AddChangeCallback(name, queueSettings, "Cyber_Change_" .. name)
end
timer.Simple(3, pushSettings)
net.Receive("Cyber_ApplySettings", function()
	local t = net.ReadTable()
	if not istable(t) then 
return 
end
	applyingSettings = true
	for _, name in ipairs(SETTING_CVARS) do
	
	local v = t[name]
	
	if v ~= nil then RunConsoleCommand(name, tostring(v)) 
end
	end
	applyingSettings = false
	-- сразу отправляем актуальное состояние на сервер (язык/чат/сохранение)
	pushLang()
	pushChat()
	pushSaveSetting()
	timer.Simple(0.1, pushSettings)
end)
concommand.Add("cyber_filter", function(_, _, args)
	local mode = string.lower(args[1] or "")
	if mode == "" then
	
	local order = { "all", "players", "npcs", "props" }
	
	local cur = filterCvar:GetString()
	
	for i, m in ipairs(order) do
	
	
	if m == cur then
	
	
	
	mode = order[i % #order + 1]
	
	
	
	break
	
	
	end
	
	end
	end
	if not FILTERS[mode] then
	
	notify("cyber_filter all|players|npcs|props")
	
	return
	end
	RunConsoleCommand("cyber_scan_filter", mode)
	notify(L("scan_mode", mode))
end)-- ── Стандартный HUD ──
hook.Add("HUDShouldDraw", "Cyber_HideDefaultHUD", function(name)
	if CurTime() < bootUntil and (name == "CHudHealth" or name == "CHudBattery" or name == "CHudAmmo"
	
	or name == "CHudSecondaryAmmo" or name == "CHudCrosshair" or name == "CHudWeaponSelection") then
	
	return false
	end
	if hideDefaultCvar:GetBool() and isCyber(LocalPlayer()) and (name == "CHudHealth" or name == "CHudBattery" or name == "CHudAmmo" or name == "CHudSecondaryAmmo") then
	
	return false
	end
end)-- ── Примитивы HUD ──
local function glowPanel(x, y, w, h, cut, col)
	-- rounded-боксы: DrawPoly в HUDPaint под DLib не заливает фон
	draw.RoundedBox(8, x, y, w, h, Color(col.r, col.g, col.b, 200))
	draw.RoundedBox(6, x + 1, y + 1, w - 2, h - 2, Color(3, 8, 13, 250))
end
local function bar(x, y, w, h, frac, col)
	surface.SetDrawColor(3, 9, 14, 230)
	surface.DrawRect(x, y, w, h)
	local fw = w * math.Clamp(frac, 0, 1)
	if fw > 0 then
	
	surface.SetDrawColor(col.r, col.g, col.b, 235)
	
	surface.DrawRect(x, y, fw, h)
	
	surface.SetDrawColor(255, 255, 255, 55)
	
	surface.DrawRect(x, y, fw, math.max(h * 0.4, 1))
	
	surface.SetDrawColor(255, 255, 255, 230)
	
	surface.DrawRect(x + fw - 2, y, 2, h)
	end
	surface.SetDrawColor(0, 0, 0, 110)
	for i = 1, 9 do
	
	surface.DrawRect(x + w * i / 10, y, 1, h)
	end
	surface.SetDrawColor(col.r, col.g, col.b, 120)
	surface.DrawOutlinedRect(x - 1, y - 1, w + 2, h + 2, 1)
end
-- Заряд батареи: значок как на камере — корпус с клеммой и делениями.
local function batteryGauge(x, y, w, h, frac, col, charging, low, now)
	frac = math.Clamp(frac, 0, 1)
	local nubW, nubH = 6, h * 0.42
	local bw, bh = w - nubW - 3, h
	local pulse = 0.5 + 0.5 * math.sin(now * (charging and 9 or 3.2))
	local a = charging and (170 + 70 * pulse) or 210
	if low then a = 90 + 120 * pulse end

	surface.SetDrawColor(3, 9, 14, 240)
	surface.DrawRect(x, y, bw, bh)

	local pad = 3
	local iw, ih = bw - pad * 2, bh - pad * 2
	local fw = iw * frac
	if fw > 0 then
		surface.SetDrawColor(col.r, col.g, col.b, 245)
		surface.DrawRect(x + pad, y + pad, fw, ih)
		surface.SetDrawColor(255, 255, 255, 55)
		surface.DrawRect(x + pad, y + pad, fw, math.max(2, ih * 0.34))
	end
	-- деления 25/50/75 %, как у индикатора камеры
	surface.SetDrawColor(3, 9, 14, 150)
	for i = 1, 3 do
		surface.DrawRect(x + pad + iw * i / 4, y + pad, 1, ih)
	end

	surface.SetDrawColor(col.r, col.g, col.b, a)
	surface.DrawOutlinedRect(x, y, bw, bh, 1)
	surface.DrawOutlinedRect(x - 1, y - 1, bw + 2, bh + 2, 1)
	-- клемма справа
	surface.DrawRect(x + bw + 2, y + (bh - nubH) * 0.5, nubW, nubH)

	-- блик зарядки
	if charging then
		local pos = x + pad + ((now * 60) % math.max(iw, 1))
		surface.SetDrawColor(200, 255, 230, 80)
		surface.DrawRect(math.min(pos, x + pad + iw - 3), y + 2, 3, bh - 4)
	end
end
local function abilityChip(x, y, w, h, label, col, isOn, cdLeft, cdTotal, unlocked, extra, needPct)
	draw.RoundedBox(4, x, y, w, h, Color(col.r, col.g, col.b, (unlocked == false) and 60 or (isOn and 255 or 190)))
	draw.RoundedBox(3, x + 1, y + 1, w - 2, h - 2, Color(3, 8, 13, 252))
	if isOn then
	
	surface.SetDrawColor(col.r, col.g, col.b, 30)
	
	surface.DrawRect(x + 2, y + 2, w - 4, h - 4)
	end
	-- индикатор состояния слева
	surface.SetDrawColor(col.r, col.g, col.b, (unlocked == false) and 40 or (isOn and 255 or 80))
	surface.DrawRect(x + 5, y + 6, 3, h - 12)
	local status, warn
	if unlocked == false then
	
	status = L("unavailable")
	elseif isOn then
	
	status = L("hud_on")
	elseif needPct then
		-- не хватает заряда: показываем, сколько процентов нужно
		status = string.format(L("need_charge"), needPct)
		warn = true
	elseif cdLeft > 0 then
	
	status = math.ceil(cdLeft) .. "s"
	elseif extra then
	
	status = extra
	else
	
	status = L("off")
	end
	draw.SimpleText(label, "CyberHUD_Chip", x + 14, y + 4,
	
	(unlocked == false) and Color(140, 150, 160, 160) or Color(238, 250, 252, 245), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	if warn then
		-- две строки: статус и сколько заряда нужно
		draw.SimpleText(L("unavailable"), "CyberHUD_Chip", x + 14, y + h - 30,
			Color(255, 190, 90, 245), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		draw.SimpleText(string.format(L("need_charge"), needPct), "CyberHUD_Tiny", x + 14, y + h - 14,
			Color(235, 175, 90, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	else
		draw.SimpleText(status, "CyberHUD_Chip", x + 14, y + h - 18,
		
		(unlocked == false) and Color(120, 130, 140, 150) or (isOn and Color(col.r, col.g, col.b, 255) or (cdLeft > 0 and Color(150, 162, 178, 235) or Color(210, 240, 245, 240))),
		
		TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
	-- лампочка справа
	local lamp = unlocked ~= false and (isOn and math.Clamp(0.55 + 0.45 * math.sin(CurTime() * 6), 0, 1) or 0.18) or 0.06
	surface.SetDrawColor(col.r, col.g, col.b, 235 * lamp)
	surface.DrawRect(x + w - 18, y + (h - 10) / 2, 10, 10)
	surface.SetDrawColor(col.r, col.g, col.b, 90 * lamp)
	surface.DrawOutlinedRect(x + w - 20, y + (h - 14) / 2, 14, 14, 1)
	if cdLeft > 0 and not isOn then
	
	surface.SetDrawColor(col.r, col.g, col.b, 210)
	
	surface.DrawRect(x + 6, y + h - 3, (w - 12) * math.Clamp(cdLeft / cdTotal, 0, 1), 2)
	end
end
local function edgeGlow(sw, sh, thickness, r, g, b, alpha)
	local steps = 36
	for i = 0, steps do
	
	local t = i / steps
	
	local a = alpha * (1 - t) * (1 - t)
	
	if a >= 1 then
	
	
	local inset = thickness * t
	
	
	surface.SetDrawColor(r, g, b, a)
	
	
	surface.DrawOutlinedRect(inset, inset, sw - inset * 2, sh - inset * 2, math.max(thickness / steps, 1))
	
	end
	end
end

-- Визуал ЭМИ: краевой импульс на экране (мир — реальными эффектами с сервера).
local EMP_VIS_DUR = 0.9
hook.Add("HUDPaint", "Cyber_EmpPulseScreen", function()
	if empCastUntil <= CurTime() then return end
	local p = 1 - math.Clamp((empCastUntil - CurTime()) / EMP_VIS_DUR, 0, 1)
	local sw, sh = ScrW(), ScrH()
	edgeGlow(sw, sh, math.max(30, 160 * (1 - p)), 90, 200, 255, math.floor(95 * (1 - p)))
end)

-- Питание: визуал разряда и предупреждающие плашки.
local lowWarned = false
hook.Add("HUDPaint", "Cyber_BatteryWarning", function()
	local lp = LocalPlayer()
	if not IsValid(lp) or not lp:GetNW2Bool("cyber_active", false) then return end
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.8, 1.4) * hudScale()
	local bat = lp:GetNW2Float("cyber_battery", 0)
	local batMax = math.max(1, lp:GetNW2Float("cyber_battery_max", 100))
	local frac = math.Clamp(bat / batMax, 0, 1)
	local empty = lp:GetNW2Bool("cyber_empty", false)
	local now = CurTime()

	if empty then
		-- псевдослучайные значения: держатся кадр, меняются ~15 раз в секунду
		local tick = math.floor(now * 15)
		local seed = tick % 100000 + 1
		local function rnd(a, b)
			seed = (seed * 16807) % 2147483647
			return a + (seed / 2147483647) * (b - a)
		end
		local function ri(a, b) return math.floor(rnd(a, b + 1)) end

		-- рваное затемнение: сила просадки скачет случайно
		surface.SetDrawColor(0, 0, 0, math.floor(rnd(70, 175)))
		surface.DrawRect(0, 0, sw, sh)
		edgeGlow(sw, sh, rnd(120, 190) * k, 0, 0, 0, math.floor(rnd(140, 225)))
		edgeGlow(sw, sh, rnd(40, 80) * k, 255, 40, 55, math.floor(rnd(50, 120)))

		-- случайные блоки цифрового мусора
		for i = 1, ri(8, 18) do
			local w = rnd(16, 260) * k
			local h = rnd(2, 30) * k
			local x, y = rnd(0, sw), rnd(0, sh)
			local kind = ri(1, 4)
			if kind == 1 then
				surface.SetDrawColor(0, 0, 0, ri(60, 160))
				surface.DrawRect(x, y, w, h)
			elseif kind == 2 then
				surface.SetDrawColor(40, 220, 255, ri(30, 110))
				surface.DrawRect(x, y, w, h)
			elseif kind == 3 then
				surface.SetDrawColor(255, 45, 65, ri(30, 110))
				surface.DrawRect(x, y, w, h)
			else
				surface.SetDrawColor(235, 255, 255, ri(20, 80))
				surface.DrawRect(x, y, w, h)
			end
			-- RGB-расслоение у части блоков
			if rnd(0, 1) > 0.6 then
				surface.SetDrawColor(255, 40, 60, 90)
				surface.DrawRect(x + rnd(2, 12), y, w, h)
				surface.SetDrawColor(40, 220, 255, 80)
				surface.DrawRect(x - rnd(2, 12), y, w, h)
			end
		end

		-- случайные разрывы строк: сдвинутые куски
		for i = 1, ri(2, 6) do
			local y = rnd(0, sh)
			local h = rnd(3, 16) * k
			local shift = rnd(-60, 60) * k
			surface.SetDrawColor(5, 8, 12, ri(80, 150))
			surface.DrawRect(shift, y, sw, h)
			surface.SetDrawColor(40, 220, 255, ri(20, 70))
			surface.DrawRect(shift, y, sw, math.max(1, h * 0.3))
		end

		-- редкие битые пиксели
		for i = 1, 28 do
			local s = rnd(1, 4) * k
			surface.SetDrawColor(255, 255, 255, ri(40, 140))
			surface.DrawRect(rnd(0, sw), rnd(0, sh), s, s)
		end

		-- случайные глобальные сбои
		local glitch = rnd(0, 1)
		if glitch > 0.9 then
			surface.SetDrawColor(0, 0, 0, 190)
			surface.DrawRect(0, 0, sw, sh)
		elseif glitch > 0.82 then
			surface.SetDrawColor(70, 200, 255, 40)
			surface.DrawRect(0, 0, sw, sh)
		end
	end

	-- звук при переходе ниже 15%
	if frac < 0.15 and not empty and not lowWarned then
		lowWarned = true
		surface.PlaySound("buttons/button10.wav")
	elseif frac >= 0.2 then
		lowWarned = false
	end
	if empty or frac < 0.15 then
		local pulse = 0.65 + 0.35 * math.abs(math.sin(now * (empty and 7 or 3)))
		local isE = empty == true
		local col = isE and Color(255, 70, 90) or Color(255, 190, 70)
		local title = isE and L("hud_empty") or (L("hud_low") .. " " .. math.floor(frac * 100) .. "%")
		local sub = isE and L("hud_empty_sub") or L("hud_low_sub")
		local tw, th = 400 * k, 64 * k
		local tx, ty = sw / 2 - tw / 2, sh * 0.72
		-- неоновое свечение и двойная рамка
		draw.RoundedBox(8, tx - 3 * k, ty - 3 * k, tw + 6 * k, th + 6 * k,
			Color(col.r, col.g, col.b, math.floor(30 * pulse)))
		draw.RoundedBox(6, tx, ty, tw, th, Color(6, 8, 12, 243))
		surface.SetDrawColor(col.r, col.g, col.b, math.floor(235 * pulse))
		surface.DrawOutlinedRect(tx, ty, tw, th, 1)
		surface.SetDrawColor(col.r, col.g, col.b, math.floor(80 * pulse))
		surface.DrawOutlinedRect(tx + 2, ty + 2, tw - 4, th - 4, 1)
		-- полоса состояния слева
		surface.SetDrawColor(col.r, col.g, col.b, math.floor(255 * pulse))
		surface.DrawRect(tx + 8 * k, ty + 10 * k, 3 * k, th - 20 * k)
		-- акцентная линия сверху
		surface.SetDrawColor(col.r, col.g, col.b, math.floor(130 * pulse))
		surface.DrawRect(tx + 20 * k, ty, 90 * k, 2 * k)
		-- значок батареи
		batteryGauge(tx + tw - 54 * k, ty + th / 2 - 8 * k, 40 * k, 16 * k,
			isE and 0.02 or frac, col, false, true, now)
		draw.SimpleText(title, "CyberHUD_Label", tx + 20 * k, ty + 11 * k,
			Color(255, 242, 242, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		draw.SimpleText(sub, "CyberHUD_Tiny", tx + 20 * k, ty + 33 * k,
			Color(col.r, col.g, col.b, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end)

-- Подсказка взлома техники под прицелом.
hook.Add("HUDPaint", "Cyber_HackPrompt", function()
	local lp = LocalPlayer()
	if not IsValid(lp) or not lp:Alive() or not lp:GetNW2Bool("cyber_active", false) then return end
	if CurTime() < bootUntil then return end
	local cfg = Cyber.Hack
	if not cfg then return end
	local tr = lp:GetEyeTrace()
	local ent = tr.Entity
	local range = cfg.Range or 4000
	if not (IsValid(ent) and Cyber.CanHackClass(ent:GetClass())) then
		-- на большой дистанции целимся коробкой, иначе подсказка не появляется
		local eye = lp:EyePos()
		local hull = util.TraceHull({
			start = eye,
			endpos = eye + lp:GetAimVector() * range,
			mins = Vector(-24, -24, -24),
			maxs = Vector(24, 24, 24),
			filter = lp,
			mask = MASK_SHOT,
		})
		ent = hull.Entity
	end
	if not IsValid(ent) or ent:IsPlayer() then return end
	if not Cyber.CanHackClass(ent:GetClass()) then return end
	if lp:EyePos():DistToSqr(ent:GetPos()) > range * range then return end
	if ent:GetNW2Bool("cyber_hacked", false) then return end
	draw.SimpleText("[" .. keyName(keyHackCvar) .. "] " .. L("hack_prompt"), "CyberHUD_Label",
		ScrW() / 2, ScrH() * 0.56, Color(120, 255, 200, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end)

-- Визуал энергии на модели убран (по просьбе).

-- Генераторы на максимуме БАТАРЕИ отображаются в HUD (без 3D-геометрии).)

-- Режим огня баз ArcCW / ARC9 / TFA
local function mapFiremode(mode)
	if isnumber(mode) then
	
	if mode == 0 then 
return L("fire_safe") 
end
	
	if mode == 1 then 
return L("fire_semi") 
end
	
	if mode >= 2 then 
return L("fire_auto") 
end
	
	if mode < 0 then 
return L("fire_burst") 
end
	elseif isstring(mode) then
	
	local m = string.lower(mode)
	
	if string.find(m, "burst", 1, true) then 
return L("fire_burst") 
end
	
	if string.find(m, "semi", 1, true) then 
return L("fire_semi") 
end
	
	if m == "safe" or string.find(m, "safety", 1, true) then 
return L("fire_safe") 
end
	
	if string.find(m, "auto", 1, true) then 
return L("fire_auto") 
end
	
	return string.upper(mode)
	end
	return nil
end-- Режим огня баз ArcCW / ARC9 / TFA
local function weaponFiremode(wep)
	-- ArcCW: текущий режим таблицей
	local okc, fm = pcall(function() 
return wep.GetCurrentFiremode and wep:GetCurrentFiremode(wep) 
end)
	if okc and istable(fm) then
	
	local r = mapFiremode(fm.Mode or fm.mode)
	
	if r then 
return r 
end
	end
	-- индекс + FireModes
	local modes = wep.Firemodes
	local idx
	local ok, v = pcall(function() 
return wep.GetFireMode and wep:GetFireMode(wep) 
end)
	if ok and isnumber(v) then idx = v 
end
	if not idx then
	
	local ok2, v2 = pcall(function() 
return wep.GetFiremode and wep:GetFiremode(wep) 
end)
	
	if ok2 and isnumber(v2) then idx = v2 
end
	end
	idx = idx or wep.FiremodeIndex or 1
	local entry = istable(modes) and (modes[idx] or modes[1]) or nil
	local r = entry and mapFiremode(istable(entry) and (entry.Mode or entry.mode or entry.Name) or entry)
	if r then 
return r 
end
	-- готовое имя (ArcCW)
	local okn, nm = pcall(function() 
return wep.GetFiremodeName and wep:GetFiremodeName(wep) 
end)
	if okn and isstring(nm) then 
return mapFiremode(nm) or nm 
end
	return nil
end-- JMod HL2: джетпак/джамп-модуль показываем в своей панели, его HUD скрываем
local function jmodEffect(ply)
	local a = ply.EZarmor
	local e = a and a.effects
	if not e then return nil end
	if e.jetmod then return "jetpack" end
	if e.jumpmod then return "jump" end
end

hook.Add("Think", "Cyber_JModHudSync", function()
	local cv = GetConVar("aboot_jumpmod_hud")
	if not cv then return end
	local want = true
	if jmodCvar:GetBool() then
		local ply = LocalPlayer()
		want = not (IsValid(ply) and ply:Alive() and isCyber(ply) and jmodEffect(ply))
	end
	if cv:GetBool() ~= want then RunConsoleCommand("aboot_jumpmod_hud", want and "1" or "0") end
end)

-- ── Основной HUD ──
hook.Add("HUDPaint", "Cyber_HUD", function()
	if CurTime() < bootUntil then 
return 
end
	local ply = LocalPlayer()
	local empUntil = IsValid(ply) and ply:GetNW2Float("cyber_emp", 0) or 0
	local empJammed = CurTime() < empUntil
	local empFrac = empJammed and (1 - (empUntil - CurTime()) / math.max(Cyber.Abilities.EMP.Duration, 0.01)) or 0
	if not IsValid(ply) or not ply:Alive() or ply:Health() <= 0 or not isCyber(ply) then
	
	shownHP, shownArmor = 0, 0
	
	lastHealth, hitFlashUntil = 0, 0
	
	if arcwBarsOff then
	
	
	arcwBarsOff = false
	
	
	RunConsoleCommand("arccw_hud_fcgbars", "1")
	
	end
	
	if arcwMinimalOff then
	
	
	arcwMinimalOff = false
	
	
	RunConsoleCommand("arccw_hud_minimal", "1")
	
	end
	
	return
	end
	ensureFonts()
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.75, 2) * hudScale()
	local now = CurTime()
	local ft = FrameTime() * 10
	if shownHP == 0 then shownHP = ply:Health() 
end
	shownHP = Lerp(ft, shownHP, ply:Health())
	shownArmor = Lerp(ft, shownArmor, ply:Armor())
	if lastHealth > 0 and ply:Health() < lastHealth then hitFlashUntil = now + 0.35 
end
	lastHealth = ply:Health()
	local hx = sw / 2
	local headA = 190 + 65 * math.sin(now * 2.5)
	draw.SimpleText("C Y B E R   O S   v" .. (Cyber.Version or "1.0"), "CyberHUD_Label", hx, 26 * k,
	
	Color(0, 245, 230, headA), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	surface.SetDrawColor(0, 240, 225, 85)
	surface.DrawLine(hx - 265 * k, 46 * k, hx - 140 * k, 46 * k)
	surface.DrawLine(hx + 140 * k, 46 * k, hx + 265 * k, 46 * k)
	local maxHP = math.max(ply:GetMaxHealth(), 1)
	local maxArmor = math.max(ply:GetMaxArmor(), 1)
	local hpFrac = math.Clamp(shownHP / maxHP, 0, 1)
	local hpCol = hpFrac < 0.3 and RED or ACCENT
	local pw, ph = 380 * k, 150 * k
	local px, py = 36 * k, sh - ph - 36 * k
	glowPanel(px, py, pw, ph, 14 * k, hpFrac < 0.3 and RED or ACCENT)
	draw.SimpleText(L("hud_integrity"), "CyberHUD_Tiny", px + 18 * k, py + 10 * k,
	
	Color(170, 225, 235, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	draw.SimpleText(math.floor(shownHP) .. " / " .. maxHP, "CyberHUD_Value", px + pw - 18 * k, py + 5 * k,
	
	hpCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	bar(px + 18 * k, py + 32 * k, pw - 36 * k, 12 * k, hpFrac, hpCol)
	draw.SimpleText(L("hud_shield"), "CyberHUD_Tiny", px + 18 * k, py + 54 * k,
	
	Color(190, 165, 250, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	draw.SimpleText(math.floor(shownArmor), "CyberHUD_Value", px + pw - 18 * k, py + 49 * k,
	
	VIOLET, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	bar(px + 18 * k, py + 74 * k, (pw - 36 * k) * 0.7, 9 * k,
	
	math.Clamp(shownArmor / maxArmor, 0, 1), VIOLET)
	-- Заряд батареи
	local bat = ply:GetNW2Float("cyber_battery", 0)
	local batMax = math.max(1, ply:GetNW2Float("cyber_battery_max", 100))
	local batFrac = math.Clamp(bat / batMax, 0, 1)
	local charging = false
	local batCol = batFrac > 0.5 and Color(90, 225, 140) or (batFrac > 0.2 and Color(240, 190, 70) or Color(255, 80, 90))
	draw.SimpleText(L("hud_battery"), "CyberHUD_Tiny", px + 18 * k, py + 92 * k,
	Color(150, 235, 180, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	local batPct = math.floor(batFrac * 100)
	batteryGauge(px + 18 * k, py + 112 * k, 64 * k, 20 * k, batFrac, batCol, charging, batFrac <= 0.2, now)
	draw.SimpleText(batPct .. "%", "CyberHUD_Value", px + pw - 18 * k, py + 106 * k,
	batCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	local chipW, chipH = 178 * k, 52 * k
	local lv = function(k) return upgrades[k] or 0 end
	local scanRange = formatMeters(Cyber.Abilities.Scan.Range * (1 + 0.15 * lv("scan")))
	local BATCFG = Cyber.Battery or {}
	-- сколько процентов заряда нужно на способность; nil, если заряда хватает
	local function needPct(cost)
		cost = cost or 0
		if bat >= cost then return nil end
		return math.Clamp(math.ceil(cost / batMax * 100), 1, 100)
	end
	local chips = {
	
	{ L("hud_shield") .. " [" .. keyName(keyShieldCvar) .. "]", ACCENT, shieldOn, shieldCd - now, Cyber.Abilities.Shield.Cooldown, lv("shield") >= 1, nil, needPct(BATCFG.ShieldCost or 10) },
	
	{ L("hud_scan") .. " [" .. keyName(keyScanCvar) .. "]", VIOLET, scanOn, scanCd - now, Cyber.Abilities.Scan.Cooldown, true, scanRange, needPct(BATCFG.ScanCost or 5) },
	
	{ L("hud_dash") .. " [" .. keyName(keyDashCvar) .. "]", RED, (CurTime() - dashFxAt) < 0.4, dashCd - now, Cyber.Abilities.Dash.Cooldown, true },
	
	{ L("hud_emp") .. " [" .. keyName(keyEmpCvar) .. "]", ACCENT, false, empCd - now, Cyber.Abilities.EMP.Cooldown, lv("emp") >= 1, nil, needPct(BATCFG.EmpCost or 35) },
	
	{ L("hud_stealth") .. " [" .. keyName(keyStealthCvar) .. "]", Color(120, 170, 255), stealthOn, stealthCd - now, Cyber.Abilities.Stealth.Cooldown, lv("stealth") >= 1, nil, needPct(BATCFG.StealthCost or 8) },
	}
	local chipGap = 6 * k
	local chipX = sw - chipW - 24 * k
	local chipTop = 24 * k
	for i, c in ipairs(chips) do
	
	abilityChip(chipX, chipTop + (i - 1) * (chipH + chipGap), chipW, chipH,
	
	
	c[1], c[2], c[3], math.max(c[4], 0), c[5], c[6], c[7], c[8])
	end
	local infoY = chipTop + #chips * (chipH + chipGap) + 6 * k
	-- панель чипов и ящиков в стиле HUD: рамка, разделитель, неоновые акценты
	local fw2, fh2 = chipW, 54 * k
	draw.RoundedBox(4, chipX, infoY, fw2, fh2, Color(0, 240, 225, 70))
	draw.RoundedBox(3, chipX + 1, infoY + 1, fw2 - 2, fh2 - 2, Color(3, 8, 13, 246))
	draw.SimpleText(L("chips"), "CyberHUD_Tiny", chipX + 10 * k, infoY + 7 * k,
		Color(130, 235, 220, 225), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	draw.SimpleText(tostring(upgrades.points or 0), "CyberHUD_Value", chipX + fw2 - 10 * k, infoY + 2 * k,
		Color(0, 245, 230, 255), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	surface.SetDrawColor(0, 240, 225, 65)
	surface.DrawRect(chipX + 8 * k, infoY + 27 * k, fw2 - 16 * k, 1)
	-- лимит берём из админского конвара (он реплицируется), конфиг — запасной
	local crateCv = GetConVar("cyber_crate_max")
	local crateMax = crateCv and crateCv:GetInt()
		or ((Cyber.ChipSources and Cyber.ChipSources.CrateMax) or 4)
	if crateMax <= 0 then
		draw.SimpleText(L("crate_off"), "CyberHUD_Tiny",
			chipX + 10 * k, infoY + 32 * k, Color(210, 150, 150, 230), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	else
		draw.SimpleText(L("crate_hud") .. " " .. crateCount .. "/" .. crateMax, "CyberHUD_Tiny",
			chipX + 10 * k, infoY + 32 * k, Color(150, 240, 210, 225), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		if crateCount < crateMax then
			local secs = math.max(0, math.ceil(crateNextTo - CurTime()))
			draw.SimpleText(secs .. "s", "CyberHUD_Tiny", chipX + fw2 - 10 * k, infoY + 32 * k,
				Color(255, 200, 90, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
		end
	end
	local jmod = jmodCvar:GetBool() and jmodEffect(ply)
	if jmod then
		local jump = jmod == "jump"
		local counter = ply:GetNW2Float("aboot_jumpmod_counter", 0)
		local frac = jump and math.Clamp(counter / 3, 0, 1) or math.Clamp(counter, 0, 1)
		local col = jump and ACCENT or Color(40, 210, 245)
		local jh = 56 * k
		local jy = py - jh - 10 * k
		glowPanel(px, jy, pw, jh, 12 * k, col)
		draw.SimpleText(L(jump and "hud_jumpmod" or "hud_jetpack"), "CyberHUD_Tiny",
			px + 22 * k, jy + 10 * k, Color(185, 235, 245, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		local label = math.floor(frac * 100) .. "%"
		if jump and counter >= 1 and ply:GetNW2Bool("EZjumpmodCanUse", false) then label = L("ready") end
		draw.SimpleText(label, "CyberHUD_Tiny", px + pw - 22 * k, jy + 10 * k,
			col, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
		bar(px + 22 * k, jy + 32 * k, pw - 44 * k, 10 * k, frac, col)
	end
	-- Иконки активных модулей/баффов под панелью HP
	local mods = {}
	if shieldOn then mods[#mods + 1] = { L("hud_shield"), ACCENT } end
	if scanOn then mods[#mods + 1] = { L("hud_scan"), VIOLET } end
	if stealthOn then mods[#mods + 1] = { L("hud_stealth"), Color(120, 170, 255) } end
	if ply:GetNW2Bool("cyber_generator", false) then mods[#mods + 1] = { L("hud_generator"), Color(80, 220, 255) } end
	if nvOn then mods[#mods + 1] = { L("hud_nvg"), Color(120, 255, 140) } end
	if jmod then mods[#mods + 1] = { (jmod == "jump" and L("hud_jumpmod") or L("hud_jetpack")), Color(40, 210, 245) } end
	if #mods > 0 then
		surface.SetFont("CyberHUD_Tiny")
		local tw = 0
		for _, m in ipairs(mods) do tw = tw + surface.GetTextSize("[" .. m[1] .. "]  ") end
		local mw, mh = tw, 20 * k
		local mx, my = px + pw / 2 - mw / 2, py + ph + 8 * k
		local offx = 0
		for _, m in ipairs(mods) do
			draw.SimpleText("[" .. m[1] .. "]", "CyberHUD_Tiny", mx + offx, my, m[2], TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			offx = offx + surface.GetTextSize("[" .. m[1] .. "]  ")
		end
	end
	if chipGainUntil > CurTime() then
	
	local a = math.Clamp((chipGainUntil - CurTime()) / 0.6, 0, 1)
	
	local rise = (1 - a) * 14 * k
	
	draw.SimpleText(string.format(L("chip_gain"), chipGainNum), "CyberHUD_Label",
	
	
	px + pw / 2, py - 24 * k - rise, Color(150, 255, 175, 255 * a),
	
	
	TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	local wep = ply:GetActiveWeapon()
	-- ArcCW: убираем его полоски режима огня, показываем режим у себя
	if IsValid(wep) then
	
	local lc = string.lower(wep:GetClass())
	
	if string.find(lc, "^arccw_") and baseHudCvar:GetBool() then
	
	
	if not arcwBarsOff then
	
	
	
	arcwBarsOff = true
	
	
	
	RunConsoleCommand("arccw_hud_fcgbars", "0")
	
	
	end
	
	
	if not arcwMinimalOff then
	
	
	
	arcwMinimalOff = true
	
	
	
	RunConsoleCommand("arccw_hud_minimal", "0")
	
	
	end
	
	else
	
	
	if arcwBarsOff then
	
	
	
	arcwBarsOff = false
	
	
	
	RunConsoleCommand("arccw_hud_fcgbars", "1")
	
	
	end
	
	
	if arcwMinimalOff then
	
	
	
	arcwMinimalOff = false
	
	
	
	RunConsoleCommand("arccw_hud_minimal", "1")
	
	
	end
	
	end
	end
	if IsValid(wep) then
	
	local cls = wep:GetClass()
	
	local utility = wep.DrawAmmo == false and (wep:GetMaxClip1() or 0) <= 0
	
	if cls == "weapon_finals_multidevice" then
	
	
	-- THE FINALS Multi-Device: показываем заряды гаджета
	
	
	local aw, ah = 300 * k, 108 * k
	
	
	local ax, ay = sw - aw - 44 * k, sh - ah - 44 * k
	
	
	local charges = wep.GetCharges and wep:GetCharges() or 0
	
	
	local maxCharges = wep.GetMaxCharges and wep:GetMaxCharges() or 1
	
	
	-- в моде бесконечность хранится как MaxCharges = -1
	
	
	local unlimited = maxCharges < 0
	
	
	local qcol = (unlimited or charges > 0) and ACCENT or RED
	
	
	glowPanel(ax, ay, aw, ah, 12 * k, qcol)
	
	
	draw.SimpleText(string.upper(wep:GetPrintName()), "CyberHUD_Tiny", ax + 18 * k, ay + 10 * k,
	
	
	
	Color(165, 225, 235, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	
	draw.SimpleText(L("charges"), "CyberHUD_Tiny", ax + aw - 18 * k, ay + 10 * k,
	
	
	
	Color(120, 190, 200, 205), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	
	
	draw.SimpleText(unlimited and "∞" or tostring(charges), "CyberHUD_Big", ax + 18 * k, ay + 26 * k, qcol,
	
	
	
	TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	
	draw.SimpleText(unlimited and "// ∞" or ("// " .. maxCharges), "CyberHUD_Label", ax + aw - 18 * k, ay + 48 * k,
	
	
	
	Color(175, 140, 255, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	
	
	bar(ax + 18 * k, ay + ah - 22 * k, aw - 36 * k, 8 * k,
	
	
	
	unlimited and 1 or math.Clamp(charges / math.max(maxCharges, 1), 0, 1), qcol)
	
	elseif not utility then
	
	
	local aw, ah = 300 * k, 108 * k
	
	local ax, ay = sw - aw - 44 * k, sh - ah - 44 * k
	
	local clip = wep:Clip1()
	
	local reserve = ply:GetAmmoCount(wep:GetPrimaryAmmoType())
	
	local maxClip = math.max(wep:GetMaxClip1(), 1)
	
	-- турель RVB: у неё нет Clip1, боезапас берём из её собственного API
	local rvb = cyberRVBLive and cyberRVBLive(ply)
	local wepName = wep:GetPrintName()
	if rvb then
		clip, reserve, maxClip = rvb.clip, rvb.reserve, math.max(rvb.maxClip, 1)
		wepName = rvb.name
	end
	
	local col = (clip > 0 or reserve > 0) and ACCENT or RED
	
	glowPanel(ax, ay, aw, ah, 12 * k, col)
	
	draw.SimpleText(string.upper(rvb and rvb.name or wep:GetPrintName()), "CyberHUD_Tiny", ax + 18 * k, ay + 10 * k,
	
	
	Color(165, 225, 235, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	local fcg = weaponFiremode(wep)
	
	draw.SimpleText(fcg and string.upper(fcg) or L("ammo"), "CyberHUD_Tiny", ax + aw - 18 * k, ay + 10 * k,
	
	
	fcg and Color(0, 245, 230, 240) or Color(120, 190, 200, 205), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	
	local infinite = havocCvar:GetBool() and wep:GetClass() == "arccw_apex_havoc"
	
	draw.SimpleText(infinite and "∞" or (clip > 0 and tostring(clip) or tostring(reserve)), "CyberHUD_Big",
	
	
	ax + 18 * k, ay + 26 * k, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	draw.SimpleText(infinite and "// ∞" or ("// " .. reserve), "CyberHUD_Label", ax + aw - 18 * k, ay + 48 * k,
	
	
	Color(175, 140, 255, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	
	
	bar(ax + 18 * k, ay + ah - 22 * k, aw - 36 * k, 8 * k, infinite and 1 or math.Clamp(clip / maxClip, 0, 1), col)
	
	end
	end
	local m, cs = 18 * k, 36 * k
	surface.SetDrawColor(0, 240, 225, 110)
	surface.DrawLine(m, m, m + cs, m)
	surface.DrawLine(m, m, m, m + cs)
	surface.DrawLine(sw - m, m, sw - m - cs, m)
	surface.DrawLine(sw - m, m, sw - m, m + cs)
	surface.DrawLine(m, sh - m, m + cs, sh - m)
	surface.DrawLine(m, sh - m, m, sh - m - cs)
	surface.DrawLine(sw - m, sh - m, sw - m - cs, sh - m)
	surface.DrawLine(sw - m, sh - m, sw - m, sh - m - cs)
	if hitFlashUntil > now then
		local a = math.Clamp((hitFlashUntil - now) / 0.35, 0, 1)
		local ease = a * a
		-- мягкая красная виньетка без «полос»
		edgeGlow(sw, sh, (46 + 84 * ease) * k, 255, 60, 76, math.floor(120 * ease))
		surface.SetDrawColor(255, 70, 86, math.floor(90 * ease))
		surface.DrawOutlinedRect(0, 0, sw, sh, 1)
	end
	if blastUntil > CurTime() then
		local rem = blastUntil - CurTime()
		local b = math.Clamp(rem / 1.1, 0, 1)
		-- короткая белая вспышка в первые 0.15 с
		local flash = math.Clamp((rem - 0.95) / 0.15, 0, 1)
		if flash > 0 then
			surface.SetDrawColor(255, 245, 245, math.floor(100 * flash))
			surface.DrawRect(0, 0, sw, sh)
		end
		-- пульсирующая красная виньетка
		local pulse = 0.8 + 0.2 * math.sin(now * 26)
		edgeGlow(sw, sh, (100 + 60 * (1 - b)) * k, 255, 52, 68, math.floor(170 * b * pulse))
		-- аккуратные красные уголки-«рамка повреждения»
		local m, cs = 18 * k, 40 * k
		surface.SetDrawColor(255, 70, 85, math.floor(170 * b))
		surface.DrawRect(m, m, cs, 2)
		surface.DrawRect(m, m, 2, cs)
		surface.DrawRect(sw - m - cs, m, cs, 2)
		surface.DrawRect(sw - m - 2, m, 2, cs)
		surface.DrawRect(m, sh - m - 2, cs, 2)
		surface.DrawRect(m, sh - m - cs, 2, cs)
		surface.DrawRect(sw - m - cs, sh - m - 2, cs, 2)
		surface.DrawRect(sw - m - 2, sh - m - cs, 2, cs)
	end
	if hurtDirUntil > now and IsValid(hurtDirEnt) then
		local a = (hurtDirUntil - now) / 0.6
		local dir = (hurtDirEnt:GetPos() - ply:EyePos()):GetNormalized()
		local ang = math.atan2(dir.y, dir.x)
		local ox, oy = sw / 2 + math.cos(ang) * 140 * k, sh / 2 - math.sin(ang) * 140 * k
		local c = Color(255, 70, 90, 200 * a)
		draw.DrawText("◄", "CyberHUD_Value", ox, oy, c, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	if empJammed then
		-- Глушение ЭМИ: виньетка с помехами и плашка ГЛУШЕНИЕ
		local jf = math.max(0, math.min(1, empFrac))
		local al = 0.55 + 0.25 * math.sin(now * 30)
		edgeGlow(sw, sh, 160 * k, 60, 200, 255, 150 * al)
		surface.SetDrawColor(30, 120, 200, 90)
		local fl = math.floor(now * 40)
		for i = 1, 5 do
			local yy = ((fl + i * 71) % 91) / 91 * sh
			local x0 = math.abs(math.sin(now * 55 + i * 7)) * sw * 0.12
			surface.DrawRect(x0, yy, sw * (0.2 + 0.15 * math.abs(math.sin(now * 8 + i))), 2)
			surface.DrawRect(sw * 0.7 - x0, yy + 4, sw * 0.25, 2)
		end
		local tw, th = 240 * k, 40 * k
		local tx, ty = sw / 2 - tw / 2, sh * 0.16
		draw.RoundedBox(3, tx, ty, tw, th, Color(8, 25, 40, 200))
		surface.SetDrawColor(60, 200, 255, 230)
		surface.DrawOutlinedRect(tx, ty, tw, th, 1)
		draw.SimpleText(L("emp_jammed"), "CyberHUD_Label", sw / 2, ty + th / 2,
			Color(80, 210, 255, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		-- полоса оставшейся длительности глушения
		bar(tx + 10 * k, ty + th - 5 * k, tw - 20 * k, 3 * k, 1 - jf, Color(60, 200, 255))
	end
end)-- ── Низкое HP ──
hook.Add("HUDPaint", "Cyber_LowHPOverlay", function()
	if CurTime() < bootUntil then 
return 
end
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() or not isCyber(ply) then 
return 
end
	local maxHP = math.max(ply:GetMaxHealth(), 1)
	local frac = ply:Health() / maxHP
	if frac >= (Cyber.LowHPThreshold or 0.15) then 
return 
end
	ensureFonts()
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.75, 2) * hudScale()
	local now = CurTime()
	local pulse = 0.5 + 0.5 * math.sin(now * 4)
	edgeGlow(sw, sh, 180 * k, 255, 30, 50, 85 + 65 * pulse)
	if math.sin(now * 13) > 0.55 then
	
	local yy = (0.5 + 0.5 * math.sin(now * 7.1)) * sh
	
	surface.SetDrawColor(255, 80, 100, 32)
	
	surface.DrawRect(sw * 0.08, yy, sw * 0.34, 2)
	end
	local m, cs = 26 * k, 54 * k
	surface.SetDrawColor(255, 60, 80, 70 + 70 * pulse)
	surface.DrawLine(m, m, m + cs, m)
	surface.DrawLine(m, m, m, m + cs)
	surface.DrawLine(sw - m, m, sw - m - cs, m)
	surface.DrawLine(sw - m, m, sw - m, m + cs)
	surface.DrawLine(m, sh - m, m + cs, sh - m)
	surface.DrawLine(m, sh - m, m, sh - m - cs)
	surface.DrawLine(sw - m, sh - m, sw - m - cs, sh - m)
	surface.DrawLine(sw - m, sh - m, sw - m, sh - m - cs)
	local bw, bh = 400 * k, 58 * k
	local bx, by = sw / 2 - bw / 2, sh * 0.15
	local cut = 12 * k
	local poly = {
	
	{ bx + cut, by }, { bx + bw, by }, { bx + bw, by + bh - cut },
	
	{ bx + bw - cut, by + bh }, { bx, by + bh }, { bx, by + cut },
	}
	draw.RoundedBox(8, bx, by, bw, bh, Color(26, 2, 9, 190 + 20 * pulse))
	surface.SetDrawColor(255, 55, 78, 110 + 95 * pulse)
	for i = 1, #poly do
	
	local a, b = poly[i], poly[i % #poly + 1]
	
	surface.DrawLine(a[1], a[2], b[1], b[2])
	end
	local sweep = bx + ((now * 110) % bw)
	surface.SetDrawColor(255, 120, 140, 18)
	surface.DrawRect(sweep, by + 3, 2, bh - 6)
	surface.SetDrawColor(255, 70, 92, 110 + 145 * pulse)
	surface.DrawRect(bx + 16 * k, by + 13 * k, 8 * k, 8 * k)
	draw.SimpleText(L("critical"), "CyberHUD_Label", bx + 32 * k, by + 17 * k,
	
	Color(255, 110, 125, 200 + 55 * pulse), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(L("hud_integrity") .. " " .. math.floor(frac * 100) .. "%", "CyberHUD_Label", bx + bw - 16 * k, by + 17 * k,
	
	Color(255, 165, 175, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	local barX, barY, barW, barH = bx + 16 * k, by + 40 * k, bw - 32 * k, 5 * k
	surface.SetDrawColor(255, 60, 80, 55)
	surface.DrawRect(barX, barY, barW, barH)
	surface.SetDrawColor(255, 60, 80, 235)
	surface.DrawRect(barX, barY, barW * math.Clamp(frac, 0, 1), barH)
	surface.SetDrawColor(0, 0, 0, 90)
	for i = 1, 9 do
	
	surface.DrawRect(barX + barW * i / 10, barY, 1, barH)
	end
end)-- ── Метки скана ──
hook.Add("HUDPaint", "Cyber_ScanMarks", function()
	if CurTime() < bootUntil then 
return 
end
	if #scanTargets == 0 then 
return 
end
	ensureFonts()
	local now = CurTime()
	local eye = EyePos()
	for i = #scanTargets, 1, -1 do
	
	local t = scanTargets[i]
	
	if now > t.expires or not IsValid(t.ent) then
	
	
	table.remove(scanTargets, i)
	
elseif catVisible(t.cat) then
	
	local isCrate = t.cat == 3 or t.cat == 5
	local isRare = t.cat == 5
	local boxH = (t.cat == 0 or isCrate) and 76 or 52
	
	local scr = (t.ent:GetPos() + Vector(0, 0, boxH * 0.5)):ToScreen()
	
	if scr.visible then
	
	local col
	
	if isCrate then
		-- энергоящик: пульсирующий бирюзово-золотой, редкий — красный
		local gl = 0.5 + 0.5 * math.sin(now * 5)
		if isRare then
			col = Color(255, 90 + 70 * gl, 60 + 40 * gl)
		else
			col = Color(255 - 60 * gl, 200 + 40 * gl, 60 + 40 * gl)
		end
	elseif t.rel == 0 then
		col = paletteContrast() and Color(80, 160, 255) or Color(70, 255, 130)   -- друг
	elseif t.rel == 1 then
		col = paletteContrast() and Color(255, 160, 40) or Color(255, 80, 90)    -- враг
	
	else
	
	col = Color(255, 210, 70)      -- нейтральный
	
	end
	
	
	
	local bw, bh = 36, boxH
	
	
	
	local x1, y1 = scr.x - bw / 2, scr.y - bh / 2
	
	
	
	local len = 10
	
	
	
	surface.SetDrawColor(col)
	
	
	
	surface.DrawLine(x1, y1, x1 + len, y1)
	
	
	
	surface.DrawLine(x1, y1, x1, y1 + len)
	
	
	
	surface.DrawLine(x1 + bw, y1, x1 + bw - len, y1)
	
	
	
	surface.DrawLine(x1 + bw, y1, x1 + bw, y1 + len)
	
	
	
	surface.DrawLine(x1, y1 + bh, x1 + len, y1 + bh)
	
	
	
	surface.DrawLine(x1, y1 + bh, x1, y1 + bh - len)
	
	
	
surface.DrawLine(x1 + bw, y1 + bh, x1 + bw - len, y1 + bh)
	
	surface.DrawLine(x1 + bw, y1 + bh, x1 + bw, y1 + bh - len)
	
	if isCrate then
		-- энергоящик: залитая рамка и значок чипов
		draw.RoundedBox(3, x1 - 4, y1 - 4, bw + 8, bh + 8, Color(255, 220, 90, 40))
		surface.SetDrawColor(255, 220, 90, 200)
		surface.DrawOutlinedRect(x1 - 4, y1 - 4, bw + 8, bh + 8, 2)
		local cy = scr.y - 6
		draw.SimpleText("◆", "CyberHUD_Value", scr.x, cy, Color(255, 230, 140), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(L("crate_mark"), "CyberHUD_Label", scr.x, cy + 16, Color(255, 230, 140), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		local gain = (Cyber.ChipSources and Cyber.ChipSources.ChipsPerCrate) or 2
		if isRare then gain = gain * ((Cyber.ChipSources and Cyber.ChipSources.RareMult) or 3) end
		draw.SimpleText("+" .. gain .. " " .. L("chips"), "CyberHUD_Label", scr.x, cy + 38, Color(120, 255, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	
	draw.SimpleText(t.name, "CyberHUD_Label", scr.x, y1 - 3, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	
	draw.SimpleText(formatMeters(eye:Distance(t.ent:GetPos())), "CyberHUD_Label", scr.x, y1 + bh + 3, VIOLET, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	
	
	end
	
	end
	end
end)-- ── Слой щита на модели ──-- ── Меню ──
if IsValid(Cyber.Menu) then Cyber.Menu:Remove() end
local menu = nil
local function cutPoly(x, y, w, h, cut)
	return {
	
	{ x + cut, y }, { x + w, y }, { x + w, y + h - cut },
	
	{ x + w - cut, y + h }, { x, y + h }, { x, y + cut },
	}
end-- DrawPoly в этой сборке не заливает фигуру, поэтому рисуем прямоугольниками
local function drawCutShape(p, col)
	local minX, minY, maxX, maxY = p[1][1], p[1][2], p[1][1], p[1][2]
	for i = 2, #p do
	
	minX = math.min(minX, p[i][1])
	
	minY = math.min(minY, p[i][2])
	
	maxX = math.max(maxX, p[i][1])
	
	maxY = math.max(maxY, p[i][2])
	end
	local cut = p[1][1] - minX
	local w, h = maxX - minX, maxY - minY
	surface.SetDrawColor(col)
	surface.DrawRect(minX + cut, minY, w - 2 * cut, h)
	surface.DrawRect(minX, minY + cut, w, h - 2 * cut)
	surface.DrawRect(minX + cut, minY, w - cut, cut)
	surface.DrawRect(minX, minY + h - cut, w - cut, cut)
end
local function drawCutOutline(p, r, g, b, a)
	surface.SetDrawColor(r, g, b, a)
	for i = 1, #p do
	
	local pt1, pt2 = p[i], p[i % #p + 1]
	
	surface.DrawLine(pt1[1], pt1[2], pt2[1], pt2[2])
	end
end
local function buyUpgrade(key)
	net.Start("Cyber_UpgradeBuy")
	net.WriteString(key)
	net.SendToServer()
end
local function styleFrame(frame)
	frame.Paint = function(self, w, h)
	
	draw.RoundedBox(0, 0, 0, w, h, Color(5, 10, 16, 250))
	
	surface.SetDrawColor(0, 240, 225, 10)
	
	for y = 0, h, 4 do surface.DrawRect(0, y, w, 1) 
end
	
	surface.SetDrawColor(0, 240, 225, 150)
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	surface.SetDrawColor(0, 240, 225, 26)
	
	surface.DrawRect(1, 1, w - 2, 40)
	
	surface.SetDrawColor(0, 240, 225, 120)
	
	surface.DrawRect(0, 40, w, 1)
	
	local scan = (CurTime() * 0.07 % 1) * h
	
	surface.SetDrawColor(0, 240, 225, 9)
	
	surface.DrawRect(0, scan, w, 1)
	
	draw.SimpleText("C Y B E R   //   T E R M I N A L", "CyberMenu_Name", 12, 20,
	
	
	ACCENT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	
	draw.SimpleText(L("chips") .. ": " .. (upgrades.points or 0), "CyberMenu_Name", w - 52, 20,
	
	
	VIOLET, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	
	local cs = 16
	
	surface.SetDrawColor(0, 240, 225, 110)
	
	surface.DrawLine(0, 41, cs, 41)
	
	surface.DrawLine(0, 41, 0, 41 + cs)
	
	surface.DrawLine(w - 1, 41, w - 1 - cs, 41)
	
	surface.DrawLine(w - 1, 41, w - 1, 41 + cs)
	
	draw.SimpleText(L("hint_close"), "CyberMenu_Small", w / 2, h - 9,
	
	
	Color(150, 190, 200, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end
end
local function styleScroll(scroll)
	local bar = scroll:GetVBar()
	bar:SetWide(8)
	bar.Paint = function(_, w, h) draw.RoundedBox(3, 0, 0, w, h, Color(8, 15, 22, 230)) 
end
	bar.btnUp.Paint = function() 
end
	bar.btnDown.Paint = function() 
end
	bar.btnGrip.Paint = function(_, w, h) draw.RoundedBox(3, 1, 0, w - 2, h, Color(0, 190, 180, 180)) end
end
local function branchMax(key)
	local m = Cyber.Upgrades.MaxLevel or 8
	local per = Cyber.Upgrades.MaxLevels and Cyber.Upgrades.MaxLevels[key]
	if per then m = math.max(1, math.min(per, m)) end
	return m
end
local STAT_TEXT = {
	health = function(lvl) 
return (Cyber.Health + lvl * 100) .. " HP" 
end,
	cooldown = function(lvl)
	
	if lvl >= branchMax("cooldown") then 
return L("no_cooldown") 
end
	
	return "-" .. (lvl * 20) .. "% " .. L("cooldown_word")
	end,
	damage = function(lvl) 
return "+" .. (12 * lvl) .. "% " .. L("damage_word") 
end,
	armor = function(lvl) 
return (100 + lvl * 25) .. " " .. L("armor_word") 
end,
	scan = function(lvl) 
return formatMeters(Cyber.Abilities.Scan.Range * (1 + 0.15 * lvl)) 
end,
	dash = function(lvl) 
	local pow = math.floor(Cyber.Abilities.Dash.Power * (1 + (lvl - 1) * (Cyber.Abilities.DashPowerPerLevel or 0)))
	local ifr = (Cyber.Abilities.Dash.IFrames or 0) + (lvl - 1) * (Cyber.Abilities.DashIFramesPerLevel or 0)
	return pow .. " " .. L("power_word") .. "  |  " .. L("dash_iframes") .. ": " .. string.format("%.2f", ifr) .. " " .. L("sec_short")
end,
	emp = function(lvl) 
	return math.floor(Cyber.Abilities.EMP.Range * (1 + (lvl - 1) * (Cyber.Abilities.EmpRangePerLevel or 0))) .. " " .. L("meters_short") 
end,
	resist = function(lvl) 
return (Cyber.DamageBlock.Base + Cyber.DamageBlock.PerLevel * lvl) .. "% " .. L("block_word") 
end,
	regen = function(lvl) 
return "+" .. lvl .. " " .. L("per_sec") 
end,
	speed = function(lvl) 
return "+" .. (4 * lvl) .. "% " .. L("speed_word") 
end,
	crit = function(lvl) 
return (4 * lvl) .. "% " .. L("crit_word") 
end,
	lifesteal = function(lvl) 
return "+" .. (5 * lvl) .. "% " .. L("lifesteal_word") 
end,
	crates = function(lvl) 
return "+" .. lvl .. " " .. L("crates_word") 
end,
	stealth = function(lvl) 
return "-" .. math.floor((Cyber.StealthPerLevel or 0.12) * lvl * 100) .. "% " .. L("stealth_word") 
end,
	battery = function(lvl) 
return "+" .. math.floor((Cyber.Battery.CapacityPerLevel or 0.15) * lvl * 100) .. "% " .. L("capacity_word") .. ", -" .. math.floor((Cyber.Battery.DrainPerLevel or 0.08) * lvl * 100) .. "% " .. L("drain_word") 
end,
	shock = function(lvl) 
return "-" .. math.min(100, lvl * 20) .. "% " .. L("fall_word") 
end,}
local function statText(key, lvl)
	local f = STAT_TEXT[key]
	return f and f(lvl) or ""
end
local function drawIcon(key, cx, cy, s, col)
	surface.SetDrawColor(col)
	if key == "shield" then
	-- контур щита
	surface.DrawRect(cx - 7 * s, cy - 6 * s, 3 * s, 12 * s)
	surface.DrawRect(cx + 4 * s, cy - 6 * s, 3 * s, 12 * s)
	surface.DrawRect(cx - 7 * s, cy - 6 * s, 14 * s, 3 * s)
	surface.DrawRect(cx - 7 * s, cy + 3 * s, 14 * s, 3 * s)
	surface.DrawRect(cx - 2 * s, cy - 9 * s, 4 * s, 3 * s)
	elseif key == "health" then
	
	surface.DrawRect(cx - 2 * s, cy - 8 * s, 4 * s, 16 * s)
	
	surface.DrawRect(cx - 8 * s, cy - 2 * s, 16 * s, 4 * s)
	elseif key == "cooldown" then
	
	local seg = 12
	
	for i = 0, seg - 1 do
	
	
	local a1 = i / seg * math.pi * 2
	
	
	local a2 = (i + 1) / seg * math.pi * 2
	
	
	surface.DrawLine(
	
	
	
	cx + math.cos(a1) * 8 * s, cy + math.sin(a1) * 8 * s,
	
	
	
	cx + math.cos(a2) * 8 * s, cy + math.sin(a2) * 8 * s)
	
	end
	
	surface.DrawRect(cx - s, cy - 4 * s, 2 * s, 5 * s)
	
	surface.DrawRect(cx, cy, 5 * s, 2 * s)
	elseif key == "damage" then
	
	for row = 0, 7 do
	
	
	local w = (row + 1) * 2 * s
	
	
	surface.DrawRect(cx - w / 2, cy - 8 * s + row * 2 * s, w, 2 * s)
	
	end
	elseif key == "armor" then
	
	for row = 0, 7 do
	
	
	local w = (8 - row) * 2 * s
	
	
	surface.DrawRect(cx - w / 2, cy - 8 * s + row * 2 * s, w, 2 * s)
	
	end
	elseif key == "scan" then
	
	surface.DrawLine(cx, cy - 8 * s, cx + 8 * s, cy)
	
	surface.DrawLine(cx + 8 * s, cy, cx, cy + 8 * s)
	
	surface.DrawLine(cx, cy + 8 * s, cx - 8 * s, cy)
	
	surface.DrawLine(cx - 8 * s, cy, cx, cy - 8 * s)
	
	surface.DrawRect(cx - 2 * s, cy - 2 * s, 4 * s, 4 * s)
	elseif key == "resist" then
	
	surface.DrawRect(cx - 8 * s, cy - 7 * s, 16 * s, 4 * s)
	
	surface.DrawRect(cx - 8 * s, cy - 2 * s, 7 * s, 4 * s)
	
	surface.DrawRect(cx + 1 * s, cy - 2 * s, 7 * s, 4 * s)
	
	surface.DrawRect(cx - 8 * s, cy + 3 * s, 16 * s, 4 * s)
	elseif key == "regen" then
	
	for row = 0, 5 do
	
	
	local w = (row + 1) * 2 * s
	
	
	surface.DrawRect(cx - w / 2, cy - 8 * s + row * 2 * s, w, 2 * s)
	
	end
	
	surface.DrawRect(cx - 6 * s, cy + 4 * s, 12 * s, 3 * s)
	elseif key == "dash" then
	-- горизонтальная стрелка рывка
	surface.DrawRect(cx - 8 * s, cy - 2 * s, 14 * s, 4 * s)
	surface.DrawRect(cx + 4 * s, cy - 6 * s, 5 * s, 3 * s)
	surface.DrawRect(cx + 4 * s, cy + 3 * s, 5 * s, 3 * s)
	surface.DrawRect(cx + 9 * s, cy - 3 * s, 3 * s, 6 * s)
	surface.DrawRect(cx - 9 * s, cy - 3 * s, 3 * s, 6 * s)
	elseif key == "emp" then
	-- радиальная волна ЭМИ
	surface.DrawCircle(cx - 8 * s, cy - 8 * s, 3 * s)
	surface.DrawCircle(cx + 8 * s, cy - 8 * s, 3 * s)
	surface.DrawCircle(cx - 8 * s, cy + 8 * s, 3 * s)
	surface.DrawCircle(cx + 8 * s, cy + 8 * s, 3 * s)
	surface.DrawCircle(cx, cy, 4 * s)
	surface.DrawRect(cx - 1 * s, cy - 9 * s, 2 * s, 6 * s)
	surface.DrawRect(cx - 1 * s, cy + 3 * s, 2 * s, 6 * s)
	surface.DrawRect(cx - 9 * s, cy - 1 * s, 6 * s, 2 * s)
	surface.DrawRect(cx + 3 * s, cy - 1 * s, 6 * s, 2 * s)
	elseif key == "speed" then
		-- линии скорости
		surface.DrawRect(cx - 8 * s, cy - 6 * s, 12 * s, 2 * s)
		surface.DrawRect(cx - 4 * s, cy - 1 * s, 12 * s, 2 * s)
		surface.DrawRect(cx - 8 * s, cy + 4 * s, 9 * s, 2 * s)
	elseif key == "crit" then
		-- прицел
		surface.DrawRect(cx - 1 * s, cy - 8 * s, 2 * s, 4 * s)
		surface.DrawRect(cx - 1 * s, cy + 4 * s, 2 * s, 4 * s)
		surface.DrawRect(cx - 8 * s, cy - 1 * s, 4 * s, 2 * s)
		surface.DrawRect(cx + 4 * s, cy - 1 * s, 4 * s, 2 * s)
		surface.DrawRect(cx - 2 * s, cy - 2 * s, 4 * s, 4 * s)
	elseif key == "lifesteal" then
		-- капля с плюсом
		surface.DrawRect(cx - 1 * s, cy - 9 * s, 2 * s, 3 * s)
		surface.DrawRect(cx - 3 * s, cy - 6 * s, 6 * s, 2 * s)
		surface.DrawRect(cx - 5 * s, cy - 4 * s, 10 * s, 4 * s)
		surface.DrawRect(cx - 4 * s, cy, 8 * s, 4 * s)
		surface.DrawRect(cx - 2 * s, cy + 4 * s, 4 * s, 2 * s)
		surface.DrawRect(cx - 1 * s, cy - 2 * s, 2 * s, 6 * s)
		surface.DrawRect(cx - 3 * s, cy, 6 * s, 2 * s)
	elseif key == "crates" then
		-- ящик
		surface.DrawRect(cx - 8 * s, cy - 6 * s, 16 * s, 3 * s)
		surface.DrawRect(cx - 7 * s, cy - 3 * s, 2 * s, 10 * s)
		surface.DrawRect(cx + 5 * s, cy - 3 * s, 2 * s, 10 * s)
		surface.DrawRect(cx - 7 * s, cy + 7 * s, 14 * s, 2 * s)
		surface.DrawRect(cx - 1 * s, cy - 3 * s, 2 * s, 10 * s)
	elseif key == "stealth" then
		-- перечёркнутый глаз
		surface.DrawLine(cx - 8 * s, cy, cx, cy - 6 * s)
		surface.DrawLine(cx, cy - 6 * s, cx + 8 * s, cy)
		surface.DrawLine(cx + 8 * s, cy, cx, cy + 6 * s)
		surface.DrawLine(cx, cy + 6 * s, cx - 8 * s, cy)
		surface.DrawRect(cx - 2 * s, cy - 2 * s, 4 * s, 4 * s)
		surface.DrawLine(cx - 8 * s, cy + 8 * s, cx + 8 * s, cy - 8 * s)
	elseif key == "battery" then
		-- батарея с зарядом
		surface.DrawRect(cx - 6 * s, cy - 8 * s, 12 * s, 2 * s)
		surface.DrawRect(cx - 6 * s, cy + 6 * s, 12 * s, 2 * s)
		surface.DrawRect(cx - 6 * s, cy - 8 * s, 2 * s, 16 * s)
		surface.DrawRect(cx + 4 * s, cy - 8 * s, 2 * s, 16 * s)
		surface.DrawRect(cx - 2 * s, cy - 11 * s, 4 * s, 3 * s)
		surface.DrawRect(cx - 3 * s, cy - 1 * s, 6 * s, 5 * s)
	elseif key == "shock" then
		-- пружина
		surface.DrawRect(cx - 8 * s, cy - 9 * s, 16 * s, 2 * s)
		surface.DrawRect(cx - 8 * s, cy + 7 * s, 16 * s, 2 * s)
		surface.DrawLine(cx - 6 * s, cy - 7 * s, cx + 6 * s, cy - 3 * s)
		surface.DrawLine(cx + 6 * s, cy - 3 * s, cx - 6 * s, cy + 1 * s)
		surface.DrawLine(cx - 6 * s, cy + 1 * s, cx + 6 * s, cy + 5 * s)
	end
end
local function buildTree(parent)
	local page = vgui.Create("DPanel", parent)
	page:SetPos(0, 0)
	page:SetSize(parent:GetWide(), parent:GetTall())
	page.Paint = function() 
end
	local TREE = Cyber.Upgrades.Order
	local globalMax = 0
	for _, k in ipairs(TREE) do globalMax = math.max(globalMax, branchMax(k)) end
	local node, stepX, stepY = 34, 56, 64
	local rowsPerCol = math.ceil(#TREE / 2)
	local ox, oy = 96, 36
	local columnW = (globalMax - 1) * stepX + node
	local columnGap = 80
	local function colOf(i) return (i - 1) >= rowsPerCol and 1 or 0 end
	local function colX(col) return ox + col * (columnW + columnGap) end
	local zoom, offX, offY = 1, 0, 0
	local fitInit = false
	local dragging, dragStartX, dragStartY, camStartX, camStartY = false, 0, 0, 0, 0
	local function transform(wx, wy)
	return wx * zoom + offX, wy * zoom + offY
	end
	local selected = { key = TREE[1], level = 1 }
	local function nodePos(rowIndex, lvl)
	
		local col = colOf(rowIndex)
		local row = (rowIndex - 1) - col * rowsPerCol
		local wx, wy = colX(col) + (lvl - 1) * stepX, oy + row * stepY
	return transform(wx, wy)
	end
	local function fitTree(w, h)
	local totalW = 2 * columnW + columnGap + 30
	local totalH = (rowsPerCol - 1) * stepY + node + 50
	zoom = math.max(0.4, math.min(1.4, math.min(w / totalW, h / totalH) * 0.92))
	offX = (w - totalW * zoom) / 2
	offY = (h - totalH * zoom) / 2
	end
	local canvas = vgui.Create("DPanel", page)
	canvas:SetPos(0, 0)
	canvas:SetSize(page:GetWide(), page:GetTall() - 148)
	canvas.Paint = function(self, w, h)
	
	if not fitInit then fitTree(w, h) fitInit = true end
	local z = zoom
	local nz = node * z
	-- лёгкие полосы строк для читаемости
	for row = 0, rowsPerCol - 1 do
		local _, sy = transform(0, oy + row * stepY)
		if row % 2 == 0 then
			local x0 = transform(colX(0), 0)
			surface.SetDrawColor(0, 240, 225, 7)
			surface.DrawRect(x0 - 4, sy - 3, (2 * columnW + columnGap) * z + 8, stepY * z - 2)
		end
	end
	for i, key in ipairs(TREE) do
		local branchName = infoOf(key)
		local lvl = upgrades[key] or 0
		local x1, y1 = nodePos(i, 1)
		draw.SimpleText(branchName, "CyberHUD_Tiny", x1, y1 - 3,
			Color(195, 230, 238), TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
	
	for l = 1, branchMax(key) do
	
	
	
	local x, y = nodePos(i, l)
	
	
	
	if l > 1 then
	
	
	
	
	local px, py = nodePos(i, l - 1)
	
	
	
	
	surface.SetDrawColor(0, 240, 225, 45)
	
	
	
	
	surface.DrawLine(px + nz, py + nz / 2, x, y + nz / 2)
	
	
	
	end
	
	
	
	local bought = l <= lvl
	
	
	
	local nextLvl = l == lvl + 1
	
	
	
	local isSel = selected.key == key and selected.level == l
	
	
	
if bought then
	
	draw.RoundedBox(4, x, y, nz, nz, Color(0, 205, 195, 235))
	
	elseif nextLvl then
	
	draw.RoundedBox(4, x, y, nz, nz, Color(6, 24, 30, 235))
	
	surface.SetDrawColor(0, 240, 225, 220)
	
	surface.DrawOutlinedRect(x, y, nz, nz, 1)
	
	local gl = 0.5 + 0.5 * math.sin(CurTime() * 4 + i * 0.7)
	
	surface.SetDrawColor(0, 240, 225, 20 + 40 * gl)
	
	surface.DrawOutlinedRect(x - 3, y - 3, nz + 6, nz + 6, 1)
	
	else
	
	draw.RoundedBox(4, x, y, nz, nz, Color(14, 22, 30, 220))
	
	surface.SetDrawColor(0, 240, 225, 45)
	
	surface.DrawOutlinedRect(x, y, nz, nz, 1)
	
	end
	
	if isSel then
	
	surface.SetDrawColor(255, 255, 255, 230)
	
	surface.DrawOutlinedRect(x - 2, y - 2, nz + 4, nz + 4, 1)
	
	surface.SetDrawColor(0, 240, 225, 55)
	
	surface.DrawOutlinedRect(x - 4, y - 4, nz + 8, nz + 8, 1)
	
	end
	
	local iconCol = bought and Color(3, 42, 46, 235) or Color(165, 215, 225, 230)
	
	drawIcon(key, x + nz / 2, y + 13 * z, z, iconCol)
	
	draw.SimpleText(tostring(l), "CyberHUD_Tiny", x + nz / 2, y + nz - 2,
	
	bought and Color(3, 42, 46, 220) or Color(140, 190, 200, 190),
	
	TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	
	end
	end
	
	if z < 0.85 then
	draw.SimpleText(L("zoom_hint"), "CyberHUD_Tiny", w / 2, 10,
	Color(190, 220, 228, 180), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end
	
	draw.SimpleText(L("pick_node"), "CyberHUD_Tiny", w / 2, h - 4,
	
	
	Color(150, 190, 200, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end
	canvas.OnMousePressed = function(self, code)
	
	if code ~= MOUSE_LEFT then 
return 
end
	
local mx, my = self:CursorPos()
	
	local nz = node * zoom
	
	for i, key in ipairs(TREE) do
	
	
	for l = 1, branchMax(key) do
	
	
	local x, y = nodePos(i, l)
	
	
	if mx >= x and mx <= x + nz and my >= y and my <= y + nz then
	
	selected.key, selected.level = key, l
	
	return
	
	end
	
	
	end
	
	end
	
	-- не попали в узел — начинаем панорамирование карты
	dragging = true
	dragStartX, dragStartY = mx, my
	camStartX, camStartY = offX, offY
	end
	canvas.OnMouseReleased = function(self, code)
	if code == MOUSE_LEFT then dragging = false end
	end
	canvas.OnCursorMoved = function(self, x, y)
	if not dragging then return end
	offX, offY = camStartX + (x - dragStartX), camStartY + (y - dragStartY)
	end
	canvas.OnMouseWheeled = function(self, delta)
	local mx, my = self:CursorPos()
	
	local oxw, oyw = (mx - offX) / zoom, (my - offY) / zoom
	local newZ = math.Clamp(zoom + delta * 0.12, 0.4, 3.0)
	zoom = newZ
	offX = mx - oxw * zoom
	offY = my - oyw * zoom
	end
	local detail = vgui.Create("DPanel", page)
	detail:SetPos(0, page:GetTall() - 144)
	detail:SetSize(page:GetWide(), 144)
	local function canBuySelected()
	
	local key = selected.key
	
	if not key then 
return false 
end
	
	local lvl = upgrades[key] or 0
	
	return lvl < branchMax(key) and (upgrades.points or 0) >= ((Cyber.Upgrades.UpgradeCosts or {})[lvl + 1] or (lvl + 1))
	end
	local buyBtn = vgui.Create("DButton", detail)
	buyBtn:SetSize(170, 32)
	buyBtn:SetPos(detail:GetWide() - 186, detail:GetTall() - 42)
	buyBtn:SetText("")
	buyBtn.Paint = function(self, w, h)
	
	local ok = canBuySelected()
	
	draw.RoundedBox(3, 0, 0, w, h, ok and Color(0, 70, 70, 235) or Color(24, 30, 38, 220))
	
	surface.SetDrawColor(0, 240, 225, ok and 220 or 70)
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	local text = L("buy")
	
	if selected.key then
	
	
	local lvl = upgrades[selected.key] or 0
	
	
	if lvl >= branchMax(selected.key) then
	
	
	
	text = L("max")
	
	
elseif (upgrades.points or 0) < ((Cyber.Upgrades.UpgradeCosts or {})[lvl + 1] or (lvl + 1)) then
	
	text = L("not_enough")
	
	
	end
	
	end
	
	draw.SimpleText(text, "CyberMenu_Small", w / 2, h / 2,
	
	
	ok and Color(0, 255, 240) or Color(180, 205, 212), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	buyBtn.DoClick = function()
	
	if selected.key and canBuySelected() then buyUpgrade(selected.key)
	else surface.PlaySound("buttons/button8.wav") end
	end
	local function canBuyAll()
	local pts = upgrades.points or 0
	if pts <= 0 then return false end
	for _, k in ipairs(Cyber.Upgrades.Order) do
		local lvl = upgrades[k] or 0
		local cost = (Cyber.Upgrades.UpgradeCosts or {})[lvl + 1] or (lvl + 1)
		if lvl < branchMax(k) and pts >= cost then return true end
	end
	return false
	end
	local maxBtn = vgui.Create("DButton", detail)
	maxBtn:SetSize(120, 32)
	maxBtn:SetPos(detail:GetWide() - 320, detail:GetTall() - 42)
	maxBtn:SetText("")
	maxBtn.Paint = function(self, w, h)
	local ok = canBuyAll()
	draw.RoundedBox(3, 0, 0, w, h, ok and Color(90, 60, 6, 235) or Color(24, 30, 38, 220))
	surface.SetDrawColor(230, 180, 60, ok and 220 or 70)
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	draw.SimpleText(L("buy_all"), "CyberMenu_Small", w / 2, h / 2,
		ok and Color(255, 220, 120) or Color(200, 180, 140), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	maxBtn.DoClick = function()
	if not canBuyAll() then
		surface.PlaySound("buttons/button8.wav")
		return
	end
	net.Start("Cyber_UpgradeBuyAll")
	net.WriteString(buyModeCvar:GetString())
	net.SendToServer()
	end
	-- трата чипов на разовые баффы
	local function buffBtn(x, label, kind)
		local b = vgui.Create("DButton", detail)
		b:SetSize(108, 32)
		b:SetPos(x, detail:GetTall() - 42)
		b:SetText("")
		b.Paint = function(self, w, h)
			draw.RoundedBox(3, 0, 0, w, h, Color(24, 34, 44, 230))
			surface.SetDrawColor(0, 240, 225, self:IsHovered() and 180 or 90)
			surface.DrawOutlinedRect(0, 0, w, h, 1)
			draw.SimpleText(label, "CyberMenu_Small", w / 2, h / 2,
				Color(190, 230, 238), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		b.DoClick = function()
			net.Start("Cyber_BuyBuff")
			net.WriteString(kind)
			net.SendToServer()
		end
	end
	buffBtn(14, L("buff_energy") .. " (3)", "energy")
	buffBtn(130, L("buff_speed") .. " (5)", "speed")
	detail.Paint = function(self, w, h)
	
	local key = selected.key
	
	draw.RoundedBox(3, 0, 0, w, h, Color(9, 17, 26, 235))
	
	surface.SetDrawColor(0, 240, 225, 70)
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	if not key then
	
	
	draw.SimpleText(L("pick_node"), "CyberMenu_Small", w / 2, h / 2,
	
	
	
	Color(180, 210, 218), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
	
	return
	
	end
	
	local name, desc = infoOf(key)
	
	local lvl = upgrades[key] or 0
	
local maxed = lvl >= branchMax(key)
	
	draw.SimpleText(name, "CyberMenu_Name", 14, 8,
	
	Color(0, 240, 225, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	draw.SimpleText(L("level") .. " " .. lvl .. " / " .. branchMax(key), "CyberMenu_Small", w - 14, 10,
	
	
	Color(170, 225, 235, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	
	draw.SimpleText(desc, "CyberMenu_Small", 14, 34,
	
	
	Color(185, 218, 226), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	local stat = statText(key, lvl)
	
	if not maxed then stat = stat .. "  >>  " .. statText(key, lvl + 1) 
end
	
	draw.SimpleText(stat, "CyberMenu_Small", 14, 56,
	
	
	Color(215, 240, 250, 240), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	
	draw.SimpleText(maxed and L("max") or (L("price") .. ": " .. ((Cyber.Upgrades.UpgradeCosts or {})[lvl + 1] or (lvl + 1)) .. " " .. L("chips")),
	
	
	"CyberMenu_Small", 14, 80,
	
	
	maxed and Color(120, 215, 150, 235) or Color(170, 130, 255, 240),
	
	
	TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
	selected.level = math.min((upgrades[selected.key] or 0) + 1, branchMax(selected.key))
	return page
end
local function buildSettings(parent)
	local sheet = vgui.Create("DScrollPanel", parent)
	sheet:SetPos(0, 0)
	sheet:SetSize(parent:GetWide(), parent:GetTall())
	sheet.Paint = function() 
end
	styleScroll(sheet)
	local y = 6
	local function section(text)
	
	local line = sheet:Add("DPanel")
	
	line:SetPos(8, y)
	
	line:SetSize(parent:GetWide() - 44, 1)
	
	line.Paint = function(_, w, h)
	
	
	surface.SetDrawColor(0, 240, 225, 45)
	
	
	surface.DrawRect(0, 0, w, h)
	
	end
	
	y = y + 6
	
	local l = sheet:Add("DLabel")
	
	l:SetPos(8, y)
	
	l:SetFont("CyberMenu_Section")
	
	l:SetText(string.upper(text))
	
	l:SetTextColor(Color(160, 235, 245))
	
	l:SizeToContents()
	
	y = y + 16
	end
	local function hint(text)
	
	local l = sheet:Add("DLabel")
	
	l:SetPos(8, y)
	
	l:SetFont("CyberMenu_Small")
	
	l:SetText(text)
	
	l:SetTextColor(Color(175, 210, 220))
	
	l:SizeToContents()
	
	y = y + 18
	end
	local function chips(labels, isActive, onPick)
	
	for i, label in ipairs(labels) do
	
	
	local idx = i
	
	
	local chip = sheet:Add("DButton")
	
	
	chip:SetSize(92, 24)
	
	
	chip:SetPos(8 + (i - 1) * 100, y)
	
	
	chip:SetText("")
	
	
	chip.Paint = function(self, w, h)
	
	
	
	local active = isActive(idx)
	
	
	
	draw.RoundedBox(3, 0, 0, w, h, active and Color(0, 60, 60, 235) or Color(16, 24, 32, 225))
	
	
	
	surface.SetDrawColor(0, 240, 225, active and 225 or (self:IsHovered() and 120 or 65))
	
	
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	
	
	draw.SimpleText(label, "CyberMenu_Small", w / 2, h / 2,
	
	
	
	
	active and Color(0, 255, 240) or Color(190, 225, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
	
	end
	
	
	chip.DoClick = function() onPick(idx) 
end
	
	end
	end
	section(L("language"))
	chips({ "RU", "EN" }, function(i) 
return langCvar:GetString() == (i == 1 and "ru" or "en") 
end, function(i)
	
	RunConsoleCommand("cyber_lang", i == 1 and "ru" or "en")
	end)
	y = y + 42
	section(L("scan_filter"))
	local modes = { "all", "players", "npcs", "props" }
	for i, mode in ipairs(modes) do
	
	local chip = sheet:Add("DButton")
	
	chip:SetSize(104, 24)
	
	
	chip:SetPos(8 + (i - 1) * 110, y)
	
	chip:SetText("")
	
	chip.Paint = function(self, w, h)
	
	
	local on = filterCvar:GetString() == mode
	
	
	draw.RoundedBox(3, 0, 0, w, h, on and Color(0, 60, 60, 235) or Color(16, 24, 32, 225))
	
	
	surface.SetDrawColor(0, 240, 225, on and 225 or (self:IsHovered() and 120 or 65))
	
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	
	draw.SimpleText(L("filter_" .. mode), "CyberMenu_Small", w / 2, h / 2,
	
	
	
	on and Color(0, 255, 240) or Color(190, 225, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
	end
	
	chip.DoClick = function()
	
	
	RunConsoleCommand("cyber_scan_filter", mode)
	
	end
	end
	y = y + 42
	section(L("buy_mode"))
	chips({ L("buy_mode_priority"), L("buy_mode_even") }, function(i) 
return buyModeCvar:GetString() == (i == 1 and "priority" or "even") 
end, function(i)
	
	RunConsoleCommand("cyber_buy_mode", i == 1 and "priority" or "even")
	end)
	y = y + 42
	section(L("save_progress"))
	chips({ L("on"), L("off") }, function(i) 
return saveCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_save_progress", i == 1 and "1" or "0")
	
	pushSaveSetting()
	end)
	y = y + 42
	section(L("boot_screen"))
	chips({ L("on"), L("off") }, function(i) 
return bootCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_boot_screen", i == 1 and "1" or "0")
	end)
	y = y + 42
	section(L("chat_messages"))
	chips({ L("on"), L("off") }, function(i) 
return chatCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_chat", i == 1 and "1" or "0")
	
	pushChat()
	end)
	y = y + 42
	section(L("havoc_ammo"))
	chips({ L("on"), L("off") }, function(i) 
return havocCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_havoc_ammo", i == 1 and "1" or "0")
	
	pushHavoc()
	end)
	y = y + 30
	hint(L("havoc_desc"))
	y = y + 10
	section(L("compat_hud"))
	chips({ L("on"), L("off") }, function(i) 
return hideDefaultCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_hide_default_hud", i == 1 and "1" or "0")
	end)
	y = y + 30
	chips({ L("on"), L("off") }, function(i) 
return baseHudCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_hide_base_hud", i == 1 and "1" or "0")
	end)
	y = y + 30
	chips({ L("on"), L("off") }, function(i) 
return jmodCvar:GetBool() == (i == 1) 
end, function(i)
	
	RunConsoleCommand("cyber_jmod_hud", i == 1 and "1" or "0")
	end)
	y = y + 30
	hint(L("compat_desc"))
	y = y + 10
	section(L("hud_settings"))
	chips({ "90%", "100%", "110%", "120%" }, function(i)
		local v = ({ 0.9, 1.0, 1.1, 1.2 })[i]
		return math.abs(hudScaleCvar:GetFloat() - v) < 0.01
	end, function(i)
		hudScaleCvar:SetFloat(({ 0.9, 1.0, 1.1, 1.2 })[i])
		ensureFonts()
	end)
	y = y + 30
	chips({ L("palette_default"), L("palette_contrast") }, function(i)
		return (paletteCvar:GetString() == "contrast") == (i == 2)
	end, function(i)
		paletteCvar:SetString(i == 1 and "default" or "contrast")
		applyPalette()
	end)
	y = y + 30
	section(L("keybinds"))
	local binds = {
	
	{ cvar = keyScanCvar, label = L("hud_scan") },
	
	{ cvar = keyShieldCvar, label = L("hud_shield") },
	
	{ cvar = keyDashCvar, label = L("hud_dash") },
	
	{ cvar = keyEmpCvar, label = L("hud_emp") },
	
	{ cvar = keyStealthCvar, label = L("hud_stealth") },
	
	{ cvar = keyNvgCvar, label = L("hud_nvg") },
	
	{ cvar = keyHackCvar, label = L("hud_hack") },
	
	{ cvar = menuKeyCvar, label = L("menu_key") },
	}
	for _, b in ipairs(binds) do
	
	local bl = sheet:Add("DLabel")
	
	bl:SetPos(8, y + 3)
	
	bl:SetFont("CyberMenu_Small")
	
	bl:SetText(b.label)
	
	bl:SetTextColor(Color(190, 220, 230))
	
	bl:SizeToContents()
	
	local keyBtn = sheet:Add("DButton")
	
	keyBtn:SetSize(170, 24)
	
	keyBtn:SetPos(190, y)
	
	keyBtn:SetText("")
	
	keyBtn.Paint = function(self, w, h)
	
	
	local capturing = keyCaptureTarget == b.cvar
	
	
	draw.RoundedBox(3, 0, 0, w, h, Color(16, 24, 32, 225))
	
	
	surface.SetDrawColor(0, 240, 225, capturing and 230 or (self:IsHovered() and 150 or 90))
	
	
	surface.DrawOutlinedRect(0, 0, w, h, 1)
	
	
	local label
	
	
	if capturing then
	
	
	
	label = L("press_key")
	
	
	else
	
	
	
	label = keyName(b.cvar)
	
	
	end
	
	
	draw.SimpleText(label, "CyberMenu_Small", w / 2, h / 2,
	
	
	
	Color(0, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
	end
	
	keyBtn.DoClick = function()
	
	
	keyCaptureTarget = b.cvar
	
	end
	
	y = y + 30
	end
	y = y + 6
	section(L("controls"))
	hint(L("hud_scan") .. ": " .. keyName(keyScanCvar))
	hint(L("hud_shield") .. ": " .. keyName(keyShieldCvar))
	hint(L("hud_nvg") .. ": " .. keyName(keyNvgCvar))
	hint(L("menu_key") .. ": " .. keyName(menuKeyCvar))
	hint(L("hint_give"))
	hint(L("hint_reset"))
	local canvas = sheet:GetCanvas()
	if IsValid(canvas) then
	
	canvas:SetTall(y + 16)
	end
	return sheet
end

local function buildAdmin(parent)
	local sheet = vgui.Create("DScrollPanel", parent)
	sheet:SetPos(0, 0)
	sheet:SetSize(parent:GetWide(), parent:GetTall())
	sheet.Paint = function() end
	styleScroll(sheet)
	local y = 6
	local function section(text)
		local line = sheet:Add("DPanel")
		line:SetPos(8, y)
		line:SetSize(parent:GetWide() - 44, 1)
		line.Paint = function(_, w, h)
			surface.SetDrawColor(0, 240, 225, 45)
			surface.DrawRect(0, 0, w, h)
		end
	y = y + 6
	local l = sheet:Add("DLabel")
	l:SetPos(8, y)
	l:SetFont("CyberMenu_Section")
	l:SetText(string.upper(text))
	l:SetTextColor(Color(160, 235, 245))
	l:SizeToContents()
	y = y + 16
	end
	section(L("admin_settings"))
	-- Переключатель: полностью отключить расход энергии
	local drainCv = GetConVar("cyber_bat_drain_off")
	local toggle = sheet:Add("DButton")
	toggle:SetPos(8, y)
	toggle:SetSize(parent:GetWide() - 44, 32)
	toggle:SetText("")
	toggle.Paint = function(self, w, h)
		local on = drainCv and drainCv:GetBool()
		draw.RoundedBox(4, 0, 0, w, h, Color(14, 22, 30, 235))
		surface.SetDrawColor(on and Color(0, 240, 200, 220) or Color(0, 170, 180, 90))
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		draw.SimpleText(L("adm_drain_off"), "CyberMenu_Small", 12, h / 2,
			Color(215, 238, 245), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(on and L("on") or L("off"), "CyberMenu_Small", w - 12, h / 2,
			on and Color(90, 255, 190) or Color(220, 140, 140), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
	toggle.DoClick = function()
		local on = drainCv and drainCv:GetBool() or false
		net.Start("Cyber_AdminSet")
		net.WriteString("drain_off")
		net.WriteFloat(on and 0 or 1)
		net.SendToServer()
	end
	y = y + 40

	-- быстрые пресеты
	local presets = {
		{ "pvp", "PvP" },
		{ "relaxed", L("adm_preset_relaxed") },
		{ "test", L("adm_preset_test") },
	}
	for i, pr in ipairs(presets) do
		local pb = sheet:Add("DButton")
		pb:SetPos(8 + (i - 1) * 118, y)
		pb:SetSize(110, 26)
		pb:SetText("")
		pb.Paint = function(self, w, h)
			draw.RoundedBox(4, 0, 0, w, h, Color(14, 22, 30, 235))
			surface.SetDrawColor(0, 240, 225, self:IsHovered() and 150 or 80)
			surface.DrawOutlinedRect(0, 0, w, h, 1)
			draw.SimpleText(pr[2], "CyberMenu_Small", w / 2, h / 2,
				Color(190, 230, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		pb.DoClick = function()
			net.Start("Cyber_AdminPreset")
			net.WriteString(pr[1])
			net.SendToServer()
		end
	end
	y = y + 38

	local adminRows = {
		{ "bat_max", L("adm_bat_max"), 10, 1000, 10 },
		{ "bat_regen", L("adm_bat_regen"), 0, 100, 1 },
		{ "bat_move_drain", L("adm_move_drain"), 0, 50, 0.5 },
		{ "bat_dash_cost", L("adm_dash_cost"), 0, 200, 1 },
		{ "bat_emp_cost", L("adm_emp_cost"), 0, 300, 1 },
		{ "crate_max", L("adm_crate_max"), 0, 50, 1 },
		{ "chips_mult", L("adm_chips_mult"), 1, 20, 1 },
	}
	local function adminVal(key)
		local name = key == "crate_max" and "cyber_crate_max" or (key == "chips_mult" and "cyber_chips_mult" or ("cyber_" .. key))
		local cv = GetConVar(name)
		return cv and cv:GetFloat() or 0
	end
	local function fmt(v)
		if math.abs(v - math.floor(v + 0.5)) < 0.001 then return tostring(math.floor(v + 0.5)) end
		return string.format("%.1f", v)
	end
	local function sendVal(key, v)
		net.Start("Cyber_AdminSet")
		net.WriteString(key)
		net.WriteFloat(v)
		net.SendToServer()
	end
	for _, row in ipairs(adminRows) do
		local key, label, mn, mx, step = row[1], row[2], row[3], row[4], row[5]
		local lbl = sheet:Add("DLabel")
		lbl:SetPos(8, y + 5)
		lbl:SetFont("CyberMenu_Small")
		lbl:SetText(label)
		lbl:SetTextColor(Color(190, 220, 230))
		lbl:SizeToContents()

		local cur = adminVal(key)
		local rowY = y
		local sx, sw2 = 206, 200
		local pending
		local dragging = false

		local track = sheet:Add("DPanel")
		track:SetPos(sx, rowY + 8)
		track:SetSize(sw2, 14)
		track:SetMouseInputEnabled(true)

		local knob = sheet:Add("DPanel")
		knob:SetSize(10, 14)
		knob:SetMouseInputEnabled(false)
		knob.Paint = function(_, w, h)
			draw.RoundedBox(3, 0, 0, w, h, Color(130, 250, 240))
		end
		local function frac(v)
			return math.Clamp((v - mn) / math.max(0.0001, mx - mn), 0, 1)
		end
		local function place()
			knob:SetPos(sx + frac(cur) * (sw2 - 10), rowY + 8)
		end
		place()

		track.Paint = function(_, w, h)
			draw.RoundedBox(4, 0, 3, w, 8, Color(14, 22, 30, 240))
			surface.SetDrawColor(0, 240, 225, 70)
			surface.DrawOutlinedRect(0, 3, w, 8, 1)
			draw.RoundedBox(4, 0, 3, math.max(2, w * frac(cur)), 8, Color(0, 215, 200, 210))
		end

		local entry
		local function setCur(v)
			cur = math.Clamp(v, mn, mx)
			place()
			if IsValid(entry) and not entry:HasFocus() then entry:SetText(fmt(cur)) end
		end
		local function snap(v)
			v = math.floor(math.Clamp(v, mn, mx) / step + 0.5) * step
			return math.Clamp(v, mn, mx)
		end
		local function preview(mouseX)
			local f = math.Clamp(mouseX / sw2, 0, 1)
			pending = snap(mn + f * (mx - mn))
			setCur(pending)
		end
		track.OnMousePressed = function(self)
			self:MouseCapture(true)
			dragging = true
			preview(self:CursorPos())
			sendVal(key, pending)
		end
		track.OnCursorMoved = function(self, x, y)
			if dragging then preview(x) end
		end
		track.OnMouseReleased = function(self)
			self:MouseCapture(false)
			if pending then sendVal(key, pending) end
			pending = nil
			dragging = false
		end

		entry = sheet:Add("DTextEntry")
		entry:SetPos(sx + sw2 + 8, rowY)
		entry:SetSize(64, 26)
		entry:SetFont("CyberMenu_Small")
		entry:SetText(fmt(cur))
		entry:SetUpdateOnType(false)
		local function commitEntry()
			local v = tonumber(entry:GetValue())
			if v then
				v = snap(v)
				sendVal(key, v)
				cur = v
				place()
			end
			entry:SetText(fmt(cur))
		end
		entry.OnEnter = commitEntry
		entry.OnLoseFocus = commitEntry

		-- подтягиваем значение, если его поменял другой админ
		track.Think = function(self)
			if dragging then
				local px = self:LocalToScreen(0, 0)
				local f = math.Clamp((gui.MouseX() - px) / sw2, 0, 1)
				pending = snap(mn + f * (mx - mn))
				setCur(pending)
				if not input.IsMouseDown(MOUSE_LEFT) then
					dragging = false
					if pending then sendVal(key, pending) end
					pending = nil
				end
				return
			end
			if pending then
				if not input.IsMouseDown(MOUSE_LEFT) then
					sendVal(key, pending)
					pending = nil
				end
				return
			end
			local real = adminVal(key)
			if math.abs(real - cur) > 0.001 then
				cur = real
				place()
				if IsValid(entry) and not entry:HasFocus() then entry:SetText(fmt(cur)) end
			end
		end

		y = y + 42
	end

	-- ── Модели, включающие кибер-режим (правится без файлов мода) ──
	section(L("admin_models"))

	local hint = sheet:Add("DLabel")
	hint:SetFont("CyberMenu_Small")
	hint:SetText(L("adm_models_hint"))
	hint:SetTextColor(Color(150, 185, 195))
	hint:SizeToContents()
	hint:SetPos(8, y)
	y = y + 22

	local rowW = parent:GetWide() - 44
	local entry = sheet:Add("DTextEntry")
	entry:SetPos(8, y)
	entry:SetSize(rowW - 116, 26)
	entry:SetFont("CyberMenu_Small")
	entry:SetUpdateOnType(false)
	entry.OnEnter = function(self)
		local path = string.Trim(self:GetValue())
		if path == "" then return end
		net.Start("Cyber_ModelsEdit")
		net.WriteString("add")
		net.WriteString(path)
		net.SendToServer()
		self:SetText("")
	end

	local addBtn = sheet:Add("DButton")
	addBtn:SetPos(8 + rowW - 110, y)
	addBtn:SetSize(110, 26)
	addBtn:SetText("")
	addBtn.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and Color(0, 70, 70, 240) or Color(16, 32, 40, 235))
		surface.SetDrawColor(0, 240, 225, self:IsHovered() and 200 or 90)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		draw.SimpleText(L("adm_models_add"), "CyberMenu_Small", w / 2, h / 2,
			Color(170, 250, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	addBtn.DoClick = function()
		local path = string.Trim(entry:GetValue())
		if path == "" then return end
		net.Start("Cyber_ModelsEdit")
		net.WriteString("add")
		net.WriteString(path)
		net.SendToServer()
		entry:SetText("")
	end
	y = y + 34

	local listHost = sheet:Add("DPanel")
	listHost:SetPos(8, y)
	listHost:SetSize(rowW, 10)
	listHost.Paint = function() end
	-- колесо над списком прокручивает саму панель, а не теряется в DPanel
	local function wheelToSheet(pnl)
		pnl.OnMouseWheel = function(_, delta)
			sheet:OnMouseWheel(delta)
			return true
		end
	end
	wheelToSheet(listHost)

	local resetBtn
	local listY = y

	-- Высота списка меняется по сети: сдвигаем всё, что ниже, и пересчитываем
	-- прокрутку DScrollPanel, иначе список налезает на кнопку сброса.
	local function fitSection()
		local h = math.max(listHost:GetTall(), 24)
		if IsValid(resetBtn) then resetBtn:SetPos(8, listY + h + 8) end
		if IsValid(sheet) then sheet:InvalidateLayout(true) end
	end

	local function renderModels()
		if not IsValid(listHost) then return end
		for _, ch in ipairs(listHost:GetChildren()) do ch:Remove() end
		local rows = CyberModels or {}
		if #rows == 0 then
			local e = vgui.Create("DLabel", listHost)
			e:SetFont("CyberMenu_Small")
			e:SetText(L("adm_models_empty"))
			e:SetTextColor(Color(150, 185, 195))
			e:SizeToContents()
			e:SetPos(2, 4)
			listHost:SetTall(24)
			fitSection()
			return
		end
		for i, path in ipairs(rows) do
			local row = vgui.Create("DPanel", listHost)
			row:SetPos(0, (i - 1) * 28)
			row:SetSize(rowW, 24)
			wheelToSheet(row)
			row.Paint = function(_, rw, rh)
				draw.RoundedBox(4, 0, 0, rw, rh, Color(14, 22, 30, 220))
				surface.SetDrawColor(0, 240, 225, 45)
				surface.DrawOutlinedRect(0, 0, rw, rh, 1)
				draw.SimpleText(path, "CyberMenu_Small", 8, rh / 2,
					Color(205, 234, 242), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
			local del = vgui.Create("DButton", row)
			del:SetPos(rowW - 26, 1)
			del:SetSize(22, 22)
			del:SetText("")
			del:SetMouseInputEnabled(true)
			del.Paint = function(self, dw, dh)
				draw.RoundedBox(3, 0, 0, dw, dh,
					self:IsHovered() and Color(80, 28, 34, 240) or Color(26, 18, 22, 220))
				draw.SimpleText("X", "CyberMenu_Small", dw / 2, dh / 2,
					self:IsHovered() and Color(255, 140, 150) or Color(200, 120, 130),
					TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
			del.DoClick = function()
				net.Start("Cyber_ModelsEdit")
				net.WriteString("remove")
				net.WriteString(path)
				net.SendToServer()
			end
		end
		listHost:SetTall(#rows * 28)
		fitSection()
	end
	Cyber_ModelsRefresh = renderModels
	renderModels()
	y = listY + math.max(listHost:GetTall(), 24) + 8

	resetBtn = sheet:Add("DButton")
	resetBtn:SetPos(8, y)
	resetBtn:SetSize(180, 26)
	resetBtn:SetText("")
	resetBtn.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and Color(50, 32, 20, 235) or Color(22, 18, 16, 225))
		surface.SetDrawColor(240, 170, 60, self:IsHovered() and 180 or 70)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		draw.SimpleText(L("adm_models_reset"), "CyberMenu_Small", w / 2, h / 2,
			Color(240, 205, 150), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	resetBtn.DoClick = function()
		net.Start("Cyber_ModelsEdit")
		net.WriteString("reset")
		net.WriteString("")
		net.SendToServer()
	end
	y = y + 38
	fitSection()

	return sheet
end

toggleMenu = function()
	if IsValid(menu) then
	
	menu:Remove()
	
	return
	end
	requestUpgrades()
	ensureFonts()
	local frame = vgui.Create("DFrame")
	menu = frame
	Cyber.Menu = frame
	frame:SetSize(math.min(780, ScrW() - 80), math.min(720, ScrH() - 80))
	frame:Center()
	frame:SetTitle("")
	frame:ShowCloseButton(false)
	frame:MakePopup()
	styleFrame(frame)
	frame.OnKeyCodePressed = function(self, code)
	
	if keyCaptureTarget then
	
	
	local target = keyCaptureTarget
	
	
	keyCaptureTarget = nil
	
	
	if code ~= KEY_ESCAPE then
	
	
	
	RunConsoleCommand(target:GetName(), tostring(code))
	
	
	end
	
	
	return
	
	end
	
	if code == KEY_ESCAPE then self:Remove() 
end
	end
	local close = vgui.Create("DButton", frame)
	close:SetSize(34, 30)
	close:SetPos(frame:GetWide() - 40, 5)
	close:SetText("")
	close.Paint = function(self, w, h)
	
	draw.SimpleText("X", "CyberMenu_Name", w / 2, h / 2,
	
	
	self:IsHovered() and Color(255, 120, 130) or Color(130, 150, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	close.DoClick = function() frame:Remove() 
end
	local tabs = {}
	local host = vgui.Create("DPanel", frame)
	host:SetPos(8, 84)
	host:SetSize(frame:GetWide() - 16, frame:GetTall() - 94)
	host.Paint = function() 
end
	local currentPage
	local function openPage(index)
	
	if IsValid(currentPage) then currentPage:Remove() 
end
	
	if index == 1 then
	currentPage = buildTree(host)
	elseif index == 3 then
	-- список моделей нужен только админской вкладке
	net.Start("Cyber_ModelsGet")
	net.SendToServer()
	currentPage = buildAdmin(host)
	else
	currentPage = buildSettings(host)
	end
	
	currentPage:SetParent(host)
	
	currentPage:SetPos(0, 0)
	
	currentPage:SetSize(host:GetWide(), host:GetTall())
	
	for i, b in ipairs(tabs) do
	
	
	b.activeTab = (i == index)
	
	end
	end
	local titles = { L("tab_tree"), L("tab_settings") }
	if IsValid(LocalPlayer()) and (LocalPlayer():IsAdmin() or LocalPlayer():IsSuperAdmin()) then
		titles[3] = L("tab_admin")
	end
	for i, title in ipairs(titles) do
	
	local b = vgui.Create("DButton", frame)
	
	b:SetSize(150, 30)
	
	b:SetPos(8 + (i - 1) * 156, 46)
	
	b:SetText("")
	
	b.Paint = function(self, w, h)
	
	
	local activeTab = self.activeTab
	
	
	local p = cutPoly(0, 0, w, h, 7)
	
	
	drawCutShape(p, activeTab and Color(0, 60, 60, 235) or Color(16, 24, 32, 220))
	
	
	drawCutOutline(p, 0, 240, 225, activeTab and 230 or (self:IsHovered() and 150 or 65))
	
	
	draw.SimpleText(title, "CyberMenu_Small", w / 2, h / 2,
	
	
	
	activeTab and Color(0, 255, 240) or Color(200, 225, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
	
	if activeTab then
	
	
	
	surface.SetDrawColor(0, 255, 240, 190)
	
	
	
	surface.DrawRect(w * 0.12, h - 3, w * 0.76, 2)
	
	
	end
	
	end
	
	b.DoClick = function() openPage(i) 
end
	
	tabs[i] = b
	end
	openPage(1)
end-- ── Экран загрузки ──
local wasCyberActive = false
hook.Add("Think", "Cyber_BootDetect", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then 
return 
end
	local active = ply:Alive() and ply:GetNW2Bool("cyber_active", false)
	if active and not wasCyberActive and bootCvar:GetBool() then
	
	bootStart = CurTime()
	
	bootUntil = bootStart + 6.2
	end
	wasCyberActive = active
end)
local function bootText(text, font, x, y, col, ax, ay)
	draw.SimpleText(text, font, x + 1, y + 1, Color(0, 0, 0, math.min(col.a, 200)), ax, ay)
	draw.SimpleText(text, font, x, y, col, ax, ay)
end

-- ── Экран загрузки (переработан) ──
hook.Add("HUDPaint", "Cyber_BootScreen", function()
	local now = CurTime()
	if bootStart <= 0 or now >= bootUntil then return end
	ensureFonts()
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.7, 2) * hudScale()
	local total = math.max(bootUntil - bootStart, 0.1)
	local elapsed = now - bootStart
	local progress = math.Clamp(elapsed / (total * 0.78), 0, 1)
	local fade = math.Clamp(math.min(elapsed / 0.2, (bootUntil - now) / 0.3), 0, 1)

	surface.SetDrawColor(3, 7, 11, 250 * fade)
	surface.DrawRect(0, 0, sw, sh)
	edgeGlow(sw, sh, 150 * k, 0, 200, 190, 20 * fade)

	-- перспективная сетка только внизу
	local horizon = sh * 0.66
	surface.SetDrawColor(0, 220, 200, 10 * fade)
	for i = 0, 12 do
		local yy = horizon + (i / 12) ^ 1.7 * (sh - horizon)
		surface.DrawRect(0, yy, sw, 1)
	end
	for i = -12, 12 do
		surface.DrawLine(sw / 2 + i * 24 * k, sh, sw / 2 + i * 150 * k, horizon)
	end
	surface.SetDrawColor(0, 240, 225, 26 * fade)
	surface.DrawRect(0, horizon, sw, 1)
	local sweep = ((elapsed * 0.28) % 1) * horizon
	surface.SetDrawColor(0, 240, 225, 8 * fade)
	surface.DrawRect(0, sweep, sw, 2 * k)

	-- эмблема
	local cx, cy = sw / 2, sh * 0.235
	local rad = 52 * k
	local rot = now * 1.15
	for ring = 0, 1 do
		local rr = rad + ring * 22 * k
		local segs = 36
		for i = 0, segs - 1 do
			if (i + ring) % 3 ~= 0 then
				local a1 = rot * (ring == 0 and 1 or -0.7) + i / segs * math.pi * 2
				local a2 = a1 + math.pi * 2 / segs * 0.72
				surface.SetDrawColor(0, 240, 225, (ring == 0 and 150 or 70) * fade)
				surface.DrawLine(cx + math.cos(a1) * rr, cy + math.sin(a1) * rr,
					cx + math.cos(a2) * rr, cy + math.sin(a2) * rr)
			end
		end
	end
	for i = 0, 11 do
		local a = rot * 1.8 + i / 12 * math.pi * 2
		surface.SetDrawColor(0, 240, 225, 90 * fade)
		surface.DrawLine(cx + math.cos(a) * (rad - 14 * k), cy + math.sin(a) * (rad - 14 * k),
			cx + math.cos(a) * (rad - 8 * k), cy + math.sin(a) * (rad - 8 * k))
	end
	local pulse = 0.5 + 0.5 * math.sin(now * 6)
	surface.SetDrawColor(0, 240, 225, (28 + 45 * pulse) * fade)
	surface.DrawRect(cx - 22 * k, cy - 22 * k, 44 * k, 44 * k)
	draw.RoundedBox(3, cx - 8 * k, cy - 8 * k, 16 * k, 16 * k, Color(0, 245, 230, 235 * fade))

	draw.SimpleText("C Y B E R   O S   v" .. (Cyber.Version or "1.0"), "CyberHUD_Value", cx, cy + rad + 44 * k,
		Color(0, 245, 230, 240 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	bootText(L("boot_init"), "CyberHUD_Tiny", cx, cy + rad + 82 * k,
		Color(170, 225, 232, 220 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	-- панели логов и систем
	local panelW = math.min(sw * 0.36, 380 * k)
	local panelY = sh * 0.50
	local panelH = 150 * k
	local leftX = sw / 2 - panelW - 12 * k
	local rightX = sw / 2 + 12 * k

	local function framePanel(x, y, w, h, title)
		draw.RoundedBox(3, x, y, w, h, Color(4, 12, 16, 200 * fade))
		surface.SetDrawColor(0, 240, 225, 55 * fade)
		surface.DrawOutlinedRect(x, y, w, h, 1)
		surface.SetDrawColor(0, 240, 225, 130 * fade)
		surface.DrawRect(x, y, 3 * k, h)
		draw.SimpleText(title, "CyberHUD_Tiny", x + 14 * k, y + 9 * k,
			Color(0, 240, 225, 210 * fade), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
	framePanel(leftX, panelY, panelW, panelH, "BOOT LOG")
	framePanel(rightX, panelY, panelW, panelH, "SYSTEMS")

	local logs = {
		{ 0.05, L("boot_log1") },
		{ 0.22, L("boot_log2") },
		{ 0.40, L("boot_log3") },
		{ 0.58, L("boot_log4") },
		{ 0.74, L("boot_log5") },
		{ 0.90, L("boot_log6") },
	}
	local ly = panelY + 34 * k
	for i, entry in ipairs(logs) do
		local on = progress >= entry[1]
		local yy = ly + (i - 1) * 18 * k
		surface.SetDrawColor(on and 70 or 60, on and 240 or 90, on and 190 or 100, (on and 240 or 150) * fade)
		surface.DrawRect(leftX + 14 * k, yy + 4 * k, 5 * k, 5 * k)
		bootText(entry[2], "CyberHUD_Tiny", leftX + 26 * k, yy,
			on and Color(150, 235, 228, 240 * fade) or Color(90, 120, 130, 160 * fade),
			TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		if on then
			draw.SimpleText("OK", "CyberHUD_Tiny", leftX + panelW - 14 * k, yy,
				Color(70, 240, 190, 200 * fade), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
		end
	end

	local stats = { { "SCAN", 0.52 }, { "SHIELD", 0.71 }, { "NEURAL", 0.63 }, { "ARMOR", 0.84 } }
	local sx = rightX + 14 * k
	local sw2 = panelW - 28 * k
	for i, st in ipairs(stats) do
		local yy = ly + (i - 1) * 22 * k
		bootText(st[1], "CyberHUD_Tiny", sx, yy, Color(180, 235, 240, 230 * fade), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		local val = math.Clamp(st[2] * math.min(progress * 1.35, 1), 0, 1)
		local bx2 = sx + 74 * k
		local bw2 = math.max(24 * k, sw2 - 74 * k - 40 * k)
		surface.SetDrawColor(0, 240, 225, 30 * fade)
		surface.DrawRect(bx2, yy + 2 * k, bw2, 7 * k)
		surface.SetDrawColor(0, 235, 218, 175 * fade)
		surface.DrawRect(bx2, yy + 2 * k, bw2 * val, 7 * k)
		draw.SimpleText(math.floor(val * 100) .. "%", "CyberHUD_Tiny", sx + sw2, yy - 1 * k,
			Color(0, 240, 230, 220 * fade), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	end

	-- общий прогресс
	local bw, bh = math.min(sw * 0.56, 560 * k), 12 * k
	local bx, by = sw / 2 - bw / 2, sh * 0.815
	draw.SimpleText(L("boot_log6"), "CyberHUD_Tiny", bx, by - 18 * k,
		Color(170, 225, 230, 210 * fade), TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
	draw.SimpleText(string.format("%03d%%", math.floor(progress * 100)), "CyberHUD_Tiny", bx + bw, by - 18 * k,
		Color(0, 245, 230, 225 * fade), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	surface.SetDrawColor(0, 240, 225, 35 * fade)
	surface.DrawOutlinedRect(bx, by, bw, bh, 1)
	local glow = 0.5 + 0.5 * math.sin(now * 5)
	surface.SetDrawColor(0, 240, 225, (150 + 70 * glow) * fade)
	surface.DrawRect(bx, by, bw * progress, bh)
	surface.SetDrawColor(0, 5, 8, 120 * fade)
	for i = 1, 27 do
		surface.DrawRect(bx + bw * i / 28, by, 1, bh)
	end

	-- нижняя полоса с подсказками
	local footH = 46 * k
	surface.SetDrawColor(3, 7, 11, 225 * fade)
	surface.DrawRect(0, sh - footH, sw, footH)
	surface.SetDrawColor(0, 240, 225, 45 * fade)
	surface.DrawRect(0, sh - footH, sw, 1)
	local keyLine = keyName(keyScanCvar) .. " " .. L("hud_scan") .. "    "
		.. keyName(keyShieldCvar) .. " " .. L("hud_shield") .. "    "
		.. keyName(keyNvgCvar) .. " " .. L("hud_nvg") .. "    "
		.. keyName(menuKeyCvar) .. " " .. L("menu_key")
	bootText(keyLine, "CyberHUD_Tiny", sw / 2, sh - footH / 2,
		Color(175, 228, 232, 225 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	-- уголки
	local m, cs = 22 * k, 42 * k
	surface.SetDrawColor(0, 240, 225, 130 * fade)
	for _, p in ipairs({ { m, m, 1, 1 }, { sw - m, m, -1, 1 }, { m, sh - m, 1, -1 }, { sw - m, sh - m, -1, -1 } }) do
		surface.DrawLine(p[1], p[2], p[1] + p[3] * cs, p[2])
		surface.DrawLine(p[1], p[2], p[1], p[2] + p[4] * cs)
	end
end)-- ── Экран смерти ──
local deathActive, deathAt = false, 0
local deathCause = "unknown"
local DEATH_CAUSE_COLOR = {
	fall = Color(255, 190, 80),
	explosion = Color(255, 110, 60),
	fire = Color(255, 150, 70),
	drown = Color(80, 170, 255),
	poison = Color(130, 220, 110),
	energy = Color(180, 130, 255),
	vehicle = Color(240, 210, 80),
	crush = Color(220, 130, 130),
	club = Color(255, 110, 110),
	bullet = Color(255, 90, 100),
	sonic = Color(120, 220, 255),
	unknown = Color(0, 230, 245),
}
local DEATH_CAUSE_CODE = {
	fall = "FALL", explosion = "BLAST", fire = "FIRE", drown = "DROWN",
	poison = "TOX", energy = "PWR", vehicle = "VEH", crush = "CRUSH",
	club = "MELEE", bullet = "BALL", sonic = "SONIC", unknown = "UNK",
}
net.Receive("Cyber_Death", function()
	deathCause = net.ReadString() or "unknown"
end)
local wasAlive = nil
hook.Add("Think", "Cyber_DeathDetect", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then 
return 
end
	-- некоторые режимы держат Alive() = true в дес-каме, поэтому смотрим ещё HP и обсервер
	local dead = (not ply:Alive()) or (ply:Health() <= 0)
	if ply.GetObserverMode then
	
	local obs = ply:GetObserverMode()
	
	if obs and obs ~= 0 then dead = true 
end
	end
	if dead then
	
	if not deathActive then deathAt = CurTime() 
end
	
	deathActive = true
	else
	
	deathActive = false
	end
end)
hook.Add("HUDPaint", "Cyber_DeathScreen", function()
	if not deathActive then return end
	local now = CurTime()
	local t = now - deathAt
	local fade = math.Clamp(t / 0.4, 0, 1)
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.7, 2) * hudScale()
	ensureFonts()
	-- глубокий тёмный фон с лёгкой дымкой
	surface.SetDrawColor(4, 7, 14, math.floor(236 * fade))
	surface.DrawRect(0, 0, sw, sh)

	-- СИЛЬНЫЙ глитч потери сигнала: разрыв кадра, сдвиг и шум
	local glitchMag = 160 * k
	local ws = math.sin(now * 19)
	local shift = (ws > 0.86) and (math.random() * 2 - 1) * glitchMag or 0
	local sh2 = (math.sin(now * 27 + 2) > 0.9) and (math.random() * 2 - 1) * glitchMag * 1.8 or 0
	local burst = (math.sin(now * 9 + 1) > 0.94) and 2 or 1
	-- сдвиг экрана целиком (двойник-луч) — мощный
	if math.abs(sh2) > 2 then
		surface.SetDrawColor(4, 7, 14, math.floor(240 * fade))
		surface.DrawRect(0, 0, sw, sh)
		surface.SetDrawColor(0, 235, 255, math.floor(60 * fade))
		surface.DrawRect(math.max(0, math.min(sw - 3, sh2)), 0, 3, sh)
		shift = shift + sh2 * 0.6
	end
	-- горизонтальный разрыв: кусок экрана смещён в сторону
	if math.abs(shift) > 2 then
		local ry = (math.sin(now * 15) * 0.5 + 0.5) * sh
		local rh = (24 + math.random() * 70) * k * burst
		surface.SetDrawColor(8, 16, 26, math.floor(240 * fade))
		surface.DrawRect(0, ry, sw, rh)
		surface.SetDrawColor(0, 235, 255, math.floor(70 * fade))
		local bx = shift > 0 and 0 or -shift
		surface.DrawRect(bx, ry, math.abs(shift), rh)
	end
	-- перспективный «цифровой пол»: расходящиеся линии от центра вниз
	local horizon = sh * 0.6
	surface.SetDrawColor(0, 225, 255, math.floor(26 * fade))
	for i = -7, 7 do
		local basex = sw / 2 + i * 90 * k
		local bx, by = sw / 2, horizon
		local tx = basex + (i * 30 * k)
		surface.DrawLine(bx, by, tx, sh)
	end
	for r = 1, 6 do
		local yy = horizon + (sh - horizon) * (r / 6)
		surface.DrawLine(0, yy, sw, yy)
	end

	-- TV-шум: плотные случайные пиксели по всему экрану
	surface.SetDrawColor(255, 255, 255, math.floor(48 * fade * burst))
	for i = 1, 320 * burst do
		local nx = math.random() * sw
		local ny = math.random() * sh
		local nw = math.max(1, math.random() * 3)
		surface.DrawRect(nx, ny, nw, nw)
	end
	-- цветной шум (красный/синий пиксели — типичный сбой цифрового сигнала)
	surface.SetDrawColor(255, 30, 60, math.floor(40 * fade * burst))
	for i = 1, 120 * burst do
		surface.DrawRect(math.random() * sw, math.random() * sh, 1, 1)
	end
	surface.SetDrawColor(40, 120, 255, math.floor(40 * fade * burst))
	for i = 1, 120 * burst do
		surface.DrawRect(math.random() * sw, math.random() * sh, 1, 1)
	end

	-- вертикальный раскол экрана: две половины смещаются в стороны
	local split = (math.sin(now * 12 + 4) > 0.88) and (math.random() * 2 - 1) * 26 * k or 0
	if math.abs(split) > 2 then
		surface.SetDrawColor(0, 235, 255, math.floor(55 * fade))
		surface.DrawRect(sw / 2 - 1, 0, 2, sh)
		surface.SetDrawColor(0, 235, 255, math.floor(150 * fade))
		surface.DrawRect(math.floor(sw / 2 - 1 + split), math.random() * sh, 1, math.random() * sh)
	end

	-- катающиеся горизонтальные помехи-«засветы» по всему экрану
	for i = 1, 5 do
		local yy = (math.sin(now * (2.6 + i * 1.4) + i * 5) * 0.5 + 0.5) * sh
		local hh = (26 + i * 22) * k
		surface.SetDrawColor(120, 235, 255, math.floor(20 * fade * (0.5 + 0.5 * math.sin(now * 5 + i * 2))))
		surface.DrawRect(0, yy, sw, hh)
	end

	-- чёткие тонкие строки помех (скан-линии со сдвигом)
	surface.SetDrawColor(255, 255, 255, math.floor(26 * fade))
	for i = 1, 26 do
		local ny = (math.random() * sh)
		surface.DrawRect(math.random() * sw * 0.4, ny, math.random() * sw * 0.6, 1)
	end

	-- «съедающая» тёмная полоса: волна отключения, уходящая вниз
	local eaterY = ((now * 0.9) % 1.3) * (sh + 300 * k) - 150 * k
	surface.SetDrawColor(2, 4, 10, math.floor((30 + 60 * burst) * fade))
	surface.DrawRect(0, eaterY, sw, 90 * k)
	surface.SetDrawColor(0, 235, 255, math.floor(55 * fade))
	surface.DrawRect(0, eaterY + 90 * k, sw, 2 * k)

	-- мощные рваные полосы искажения — гуще и толще
	for i = 1, 30 do
		local gm = (math.sin(now * (1.6 + i * 0.23) + i * 2.1) * 0.5 + 0.5)
		if gm > 0.42 then
			local seg = math.random() * sw
			local gy = (math.random() * 0.94 + 0.02) * sh
			local gh = (2 + (i % 5) * 7) * k * burst
			surface.SetDrawColor((i % 2 == 0) and Color(0, 235, 255) or Color(190, 90, 255),
				math.floor((i % 2 == 0 and 85 or 72) * fade * (gm - 0.42) / 0.58))
			surface.DrawRect(seg, gy, sw - seg, gh)
		end
	end

	-- «гостевой» сдвиг: дублирующая полоса-двойник кадра
	if math.abs(shift) > 2 then
		local ry2 = (math.sin(now * 8 + 1) * 0.5 + 0.5) * sh
		surface.SetDrawColor(0, 235, 255, math.floor(60 * fade))
		surface.DrawRect(0, ry2, sw, 3 * k)
		surface.SetDrawColor(150, 110, 255, math.floor(50 * fade))
		surface.DrawRect(shift > 0 and -shift or 0, ry2 + 3 * k, sw, 2 * k)
	end

	-- цветовой всполох искажения — чаще, голубое/фиолетовое залитие
	local flash = (math.sin(now * 11 + 3) > 0.9) and 1 or 0
	surface.SetDrawColor(0, 50 + 60 * flash, 80 + 90 * flash, math.floor((14 + 55 * flash) * fade))
	surface.DrawRect(0, 0, sw, sh)

	-- RGB-разложение по краям экрана (хроматическая аберрация) — пульсирует
	local ca = 12 * k + 10 * k * math.abs(math.sin(now * 4))
	local capulse = 0.5 + 0.5 * math.sin(now * 7)
	surface.SetDrawColor(255, 40, 80, math.floor((85 + 60 * capulse) * fade))
	surface.DrawRect(0, 0, ca, sh)
	surface.SetDrawColor(40, 120, 255, math.floor((85 + 60 * capulse) * fade))
	surface.DrawRect(sw - ca, 0, ca, sh)
	surface.SetDrawColor(150, 110, 255, math.floor(60 * fade))
	surface.DrawRect(0, sh - 14 * k, sw, 14 * k)

	-- неоновая кромка
	edgeGlow(sw, sh, 150 * k, 0, 225, 255, math.floor(30 * fade))

	-- панель: тёмное стекло с неоновой каймой
	local pw, ph = 660 * k, 430 * k
	local px, py = sw / 2 - pw / 2, sh / 2 - ph / 2
	glowPanel(px, py, pw, ph, 4, ACCENT)
	-- внутренняя тень-подложка
	draw.RoundedBox(2, px + 2, py + 2, pw - 4, ph - 4, Color(3, 8, 14, math.floor(170 * fade)))
	-- уголки-скобки
	local cs = 20 * k
	surface.SetDrawColor(0, 240, 255, 225 * fade)
	surface.DrawLine(px, py, px + cs, py)
	surface.DrawLine(px, py, px, py + cs)
	surface.DrawLine(px + pw - cs, py, px + pw, py)
	surface.DrawLine(px + pw, py, px + pw, py + cs)
	surface.DrawLine(px, py + ph - cs, px, py + ph)
	surface.DrawLine(px, py + ph, px + cs, py + ph)
	surface.DrawLine(px + pw - cs, py + ph, px + pw, py + ph)
	surface.DrawLine(px + pw, py + ph - cs, px + pw, py + ph)

	-- верхняя строка: индентификатор системы и статус
	draw.SimpleText("CYBER  OS  //  FTL  CORE", "CyberHUD_Tiny", px + 26 * k, py + 20 * k,
		Color(0, 230, 245, 215 * fade), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	local blink = 0.5 + 0.5 * math.sin(now * 6)
	draw.SimpleText("SIGNAL LOST", "CyberHUD_Tiny", px + pw - 26 * k, py + 20 * k,
		Color(255, 70, 90, math.floor((130 + 125 * blink) * fade)), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	-- разделитель
	surface.SetDrawColor(0, 240, 255, math.floor(70 * fade))
	surface.DrawRect(px + 26 * k, py + 46 * k, pw - 52 * k, 1)

	-- заголовок с RGB-сдвигом и шумом
	local title = L("death_title")
	bootText(title, "CyberHUD_Big", px + pw / 2 - 2 * k, py + 56 * k,
		Color(255, 60, 80, math.floor(150 * fade)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	bootText(title, "CyberHUD_Big", px + pw / 2 + 2 * k, py + 56 * k,
		Color(150, 110, 255, math.floor(150 * fade)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	bootText(title, "CyberHUD_Big", px + pw / 2, py + 56 * k,
		Color(0, 240, 255, math.floor(250 * fade)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	draw.SimpleText(L("death_sub"), "CyberHUD_Label", px + pw / 2, py + 112 * k,
		Color(165, 205, 235, math.floor(225 * fade)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

	-- диагностическая карточка причины
	local cause = DEATH_CAUSE_COLOR[deathCause] or DEATH_CAUSE_COLOR.unknown
	local cx, cy = px + 26 * k, py + 134 * k
	local cw, ch = pw - 52 * k, 66 * k
	draw.RoundedBox(4, cx, cy, cw, ch, Color(9, 15, 22, math.floor(225 * fade)))
	surface.SetDrawColor(cause.r, cause.g, cause.b, math.floor(140 * fade))
	surface.DrawOutlinedRect(cx, cy, cw, ch, 1)
	surface.SetDrawColor(cause.r, cause.g, cause.b, 240 * fade)
	surface.DrawRect(cx, cy, 4 * k, ch)
	-- кода в правом верхнем углу
	surface.SetDrawColor(cause.r, cause.g, cause.b, math.floor(120 * fade))
	surface.DrawRect(cx + cw - 92 * k, cy, 60 * k, 1)
	draw.SimpleText(DEATH_CAUSE_CODE[deathCause] or "UNK", "CyberHUD_Tiny", cx + cw - 16 * k, cy + 12 * k,
		Color(200, 230, 240, math.floor(180 * fade)), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	-- статус-лампа
	local ledAlpha = (90 + 160 * blink) * fade
	local ledCol = Color(cause.r, cause.g, cause.b, math.floor(ledAlpha))
	draw.RoundedBox(4, cx + cw - 26 * k, cy + ch - 24 * k, 9 * k, 9 * k, ledCol)
	draw.SimpleText(L("death_cause_label"), "CyberHUD_Tiny", cx + 16 * k, cy + 10 * k,
		Color(150, 195, 210, math.floor(225 * fade)), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	draw.SimpleText(L("death_cause_" .. deathCause), "CyberDeath_Cause", cx + 16 * k, cy + 26 * k,
		Color(cause.r, cause.g, cause.b, math.floor(250 * fade)), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetDrawColor(0, 240, 255, math.floor(60 * fade))
	surface.DrawRect(px + 26 * k, py + 208 * k, pw - 52 * k, 1)

	-- статусные строки систем
	local rows = {
		{ L("death_core"), L("death_stopped"), RED },
		{ L("death_shield"), L("death_off"), VIOLET },
		{ L("death_scanner"), L("death_nosignal"), ACCENT },
		{ L("death_integrity"), "0%", RED },
	}
	for i, row in ipairs(rows) do
		local yy = py + 214 * k + (i - 1) * 32 * k
		local b = 0.4 + 0.6 * math.abs(math.sin(now * 3 + i))
		local col = row[3]
		surface.SetDrawColor(col.r, col.g, col.b, math.floor(235 * b * fade))
		surface.DrawRect(px + 28 * k, yy + 6 * k, 6 * k, 6 * k)
		draw.SimpleText(row[1], "CyberHUD_Label", px + 44 * k, yy,
			Color(205, 230, 240, math.floor(235 * fade)), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		draw.SimpleText(row[2], "CyberHUD_Label", px + pw - 28 * k, yy,
			Color(col.r, col.g, col.b, math.floor(240 * fade)), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	end

	-- кардиограмма «плоская линия» с неоновой рамкой
	local ey = py + 350 * k
	local ex1, ex2 = px + 26 * k, px + pw - 26 * k
	surface.SetDrawColor(0, 200, 230, math.floor(30 * fade))
	surface.DrawRect(ex1, ey - 13 * k, ex2 - ex1, 26 * k)
	surface.SetDrawColor(0, 240, 255, math.floor(95 * fade))
	surface.DrawOutlinedRect(ex1, ey - 13 * k, ex2 - ex1, 26 * k, 1)
	surface.SetDrawColor(255, 60, 80, math.floor(200 * fade))
	local beat = (math.sin(now * 5.5) > 0.97) and 7 * k or 0
	surface.DrawRect(ex1, ey - beat, ex2 - ex1, 2)

	-- прогресс-бар перезагрузки с заполнением
	local rev = 0.42 + 0.58 * math.abs(math.sin(now * 0.35)) -- плавный цикл восстановления
	local bxx, byy = px + 26 * k, py + ph - 34 * k
	local bww = pw - 52 * k
	draw.RoundedBox(3, bxx, byy, bww, 8 * k, Color(6, 12, 18, math.floor(220 * fade)))
	surface.SetDrawColor(150, 110, 255, math.floor(120 * fade))
	surface.DrawOutlinedRect(bxx, byy, bww, 8 * k, 1)
	surface.SetDrawColor(0, 240, 255, math.floor(235 * fade))
	surface.DrawRect(bxx + 1, byy + 1, math.max(1, (bww - 2) * rev), 6 * k)
	draw.SimpleText(string.upper(L("death_reboot")) .. "  " .. math.floor(rev * 100) .. "%",
		"CyberHUD_Tiny", px + pw / 2, byy - 16 * k, Color(0, 240, 255, math.floor(230 * fade)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end)-- ── Ночное видение ──
hook.Add("Think", "Cyber_NVGReset", function()
	if not nvOn then 
return 
end
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("cyber_active", false) then
	
	setNV(false)
	end
end)
hook.Add("Think", "Cyber_NVGUpdate", function()
	if not nvOn then 
return 
end
	if IsValid(LocalPlayer()) and LocalPlayer():GetNW2Bool("cyber_empty", false) then
		setNV(false)
		return
	end
	if not IsValid(nvLight) then
	
	if CurTime() >= nvRetry then
	
	
	nvRetry = CurTime() + 2
	
	
	setNV(true)
	
	end
	
	return
	end
	local ply = LocalPlayer()
	if not IsValid(ply) then 
return 
end
	local ang = ply:EyeAngles()
	nvLight:SetPos(ply:EyePos() + ang:Forward() * 12)
	nvLight:SetAngles(ang)
	nvApply(nvLight)
	if nvLight.Update then nvLight:Update() end
end)
hook.Add("RenderScreenspaceEffects", "Cyber_NVG", function()
	if not nvOn or CurTime() < bootUntil then 
return 
end
	local ply = LocalPlayer()
	if not IsValid(ply) or not isCyber(ply) then 
return 
end
	-- Тонируем только мир: эффект рисуется до HUD, интерфейс не засвечивается.
	-- ColorModify не используем — он применяется ко всему кадру вместе с HUD.
	-- Обычное альфа-смешение: не зависит от BLEND_* (DLib их не видит)
	local alpha = math.Clamp(GetConVar("cyber_nv_tint"):GetFloat(), 0, 120)
	if not IsValid(nvLight) then alpha = alpha + 16 end
	surface.SetDrawColor(0, 70, 30, alpha)
	surface.DrawRect(0, 0, ScrW(), ScrH())
	-- Слабая подсветка кадра: поднимает чёрный, поэтому в темноте видны
	-- контуры, но свет не превращается в прожектор.
	local lift = math.Clamp(GetConVar("cyber_nv_ambient"):GetFloat(), 0, 120)
	surface.SetDrawColor(255, 255, 255, lift)
	surface.DrawRect(0, 0, ScrW(), ScrH())
end)
hook.Add("HUDPaint", "Cyber_NVGOverlay", function()
	if not nvOn or CurTime() < bootUntil then 
return 
end
	local ply = LocalPlayer()
	if not IsValid(ply) or not isCyber(ply) then 
return 
end
	ensureFonts()
	local sw, sh = ScrW(), ScrH()
	local k = math.Clamp(sh / 1080, 0.75, 2) * hudScale()
	local now = CurTime()
	edgeGlow(sw, sh, 120 * k, 80, 255, 140, 26)
	surface.SetDrawColor(60, 255, 140, 3)
	for i = 0, 120 do
	
	surface.DrawRect(0, i * sh / 120, sw, 1)
	end
	local m, cs = 22 * k, 42 * k
	surface.SetDrawColor(110, 255, 160, 150)
	surface.DrawLine(m, m, m + cs, m)
	surface.DrawLine(m, m, m, m + cs)
	surface.DrawLine(sw - m, m, sw - m - cs, m)
	surface.DrawLine(sw - m, m, sw - m, m + cs)
	surface.DrawLine(m, sh - m, m + cs, sh - m)
	surface.DrawLine(m, sh - m, m, sh - m - cs)
	surface.DrawLine(sw - m, sh - m, sw - m - cs, sh - m)
	surface.DrawLine(sw - m, sh - m, sw - m, sh - m - cs)
	surface.SetDrawColor(120, 255, 170, 200)
	surface.DrawRect(sw - 44 * k, sh - 132 * k, 5 * k, 5 * k)
	draw.SimpleText(L("hud_nvg") .. "  //  " .. keyName(keyNvgCvar), "CyberHUD_Tiny", sw - 34 * k, sh - 129 * k,
	
	Color(130, 255, 175, 225), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end)-- ── ArcCW: жёсткая привязка worldmodel к руке (bone merge) ──
local arcwBoneCvar = 
CreateClientConVar("cyber_arccw_bonemerge", "1", true, false)
local function applyArcwBoneMerge(wep)
	if not IsValid(wep) then 
return 
end
	if not string.find(string.lower(wep:GetClass()), "^arccw_") then 
return 
end
	if wep.CyberArcwOrig == nil then
	
	wep.CyberArcwOrig = { wmo = wep.WorldModelOffset, mirror = wep.MirrorVMWM }
	end
	local cls = string.lower(wep:GetClass())
	local want = arcwBoneCvar:GetBool() and cls == "arccw_apex_havoc"
	if want and not wep.CyberArcwApplied then
	
	if wep.WorldModelOffset ~= nil or wep.MirrorVMWM then
	
	
	wep.WorldModelOffset = nil
	
	
	wep.MirrorVMWM = false
	
	
	wep.CyberArcwApplied = true
	
	
	if isfunction(wep.KillModels) then pcall(wep.KillModels, wep) 
end
	
	end
	elseif not want and wep.CyberArcwApplied then
	
	wep.WorldModelOffset = wep.CyberArcwOrig.wmo
	
	wep.MirrorVMWM = wep.CyberArcwOrig.mirror
	
	wep.CyberArcwApplied = false
	
	if isfunction(wep.KillModels) then pcall(wep.KillModels, wep) 
end
	end
end
hook.Add("Think", "Cyber_ArcCWBoneMerge", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then 
return 
end
	for _, wep in ipairs(ply:GetWeapons()) do
	
	applyArcwBoneMerge(wep)
	end
end)

-- ══════════════════════════════════════════════════════════════════
-- RVB (Realistic Vehicle Base) — совместимость: патроны турели в нашем HUD
-- Изолированный блок, не трогает код выше. Работает, только если загружен RVB.
-- ══════════════════════════════════════════════════════════════════

-- Найти турель, за которой сейчас сидит игрок.
-- Эмплейсмент RVB не vehicle и не стоит родителем игрока: связь только через
-- сетевой ключ rvbt_ctl<i> (какое место работает оружием i). Плюс обычные
-- варианты — родитель и оружие-энтить.
local function cyberRVBGun(ply)
	if not IsValid(ply) then return nil end
	-- Эмплейсмент RVB: обычная энтить с .Weapons, оператор берётся из SeatEnts
	-- по ключу rvbt_ctl<i> (если он проставлен) иначе — по любому занятому месту.
	for _, e in ipairs(ents.GetAll()) do
		if not IsValid(e) or e:IsPlayer() or not istable(e.Weapons) then continue end
		for i = 1, #e.Weapons do
			local ctl = e:GetNW2Int("rvbt_ctl" .. i, 0)
			local se = e.SeatEnts and e.SeatEnts[ctl]
			local drv = IsValid(se) and se.GetDriver and se:GetDriver()
			if drv == ply then return e end
		end
		if istable(e.SeatEnts) then
			for _, se in pairs(e.SeatEnts) do
				if IsValid(se) and se.GetDriver and se:GetDriver() == ply then return e end
			end
		end
	end
	-- игрок сидит в самом эмплейсменте (у части турелей есть сиденье)
	local par = ply:GetParent()
	if IsValid(par) and istable(par.Weapons) then return par end
	local veh = ply:GetVehicle()
	local vehpar = IsValid(veh) and veh:GetParent()
	if IsValid(vehpar) and istable(vehpar.Weapons) then return vehpar end
	return nil
end


-- Достать текущее оружие турели и его боезапас.
-- RVB держит боезапас в сетевых ключах rvbt_a<i> (в ленте) и rvbt_s<i> (запасные
-- ленты), конфиг ленты — w.belt. RVB.WeaponState живёт только на сервере.
local function cyberRVBState(gun, ply)
	if not IsValid(gun) then return nil end
	if RVB and RVB.GetWeapons and istable(gun.Weapons) then
		local ok, weapons = pcall(RVB.GetWeapons, gun)
		if ok and istable(weapons) and #weapons > 0 then
			local w
			local seat = 1
			local veh = IsValid(ply) and ply:GetVehicle()
			if IsValid(veh) and veh == gun and veh.GetPassenger then
				local p = veh:GetPassenger(1)
				if IsValid(p) then seat = 2 end -- водитель занят: это стрелок
			end
			if RVB.WeaponForSeat then
				local okw, sel = pcall(RVB.WeaponForSeat, gun, seat)
				if okw then w = sel end
			end
			w = w or weapons[1]
			local idx = w.index or 1
			local belt = tonumber(w.belt) or 0
			return {
				name = (w.name and string.upper(w.name)) or "RVB",
				clip = gun:GetNW2Int("rvbt_a" .. idx, belt),
				reserve = gun:GetNW2Int("rvbt_s" .. idx, tonumber(w.belts) or 0),
				maxClip = math.max(belt, 1),
			}
		end
	end
	-- обычная турель: патроны на самой сущности
	local okc, clip = pcall(function() return gun:Clip1() end)
	if not okc or not isnumber(clip) or clip < 0 then return nil end
	local okm, maxClip = pcall(function() return gun:GetMaxClip1() end)
	local oka, reserve = pcall(function()
		return LocalPlayer():GetAmmoCount(gun:GetPrimaryAmmoType())
	end)
	local name = gun.PrintName or gun:GetClass()
	return {
		name = name,
		clip = clip,
		reserve = (oka and tonumber(reserve)) or 0,
		maxClip = math.max((okm and tonumber(maxClip)) or clip, 1),
	}
end

-- Живое состояние турели для панели оружия (nil, если игрок не за турелью).
function cyberRVBLive(ply)
	local gun = cyberRVBGun(ply)
	if not IsValid(gun) then return nil end
	return cyberRVBState(gun, ply)
end

-- Прицел турели RVB ------------------------------------------------------------------
-- Штатный RVB_GunnerHUD рисует свой крест только для RVB.GetPlayerVehicle, а за
-- эмплейсментом игрок в сиденье не сидит. Считаем сами: ствол по MountMuzzle
-- (там же yaw/pitch крепления), дальше трасса — цель на её конце и есть точка,
-- куда реально уйдёт пуля.
local function cyberRVBGunAim(gun, ply)
	if not (IsValid(gun) and istable(gun.Weapons) and RVB) then return nil end
	if not (RVB.GetWeapons and RVB.ClientTurret and RVB.MountMuzzle) then return nil end
	local okw, weapons = pcall(RVB.GetWeapons, gun)
	if not okw or not istable(weapons) or #weapons == 0 then return nil end
	local w = weapons[1]
	if RVB.WeaponForSeat and IsValid(ply) then
		local v = ply:GetVehicle()
		if IsValid(v) then
			local ok, sel = pcall(RVB.WeaponForSeat, gun, 1)
			if ok and sel then w = sel end
		end
	end
	local idx = w.index or 1
	-- yaw/pitch берём из того же состояния, которое RVB крутит для костей
	local oky, yaw = pcall(RVB.ClientTurret, gun, idx)
	local pitch = 0
	if not oky then yaw = 0 end
	local stt = gun.RVBWC and gun.RVBWC[w.mount or idx]
	if istable(stt) then
		pitch = tonumber(stt.pitch) or 0
		yaw = tonumber(yaw) or tonumber(stt.yaw) or 0
	end
	local okm, m, d = pcall(RVB.MountMuzzle, gun, w, yaw or 0, pitch)
	if not okm or not m or not d then return nil end
	local src = gun:LocalToWorld(m)
	local dir = gun:LocalToWorld(m + d) - src
	if dir:LengthSqr() < 1e-6 then return nil end
	dir:Normalize()
	local tr = util.TraceLine({
		start = src, endpos = src + dir * 32000,
		filter = { gun, ply }, mask = MASK_SHOT,
	})
	return tr, w
end

local function cyberDrawRVBCrosshair(tr, w)
	local big = ScrH() / 1080
	local sp = tr.HitPos:ToScreen()
	local cx, cy
	if sp.visible then
		cx, cy = sp.x, sp.y
	else
		cx, cy = ScrW() / 2, ScrH() / 2
	end
	local r = math.Clamp(11 * big, 7, 22)
	local gap = 5 * big
	local arm = 8 * big
	local col = Color(120, 240, 200, 235)
	surface.SetDrawColor(col)
	-- кольцо отрезками: DrawCircle и DrawPoly в HUDPaint на DLib не заливают
	local seg = 28
	local px, py = cx + math.cos(0) * r, cy + math.sin(0) * r
	for k = 1, seg do
		local a = (k / seg) * math.pi * 2
		local nx, ny = cx + math.cos(a) * r, cy + math.sin(a) * r
		surface.DrawLine(px, py, nx, ny)
		px, py = nx, ny
	end
	-- четыре засечки с просветом в центре
	surface.DrawRect(cx - gap - arm, cy - 1, arm, 2)
	surface.DrawRect(cx + gap, cy - 1, arm, 2)
	surface.DrawRect(cx - 1, cy - gap - arm, 2, arm)
	surface.DrawRect(cx - 1, cy + gap, 2, arm)
	-- точка точно в месте попадания
	surface.DrawRect(cx - 1.5, cy - 1.5, 3, 3)
end

hook.Add('HUDPaint', 'Cyber_RVBCrosshair', function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local gun = cyberRVBGun(ply)
	if not IsValid(gun) then return end
	local ok, tr, w = pcall(cyberRVBGunAim, gun, ply)
	if not ok or not tr then return end
	pcall(cyberDrawRVBCrosshair, tr, w)
end)

hook.Add('HUDShouldDraw', 'Cyber_HideRVBCrosshair', function(name)
	if name ~= 'CHudCrosshair' then return end
	local ply = LocalPlayer()
	if IsValid(ply) and IsValid(cyberRVBGun(ply)) then return false end
end)

-- Пока Cyber ведёт панель турели, штатный gunner-HUD RVB и счётчик патронов
-- движка по центру не нужны. Готовый хук RVB убирается из таблицы целиком:
-- у RVB нет своего конвара для отключения, а повторный вызов его функции
-- нарисовал бы панель ещё раз.
local function cyberStockGunnerHUD(ply)
	local hud = hook.GetTable().HUDPaint
	local fn = hud and hud.RVB_GunnerHUD
	if type(fn) ~= 'function' then return nil end
	local mine = IsValid(ply) and cyberRVBLive(ply)
	if mine and not Cyber_RVBHudOff then
		hook.Remove('HUDPaint', 'RVB_GunnerHUD')
		Cyber_RVBHudOff = true
	elseif not mine and Cyber_RVBHudOff then
		hook.Add('HUDPaint', 'RVB_GunnerHUD', fn)
		Cyber_RVBHudOff = false
	end
end

hook.Add('HUDShouldDraw', 'Cyber_HideRVBAmmo', function(name)
	if name ~= 'CHudAmmo' and name ~= 'CHudSecondaryAmmo' then return end
	local ply = LocalPlayer()
	if IsValid(ply) and cyberRVBLive(ply) then return false end
end)

-- перебор энтитей на кадр не нужен: турель меняется только вместе с родителем
local lastGun
hook.Add('Think', 'Cyber_StockGunnerHUD', function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local gun = cyberRVBGun(ply)
	if gun == lastGun then return end
	lastGun = gun
	cyberStockGunnerHUD(ply)
end)

-- Диагностика: что видит HUD, сев за турель.
concommand.Add("cyber_rvb_debug", function()
	local ply = LocalPlayer()
	print("[cyber] RVB=", RVB and "да" or "НЕТ")
	local act = ply:GetActiveWeapon()
	print("[cyber] активное оружие:", act, IsValid(act) and act:GetClass() or "-")
	local par = ply:GetParent()
	print("[cyber] parent:", par, IsValid(par) and par:GetClass() or "-")
	local gun = cyberRVBGun(ply)
	print("[cyber] найденная турель:", gun, IsValid(gun) and gun:GetClass() or "-")
	if IsValid(gun) then
		print("[cyber] .Weapons:", istable(gun.Weapons) and #gun.Weapons or "нет")
		for i = 1, 4 do
			print(string.format("  rvbt_a%d=%d rvbt_s%d=%d", i,
				gun:GetNW2Int("rvbt_a" .. i, -1), i, gun:GetNW2Int("rvbt_s" .. i, -1)))
		end
		local st = cyberRVBState(gun, ply)
		if st then
			print(string.format("[cyber] панель: %s %d // %d (лента %d)",
				st.name, st.clip, st.reserve, st.maxClip))
		else
			print("[cyber] состояние не получено")
		end
	end
	print(string.format("[cyber] fallback: Clip1=%s MaxClip1=%s AmmoType=%s",
		tostring(IsValid(act) and act:Clip1()), tostring(IsValid(act) and act:GetMaxClip1()),
		tostring(IsValid(act) and act:GetPrimaryAmmoType())))
	for _, e in ipairs(ents.GetAll()) do
		if IsValid(e) and istable(e.Weapons) then
			local bits = {}
			for i = 1, #e.Weapons do
				local w = e.Weapons[i]
				local ctl = e:GetNW2Int('rvbt_ctl' .. i, -1)
				local se = e.SeatEnts and e.SeatEnts[ctl]
				local drv = IsValid(se) and se.GetDriver and se:GetDriver() or nil
				bits[#bits + 1] = string.format('ctl%d=%d drv=%s seat=%s', i, ctl, tostring(drv),
					istable(w) and tostring(w.seat) or '?')
			end
			print('[cyber]', e:GetClass(), e:EntIndex(), table.concat(bits, ' | '),
				'seatEnts=' .. (e.SeatEnts and 'net' or 'NONE'))
		end
	end
end)
