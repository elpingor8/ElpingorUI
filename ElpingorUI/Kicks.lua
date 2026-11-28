-- ElpingorUI · Kicks del grupo (Elpingor, 21-11): un icono a la derecha de cada marco de grupo con el
-- corte de su clase (Patada, Zurrar, Contrahechizo, Choque de tierra...). Brillante = listo;
-- gris con el reloj girando = gastado. Se entera cuando alguien lo lanza (UNIT_SPELLCAST_SUCCEEDED).
-- Si el juego da el hechizo como valor secreto, ese uso no se ve (no se puede leer).
-- /ekicks enciende o apaga los iconos.

local P = "|cff0cd29fElpingorUI|r: "

-- clase -> { hechizo para el icono, segundos }; ALT: otros cortes que también cuentan
local POR_CLASE = {
    ROGUE   = { 1766, 10 },    -- Patada
    WARRIOR = { 6552, 10 },    -- Zurrar
    MAGE    = { 2139, 24 },    -- Contrahechizo
    SHAMAN  = { 8042, 6 },     -- Choque de tierra
    WARLOCK = { 19244, 24 },   -- Bloqueo de hechizo (manáfago)
    PRIEST  = { 15487, 45 },   -- Silencio (sombras)
    DRUID   = { 16979, 15 },   -- Carga feral
    PALADIN = { 96231, 15 },   -- Reprender (si existe)
    DEATHKNIGHT = { 47528, 10 },
}
local ALT = { [72] = 12 }      -- Golpe con escudo (guerrero)
-- 27-11: estos cortes son de talento o de mascota; no todos los de la clase lo tienen (un cura sagrado
-- no tiene Silencio). Solo se enseñan si el jugador lo sabe o si al compañero se le ha visto usarlo.
local DE_TALENTO = { PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true }
local OTROS_RANGOS = { WARLOCK = { 19647 } }   -- Bloqueo de hechizo, rango 2
local visto = {}                                -- GUID -> true cuando usó su corte de verdad

local function Nombre(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end

-- nombre del hechizo -> segundos (todas las ranks tienen el mismo nombre)
local CD = {}
local function Preparar()
    for _, v in pairs(POR_CLASE) do local n = Nombre(v[1]); if n then CD[n] = v[2] end end
    for id, s in pairs(ALT) do local n = Nombre(id); if n then CD[n] = s end end
end

local function Secreto(v) return issecretvalue and issecretvalue(v) end
local function On() return not (ElpingorUIDB and ElpingorUIDB.kicksOff) end

local iconos = {}      -- unidad -> frame
local hasta = {}       -- GUID -> GetTime() en que vuelve a estar listo

-- Busca el marco de grupo visible de cada unidad pedida (EllesmereUI o Blizzard), sea cual sea su nombre.
-- 23-11: UNA sola pasada por todos los marcos para todas las unidades (antes era una pasada entera por
-- cada miembro, hasta 5 seguidas en cada cambio de grupo y pantalla de carga: posible tirón).
local function MarcosDe(quiero)
    local mejor, area = {}, {}
    local function Mirar(f)
        if f:IsForbidden() or not f.GetAttribute or not f:IsVisible() then return end
        local u = f:GetAttribute("unit")
        if type(u) ~= "string" or not quiero[u] then return end
        -- solo marcos de grupo: fuera el marco del jugador, el objetivo y el foco
        if f == PlayerFrame or f == TargetFrame or f == FocusFrame then return end
        local n = f:GetName() or ""
        if n:find("^EllesmereUIUnitFrames") or n:find("^Player") then return end
        local w, h = f:GetSize()
        if Secreto(w) or Secreto(h) or type(w) ~= "number" or type(h) ~= "number" then return end
        if w * h > (area[u] or 0) and w < 400 then mejor[u], area[u] = f, w * h end
    end
    local f = EnumerateFrames()
    while f do
        pcall(Mirar, f)
        f = EnumerateFrames(f)
    end
    return mejor
end

local function MarcoDe(unit) return MarcosDe({ [unit] = true })[unit] end

local function Icono(unit)
    local b = iconos[unit]
    if not b then
        b = CreateFrame("Frame", nil, UIParent)
        b:SetFrameStrata("MEDIUM")
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cd:SetAllPoints()
        b.cd:SetHideCountdownNumbers(false)
        b.cd:SetScript("OnCooldownDone", function() b.tex:SetDesaturated(false); b:SetAlpha(1) end)
        iconos[unit] = b
    end
    return b
end

local function Sabe(id)
    if IsPlayerSpell then local ok, r = pcall(IsPlayerSpell, id); if ok and r then return true end end
    if IsSpellKnown then
        local ok, r = pcall(IsSpellKnown, id); if ok and r then return true end
        ok, r = pcall(IsSpellKnown, id, true); if ok and r then return true end   -- de la mascota
    end
    return false
end

local function TieneCorte(unit, clase)
    if not DE_TALENTO[clase] then return true end
    local g = UnitGUID(unit)
    if g and not Secreto(g) and visto[g] then return true end
    if UnitIsUnit(unit, "player") then
        if Sabe(POR_CLASE[clase][1]) then return true end
        for _, id in ipairs(OTROS_RANGOS[clase] or {}) do if Sabe(id) then return true end end
    end
    return false
end

local function Colocar()
    for _, b in pairs(iconos) do b:Hide() end
    if not On() or not IsInGroup() or IsInRaid() then return end
    local UNIDADES = { "player", "party1", "party2", "party3", "party4" }
    local quiero = {}
    for _, unit in ipairs(UNIDADES) do
        local _, clase = UnitClass(unit)
        if UnitExists(unit) and clase and POR_CLASE[clase] and TieneCorte(unit, clase) then quiero[unit] = true end
    end
    if not next(quiero) then return end
    local marcos = MarcosDe(quiero)
    for _, unit in ipairs(UNIDADES) do
        if quiero[unit] then
            local _, clase = UnitClass(unit)
            local info = POR_CLASE[clase]
            local marco = marcos[unit]
            if marco then
                local b = Icono(unit)
                local h = marco:GetHeight()
                if Secreto(h) or not h or h <= 0 then h = 30 end
                local s = math.max(math.min(h * 0.6, 28), 16)
                b:SetSize(s, s)
                b:ClearAllPoints()
                b:SetPoint("LEFT", marco, "RIGHT", 3, 0)
                b:SetFrameLevel((marco:GetFrameLevel() or 1) + 5)
                local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(info[1])
                    or (GetSpellTexture and GetSpellTexture(info[1]))
                b.tex:SetTexture(tex or 134400)
                local g = UnitGUID(unit)
                local fin = g and not Secreto(g) and hasta[g]
                local dur = CD[Nombre(info[1]) or ""] or info[2]
                if fin and fin > GetTime() then
                    b.cd:SetCooldown(fin - dur, dur)
                    b.tex:SetDesaturated(true); b:SetAlpha(0.8)
                else
                    b.cd:Clear(); b.tex:SetDesaturated(false); b:SetAlpha(1)
                end
                b:Show()
            end
        end
    end
end

-- n = nombre del hechizo (o nil para sacarlo del id). Lo usan el evento del propio jugador y el registro
-- de combate (aliados).
local function Lanzado(unit, spellID, n)
    if not n then
        if Secreto(spellID) or not spellID then return end
        n = Nombre(spellID)
    end
    local s = n and CD[n]
    if not s then return end
    local g = UnitGUID(unit)
    if g and not Secreto(g) then
        if hasta[g] and hasta[g] > GetTime() + s - 1 then return end   -- ya contado (llegó por los dos lados)
        hasta[g] = GetTime() + s
        if not visto[g] then visto[g] = true; Colocar() end            -- ahora sí se sabe que lo tiene
    end
    local b = iconos[unit]
    if b and b:IsShown() then
        local tex = spellID and not Secreto(spellID) and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex then b.tex:SetTexture(tex) end
        b.cd:SetCooldown(GetTime(), s)
        b.tex:SetDesaturated(true); b:SetAlpha(0.8)
    end
end

-- 25-11: el aviso de hechizo lanzado de los ALIADOS no llegaba bien (el icono salía pero no contaba). El
-- registro de combate sí trae sus patadas: se busca qué compañero es por su GUID.
local function DelRegistro()
    local _, sub, _, srcGUID, _, _, _, _, _, _, _, spellID, spellName = CombatLogGetCurrentEventInfo()
    if sub ~= "SPELL_CAST_SUCCESS" or not srcGUID or Secreto(srcGUID) or Secreto(spellName) then return end
    if not (spellName and CD[spellName]) then return end
    for i = 1, 4 do
        local u = "party" .. i
        local g = UnitGUID(u)
        if g and not Secreto(g) and g == srcGUID then Lanzado(u, spellID, spellName) return end
    end
end

-- 27-11: el juego no siempre avisa de las patadas de los aliados. Como todos llevan ElpingorUI, cada uno
-- manda la suya al grupo por mensaje de addon (como hace Naowh con las bendiciones) y los demás la pintan.
local PREFIJO = "ElpingorKick"
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIJO) end
local function Avisar(spellID)
    if Secreto(spellID) or not spellID or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local n = Nombre(spellID)
    if not (n and CD[n]) or not IsInGroup() or IsInRaid() then return end
    local canal = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or "PARTY"
    pcall(C_ChatInfo.SendAddonMessage, PREFIJO, tostring(spellID), canal)
end
local function Recibido(texto, quien)
    local id = tonumber(texto)
    if not id or not quien or Secreto(quien) then return end
    local nombre = Ambiguate(quien, "none")
    if nombre == UnitName("player") then return end
    for i = 1, 4 do
        local u = "party" .. i
        local un = UnitName(u)
        if un and not Secreto(un) and un == nombre then Lanzado(u, id) return end
    end
end

local pendiente, tarde = false, false
local function ColocarLuego()
    if pendiente then return end
    pendiente = true
    C_Timer.After(0.5, function() pendiente = false; Colocar() end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
-- 28-11 (A9): RegisterUnitEvent solo admite 2 unidades; con 5 se perdían party2-4. Se registra entero y se filtra.
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
local GRUPO = { player = true, party1 = true, party2 = true, party3 = true, party4 = true }
ev:RegisterEvent("CHAT_MSG_ADDON")
-- 25-11: COMBAT_LOG_EVENT_UNFILTERED NO: en Forever es protegido (ADDON_ACTION_FORBIDDEN al registrarlo).
ev:SetScript("OnEvent", function(_, event, unit, a2, spellID, a4)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        if IsInGroup() and On() then pcall(DelRegistro) end
        return
    end
    if event == "CHAT_MSG_ADDON" then   -- unit = prefijo, a2 = texto, a4 = quién lo manda
        if unit == PREFIJO and On() then pcall(Recibido, a2, a4) end
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not GRUPO[unit] then return end
        pcall(Lanzado, unit, spellID)
        if unit == "player" then pcall(Avisar, spellID) end   -- aunque /ekicks esté apagado: los demás lo quieren
        return
    end
    if event == "PLAYER_LOGIN" then Preparar() end
    ColocarLuego()
    -- los marcos de grupo a veces se crean tarde. 28-11 (A2): una sola repasada a los 3 s aunque lleguen
    -- muchos cambios de grupo seguidos (antes, una pasada por todos los marcos por cada evento).
    if not tarde then
        tarde = true
        C_Timer.After(3, function() tarde = false; Colocar() end)
    end
end)

SLASH_ELPINGORKICKS1 = "/ekicks"
SlashCmdList.ELPINGORKICKS = function(msg)
    if msg == "prueba" then
        for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
            if UnitExists(unit) then
                local _, clase = UnitClass(unit)
                local m = MarcoDe(unit)
                print(P .. unit .. " " .. tostring(clase) .. " -> " .. (m and (m:GetName() or tostring(m)) or "SIN MARCO")
                    .. (iconos[unit] and iconos[unit]:IsShown() and " (icono visible)" or ""))
            end
        end
        print(P .. "en grupo: " .. tostring(IsInGroup()) .. ", banda: " .. tostring(IsInRaid()) .. ", nombres: " .. tostring(next(CD) ~= nil) .. ", encendido: " .. tostring(On()))
        local ok, err = pcall(Colocar)
        if not ok then print(P .. "error al colocar los kicks: " .. tostring(err)) end
        return
    end
    ElpingorUIDB = ElpingorUIDB or {}
    ElpingorUIDB.kicksOff = not ElpingorUIDB.kicksOff or nil
    print(P .. "kicks del grupo " .. (On() and "encendidos." or "apagados."))
    local ok, err = pcall(Colocar)
    if not ok then print(P .. "error al colocar los kicks: " .. tostring(err)) end
end
