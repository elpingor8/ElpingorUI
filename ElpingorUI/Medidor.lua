-- ElpingorUI · Medidor.lua (v66, 7-12)
-- El medidor de daño de EllesmereUI (el del juego, C_DamageMeter) solo se limpia solo al empezar
-- una piedra M+. Aquí se limpia como hacía Details: al entrar en una mazmorra, banda, BG o arena
-- NUEVA. Volver a la misma (morir y volver corriendo, un /reload, desconectarse) no lo limpia,
-- salvo que hayas estado fuera más de 15 minutos (otra vuelta a la misma mazmorra).
-- /emedidor lo apaga o lo enciende.

local P = "|cff0cd29fElpingorUI|r: "
local TIPOS = { party = true, raid = true, pvp = true, arena = true, scenario = true }
local FUERA_MAX = 15 * 60
local pendiente = false

local function DB()
    ElpingorUIDB = ElpingorUIDB or {}
    return ElpingorUIDB
end

local function Limpiar(nombre)
    if not (C_DamageMeter and C_DamageMeter.ResetAllCombatSessions) then return end
    if InCombatLockdown() then pendiente = nombre or true return end
    pendiente = false
    local ok = pcall(C_DamageMeter.ResetAllCombatSessions)
    if ok then
        print(P .. "medidor de daño limpio" .. (type(nombre) == "string" and (" (" .. nombre .. ")") or "") .. ".")
    end
end

local function Revisar()
    local db = DB()
    if db.medidorAutoOff then return end
    local dentro, tipo = IsInInstance()
    if not (dentro and TIPOS[tipo]) then
        -- fuera: se apunta cuándo salió, para saber si al volver es otra vuelta
        if db.medidorClave and not db.medidorSalio then db.medidorSalio = time() end
        return
    end
    local nombre, _, dificultad, _, _, _, _, mapa = GetInstanceInfo()
    local clave = tostring(mapa or nombre) .. ":" .. tostring(dificultad or 0)
    local misma = (clave == db.medidorClave)
    local rato = db.medidorSalio and (time() - db.medidorSalio) or 0
    db.medidorSalio = nil
    if misma and rato < FUERA_MAX then return end
    db.medidorClave = clave
    Limpiar(nombre)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pendiente then Limpiar(pendiente) end
        return
    end
    -- un momento después de cargar, para que GetInstanceInfo ya sepa dónde estás
    C_Timer.After(1, function() pcall(Revisar) end)
end)

SLASH_ELPINGORMEDIDOR1 = "/emedidor"
SlashCmdList.ELPINGORMEDIDOR = function()
    local db = DB()
    db.medidorAutoOff = not db.medidorAutoOff or nil
    print(P .. "limpiar el medidor al entrar en una mazmorra o BG nuevos: "
        .. (db.medidorAutoOff and "|cffff5555apagado|r" or "|cff55ff55encendido|r"))
end
