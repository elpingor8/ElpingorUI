-- ElpingorUI · Instalador dentro del juego (2.3).
-- Sale solo la primera vez (o con /elpingor). Detecta la pantalla, importa los perfiles de las 9 clases
-- en EllesmereUI con su función para instaladores (ImportProfileSilent) y pone los ajustes de Capping,
-- BattleGroundEnemies, ForeverCore, Questie y Attune. Antes guarda una copia para «Volver a mi interfaz».
-- Los datos están en Datos.lua (lo genera herramientas\generar_instalador.py).

local P = "|cff0cd29fElpingorUI|r: "

-- 28-11 (A3): los datos (1,6 MB) viven en el addon aparte ElpingorUI_Datos, que solo se carga
-- cuando hace falta (instalar o aplicar algo pendiente), no en cada inicio de sesión.
local function Datos()
    if not ElpingorUI_DATA and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "ElpingorUI_Datos") end
    return ElpingorUI_DATA
end

-- Questie: el perfil que trae el instalador ya dice «migraciones hechas», así que en un PC nuevo
-- Questie no crea sus tablas globales y falla al iniciar (lastKnownDailyReset nil). Las creamos antes.
-- 21-11: Questie está en OptionalDeps, así que carga ANTES que ElpingorUI y su ADDON_LOADED ya pasó
-- cuando llegamos (en el PC de Sara salía el error igual). Se arregla al cargar ElpingorUI y, por si
-- acaso, también en el ADDON_LOADED de Questie. Questie se inicia después (PLAYER_LOGIN).
do
    local function ArreglarQuestie()
        if type(QuestieConfig) ~= "table" then return end
        if type(QuestieConfig.global) ~= "table" then QuestieConfig.global = {} end
        local g = QuestieConfig.global
        for _, k in ipairs({ "lastKnownDailyReset", "unavailableQuestsDeterminedByTalking", "unavailableDailyQuestsByNpc" }) do
            if type(g[k]) ~= "table" then g[k] = {} end
        end
    end
    local q = CreateFrame("Frame")
    q:RegisterEvent("ADDON_LOADED")
    q:SetScript("OnEvent", function(self, _, name)
        if name == "Questie" or name == "ElpingorUI" then pcall(ArreglarQuestie) end
    end)
end

local ACCENT = { 0.05, 0.82, 0.62 }
-- Crédito informativo, sin pedir nada: Blizzard no permite anuncios ni pedir apoyo dentro de un addon.
local CREDITO = "Hecha por Elpingor  ·  Tutorial, ayuda y novedades: |cff0cd29fYouTube @elpingor8|r"
local REDES = "Instagram y TikTok: @elpingor8   ·   Twitch: twitch.tv/elpingor8"

local PANTALLAS = { "16-9", "21-9", "16-10" }
local NOMBRE_PANTALLA = { ["16-9"] = "Normal 16:9", ["21-9"] = "Panorámica 21:9", ["16-10"] = "16:10" }

local OTROS = {   -- variable global -> addon que la usa
    { var = "CappingSettings",       addon = "Capping",                  grupo = "bg" },
    { var = "BattleGroundEnemiesDB", addon = "BattleGroundEnemiesFixed", grupo = "bg" },
    { var = "ForeverCoreDB",         addon = "ForeverCore",              grupo = "misiones" },
    { var = "QuestieConfig",         addon = "Questie",                  grupo = "misiones" },
    { var = "Attune_DB",             addon = "Attune",                   grupo = "misiones" },
    { var = "BetterBlizzPlatesDB",   addon = "BetterBlizzPlates",        grupo = "interfaz" },   -- placas Skill Capped (20-11)
    { var = "DrpulseV2DB",           addon = "Drpulse",                  grupo = "bg" },         -- DR arriba de la placa
}

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = DeepCopy(v) end
    return o
end

-- Escribe src dentro de dst sin cambiar las tablas que ya usa el addon (AceDB guarda referencias).
local function Merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then Merge(dst[k], v)
        else dst[k] = DeepCopy(v) end
    end
end

-- 21-11: BBF como el de Elpingor (dragón incluido) también para quien ya tenía ElpingorUI instalada:
-- se copia UNA vez al cargar, antes del PLAYER_LOGIN de BBF. Luego se respeta lo que cambies en /bbf.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, _, name)
        if name ~= "ElpingorUI" then return end
        self:UnregisterAllEvents()
        if not (ElpingorUIDB and ElpingorUIDB.instalado) or ElpingorUIDB.bbfElpingor1 then return end
        local D = Datos()
        local src = D and D.sv and D.sv["16-9"] and D.sv["16-9"].BetterBlizzFramesDB
        if type(src) ~= "table" or type(BetterBlizzFramesDB) ~= "table" then return end
        Merge(BetterBlizzFramesDB, src)
        ElpingorUIDB.bbfElpingor1 = true
    end)
end

local function DetectarPantalla()
    local w, h = GetPhysicalScreenSize()
    if not (w and h and h > 0) then return "16-9" end
    local r = w / h
    if r >= 2.1 then return "21-9" end
    if r <= 1.65 then return "16-10" end
    return "16-9"
end

local function Loaded(a) return C_AddOns.IsAddOnLoaded(a) end

-------------------------------------------------------------------------------
--  Addons de la interfaz Clásica (3.0). Se ENSEÑA la lista antes de aplicar (no como otros instaladores,
--  que apagan sin avisar). Los que sobran ya los hace EllesmereUI; solo se apagan, no se borran.
-------------------------------------------------------------------------------
local NECESARIOS = { "EllesmereUI", "EllesmereUIOptions", "EllesmereUILocales", "BetterBlizzPlates",
    "EllesmereUIUnitFrames", "EllesmereUIRaidFrames", "EllesmereUIMinimap",
    "EllesmereUIChat", "EllesmereUIBags", "EllesmereUIDamageMeters", "EllesmereUIQoL", "BetterBlizzFrames",
    -- 15-12 (su lista definitiva): GearQuest fuera; el equipo para subir lo da Forever Leveling BiS.
    "SexyInterrupter", "SexyEditMode",           -- 15-12: los cortes del grupo (sustituyen a Kicks/Corte/Interrupción nuestros)
    "ForeverDungeonJournal", "Mastercraft", "Auctionator",   -- 13-12 (su «quita Naowh»): mazmorras, profesiones y subasta
    "EUIAddonSkins",   -- 13-12 (lo instaló él): pinta Questie, DungeonJournal, Attune… con el estilo de EllesmereUI
    "EllesmereUICooldownManager", "EllesmereUIAuraBuffReminders",   -- 13-12 (su «sí»): CDM y recordatorio de bufos vuelven
    "Attune" }                                   -- 01-12 (Elpingor): Attune se queda. 13-12: MiniAuras fuera (sus avisos no van en Forever)
-- 24-11: Naowh Forever es la pieza principal (todos sus módulos); EllesmereUI se queda con lo que Naowh no tiene.
local NECESARIOS_PREFIJOS = {}               -- 13-12: Naowh fuera (su «quítalo y sin sustitutos»)
-- 22-11: bolsas con Baganator (por categorías). 13-12: al revés, con su sí: la de EllesmereUI y Baganator a SOBRAN.
-- GlowingBars ya no sobra (18-11): vuelve a la lista, lo usan sus amigos guerreros.
-- 01-12: MiniAuras y Attune salen de aquí: se usan (MiniCC vuelve el 04-12: el puente ya no hace falta). Fuera Leatrix Plus, What's Training y AtlasLoot.
local SOBRAN = { "SkillCapped", "EllesmereUINameplates", "oGlowClassic", "Leatrix_Maps",
    "Details", "Bagnon", "BagBrother", "EllesmereUIActionBars",
    "ForeverProfessionMaster", "CraftProfit",   -- 18-11: los cubría Mastercraft; desde el 24-11, Naowh
    "Baganator", "Syndicator",                   -- 13-12 (su «quita Baganator»): vuelve la bolsa de EllesmereUI
    -- 24-11: lo que ya hace Naowh Forever (y el módulo de Naowh que lo hace)
    -- 15-12: ForeverTrinketMenu vuelve (Naowh ya no está; lo pidió él).
    -- 15-12 (suyo): RareScanner, HandyNotes y HandyNotes_ForeverBooks vuelven (raros y libros en el mapa).
    "SkillUpForever",                                                   -- Professions (Mastercraft vuelve el 13-12)
    -- 15-12 (suyo): Lueur y ForeverLootSparkles vuelven.
    "ClassPetWatcher",                           -- aviso de mascota (15-12: no lo quiere)
    "Leatrix_Plus",                              -- sus automatismos los hace Naowh
    -- 18-12 (suyo): What's Training vuelve (qué hechizos aprender en cada nivel).
    "EllesmereUIResourceBars",                   -- swing timer (el recordatorio de bufos vuelve el 13-12)
    "EllesmereUIMythicTimer",                    -- sin M+ en Forever (14-12: Quickdraw se queda, lo usa con la Y)
    -- 04-12 (revisión de addons, su «Limpieza segura»): QuestieTrace solo recoge datos para Questie,
    -- BlizzMove_Debug es de depuración y MiniCC ya solo es el puente de ajustes de MiniAuras.
    -- 11-12: ProcDoc se queda (decisión suya): ya no se apaga.
    "QuestieTrace", "BlizzMove_Debug", "MiniCC", "MiniAuras",
    -- 13-12 (su «quitalos del todo»): el mercado lo hace Naowh; LootTriage solo servía con Baganator.
    -- 15-12 (su lista definitiva): LFG Forever vuelve; Forever Fishing y GearQuest salen.
    "Disenchantry", "ForeverQuestTint", "LootTriage", "ForeverFishing",
    "ProcDoc",                                   -- 15-12 (suyo): los procs los avisa HIVE Combat
    -- 15-12 (suyo): Mastercraft ya trae los puntos de recolección en minimapa y mapa.
    "GatherLite",
    -- 15-12: lo hace Forever Loot Sparkles : Herbs & Ores (los dos tocan los CVars de soft target y se pelean)
    "Lueur" }   -- Auctionator vuelve el 13-12 (sin Naowh)
local SOBRAN_PREFIJOS = { "Details_", "Bagnon_", "AtlasLoot", "AtlasBIS", "NaowhForever",   -- 13-12: Naowh fuera
    "GearQuestForever" }   -- 15-12: GearQuest y sus módulos de clase (lo hace Forever Leveling BiS)
local POR_QUE = { EllesmereUIActionBars = "barras de Blizzard", EllesmereUINameplates = "placas con BetterBlizzPlates",
    ForeverProfessionMaster = "lo hace Mastercraft", CraftProfit = "lo hace Mastercraft",
    Baganator = "bolsas de EllesmereUI", Syndicator = "bolsas de EllesmereUI",
    GatherLite = "lo hace Mastercraft", Lueur = "lo hace Forever Loot Sparkles",
    GearQuestForever = "lo hace Forever Leveling BiS", ProcDoc = "lo hace HIVE Combat",
    OpenMap = "lo hace UnrealWorld" }

local function Existe(a)
    local _, _, _, _, reason = C_AddOns.GetAddOnInfo(a)
    return reason ~= "MISSING"
end
-- Cargado en esta sesión (fiable). GetAddOnEnableState no coincidía con lo cargado en WoW Forever.
-- 25-11: los que se cargan bajo demanda (opciones, idiomas, buscador de Naowh) no están cargados hasta que
-- hacen falta; si el juego dice DEMAND_LOADED están encendidos y no hay que pedirlos (salían siempre en la lista).
local function Encendido(a)
    if C_AddOns.IsAddOnLoaded(a) then return true end
    local _, _, _, _, reason = C_AddOns.GetAddOnInfo(a)
    return reason == "DEMAND_LOADED"
end

local function PlanAddons()
    local encender, apagar, visto = {}, {}, {}
    local function Falta(a)
        if not visto[a] and Existe(a) and not Encendido(a) then visto[a] = true; encender[#encender + 1] = a end
    end
    -- 25-11: la base son los marcos de EllesmereUI (con la barra de lanzamiento de «Resource & Cast Bars»);
    -- BetterBlizzFrames solo si se eligió «Marcos de Blizzard» en /elpingor.
    local blizz = ElpingorUIDB and ElpingorUIDB.marcosBlizzard
    for _, a in ipairs(NECESARIOS) do
        if not (a == "BetterBlizzFrames" and not blizz) then Falta(a) end
    end
    if not blizz then Falta("EllesmereUIResourceBars") end
    Falta("UnrealWorld")   -- 22-12 (suyo): el mapa, en lugar de OpenMap
    local total = C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
    for i = 1, total do
        local name = C_AddOns.GetAddOnInfo(i)
        for _, pre in ipairs(NECESARIOS_PREFIJOS) do
            if name and name:sub(1, #pre) == pre then Falta(name) end
        end
    end
    local function Sobra(a)
        if not visto[a] and Existe(a) and Encendido(a) then visto[a] = true; apagar[#apagar + 1] = a end
    end
    local barrasEUI = not (ElpingorUIDB and ElpingorUIDB.barrasEUI == false)   -- 01-12: EllesmereUI salvo que se elija Blizzard
    if barrasEUI then Falta("EllesmereUIActionBars") end
    for _, a in ipairs(SOBRAN) do
        if not (a == "EllesmereUIResourceBars" and not blizz) and not (a == "EllesmereUIActionBars" and barrasEUI) then Sobra(a) end
    end
    if Existe("UnrealWorld") then Sobra("OpenMap") end   -- 22-12: solo si tiene el que lo sustituye
    if blizz then Sobra("EllesmereUIResourceBars") else Sobra("BetterBlizzFrames") end
    local n = C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
    for i = 1, n do
        local name = C_AddOns.GetAddOnInfo(i)
        for _, pre in ipairs(SOBRAN_PREFIJOS) do
            if name and name:sub(1, #pre) == pre then Sobra(name) end
        end
    end
    return encender, apagar
end

local function TextoPlan()
    local encender, apagar = PlanAddons()
    if #encender == 0 and #apagar == 0 then return "Tus addons ya están como hacen falta." end
    local t = {}
    if #apagar > 0 then t[#t + 1] = "Se apagan (no hacen falta o ya lo hace EllesmereUI): " .. table.concat(apagar, ", ") end
    if #encender > 0 then t[#t + 1] = "Se encienden: " .. table.concat(encender, ", ") end
    return table.concat(t, "\n")
end

local function AplicarAddons()
    local encender, apagar = PlanAddons()
    for _, a in ipairs(encender) do C_AddOns.EnableAddOn(a) end
    for _, a in ipairs(apagar) do C_AddOns.DisableAddOn(a) end
    return #encender + #apagar
end

-------------------------------------------------------------------------------
--  Naowh Forever y compañía (24-11). Regla de Elpingor: lo que hace Naowh, lo hace Naowh; EllesmereUI y los
--  demás se quedan con lo que Naowh no tiene. Todo se escribe en sus tablas y vale tras el ReloadUI.
-------------------------------------------------------------------------------
-- Ajustes que no dependen del perfil: también los pone /elpingor fix.
local EUI_REPETIDOS = { "quickLoot", "repairWarning", "autoRepair", "autoFillDelete",
    "autoGossip", "hideScreenshotStatus", "talentAlertEnabled" }   -- los hace Naowh (botín, reparar...)
local function AjustesFijos()
    local n = 0
    -- 25-11: sin placas de nombre de jugadores amigos (salía «nombre + icono de clase» flotando sobre el focus).
    -- Una vez: si alguien las vuelve a encender en Opciones > Placas de nombre, se respeta.
    -- 14-12 (decisión suya): sin los números de lo que te hacen a ti (daño y curación recibidos); con el bloque
    -- justo debajo del personaje cruzaban los cooldowns, y eso ya se ve en la barra de vida. Tus golpes al
    -- enemigo siguen saliendo. Una vez: si alguien lo vuelve a encender en Opciones > Combate, se respeta.
    -- 14-12: apaga en este personaje lo que no da nada (depuración) y las clases de GearQuest que no son la suya.
    -- Se nota al volver a entrar con el personaje. Una vez por personaje.
    do
        -- 15-12: por GUID. En Forever UnitName da el nombre de la cuenta («Elpingor») en todos los personajes
        -- y el reino sale vacío, así que la marca valía para todos y el apagado iba a otro personaje.
        local quien = UnitGUID and UnitGUID("player")
        ElpingorUIDB.addonsLimpios = ElpingorUIDB.addonsLimpios or {}
        if quien and not ElpingorUIDB.addonsLimpios[quien] then
            ElpingorUIDB.addonsLimpios[quien] = true
            local Off = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn or function() end
            local yo = quien
            for _, a in ipairs({ "BlizzMove_Debug", "QuestieTrace" }) do pcall(Off, a, yo) end
            local _, clase = (UnitClass or function() end)("player")
            for _, c in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
                if c ~= clase then pcall(Off, "GearQuestForever_" .. c, yo) end
            end
        end
    end
    -- 14-12: el botón de EllesmerePoisons como lo dejó él en Pinchador (sus ajustes son por personaje).
    -- Solo si este personaje aún no lo ha tocado (sin forma propia).
    if Loaded("EllesmerePoisons") and type(EllesmerePoisonsDB) == "table" and EllesmerePoisonsDB.shape == nil then
        local p = EllesmerePoisonsDB
        p.shape, p.size, p.direction, p.spacing = "circle", 34, "UP", 8
        p.barStyle, p.animation, p.mouseover = "solid", "cascade", true
        p.glowColor = { r = 0.45, g = 1, b = 0.25, a = 0.8 }
        p.position = { point = "CENTER", relPoint = "CENTER", x = -391, y = -426.5 }
        n = n + 1
    end
    if not ElpingorUIDB.sinNumerosPropios and not InCombatLockdown() then
        ElpingorUIDB.sinNumerosPropios = true
        pcall(SetCVar, "enableFloatingCombatText", 0)
    end
    if not ElpingorUIDB.sinPlacasAmigas and not InCombatLockdown() then
        ElpingorUIDB.sinPlacasAmigas = true
        pcall(SetCVar, "nameplateShowFriendlyPlayers", 0)
        pcall(SetCVar, "nameplateShowFriends", 0)
    end
    -- 27-11: en las placas solo salían los debuffs de la lista blanca de BBP (con nombres de hechizos viejos),
    -- y al cazador no le salían su sangrado ni su bomba. Con el filtro «Blizzard» encendido (el de serie de
    -- BBP) salen también los tuyos que el juego marca para la placa, sin tener que apuntarlos uno a uno.
    -- Una vez: si alguien lo apaga en /bbp, se respeta.
    if Loaded("BetterBlizzPlates") and type(BetterBlizzPlatesDB) == "table" and not ElpingorUIDB.placasDebuffsBlizzard then
        BetterBlizzPlatesDB.otherNpdeBuffFilterBlizzard = true
        ElpingorUIDB.placasDebuffsBlizzard = true
        n = n + 1
    end
    -- 14-12 (decisión suya): los combos, en la placa del enemigo (ahí mira en combate), no en el centro.
    -- Una vez: si alguien los apaga en /bbp, se respeta.
    if Loaded("BetterBlizzPlates") and type(BetterBlizzPlatesDB) == "table" and not ElpingorUIDB.placasConCombos then
        BetterBlizzPlatesDB.foreverComboPoints = true
        BetterBlizzPlatesDB.nameplateResourceOnTarget = "1"   -- BBP lo guarda como texto y lo pasa al cvar
        ElpingorUIDB.placasConCombos = true
        n = n + 1
    end
    if Loaded("NaowhForever") and type(NaowhForeverDB) == "table" then
        NaowhForeverDB.account = NaowhForeverDB.account or {}
        NaowhForeverDB.account.onboardingSeen = true      -- sin la ventana de bienvenida: ya viene configurado
        NaowhForeverDB.account.welcomeSeen = true
        -- 25-11: fila «Ranged» del temporizador de golpes de Naowh (sustituye la barra de varita de ElpingorUI).
        -- Una vez por perfil: si alguien la apaga luego en /nf, se respeta.
        if type(NaowhForeverDB.profiles) == "table" then
            ElpingorUIDB.distanciaNaowh = ElpingorUIDB.distanciaNaowh or {}
            for nombre, prof in pairs(NaowhForeverDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.distanciaNaowh[nombre] then
                    if type(prof.swingTimer) ~= "table" then prof.swingTimer = {} end
                    prof.swingTimer.showR = true
                    ElpingorUIDB.distanciaNaowh[nombre] = true
                end
            end
        end
        -- 26-11: barra de abalorios de Naowh (sustituye a Forever Trinket Menu, quitado en la 2.0) y
        -- «PvP Auras: Focus» sin el nombre flotando. Una vez por perfil: si alguien lo cambia en /nf, se respeta.
        if type(NaowhForeverDB.profiles) == "table" then
            ElpingorUIDB.abaloriosNaowh = ElpingorUIDB.abaloriosNaowh or {}
            for nombre, prof in pairs(NaowhForeverDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.abaloriosNaowh[nombre] then
                    for _, v in pairs(prof) do
                        if type(v) == "table" and v.trinketBar ~= nil then v.trinketBar = true; v.trinketReady = true end
                    end
                    if type(prof.pvp) ~= "table" then prof.pvp = {} end
                    prof.pvp.focusName = false
                    ElpingorUIDB.abaloriosNaowh[nombre] = true
                end
            end
            -- 26-11: «PvP Auras» del objetivo apagadas (repetían lo que EllesmereUI ya enseña debajo de su
            -- barra). Se apagan sus tres filas; las del focus siguen. Una vez por perfil, como arriba.
            ElpingorUIDB.pvpObjetivo = ElpingorUIDB.pvpObjetivo or {}
            for nombre, prof in pairs(NaowhForeverDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.pvpObjetivo[nombre] then
                    if type(prof.pvp) ~= "table" then prof.pvp = {} end
                    prof.pvp.buffs, prof.pvp.cc, prof.pvp.debuffs = false, false, false
                    ElpingorUIDB.pvpObjetivo[nombre] = true
                end
            end
            -- 27-11: abalorios en vertical (uno debajo del otro) y el selector de clic derecho a la
            -- izquierda, para que no tape el otro abalorio. Una vez por perfil, como arriba.
            ElpingorUIDB.abaloriosVertical = ElpingorUIDB.abaloriosVertical or {}
            for nombre, prof in pairs(NaowhForeverDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.abaloriosVertical[nombre] then
                    for _, v in pairs(prof) do
                        if type(v) == "table" and v.trinketBar ~= nil then
                            v.trinketGrow, v.trinketPickerSide = "DOWN", "left"
                        end
                    end
                    ElpingorUIDB.abaloriosVertical[nombre] = true
                end
            end
        end
        -- 25-11: Naowh con la misma letra que el resto (Expressway) en vez de la suya; el reloj también.
        if not ElpingorUIDB.letraNaowh then
            ElpingorUIDB.letraNaowh = true
            NaowhForeverDB.account.uiFont = "Expressway"
            if type(NaowhForeverDB.profiles) == "table" then
                for _, prof in pairs(NaowhForeverDB.profiles) do
                    if type(prof) == "table" then
                        for k, v in pairs(prof) do
                            if type(v) == "table" and type(v.clockFont) == "string" then v.clockFont = "Expressway" end
                        end
                        if type(prof.clockFont) == "string" then prof.clockFont = "Expressway" end
                    end
                end
            end
        end
        n = n + 1
    end
    if Loaded("EllesmereUI") and type(EllesmereUIDB) == "table" then
        -- 13-12 (sin Naowh, su «sí»): lo que hacía Naowh lo vuelve a hacer EllesmereUI (reparar, botín rápido,
        -- diálogos...). Una vez por cuenta; luego se respeta lo que elija cada uno.
        if not ElpingorUIDB.euiSinNaowh then
            ElpingorUIDB.euiSinNaowh = true
            for _, k in ipairs(EUI_REPETIDOS) do EllesmereUIDB[k] = true end
        end
        -- 01-12: los grises los vende EllesmereUI, que repite hasta vaciar; Naowh lo pide una sola vez y se quedaban
        -- objetos sin vender. Una vez por módulo; luego se respeta lo que elija cada uno.
        if Loaded("EllesmereUIQoL") and not ElpingorUIDB.ventaEUI then
            ElpingorUIDB.ventaEUI = true
            EllesmereUIDB.autoSellJunk = true
        end
        -- 04-12 (v65, BG del 3-12): sin los errores rojos («Not enough energy», «Out of range»…) encima de las
        -- placas; EllesmereUI deja los importantes (bolsa llena). Es global, no viaja en los códigos de perfil.
        -- Una vez por cuenta; luego se respeta lo que elija cada uno.
        if Loaded("EllesmereUIQoL") and not ElpingorUIDB.erroresEUI then
            ElpingorUIDB.erroresEUI = true
            EllesmereUIDB.hideErrorMessages = true
        end
        -- 15-12: sin "flightTimer": el tiempo de vuelo de EllesmereUI se queda (lo enciende Retoques, flag vueloArriba2).
        -- 22-12: una vez por cuenta (antes en cada carga: a quien lo encendía se le volvía a apagar).
        if not ElpingorUIDB.sinLootFeed then
            ElpingorUIDB.sinLootFeed = true
            if type(EllesmereUIDB.lootFeed) ~= "table" then EllesmereUIDB.lootFeed = {} end
            EllesmereUIDB.lootFeed.enabled = false
        end
        -- 25-11: marco de tiradas de botín de EllesmereUI encendido (viene apagado de fábrica y Naowh no tiene).
        -- Una vez por perfil: si alguien lo apaga luego en /eui, se respeta.
        if type(EllesmereUIDB.profiles) == "table" then
            ElpingorUIDB.tiradas = ElpingorUIDB.tiradas or {}
            for nombre, prof in pairs(EllesmereUIDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.tiradas[nombre] then
                    prof.addons = prof.addons or {}
                    prof.addons.EllesmereUIQoL = prof.addons.EllesmereUIQoL or {}
                    local q = prof.addons.EllesmereUIQoL
                    if type(q.lootRolls) ~= "table" then q.lootRolls = {} end
                    q.lootRolls.enabled = true
                    ElpingorUIDB.tiradas[nombre] = true
                end
            end
            -- 25-11: buffos encima del marco del jugador de EllesmereUI (la fila de arriba se esconde), una vez por perfil.
            ElpingorUIDB.buffsMarco = ElpingorUIDB.buffsMarco or {}
            for nombre, prof in pairs(EllesmereUIDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.buffsMarco[nombre] then
                    prof.addons = prof.addons or {}
                    prof.addons.EllesmereUIUnitFrames = prof.addons.EllesmereUIUnitFrames or {}
                    local uf = prof.addons.EllesmereUIUnitFrames
                    if type(uf.player) ~= "table" then uf.player = {} end
                    uf.player.showBuffs = true
                    uf.player.maxBuffs = 16
                    ElpingorUIDB.buffsMarco[nombre] = true
                end
            end
            -- 25-11: esos buffos, por encima del nombre (se pisaban con «23 | Elpingor»).
            ElpingorUIDB.buffsAltura = ElpingorUIDB.buffsAltura or {}
            for nombre, prof in pairs(EllesmereUIDB.profiles) do
                local uf = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" and type(uf.player) == "table" and not ElpingorUIDB.buffsAltura[nombre] then
                    uf.player.buffOffsetY = 16
                    ElpingorUIDB.buffsAltura[nombre] = true
                end
            end
            -- 25-11: toda la interfaz con la misma letra, Expressway (EUI global, sus dos estilos y cada perfil).
            if not ElpingorUIDB.letraEUI then
                ElpingorUIDB.letraEUI = true
                local function Poner(f)
                    if type(f) ~= "table" then return end
                    f.global = "Expressway"
                    if type(f._styleSlots) == "table" then
                        for _, s in pairs(f._styleSlots) do if type(s) == "table" then s.global = "Expressway" end end
                    end
                end
                if type(EllesmereUIDB.fonts) ~= "table" then EllesmereUIDB.fonts = {} end
                Poner(EllesmereUIDB.fonts)
                for _, prof in pairs(EllesmereUIDB.profiles) do if type(prof) == "table" then Poner(prof.fonts) end end
            end
            -- 27-11: auras junto al personaje siempre visibles (también fuera de combate y en mundo abierto) y una
            -- tercera barra «Utilidad» debajo del personaje: sprint, carrerilla, aspectos, lobo fantasma, caída lenta...
            -- Una vez por perfil: si alguien la cambia o la borra luego en /eui, se respeta.
            ElpingorUIDB.barraUtilidad = ElpingorUIDB.barraUtilidad or {}
            local UTILIDAD = {
                2983, 8696, 11305,   -- Sprint
                1850, 9821,          -- Carrerilla (druida)
                5118, 13159,         -- Aspecto del guepardo / de la manada
                2645,                -- Lobo fantasma
                130, 1706,           -- Caída lenta / Levitar
                131, 546, 5697,      -- Respiración acuática / Andar sobre el agua / Respiración inagotable
                1044,                -- Bendición de libertad
            }
            for nombre, prof in pairs(EllesmereUIDB.profiles) do
                local uf = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUIUnitFrames
                local pab = type(uf) == "table" and uf.playerAuraBars
                local barras = type(pab) == "table" and pab.customBuffBars
                if type(barras) == "table" and not ElpingorUIDB.barraUtilidad[nombre] then
                    local modelo, hay
                    for _, b in ipairs(barras) do
                        if type(b) == "table" then
                            if b.name == "Defensivos" or b.name == "Ofensivos" then
                                b.visibility = "always"
                                modelo = modelo or b
                            elseif b.name == "Utilidad" then
                                hay = true
                            end
                        end
                    end
                    if not hay then
                        local u = {}
                        if modelo then for k, v in pairs(modelo) do if type(v) ~= "table" then u[k] = v end end end
                        local maxId = 0
                        for _, b in ipairs(barras) do if type(b) == "table" and tonumber(b.id) then maxId = math.max(maxId, b.id) end end
                        u.id = math.max(maxId + 1, tonumber(pab.nextBarId) or 1)
                        pab.nextBarId = u.id + 1
                        u.name = "Utilidad"
                        u.enabled = true
                        u.visibility = "always"
                        u.showAllBuffs = false
                        u.filters, u.ownOnlySpells = {}, {}
                        u.spells = {}
                        for i, id in ipairs(UTILIDAD) do u.spells[i] = id end
                        u.growDirection = "CENTER_HORIZONTAL"
                        u.iconSize = 26
                        u.iconsPerRow, u.maxRows, u.maxTotal = 6, 1, 6
                        u.pos = { point = "CENTER", relPoint = "CENTER", x = 0, y = -120, design = true }
                        barras[#barras + 1] = u
                    end
                    ElpingorUIDB.barraUtilidad[nombre] = true
                    n = n + 1
                end
            end
            -- 28-11: buffos del marco del jugador solo de combate (una vez por perfil). Fuera los permanentes
            -- (rastreos, auras, formas, monturas), los de grupo largos (Entereza, Marca, Intelecto, bendiciones...)
            -- y comida, elixires y frascos. Se guarda cómo estaba: «/elpingor buffs» lo quita y lo vuelve a poner.
            ElpingorUIDB.buffsCombate = ElpingorUIDB.buffsCombate or {}
            ElpingorUIDB.buffsCombateCopia = ElpingorUIDB.buffsCombateCopia or {}
            local function Copia(t)
                if type(t) ~= "table" then return t end
                local c = {} for k, v in pairs(t) do c[k] = v end return c
            end
            if ElpingorUIDB.buffsDevolver then
                ElpingorUIDB.buffsDevolver = nil
                ElpingorUIDB.buffsDevueltos = true
                for nombre, prof in pairs(EllesmereUIDB.profiles) do
                    local uf = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUIUnitFrames
                    local c = ElpingorUIDB.buffsCombateCopia[nombre]
                    if type(uf) == "table" and type(uf.player) == "table" and type(c) == "table" then
                        uf.player.buffShowAll = c.buffShowAll
                        uf.player.buffHasDuration = c.buffHasDuration
                        uf.player.buffBlacklist = Copia(c.buffBlacklist)
                        n = n + 1
                    end
                end
            else
                local LARGOS = {}
                if type(EllesmereUI.FOREVER_BUFF_FAMILIES) == "table" then
                    for _, fam in pairs(EllesmereUI.FOREVER_BUFF_FAMILIES) do
                        if type(fam) == "table" and type(fam.ids) == "table" then
                            for _, id in ipairs(fam.ids) do LARGOS[id] = true end
                        end
                    end
                end
                local cons = type(EllesmereUI.BUFF_PRESET_IDS) == "table" and EllesmereUI.BUFF_PRESET_IDS.consumables
                if type(cons) == "table" then for id in pairs(cons) do LARGOS[id] = true end end
                for nombre, prof in pairs(EllesmereUIDB.profiles) do
                    if type(prof) == "table" and not ElpingorUIDB.buffsCombate[nombre] and next(LARGOS) then
                        prof.addons = prof.addons or {}
                        prof.addons.EllesmereUIUnitFrames = prof.addons.EllesmereUIUnitFrames or {}
                        local uf = prof.addons.EllesmereUIUnitFrames
                        if type(uf.player) ~= "table" then uf.player = {} end
                        local p = uf.player
                        ElpingorUIDB.buffsCombateCopia[nombre] = {
                            buffShowAll = p.buffShowAll, buffHasDuration = p.buffHasDuration,
                            buffBlacklist = Copia(p.buffBlacklist),
                        }
                        -- «Has Duration» y «All Buffs» van por separado en EllesmereUI: con el primero, el segundo apagado.
                        p.buffShowAll = false
                        p.buffHasDuration = true
                        if type(p.buffBlacklist) ~= "table" then p.buffBlacklist = {} end
                        for id in pairs(LARGOS) do p.buffBlacklist[id] = true end
                        ElpingorUIDB.buffsCombate[nombre] = true
                        n = n + 1
                    end
                end
            end
            -- 25-11: barra de tótems de EllesmereUI (iconos con su tiempo) encendida para el chamán, una vez por perfil.
            ElpingorUIDB.totems = ElpingorUIDB.totems or {}
            for nombre, prof in pairs(EllesmereUIDB.profiles) do
                if type(prof) == "table" and not ElpingorUIDB.totems[nombre] then
                    prof.addons = prof.addons or {}
                    prof.addons.EllesmereUIResourceBars = prof.addons.EllesmereUIResourceBars or {}
                    local rb = prof.addons.EllesmereUIResourceBars
                    if type(rb.totemBar) ~= "table" then rb.totemBar = {} end
                    if type(rb.totemBar.enabledClasses) ~= "table" then rb.totemBar.enabledClasses = {} end
                    rb.totemBar.enabledClasses.SHAMAN = true
                    rb.totemBar.showTimer = true
                    ElpingorUIDB.totems[nombre] = true
                end
            end
            -- 25-11: la base son los marcos de EllesmereUI; con «Marcos de Blizzard» elegido, los de Blizzard.
            -- Todos los perfiles igual, para que al cambiar de clase no salgan otros marcos.
            local fuente = ElpingorUIDB.marcosBlizzard and "blizzard" or "eui"
            for _, prof in pairs(EllesmereUIDB.profiles) do
                local uf = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" then
                    uf.frameSource = type(uf.frameSource) == "table" and uf.frameSource or {}
                    for _, u in ipairs({ "player", "target", "focus", "pet", "targettarget", "boss" }) do
                        uf.frameSource[u] = fuente
                    end
                end
            end
        end
        n = n + 1
    end
    -- 01-12: con la venta de EllesmereUI, ni Naowh (sellJunk) ni RestedXP venden grises; lo que marques como basura
    -- en Naowh (scrapMarker) lo sigue vendiendo Naowh. Una vez por perfil.
    if ElpingorUIDB.ventaEUI then
        ElpingorUIDB.ventaUnica = ElpingorUIDB.ventaUnica or {}
        local hechos = ElpingorUIDB.ventaUnica
        if Loaded("NaowhForever") and type(NaowhForeverDB) == "table" and type(NaowhForeverDB.profiles) == "table" then
            for nombre, prof in pairs(NaowhForeverDB.profiles) do
                if not hechos["N:" .. tostring(nombre)] and type(prof) == "table" then
                    hechos["N:" .. tostring(nombre)] = true
                    if type(prof.qol) ~= "table" then prof.qol = {} end
                    prof.qol.sellJunk = false
                end
            end
        end
        if Loaded("RXPGuides") and type(RXPSettings) == "table" and type(RXPSettings.profiles) == "table" then
            for nombre, prof in pairs(RXPSettings.profiles) do
                if not hechos["R:" .. tostring(nombre)] and type(prof) == "table" then
                    hechos["R:" .. tostring(nombre)] = true
                    prof.autoSellJunk = false
                end
            end
        end
    end
    -- 12-12: los «Vendor Treasures» de RestedXP doblan a los vendedores del mapa de ciudad de Naowh
    -- (bolsita bajo cada vendedor). Se apagan una vez por perfil; si alguien los vuelve a encender, se quedan.
    if Loaded("RXPGuides") and type(RXPSettings) == "table" and type(RXPSettings.profiles) == "table" then
        ElpingorUIDB.vendorTreasures = ElpingorUIDB.vendorTreasures or {}
        for nombre, prof in pairs(RXPSettings.profiles) do
            if not ElpingorUIDB.vendorTreasures[tostring(nombre)] and type(prof) == "table" then
                ElpingorUIDB.vendorTreasures[tostring(nombre)] = true
                prof.enableVendorTreasure = false
            end
        end
        -- 15-12 (lo pidió él): fuera el temporizador de vuelo de RestedXP, que salía encima de su guía;
        -- ya lo lleva el de EllesmereUI, arriba en el centro. Una vez por perfil.
        ElpingorUIDB.rxpVuelo = ElpingorUIDB.rxpVuelo or {}
        for nombre, prof in pairs(RXPSettings.profiles) do
            if not ElpingorUIDB.rxpVuelo[tostring(nombre)] and type(prof) == "table" then
                ElpingorUIDB.rxpVuelo[tostring(nombre)] = true
                prof.showFlightTimers = false
            end
        end
    end
    -- 12-12 (revisión del vídeo de mazmorra): el «Run Panel» de Naowh en una línea (compacto) para que no
    -- llene el lado derecho en combate, y fuera el letrero grande de talentos de Naowh (Blizzard ya avisa con
    -- su bocadillo). Una vez por perfil; si alguien lo cambia luego en /nf, se respeta.
    if Loaded("NaowhForever") and type(NaowhForeverDB) == "table" and type(NaowhForeverDB.profiles) == "table" then
        ElpingorUIDB.revisionVideo = ElpingorUIDB.revisionVideo or {}
        for nombre, prof in pairs(NaowhForeverDB.profiles) do
            local clave = "N:" .. tostring(nombre)
            if not ElpingorUIDB.revisionVideo[clave] and type(prof) == "table" then
                ElpingorUIDB.revisionVideo[clave] = true
                if type(prof.journal) ~= "table" then prof.journal = {} end
                prof.journal.runCompact = true
                if type(prof.qol) ~= "table" then prof.qol = {} end
                prof.qol.talentPoints = false
            end
        end
        -- 12-12: la «Journey Card» de Naowh (tiempo de viaje a la misión) se queda clavada dentro de las mazmorras,
        -- donde no puede recalcular (en el vídeo, «2:05» durante 40 minutos). Fuera la tarjeta; la ruta sigue en el
        -- mapa y el minimapa. Una vez por perfil; si alguien la vuelve a encender en /nf, se queda.
        for nombre, prof in pairs(NaowhForeverDB.profiles) do
            local clave = "J:" .. tostring(nombre)
            if not ElpingorUIDB.revisionVideo[clave] and type(prof) == "table" then
                ElpingorUIDB.revisionVideo[clave] = true
                if type(prof.journeys) ~= "table" then prof.journeys = {} end
                prof.journeys.card = false
            end
        end
    end
    -- 12-12: la lista de misiones es la de Questie, para siempre (su «Questie se queda… es mucho mejor que el de
    -- Blizzard»). Con ella encendida, Questie esconde la de Blizzard (la que viste EllesmereUI), que si no sale
    -- arriba, encima del minimapa. La «cabecera vacía» de las mazmorras es Questie encogiéndose dentro
    -- (minimizeTrackerInInstances), no un fallo. Un rato de ese día se apagó con la marca «Q:»: donde esté esa
    -- marca, se vuelve a encender una vez («Q2:»). Si alguien la apaga a mano después, se respeta.
    if Loaded("Questie") and type(QuestieConfig) == "table" and type(QuestieConfig.profiles) == "table" then
        ElpingorUIDB.revisionVideo = ElpingorUIDB.revisionVideo or {}
        for nombre, prof in pairs(QuestieConfig.profiles) do
            local clave = "Q2:" .. tostring(nombre)
            if not ElpingorUIDB.revisionVideo[clave] and type(prof) == "table" then
                ElpingorUIDB.revisionVideo[clave] = true
                if ElpingorUIDB.revisionVideo["Q:" .. tostring(nombre)] and prof.trackerEnabled == false then
                    prof.trackerEnabled = true
                end
            end
        end
    end
    -- 12-12: nombres cortados. En el jugador y el objetivo el nombre va encima de la barra, pero EllesmereUI le
    -- resta el hueco de la vida («631 | 9%») como si fueran en la misma línea: «Width %» al máximo (200).
    -- En el grupo, el tope de 15 letras cortaba «Gavery Lightbea…»: sube a 20. Solo perfiles ElpingorUI, una vez.
    if Loaded("EllesmereUI") and type(EllesmereUIDB) == "table" and type(EllesmereUIDB.profiles) == "table" then
        ElpingorUIDB.revisionVideo = ElpingorUIDB.revisionVideo or {}
        for nombre, prof in pairs(EllesmereUIDB.profiles) do
            local clave = "E:" .. tostring(nombre)
            if not ElpingorUIDB.revisionVideo[clave] and type(prof) == "table" and type(prof.addons) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo[clave] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" then
                    for _, u in ipairs({ "player", "target" }) do
                        if type(uf[u]) == "table" then uf[u].leftTextWidthPct = 200 end
                    end
                end
                local rf = prof.addons.EllesmereUIRaidFrames
                if type(rf) == "table" then rf.nameMaxLength = 20 end
            end
            -- 13-12 (su «como ponemos el CDM que no me sale»): las 3 barras del Cooldown Manager de EllesmereUI
            -- (reutilizaciones, utilidad y bufos) estaban apagadas desde la v33. Se encienden una vez por perfil;
            -- la del kick del foco y la fila fantasma no se tocan. Si alguien las apaga en /eui, se respeta.
            local cd = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUICooldownManager
            if not ElpingorUIDB.revisionVideo["C:" .. tostring(nombre)] and type(cd) == "table"
               and tostring(nombre):find("^ElpingorUI ") and type(cd.cdmBars) == "table" and type(cd.cdmBars.bars) == "table" then
                ElpingorUIDB.revisionVideo["C:" .. tostring(nombre)] = true
                cd.cdmBars.enabled = true
                for i = 1, 3 do
                    local b = cd.cdmBars.bars[i]
                    if type(b) == "table" and b.key ~= "focuskick" and b.key ~= "__ghost_cd" then b.enabled = true end
                end
            end
            -- 14-12 (decisión suya): los bufos activos ya salen en las barras de los lados (Player Aura Bars);
            -- la barra de bufos del CDM los repetía. Se apaga una vez por perfil.
            if not ElpingorUIDB.revisionVideo["B:" .. tostring(nombre)] and type(cd) == "table"
               and tostring(nombre):find("^ElpingorUI ") and type(cd.cdmBars) == "table" and type(cd.cdmBars.bars) == "table" then
                ElpingorUIDB.revisionVideo["B:" .. tostring(nombre)] = true
                for i, b in pairs(cd.cdmBars.bars) do
                    if type(b) == "table" and (b.key == "buffs" or (b.key == nil and i == 3)) then b.enabled = false end
                end
            end
            -- 14-12: el temporizador de golpes lo daba Naowh (quitado el 13-12); ahora, el de EllesmereUI
            -- (viene apagado de serie), con la fila de distancia como tenía en Naowh. Una vez por perfil.
            local rb = type(prof) == "table" and type(prof.addons) == "table" and prof.addons.EllesmereUIResourceBars
            if not ElpingorUIDB.revisionVideo["W:" .. tostring(nombre)] and type(rb) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["W:" .. tostring(nombre)] = true
                if type(rb.swingTimer) ~= "table" then rb.swingTimer = {} end
                rb.swingTimer.enabled = true
                rb.swingTimer.showR = true
            end
            -- 14-12 (pedido suyo): bloque compacto en el centro, entre el marco del jugador y el del objetivo
            -- (referencia: Standalone Resource Bars, más fino). De arriba abajo: bufos de utilidad, cooldowns
            -- (iconos de 48), combos, energía, utilidad (30), golpes y casteo; todo de 250 de ancho, el de las
            -- filas de iconos. Recursos medio transparentes fuera de combate. Una vez por perfil (si luego lo
            -- mueve en Unlock Mode, se respeta).
            if not ElpingorUIDB.revisionVideo["L6:" .. tostring(nombre)] and type(rb) == "table" and type(cd) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L6:" .. tostring(nombre)] = true
                local ANCHO = 250
                local function Pon(t, y, h)
                    t.unlockPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = y }
                    t.width = ANCHO
                    if h then t.height = h end
                end
                for _, k in ipairs({ "primary", "secondary", "swingTimer", "castBar" }) do
                    if type(rb[k]) ~= "table" then rb[k] = {} end
                end
                local s, p = rb.secondary, rb.primary
                s.enabled = true; Pon(s, -127, 8); s.pipWidth = ANCHO; s.pipHeight = 8
                s.hideTextAtZero = true; s.textSize = 9                       -- combos: sin el «0»
                p.enabled = true; Pon(p, -139, 11); p.textFormat = "curpp"    -- energía: el número, no el %
                for _, t in ipairs({ s, p }) do t.oocFadeEnabled = true; t.oocAlpha = 0.5 end
                Pon(rb.swingTimer, -186, 8)                                   -- golpes (solo sale al atacar)
                Pon(rb.castBar, -200, 14)
                cd.cdmBarPositions = type(cd.cdmBarPositions) == "table" and cd.cdmBarPositions or {}
                cd.cdmBarPositions.cooldowns = { point = "CENTER", relPoint = "CENTER", x = 0, y = -98 }
                cd.cdmBarPositions.utility   = { point = "CENTER", relPoint = "CENTER", x = 0, y = -162 }
                if type(cd.cdmBars) == "table" and type(cd.cdmBars.bars) == "table" then
                    for i, b in pairs(cd.cdmBars.bars) do
                        if type(b) == "table" and (b.key == "cooldowns" or (b.key == nil and i == 1)) then b.iconSize = 48 end
                    end
                end
                -- Bufos de utilidad (Player Aura Bars) encima del bloque, sin pisar los cooldowns; y fuera del
                -- marco del jugador los que ya salen ahí (salían dos veces).
                local uf = prof.addons.EllesmereUIUnitFrames
                local pab = type(uf) == "table" and type(uf.playerAuraBars) == "table" and uf.playerAuraBars.customBuffBars
                if type(pab) == "table" then
                    for _, bar in pairs(pab) do
                        if type(bar) == "table" and bar.name == "Utilidad" then
                            bar.pos = { design = true, point = "CENTER", relPoint = "CENTER", x = 0, y = -57 }
                            if type(uf.player) == "table" and type(bar.spells) == "table" then
                                uf.player.buffBlacklist = type(uf.player.buffBlacklist) == "table" and uf.player.buffBlacklist or {}
                                for _, id in pairs(bar.spells) do uf.player.buffBlacklist[id] = true end
                            end
                        end
                    end
                end
            end
            -- 14-12 (segunda revisión, decisión suya): combos más visibles (10 de alto); sin la fila de
            -- distancia del temporizador (vacía cuerpo a cuerpo); el recurso solo en el centro (fuera del marco
            -- del jugador); y sin la barra vacía de maná en objetivo y foco cuando no tienen. Una vez por perfil.
            if not ElpingorUIDB.revisionVideo["L7:" .. tostring(nombre)] and type(rb) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L7:" .. tostring(nombre)] = true
                if type(rb.secondary) == "table" then rb.secondary.pipHeight = 10; rb.secondary.height = 10 end
                if type(rb.swingTimer) == "table" then rb.swingTimer.showR = false end
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" then
                    if type(uf.player) == "table" then uf.player.powerPosition = "none" end
                    for _, u in ipairs({ "target", "focus" }) do
                        if type(uf[u]) == "table" then uf[u].hideEmptyPower = true end
                    end
                end
            end
            -- 14-12 (tercera revisión, decisión suya): combos fuera del centro (van en la placa del enemigo);
            -- iconos más pequeños (42 y 26) y bloque de 220; los marcos de jugador y objetivo pegados al bloque
            -- con un margen pequeño. Una vez por perfil.
            if not ElpingorUIDB.revisionVideo["L8:" .. tostring(nombre)] and type(rb) == "table" and type(cd) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L8:" .. tostring(nombre)] = true
                local function Pon(k, y, h)
                    if type(rb[k]) ~= "table" then rb[k] = {} end
                    rb[k].unlockPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = y }
                    rb[k].width = 220
                    if h then rb[k].height = h end
                end
                if type(rb.secondary) == "table" then rb.secondary.enabled = false end
                Pon("primary", -128, 11)
                Pon("swingTimer", -169, 8)
                Pon("castBar", -182, 14)
                cd.cdmBarPositions = type(cd.cdmBarPositions) == "table" and cd.cdmBarPositions or {}
                cd.cdmBarPositions.cooldowns = { point = "CENTER", relPoint = "CENTER", x = 0, y = -100 }
                cd.cdmBarPositions.utility   = { point = "CENTER", relPoint = "CENTER", x = 0, y = -148 }
                if type(cd.cdmBars) == "table" and type(cd.cdmBars.bars) == "table" then
                    for i, b in pairs(cd.cdmBars.bars) do
                        if type(b) == "table" then
                            if b.key == "cooldowns" or (b.key == nil and i == 1) then b.iconSize = 42 end
                            if b.key == "utility" or (b.key == nil and i == 2) then b.iconSize = 26 end
                        end
                    end
                end
                local uf = prof.addons.EllesmereUIUnitFrames
                local ps = type(uf) == "table" and uf.positions
                if type(ps) == "table" then
                    -- marco de 170: borde interior a 120 del centro (bloque de 220 + margen de 10)
                    if type(ps.player) == "table" then ps.player.x = -205 end
                    if type(ps.target) == "table" then
                        local dx = 205 - (tonumber(ps.target.x) or 205)
                        ps.target.x = 205
                        if type(ps.targettarget) == "table" and tonumber(ps.targettarget.x) then
                            ps.targettarget.x = ps.targettarget.x + dx
                        end
                    end
                end
            end
            -- 14-12 (cuarta revisión): el icono del casteo va fuera de la barra (un cuadrado de su alto); para que
            -- barra + icono midan los 220 del bloque, la barra va 14 más corta. Una vez por perfil.
            if not ElpingorUIDB.revisionVideo["L9:" .. tostring(nombre)] and type(rb) == "table"
               and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L9:" .. tostring(nombre)] = true
                if type(rb.castBar) == "table" then
                    local h = tonumber(rb.castBar.height) or 14
                    rb.castBar.width = (rb.castBar.showIcon == false) and 220 or (220 - h)
                end
            end
            -- 14-12 (pedido suyo): sin la barra de recurso, la vida del jugador era más baja que vida + recurso del
            -- objetivo; ahora mide lo mismo que las dos juntas. Una vez por perfil.
            if not ElpingorUIDB.revisionVideo["L10:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L10:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" and type(uf.player) == "table" and uf.player.powerPosition == "none" then
                    local tg = type(uf.target) == "table" and uf.target or {}
                    uf.player.healthHeight = (tonumber(tg.healthHeight) or 24) + (tonumber(tg.powerHeight) or 8)
                end
            end
            -- 14-12: el número de energía era pequeño (10) y se perdía; blanco y de 12.
            if not ElpingorUIDB.revisionVideo["L11:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L11:" .. tostring(nombre)] = true
                if type(rb) == "table" and type(rb.primary) == "table" then
                    rb.primary.textSize = 12
                    rb.primary.textCustomColored = true
                    rb.primary.textFillR, rb.primary.textFillG, rb.primary.textFillB, rb.primary.textFillA = 1, 1, 1, 1
                end
            end
            -- 14-12 (su «ponlos de 30»): con otros talentos la fila de cooldowns pasa de 5 a 7 y a 42 se salía
            -- del bloque de 220 y pisaba el marco; a 30 caben 7 en el mismo ancho.
            if not ElpingorUIDB.revisionVideo["L12:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L12:" .. tostring(nombre)] = true
                if type(cd) == "table" and type(cd.cdmBars) == "table" and type(cd.cdmBars.bars) == "table" then
                    for i, b in ipairs(cd.cdmBars.bars) do
                        if type(b) == "table" and (b.key == "cooldowns" or (b.key == nil and i == 1)) then b.iconSize = 30 end
                    end
                end
            end
            -- 19-12 (captura de su amigo en una BG de 40): sin tamaño propio para 40, la banda salía con los marcos
            -- de grupo pequeño y tapaba media pantalla. Tamaño de 40 más pequeño (8 grupos x 72 = 576 de ancho).
            -- (20-12: era «L14», repetido con el de los bufos del objetivo; en perfiles ya instalados no se aplicaba.)
            if not ElpingorUIDB.revisionVideo["L16:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L16:" .. tostring(nombre)] = true
                local rf = prof.addons.EllesmereUIRaidFrames
                if type(rf) == "table" then
                    rf.raidSizeOverrides = type(rf.raidSizeOverrides) == "table" and rf.raidSizeOverrides
                        or { _topLeftAnchored = true, _cornerAnchored = true }
                    -- 22-12: solo si no hay ya un tamaño de 40: el que haya puesto cada uno se respeta.
                    if type(rf.raidSizeOverrides[40]) ~= "table" then
                        rf.raidSizeOverrides[40] = { offsetX = 0, offsetY = 0, width = 72, height = 34 }
                    end
                end
            end
            -- 14-12: FPS y ping en el minimapa (lo daba Naowh; ahora el de EllesmereUIMinimap).
            if not ElpingorUIDB.revisionVideo["L13:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L13:" .. tostring(nombre)] = true
                local mm = prof.addons.EllesmereUIMinimap
                if type(mm) == "table" then
                    mm.minimap = type(mm.minimap) == "table" and mm.minimap or {}
                    mm.minimap.showFPS = true
                    mm.minimap.fpsShowWorldMS = true
                end
            end
            -- 15-12 (pedido suyo): los bufos del enemigo en el marco del objetivo. Salían solo 4, de 22 y sin
            -- tiempo: un Escudo divino o un Bloque de hielo quedaban fuera si el enemigo llevaba Fortaleza, Marca...
            -- Ahora de 24 y con su cuenta atrás (cuántos y en qué filas lo fija L15).
            if not ElpingorUIDB.revisionVideo["L14:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L14:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" and type(uf.target) == "table" then
                    local t = uf.target
                    if t.showBuffs ~= false then
                        t.maxBuffs = math.max(tonumber(t.maxBuffs) or 4, 8)
                        t.buffSize = math.max(tonumber(t.buffSize) or 22, 24)
                        t.buffShowCooldownText = true
                        t.buffCooldownTextSize = 11
                    end
                end
            end
            -- 15-12 (pedido suyo: «cuando llegue al borde, una segunda fila hacia arriba»). El marco del objetivo
            -- mide 169: 8 bufos de 24 en una fila (199) se salían por encima del retrato. Ahora filas de 6
            -- (6×24 + 5 = 149) y hasta 12, que crecen hacia arriba (ancla arriba-izquierda, crecimiento auto).
            -- El del jugador (hasta 16 de 22 en una fila) se metía igual: filas de 7 (7×22 + 6 = 160).
            if not ElpingorUIDB.revisionVideo["L15:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L15:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" then
                    local t = uf.target
                    if type(t) == "table" and (t.buffAnchor or "topleft") == "topleft" then
                        t.maxBuffs = math.max(tonumber(t.maxBuffs) or 4, 12)
                        t.buffMaxPerRow = 6
                    end
                    local p = uf.player
                    if type(p) == "table" and (p.buffAnchor or "topleft") == "topleft" then
                        p.buffMaxPerRow = 7
                    end
                end
            end
            -- 20-12 (pedido suyo, «todos los tuyos»): los debufos del objetivo salían todos (hasta 20 de 30 en
            -- una fila) y se metían en el medidor. Ahora solo los del jugador, al ancho de la vida (marco de 170):
            -- filas de 6 de 27 (6×27 + 5 = 167) que bajan las que hagan falta (hasta 30). Bufos: en banda no se
            -- veían todos con 12; ahora hasta 32, filas de 7 de 23 (7×23 + 6 = 167) que suben.
            -- 23-12 (al amigo le seguía saliendo la fila larga con la 2.33): quien reinstaló con la 2.31 recuperó los
            -- valores viejos del paquete, pero las marcas L17 y L18 seguían puestas y ya no se aplicaban. Una vez por
            -- perfil: si todo sigue como lo traía ese paquete, se quitan. Lo que alguien haya cambiado se respeta.
            if not ElpingorUIDB.revisionVideo["L19:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L19:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                local t = type(uf) == "table" and uf.target
                if type(t) == "table" and not t.onlyPlayerDebuffs and not t.debuffMaxPerRow and t.debuffSize == 30 then
                    ElpingorUIDB.revisionVideo["L17:" .. tostring(nombre)] = nil
                end
                local p = type(uf) == "table" and uf.player
                if type(p) == "table" and p.buffSpells == nil and p.buffHasDuration == true then
                    ElpingorUIDB.revisionVideo["L18:" .. tostring(nombre)] = nil
                end
            end
            if not ElpingorUIDB.revisionVideo["L17:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L17:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                local t = type(uf) == "table" and uf.target
                if type(t) == "table" then
                    t.onlyPlayerDebuffs = true
                    t.debuffSize, t.debuffMaxPerRow, t.maxDebuffs = 27, 6, 30
                    t.debuffAnchor, t.debuffGrowth = "bottomleft", "auto"
                    if t.showBuffs ~= false then
                        t.buffSize, t.buffMaxPerRow, t.maxBuffs = 23, 7, 32
                    end
                end
            end
            -- 20-12 (pedido suyo): encima del marco del jugador, solo los bufos de banda (todas las familias de
            -- Forever: Fortaleza, Marca, Intelecto, Bendiciones, Grito...), frascos, elixires y Bien alimentado.
            -- Todos los demás, en la barra de arriba a la derecha, siempre a la vista (era «al pasar el ratón»)
            -- y en hasta 4 filas de 10. Los ids se sacan en el juego de las listas de EllesmereUI.
            if not ElpingorUIDB.revisionVideo["L18:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L18:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                if type(uf) == "table" then
                    local p = uf.player
                    local fam = EllesmereUI and EllesmereUI.FOREVER_BUFF_FAMILIES
                    local pre = EllesmereUI and EllesmereUI.BUFF_PRESETS and EllesmereUI.BUFF_PRESETS.spells
                    if type(p) == "table" and type(fam) == "table" then
                        local lista, visto = {}, {}
                        local function Mete(id)
                            if type(id) == "number" and not visto[id] then visto[id] = true; lista[#lista + 1] = id end
                        end
                        for _, f in pairs(fam) do
                            if type(f) == "table" and type(f.ids) == "table" then for _, id in ipairs(f.ids) do Mete(id) end end
                        end
                        local cons = type(pre) == "table" and pre.consumables
                        if type(cons) == "table" then
                            for id in pairs(cons) do if id ~= 433 and id ~= 430 then Mete(id) end end  -- sin comer/beber
                        end
                        for _, id in ipairs({ 19705, 19706, 19707, 19708, 19709, 19710, 19711, 24799, 25661,
                            18125, 18141, 18191, 18192, 18193, 18194, 22730, 23697, 25694, 25941 }) do Mete(id) end  -- Bien alimentado
                        p.buffShowAll, p.buffHasDuration = false, false
                        p.buffFilters, p.buffNegFilters = nil, nil
                        p.buffSpells = lista
                    end
                    local pab = uf.playerAuraBars
                    local db = type(pab) == "table" and pab.defaultBuffs
                    if type(db) == "table" then
                        db.visibility = "always"
                        db.iconsPerRow, db.maxRows, db.maxTotal = 10, 4, 40
                    end
                end
            end
            -- 25-12 (captura suya: los bufos cortados por el borde de arriba): la barra se coloca por su centro, y al
            -- pasar de 2 a 4 filas (L18) creció también hacia arriba y se salía 9 puntos. Quien instaló con la altura
            -- de antes (473) pasa a la de la base (443). Solo si se sale (media pantalla 540 - media barra 76 = 464).
            if not ElpingorUIDB.revisionVideo["L20:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L20:" .. tostring(nombre)] = true
                local uf = prof.addons.EllesmereUIUnitFrames
                local pab = type(uf) == "table" and uf.playerAuraBars
                local db = type(pab) == "table" and pab.defaultBuffs
                local pos = type(pab) == "table" and pab.buffsPos
                if type(db) == "table" and db.maxRows == 4 and type(pos) == "table" and pos.point == "CENTER"
                    and (pos.relPoint or "CENTER") == "CENTER" and type(pos.y) == "number" and pos.y > 464 then
                    pos.y = 443
                end
            end
            -- 25-12 (revisión): en 16:10 y 21:9 el paquete movía el minimapa pero no los bufos: en 16:10 quedaban
            -- 71 puntos metidos debajo del minimapa y en 21:9 a 354 de él. Se mueven lo mismo que el minimapa, solo si
            -- los dos siguen donde los puso el paquete (bufos en x 507, minimapa en 839,5 + la diferencia).
            if not ElpingorUIDB.revisionVideo["L21:" .. tostring(nombre)] and tostring(nombre):find("^ElpingorUI ") then
                ElpingorUIDB.revisionVideo["L21:" .. tostring(nombre)] = true
                local inst = ElpingorUIDB.instalado
                local dx = type(inst) == "table" and ({ ["21-9"] = 330, ["16-10"] = -96 })[inst.pantalla or ""]
                local uf, mm = prof.addons.EllesmereUIUnitFrames, prof.addons.EllesmereUIMinimap
                local pab = type(uf) == "table" and uf.playerAuraBars
                local pos = type(pab) == "table" and pab.buffsPos
                local mpos = type(mm) == "table" and type(mm.minimap) == "table" and mm.minimap.position
                if dx and type(pos) == "table" and pos.point == "CENTER" and (pos.relPoint or "CENTER") == "CENTER"
                    and type(pos.x) == "number" and math.abs(pos.x - 507) < 1
                    and type(mpos) == "table" and mpos.point == "CENTER" and type(mpos.x) == "number"
                    and math.abs(mpos.x - (839.5 + dx)) < 1 then
                    pos.x = pos.x + dx
                end
            end
        end
    end
    -- ProcDoc necesita el Cooldown Manager del juego encendido; se queda funcionando pero invisible.
    -- (cdmShownByDefault: si falta, ProcDoc vuelve a enseñarlo al cargar.) Vale para toda la cuenta.
    if Loaded("ProcDoc") and type(ProcDocDB) == "table" then
        ProcDocDB.globalVars = ProcDocDB.globalVars or {}
        ProcDocDB.globalVars.cdmHideBuffs = false   -- 13-12: el CDM de EllesmereUI vuelve y lee esos iconos; escondidos, salía vacío
        ProcDocDB.globalVars.cdmShownByDefault = true
        n = n + 1
    end
    return n
end

-- 25-11: los ajustes fijos (los de «una vez por perfil» incluidos) se ponen también al cargar ElpingorUI,
-- para que lleguen a quien solo actualiza (antes solo con Instalar o Arreglar: en la 2.6 no llegaban los
-- buffos sobre el marco). EllesmereUI ya cargó (OptionalDeps) y aún no creó sus marcos (PLAYER_LOGIN).
-- Naowh carga después: lo suyo se pone en su propio ADDON_LOADED.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(_, _, name)
        if name == "ElpingorUI" or name == "NaowhForever" then
            ElpingorUIDB = ElpingorUIDB or {}
            if ElpingorUIDB.instalado then pcall(AjustesFijos) end
        end
    end)
end

-- 22-12 (al brujo de su amigo no le entraban solas las habilidades nuevas en el bloque del centro). EllesmereUI
-- guarda una lista de habilidades escondidas por clase (__ghost_cd). Si la ficha de la clase no lleva la marca
-- _barFilterModelV6 y su lista ya tiene algo, mete ahí TODAS las demás, también las que aún no se han aprendido; y
-- al importar un perfil se copian las escondidas del que hubiera activo. Aquí, en los perfiles «ElpingorUI »:
--   · la marca se pone siempre, para que ese paso no vuelva a esconder nada;
--   · las escondidas se vacían UNA vez por perfil y clase (y otra al reinstalar). Lo que alguien esconda después se
--     respeta, y el orden y lo añadido a mano no se tocan.
local function SacarEscondidasCDM()
    local sa = type(EllesmereUIDB) == "table" and EllesmereUIDB.spellAssignments
    if type(sa) ~= "table" or type(sa.profiles) ~= "table" then return 0 end
    ElpingorUIDB.cdmEscondidas = ElpingorUIDB.cdmEscondidas or {}
    local hechas, n = ElpingorUIDB.cdmEscondidas, 0
    for nombre, perfil in pairs(sa.profiles) do
        if tostring(nombre):find("^ElpingorUI ") and type(perfil) == "table" and type(perfil.specProfiles) == "table" then
            for spec, ficha in pairs(perfil.specProfiles) do
                if type(ficha) == "table" then
                    ficha._barFilterModelV6 = true
                    ficha._importGhostMode = nil
                    local clave = tostring(nombre) .. ":" .. tostring(spec)
                    if not hechas[clave] then
                        hechas[clave] = true
                        local g = type(ficha.barSpells) == "table" and ficha.barSpells.__ghost_cd
                        local lista = type(g) == "table" and g.assignedSpells
                        if type(lista) == "table" then
                            for i = #lista, 1, -1 do
                                local id = lista[i]
                                local suya = type(g.customSpellIDs) == "table" and g.customSpellIDs[id]
                                if type(id) == "number" and id > 0 and not suya then table.remove(lista, i); n = n + 1 end
                            end
                        end
                    end
                end
            end
        end
    end
    return n
end
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, _, name)
        if name ~= "ElpingorUI" then return end
        self:UnregisterEvent("ADDON_LOADED")
        if not (ElpingorUIDB and ElpingorUIDB.instalado) then return end
        local ok, n = pcall(SacarEscondidasCDM)
        if ok and n > 0 then
            C_Timer.After(6, function()
                print(P .. "el bloque del centro tenía " .. n .. " habilidades escondidas: ya salen solas al aprenderlas.")
            end)
        end
    end)
end

-- 02-12 · EllesmereUI 10 saca en una instalación nueva su asistente de inicio y un aviso de la 10.0, y
-- taparían a nuestro instalador. EllesmereUI ya cargó (OptionalDeps) y decidió en su ADDON_LOADED; la
-- ventana sale después de PLAYER_LOGIN. Si ElpingorUI aún no está instalado, se cierra aquí: el perfil
-- que importa nuestro instalador ya trae todo lo que el asistente iba a preguntar.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, _, name)
        if name ~= "ElpingorUI" then return end
        self:UnregisterEvent("ADDON_LOADED")
        if ElpingorUIDB and ElpingorUIDB.instalado then return end
        local W = EllesmereUI and EllesmereUI._SetupWizard
        if W and W.Settle and (EllesmereUI._setupWizardDue or EllesmereUI._styleChoicePending) then
            pcall(W.Settle)
        end
        if type(EllesmereUIDB) == "table" then EllesmereUIDB.release10IntroShown = true end
    end)
end

-- El perfil de Naowh de Elpingor (Datos.lua, naowh) dentro del perfil que usa este personaje.
local function PerfilNaowh(datos)
    if not (datos and Loaded("NaowhForever") and type(NaowhForeverDB) == "table") then return false end
    local api = _G.NaowhForever_API
    local nombre = api and api.GetCurrentProfileKey and api:GetCurrentProfileKey() or "Default"
    NaowhForeverDB.profiles = NaowhForeverDB.profiles or {}
    if type(NaowhForeverDB.profiles[nombre]) ~= "table" then NaowhForeverDB.profiles[nombre] = {} end
    Merge(NaowhForeverDB.profiles[nombre], DeepCopy(datos))
    return true
end

-------------------------------------------------------------------------------
--  Pendientes (25-11). Un addon que el instalador ENCIENDE no está cargado al pulsar Instalar, así que sus
--  ajustes no se podían escribir y se quedaba de fábrica (PC de un amigo: Naowh, BBF, Capping, ProcDoc...).
--  Lo que falta queda apuntado en ElpingorUIDB.pendiente y se pone en cuanto ese addon carga (tras el
--  ReloadUI). ElpingorUIDB.puesto recuerda lo ya puesto: /elpingor fix solo completa lo que nunca se puso.
-------------------------------------------------------------------------------
local FIJOS_ADDONS = { "NaowhForever", "EllesmereUI", "ProcDoc" }
local aplicadosAlCargar = 0

local function Apuntar(clave)
    ElpingorUIDB.pendiente = ElpingorUIDB.pendiente or {}
    ElpingorUIDB.pendiente[clave] = true
end

local function Puesto(clave)
    ElpingorUIDB.puesto = ElpingorUIDB.puesto or {}
    ElpingorUIDB.puesto[clave] = true
    if ElpingorUIDB.pendiente then ElpingorUIDB.pendiente[clave] = nil end
end

local function AplicarPendiente()
    local p = ElpingorUIDB and ElpingorUIDB.pendiente
    local D = p and Datos()
    if not (p and D) then return 0 end
    local n = 0
    local sv = D.sv[ElpingorUIDB.pendientePantalla or "16-9"] or D.sv["16-9"]
    for _, o in ipairs(OTROS) do
        if p[o.var] and sv[o.var] and Loaded(o.addon) then
            if type(_G[o.var]) ~= "table" then _G[o.var] = {} end
            Merge(_G[o.var], sv[o.var])
            Puesto(o.var)
            n = n + 1
        end
    end
    if p.naowh and PerfilNaowh(D.naowh) then Puesto("naowh") n = n + 1 end
    if p.fijos then
        AjustesFijos()
        local faltan = false
        for _, a in ipairs(FIJOS_ADDONS) do
            if Existe(a) and not Loaded(a) then faltan = true end
        end
        if not faltan then Puesto("fijos") end
        n = n + 1
    end
    if next(p) == nil then ElpingorUIDB.pendiente = nil end
    return n
end

-- Apunta como pendiente todo lo de estos grupos que aún no se ha puesto (o todo, si «todo»).
local function ApuntarTodo(opc, todo)
    local puesto = ElpingorUIDB.puesto or {}
    for _, o in ipairs(OTROS) do
        if opc[o.grupo] and (todo or not puesto[o.var]) then Apuntar(o.var) end
    end
    if opc.interfaz then
        if todo or not puesto.naowh then Apuntar("naowh") end
        Apuntar("fijos")
    end
end

-- Al cargar cada addon: lo suyo se escribe antes de que se inicie (ElpingorUI carga antes que Naowh o
-- ProcDoc y se apuntó antes al evento). Lo de los que cargan antes que ElpingorUI (OptionalDeps) se pone
-- al cargar ElpingorUI y pide una recarga más, por si ya habían leído sus ajustes.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(_, event, name)
        if event == "PLAYER_LOGIN" then
            local n = 0
            if ElpingorUIDB and ElpingorUIDB.pendiente then
                local ok, r = pcall(AplicarPendiente)
                n = ok and r or 0
            end
            -- lo que siga pendiente es de un addon que no carga en este personaje: no se repite en cada
            -- entrada (/elpingor fix lo vuelve a intentar)
            if ElpingorUIDB then ElpingorUIDB.pendiente = nil end
            if aplicadosAlCargar > 0 or n > 0 then
                C_Timer.After(3, function() StaticPopup_Show("ELPINGORUI_RECARGAR_PENDIENTE") end)
            end
            aplicadosAlCargar = 0
            return
        end
        if not (ElpingorUIDB and ElpingorUIDB.pendiente) then return end
        local ok, n = pcall(AplicarPendiente)
        if ok and name == "ElpingorUI" then aplicadosAlCargar = aplicadosAlCargar + (n or 0) end
    end)
end

StaticPopupDialogs["ELPINGORUI_RECARGAR_PENDIENTE"] = {
    text = "ElpingorUI: ya están puestos los ajustes de los addons que se acaban de encender.\nRecarga una vez para terminar.",
    button1 = "Recargar", button2 = "Luego",
    OnAccept = function() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Diseño del Modo edición de la Clásica (cadena exportada en Datos.lua, si la hay): se añade a los diseños
-- de la cuenta con el nombre «ElpingorUI Clásica» y Clasica.lua lo activa en el siguiente arranque.
local DISENO = "ElpingorUI Clásica"
local function ImportarDiseno(str)
    if type(str) ~= "string" or str == "" then return false end
    -- Mejor con la función de EllesmereUI (adapta el diseño, respeta el máximo de diseños y lo activa;
    -- Instalar recarga justo después, como pide para no dejar el Modo edición contaminado).
    if EllesmereUI and EllesmereUI.ApplyPresetEditMode then
        return EllesmereUI.ApplyPresetEditMode(str, DISENO) and "activo" or false
    end
    if not (C_EditMode and C_EditMode.ConvertStringToLayoutInfo and C_EditMode.GetLayouts) then return false end
    local info = C_EditMode.GetLayouts()
    if not (info and info.layouts) then return false end
    for _, l in ipairs(info.layouts) do if l.layoutName == DISENO then return true end end
    local ok, nuevo = pcall(C_EditMode.ConvertStringToLayoutInfo, str)
    if not (ok and nuevo) then return false end
    nuevo.layoutName = DISENO
    nuevo.layoutType = Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or nuevo.layoutType
    info.layouts[#info.layouts + 1] = nuevo
    C_EditMode.SaveLayouts(info)
    return true
end

-------------------------------------------------------------------------------
--  Instalar / volver
-------------------------------------------------------------------------------
local function GuardarCopia()
    local db = EllesmereUIDB
    local copia = { fecha = date("%Y-%m-%d %H:%M"), sv = {} }
    if db then
        copia.activeProfile = db.activeProfile
        copia.specProfiles = DeepCopy(db.specProfiles)
        copia.ppUIScale = db.ppUIScale
    end
    for _, o in ipairs(OTROS) do copia.sv[o.var] = DeepCopy(_G[o.var]) end
    -- 3.0: estado de los addons que el instalador puede tocar, para devolverlos al volver
    copia.addons = {}
    local encender, apagar = PlanAddons()
    for _, a in ipairs(encender) do copia.addons[a] = false end
    for _, a in ipairs(apagar) do copia.addons[a] = true end
    -- 24-11: el perfil de Naowh que tenía este personaje, para devolverlo al volver
    local api = _G.NaowhForever_API
    if type(NaowhForeverDB) == "table" and type(NaowhForeverDB.profiles) == "table" then
        local nombre = api and api.GetCurrentProfileKey and api:GetCurrentProfileKey() or "Default"
        copia.naowh = { nombre = nombre, perfil = DeepCopy(NaowhForeverDB.profiles[nombre]) }
    end
    ElpingorUIDB.copia = copia
end

local function Instalar(pantalla, opc)
    if InCombatLockdown() then print(P .. "sal de combate para instalar.") return end
    local D = Datos()
    if not D then print(P .. "faltan los datos del instalador (addon ElpingorUI_Datos).") return end
    ElpingorUIDB = ElpingorUIDB or {}
    if not ElpingorUIDB.copia then GuardarCopia() end   -- la copia es de lo que había ANTES de ElpingorUI

    local fallos = {}
    if opc.interfaz then
        if not (EllesmereUI and EllesmereUI.ImportProfileSilent) then
            fallos[#fallos + 1] = "EllesmereUI no está cargado"
        else
            if EllesmereUI.RegisterExternalInstaller then EllesmereUI.RegisterExternalInstaller("ElpingorUI") end
            for _, e in ipairs(D.eui[pantalla]) do
                local ok, err = EllesmereUI.ImportProfileSilent({
                    importString = e.str, profileName = e.name,
                    applyUIScale = true, autoAssignSpecs = true, cleanSlate = true,
                })
                if not ok then fallos[#fallos + 1] = e.name .. " (" .. tostring(err) .. ")" end
                -- 23-12: es un perfil nuevo: sus ajustes de «una vez» se vuelven a poner (si no, reinstalar los perdía)
                for clave in pairs(ElpingorUIDB.revisionVideo or {}) do
                    if clave:match("^%w+:(.*)$") == e.name then ElpingorUIDB.revisionVideo[clave] = nil end
                end
                -- 22-12: el perfil recién importado hereda las escondidas del que estaba activo: se vacían al recargar
                for clave in pairs(ElpingorUIDB.cdmEscondidas or {}) do
                    if clave:sub(1, #e.name + 1) == e.name .. ":" then ElpingorUIDB.cdmEscondidas[clave] = nil end
                end
            end
        end
    end
    if #fallos > 0 then
        print(P .. "no se pudo instalar: " .. table.concat(fallos, ", ") .. ". Haz una captura y mándasela a Elpingor.")
        return
    end
    if ElpingorUIDB.barrasEUI == nil then ElpingorUIDB.barrasEUI = true end   -- 01-12 (Elpingor): barras de EllesmereUI de serie; false = eligió Blizzard
    if opc.addons then AplicarAddons() end
    -- 25-11: todo lo de los grupos marcados se pone ahora en los addons ya cargados; lo de los que se acaban
    -- de encender, en cuanto carguen tras la recarga (Pendientes)
    ElpingorUIDB.pendiente = nil
    ElpingorUIDB.marcosBlizzard = nil   -- 25-11: (re)instalar vuelve a la base: marcos de EllesmereUI
    ElpingorUIDB.pendientePantalla = pantalla
    ApuntarTodo(opc, true)
    AplicarPendiente()
    if opc.interfaz then
        local r = ImportarDiseno(D.editmode)
        if r == "activo" then ElpingorUIDB.disenoClasica30 = true      -- ya activo; se recarga abajo
        elseif r then ElpingorUIDB.disenoClasica30 = nil end            -- que Clasica.lua lo ofrezca al recargar
    end
    ElpingorUIDB.bbfEstilo = nil             -- el estilo de BBF se vuelve a poner (Estilo.lua)
    ElpingorUIDB.instalado = { version = C_AddOns.GetAddOnMetadata("ElpingorUI", "Version"), pantalla = pantalla,
        fecha = date("%Y-%m-%d %H:%M"), addons = opc.addons and true or false,
        opc = { interfaz = opc.interfaz, bg = opc.bg, misiones = opc.misiones, addons = opc.addons } }
    ElpingorUIDB.omitido = nil
    ReloadUI()
end

local function Volver()
    if InCombatLockdown() then print(P .. "sal de combate.") return end
    local c = ElpingorUIDB and ElpingorUIDB.copia
    if not c then print(P .. "no hay copia guardada.") return end
    local db = EllesmereUIDB
    if db then
        db.specProfiles = DeepCopy(c.specProfiles) or {}
        db.ppUIScale = c.ppUIScale
        if c.activeProfile and db.profiles and db.profiles[c.activeProfile] then db.activeProfile = c.activeProfile end
    end
    for _, o in ipairs(OTROS) do
        if Loaded(o.addon) then
            local old = c.sv[o.var]
            local cur = _G[o.var]
            if type(cur) == "table" and type(old) == "table" then
                for k in pairs(cur) do cur[k] = nil end
                Merge(cur, old)
            else
                _G[o.var] = DeepCopy(old)
            end
        end
    end
    for a, on in pairs(c.addons or {}) do
        if on then C_AddOns.EnableAddOn(a) else C_AddOns.DisableAddOn(a) end
    end
    if c.naowh and type(c.naowh.perfil) == "table" and type(NaowhForeverDB) == "table"
        and type(NaowhForeverDB.profiles) == "table" then
        local cur = NaowhForeverDB.profiles[c.naowh.nombre]
        if type(cur) == "table" then
            for k in pairs(cur) do cur[k] = nil end
            Merge(cur, c.naowh.perfil)
        else
            NaowhForeverDB.profiles[c.naowh.nombre] = DeepCopy(c.naowh.perfil)
        end
    end
    ElpingorUIDB.instalado = nil
    ElpingorUIDB.copia = nil
    ElpingorUIDB.omitido = true
    ReloadUI()
end

-------------------------------------------------------------------------------
--  Ventana
-------------------------------------------------------------------------------
local win
local function Texto(parent, size, txt, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local font = fs:GetFont()
    fs:SetFont(font, size, "")
    fs:SetText(txt)
    if r then fs:SetTextColor(r, g, b) end
    return fs
end

local function Boton(parent, w, txt, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 26)
    b:SetText(txt)
    b:SetScript("OnClick", fn)
    return b
end

local function Casilla(parent, txt, sub)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(26, 26)
    c:SetChecked(true)
    local t = Texto(c, 13, txt)
    t:SetPoint("LEFT", c, "RIGHT", 4, 6)
    local s = Texto(c, 11, sub, 0.7, 0.7, 0.7)
    s:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2)
    -- 25-11: que no se salga de la ventana (la de «Interfaz Clásica» era muy larga)
    s:SetWidth(480); if s.SetJustifyH then s:SetJustifyH("LEFT") end
    return c
end

-- 22-12: reinstalar borra lo que cada uno haya cambiado, así que se pregunta antes. Actualizar ya no pasa por aquí.
StaticPopupDialogs["ELPINGORUI_REINSTALAR"] = {
    text = "ElpingorUI: reinstalar pone la interfaz de cero.\nPerderás lo que hayas cambiado a mano: posiciones, tamaños, barras y ajustes.\n\nPara actualizar NO hace falta: las novedades ya están puestas.",
    button1 = "Reinstalar", button2 = "Cancelar",
    OnAccept = function(_, data) data() end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
}

local function Crear()
    win = CreateFrame("Frame", "ElpingorUIInstalador", UIParent, "BackdropTemplate")
    win:SetSize(560, 520)
    win:SetPoint("CENTER", 0, 40)
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    win:SetBackdropColor(0.04, 0.05, 0.07, 0.96)
    win:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
    tinsert(UISpecialFrames, "ElpingorUIInstalador")   -- se cierra con Esc

    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    local title = Texto(win, 26, "ElpingorUI", ACCENT[1], ACCENT[2], ACCENT[3])
    title:SetPoint("TOP", 0, -18)
    local ver = Texto(win, 11, "Instalador · versión " .. (C_AddOns.GetAddOnMetadata("ElpingorUI", "Version") or "?"), 0.7, 0.7, 0.7)
    ver:SetPoint("TOP", title, "BOTTOM", 0, -2)
    local credito = Texto(win, 12, CREDITO)
    credito:SetPoint("TOP", ver, "BOTTOM", 0, -10)
    local redes = Texto(win, 11, REDES, 0.7, 0.7, 0.7)
    redes:SetPoint("TOP", credito, "BOTTOM", 0, -4)

    -- Pantalla
    local lp = Texto(win, 13, "Tu pantalla:")
    lp:SetPoint("TOPLEFT", 28, -128)
    win.pantalla = DetectarPantalla()
    win.botonesPantalla = {}
    local prev
    for _, k in ipairs(PANTALLAS) do
        local b = Boton(win, 130, NOMBRE_PANTALLA[k], function()
            win.pantalla = k; win:Refrescar()
        end)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 8, 0) else b:SetPoint("TOPLEFT", lp, "BOTTOMLEFT", 0, -6) end
        win.botonesPantalla[k] = b
        prev = b
    end
    local auto = Texto(win, 11, "(detectada sola; cámbiala si no es la tuya)", 0.7, 0.7, 0.7)
    auto:SetPoint("TOPLEFT", win.botonesPantalla["16-9"], "BOTTOMLEFT", 0, -4)

    -- Qué instalar
    win.cInterfaz = Casilla(win, "Interfaz Clásica", "Marcos de EllesmereUI, barras de Blizzard y lo demás con EllesmereUI (9 clases)")
    win.cInterfaz:SetPoint("TOPLEFT", 26, -205)
    win.cBG = Casilla(win, "Campos de batalla y arena", "Tiempos de bases (Capping) y barras de los enemigos con abalorio y DR (BattleGroundEnemies)")
    win.cBG:SetPoint("TOPLEFT", win.cInterfaz, "BOTTOMLEFT", 0, -14)
    win.cMis = Casilla(win, "Misiones", "Questie y la columna de reagentes, colocados")
    win.cMis:SetPoint("TOPLEFT", win.cBG, "BOTTOMLEFT", 0, -14)
    win.cAddons = Casilla(win, "Addons", "Encender los que hacen falta y apagar los que sobran (no se borra nada):")
    win.cAddons:SetPoint("TOPLEFT", win.cMis, "BOTTOMLEFT", 0, -14)
    win.lAddons = Texto(win, 11, "", 0.85, 0.75, 0.5)
    win.lAddons:SetPoint("TOPLEFT", win.cAddons, "BOTTOMLEFT", 30, -4)
    win.lAddons:SetWidth(490)
    if win.lAddons.SetJustifyH then win.lAddons:SetJustifyH("LEFT") end

    local nota = Texto(win, 11, "Se recarga la interfaz al terminar. Lo de antes se guarda: puedes volver cuando quieras.", 0.7, 0.7, 0.7)
    nota:SetPoint("BOTTOM", 0, 58)

    win.instalar = Boton(win, 200, "Instalar", function()
        local pantalla = win.pantalla
        local opc = { interfaz = win.cInterfaz:GetChecked(), bg = win.cBG:GetChecked(),
            misiones = win.cMis:GetChecked(), addons = win.cAddons:GetChecked() }
        if not ElpingorUIDB.instalado then Instalar(pantalla, opc) return end
        local dlg = StaticPopup_Show("ELPINGORUI_REINSTALAR")
        if dlg then dlg.data = function() Instalar(pantalla, opc) end end
    end)
    win.instalar:SetPoint("BOTTOM", 0, 20)
    win.ahora = Boton(win, 110, "Ahora no", function()
        ElpingorUIDB.omitido = true; win:Hide()
        print(P .. "puedes abrir el instalador cuando quieras con /elpingor")
    end)
    win.ahora:SetPoint("RIGHT", win.instalar, "LEFT", -10, 0)
    win.volver = Boton(win, 150, "Volver a mi interfaz", Volver)
    win.volver:SetPoint("LEFT", win.instalar, "RIGHT", 10, 0)
    -- 13-12: fuera la opción «Marcos de Blizzard» (y BetterBlizzFrames del paquete), con su sí. El botón solo
    -- sale a quien ya los tenía de Blizzard, para que pueda volver a los de EllesmereUI (/elpingor marcos).
    win.barras = Boton(win, 150, "", function() win:Hide() SlashCmdList.ELPINGORUI("barras") end)
    win.barras:SetPoint("TOPLEFT", 10, -10)
    win.marcos = Boton(win, 150, "Marcos de EllesmereUI", function() win:Hide() SlashCmdList.ELPINGORUI("marcos") end)
    win.marcos:SetPoint("TOPLEFT", win.barras, "BOTTOMLEFT", 0, -4)

    function win:Refrescar()
        for k, b in pairs(self.botonesPantalla) do
            if k == self.pantalla then b:LockHighlight() else b:UnlockHighlight() end
        end
        self.volver:SetEnabled(ElpingorUIDB.copia ~= nil)
        local inst = ElpingorUIDB.instalado
        self.instalar:SetText(inst and "Reinstalar" or "Instalar")   -- 22-12: actualizar es solo (PLAYER_LOGIN)
        self.lAddons:SetText(TextoPlan())
        self.marcos:SetShown(ElpingorUIDB.marcosBlizzard and true or false)
        self.barras:SetText(ElpingorUIDB.barrasEUI and "Barras de Blizzard" or "Barras de EllesmereUI")
    end
end

-- /elpingor fix: arreglo rápido sin reinstalar: addons de la Clásica, estilo de BBF y diseño del Modo edición.
StaticPopupDialogs["ELPINGORUI_RECARGAR_FIX"] = {
    text = "ElpingorUI: arreglo preparado.\nRecarga para aplicarlo.",
    button1 = "Recargar", button2 = "Luego",
    OnAccept = function() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function Arreglar()
    if InCombatLockdown() then print(P .. "sal de combate.") return end
    ElpingorUIDB = ElpingorUIDB or {}
    local n = AplicarAddons()
    -- 25-11: completa lo que nunca se llegó a poner (addons que estaban apagados al instalar: Naowh, BBF,
    -- Capping...). Lo ya puesto no se pisa. Sin instalar antes, usa todos los grupos y la pantalla detectada.
    local inst = ElpingorUIDB.instalado
    local opc = inst and inst.opc or { interfaz = true, bg = true, misiones = true, addons = true }
    ElpingorUIDB.pendientePantalla = inst and inst.pantalla or DetectarPantalla()
    ApuntarTodo(opc, false)
    local m = AplicarPendiente()   -- los cargados, ya; los recién encendidos, al recargar
    ElpingorUIDB.bbfEstilo = nil
    ElpingorUIDB.disenoClasica30 = nil
    print(P .. "arreglo: " .. n .. " addons encendidos o apagados, " .. m .. " ajustes puestos; lo de los addons recién encendidos se pone al recargar.")
    StaticPopup_Show("ELPINGORUI_RECARGAR_FIX")
end

-- 25-11: marcos de unidad de EllesmereUI o de Blizzard (con BetterBlizzFrames). EllesmereUI no trae botón
-- para cambiar la fuente del marco (su engranaje «Frame Source» no se dibuja), así que se cambia aquí.
local UNIDADES = { "player", "target", "focus", "pet", "targettarget", "boss" }
StaticPopupDialogs["ELPINGORUI_MARCOS"] = {
    text = "%s",
    button1 = "Cambiar y recargar", button2 = "Cancelar",
    OnAccept = function(_, data) data() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function MarcosEUI() return not (ElpingorUIDB and ElpingorUIDB.marcosBlizzard) end
local function CambiarMarcos(aEUI)
    if InCombatLockdown() then print(P .. "sal de combate.") return end
    local m = EllesmereUI and EllesmereUI._ModuleNS and EllesmereUI._ModuleNS.EllesmereUIUnitFrames
    local p = m and m.db and m.db.profile
    if aEUI and not p then
        print(P .. "los marcos de EllesmereUI no están cargados: enciende «EllesmereUI Unit Frames» en AddOns.")
        return
    end
    local texto = aEUI
        and "Pasar a los marcos de unidad de EllesmereUI?\nSe apaga BetterBlizzFrames. La primera vez salen en su sitio por defecto: colócalos con /unlock."
        or "Volver a los marcos de Blizzard con BetterBlizzFrames (los de ElpingorUI)?"
    local dlg = StaticPopup_Show("ELPINGORUI_MARCOS", texto)
    if not dlg then return end
    dlg.data = function()
        if p then
            p.frameSource = p.frameSource or {}
            p.enabledFrames = p.enabledFrames or {}
            for _, u in ipairs(UNIDADES) do
                p.frameSource[u] = aEUI and "eui" or "blizzard"
                p.enabledFrames[u] = true
            end
            -- 25-11: sin BetterBlizzFrames hace falta la barra de lanzamiento de EllesmereUI (la del jugador
            -- viene apagada de fábrica); la del objetivo y la del foco también, por si el perfil las apagó.
            for _, u in ipairs({ "player", "target", "focus" }) do
                if type(p[u]) ~= "table" then p[u] = {} end
            end
            -- La barra del jugador es la de «Resource & Cast Bars» (con retraso y texto, como al principio);
            -- la del marco del jugador se queda apagada para que no salgan dos.
            p.player.showPlayerCastbar = false
            -- 25-11: los marcos de EllesmereUI van al MISMO sitio que los de Blizzard que se ven ahora (centro con
            -- centro, en unidades de UIParent, como los guarda EllesmereUI). Al volver no hace falta nada: el
            -- diseño del Modo edición de Blizzard no se toca.
            if aEUI then
                local BLIZ = { player = "PlayerFrame", target = "TargetFrame", focus = "FocusFrame",
                    pet = "PetFrame", targettarget = "TargetFrameToT", boss = "Boss1TargetFrame" }
                local ux, uy = UIParent:GetCenter()
                local ues = UIParent:GetEffectiveScale()
                p.positions = p.positions or {}
                for u, nombre in pairs(BLIZ) do
                    local f = _G[nombre]
                    local ok, cx, cy = pcall(function() return f:GetCenter() end)
                    if ok and cx and cy and ux then
                        local k = f:GetEffectiveScale() / ues
                        p.positions[u] = { point = "CENTER", relPoint = "CENTER",
                            x = math.floor((cx * k - ux) + 0.5), y = math.floor((cy * k - uy) + 0.5) }
                    end
                end
                -- Barra de lanzamiento del jugador: donde estaba la de Blizzard (entre los dos marcos en el
                -- diseño de ElpingorUI); si no se puede leer, en medio del jugador y el objetivo.
                local cbf = _G.PlayerCastingBarFrame or _G.CastingBarFrame
                local ok, cx, cy = pcall(function() return cbf:GetCenter() end)
                local a, b = p.positions.player, p.positions.target
                if ok and cx and cy then
                    local k = cbf:GetEffectiveScale() / ues
                    p.positions.playerCastbar = { point = "CENTER", relPoint = "CENTER",
                        x = math.floor((cx * k - ux) + 0.5), y = math.floor((cy * k - uy) + 0.5) }
                elseif a and b then
                    p.positions.playerCastbar = { point = "CENTER", relPoint = "CENTER",
                        x = math.floor((a.x + b.x) / 2 + 0.5), y = math.floor((a.y + b.y) / 2 + 0.5) }
                end
                -- Barra de lanzamiento de «Resource & Cast Bars»: solo ella (lo demás de ese módulo lo hace Naowh),
                -- con el retraso (latencia) y su texto, del tamaño que tenía la de BetterBlizzFrames (220x16 a
                -- escala 1,2) y en el sitio de la de Blizzard.
                local nombre = EllesmereUIDB and EllesmereUIDB.activeProfile or "Default"
                local prof = EllesmereUIDB and type(EllesmereUIDB.profiles) == "table" and EllesmereUIDB.profiles[nombre]
                if type(prof) == "table" then
                    prof.addons = prof.addons or {}
                    prof.addons.EllesmereUIResourceBars = prof.addons.EllesmereUIResourceBars or {}
                    local rb = prof.addons.EllesmereUIResourceBars
                    for _, k in ipairs({ "health", "primary", "secondary", "gcdBar", "swingTimer" }) do
                        if type(rb[k]) ~= "table" then rb[k] = {} end
                        rb[k].enabled = false
                    end
                    if type(rb.castBar) ~= "table" then rb.castBar = {} end
                    local c = rb.castBar
                    c.enabled = true; c.latencyEnabled = true; c.latencyShowText = true
                    c.width = 264; c.height = 19
                    local pc = p.positions.playerCastbar
                    if pc then c.unlockPos = { point = "CENTER", relPoint = "CENTER", x = pc.x, y = pc.y } end
                end
            end
            if aEUI then p.target.showCastbar = true; p.focus.showCastbar = true end
            -- El perfil de ElpingorUI deja las barras de EllesmereUI transparentes (relleno, fondo y borde a 0)
            -- porque no se usaban: se veía solo el icono y el nombre del hechizo. Se les devuelve lo de fábrica.
            if aEUI then
                for _, u in ipairs({ "player", "target", "focus" }) do
                    local s = p[u]
                    if s.castFillOpacity == 0 then s.castFillOpacity = 100 end
                    if s.castBgAlpha == 0 then s.castBgAlpha = 0.5 end
                    if s.castBorderAlpha == 0 then s.castBorderAlpha = 1 end
                end
            end
        end
        ElpingorUIDB.marcosBlizzard = (not aEUI) or nil
        if Existe("BetterBlizzFrames") then
            if aEUI then C_AddOns.DisableAddOn("BetterBlizzFrames") else C_AddOns.EnableAddOn("BetterBlizzFrames") end
        end
        if Existe("EllesmereUIResourceBars") then
            if aEUI then C_AddOns.EnableAddOn("EllesmereUIResourceBars") else C_AddOns.DisableAddOn("EllesmereUIResourceBars") end
        end
        ElpingorUIDB.bbfEstilo = nil
        ReloadUI()
    end
end

-- 26-11: barras de acción de EllesmereUI en vez de las de Blizzard, para quien las prefiera (/elpingor barras).
-- Con ElpingorUIDB.barrasEUI, ElpingorUI deja de apagarlas (Clasica.lua y la lista de addons).
local function CambiarBarras()
    if InCombatLockdown() then print(P .. "sal de combate.") return end
    local aEUI = not ElpingorUIDB.barrasEUI
    local texto = aEUI
        and "Usar las barras de acción de EllesmereUI?\nSustituyen a las de Blizzard. Se colocan y configuran en /eui (Action Bars) y con /unlock."
        or "Volver a las barras de acción de Blizzard (las de ElpingorUI, con el Modo edición)?"
    local dlg = StaticPopup_Show("ELPINGORUI_MARCOS", texto)
    if dlg then
        dlg.data = function()
            ElpingorUIDB.barrasEUI = aEUI   -- false = Blizzard elegido a mano: se respeta al reinstalar
            if ElpingorUIDB.addonsPedido then
                ElpingorUIDB.addonsPedido["EllesmereUIActionBars:on"] = nil
                ElpingorUIDB.addonsPedido["EllesmereUIActionBars:off"] = nil
            end
            if aEUI then C_AddOns.EnableAddOn("EllesmereUIActionBars") else C_AddOns.DisableAddOn("EllesmereUIActionBars") end
            ReloadUI()
        end
    end
end

local function Abrir()
    ElpingorUIDB = ElpingorUIDB or {}
    if not win then Crear() end
    win:Refrescar()
    win:Show()
end

SLASH_ELPINGORUI1 = "/elpingor"
SLASH_ELPINGORUI2 = "/elpingorui"
SlashCmdList.ELPINGORUI = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "fix" or msg == "arreglar" then Arreglar()
    elseif msg == "marcos" then
        -- 13-12: ya solo se puede volver a los de EllesmereUI; los de Blizzard no se ofrecen.
        if MarcosEUI() then print(P .. "ya usas los marcos de EllesmereUI.") else CambiarMarcos(true) end
    elseif msg == "barras" then CambiarBarras()
    elseif msg == "buffs" then
        -- 28-11: interruptor de la fila de buffos del marco: solo de combate <-> como estaba.
        -- Se aplica al recargar, en AjustesFijos, antes de que EllesmereUI lea sus ajustes.
        if InCombatLockdown() then print(P .. "sal de combate.") return end
        local puestos = ElpingorUIDB.buffsCombate and next(ElpingorUIDB.buffsCombate) and not ElpingorUIDB.buffsDevueltos
        if puestos then
            ElpingorUIDB.buffsDevolver = true
        else
            ElpingorUIDB.buffsCombate, ElpingorUIDB.buffsDevueltos = nil, nil
        end
        Apuntar("fijos")
        ReloadUI()
    else Abrir() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    ElpingorUIDB = ElpingorUIDB or {}
    if ElpingorUIDB.instalado and ElpingorUIDB.instalado.fecha and not ElpingorUIDB.instalado.avisado then
        ElpingorUIDB.instalado.avisado = true
        print(P .. "instalada (pantalla " .. NOMBRE_PANTALLA[ElpingorUIDB.instalado.pantalla] .. "). Instalador: /elpingor")
    end
    -- 22-12 (a su amigo «Actualizar» le borró todo lo que tenía colocado): actualizar ya no reinstala. Las novedades
    -- llegan solas por AjustesFijos (ADDON_LOADED), cada una UNA vez, y lo demás de cada uno no se toca. Aquí solo
    -- se apunta la versión y se dice. REGLA: toda novedad de diseño va en AjustesFijos con su marca, y si toca algo
    -- que la gente ajusta (posición, tamaño, barras), solo cuando siga con el valor que traía el paquete.
    local actual = C_AddOns.GetAddOnMetadata("ElpingorUI", "Version")
    local inst = ElpingorUIDB.instalado
    if inst and inst.version ~= actual then
        if not ElpingorUIDB.autor then   -- en el PC de Elpingor, sin avisar
            print(P .. "actualizada a la versión " .. tostring(actual) .. " (tenías la " .. tostring(inst.version)
                .. "). Lo que tenías colocado se queda como estaba; no tienes que hacer nada. Si algo se ve mal: /elpingor fix")
        end
        inst.version = actual
    end
    if not ElpingorUIDB.instalado and not ElpingorUIDB.omitido then C_Timer.After(2, Abrir) end
end)

ElpingorUI_Instalador = { Instalar = Instalar, Volver = Volver, DetectarPantalla = DetectarPantalla, Abrir = Abrir,
    PlanAddons = PlanAddons, Arreglar = Arreglar, ImportarDiseno = ImportarDiseno }

-- 14-12 (su «hay que encontrar una solución»): al cambiar de talentos cambia cuántos cooldowns hay en el CDM.
-- Aquí el tamaño de los iconos se recalcula solo para que cada fila quepa en el ancho del bloque (220):
-- cooldowns hasta 42, utilidad hasta 26. Solo fuera de combate y solo en perfiles «ElpingorUI ».
-- (15-12: vuelto a poner; la copia de la carpeta de addons del 14-12 a las 12:58 lo había borrado.)
do
    local ANCHO, MAX = 220, { cooldowns = 42, utility = 26 }
    local f, pendiente, reintentos = CreateFrame("Frame"), false, 0
    local function Ajustar()
        pendiente = false
        if InCombatLockdown() then pendiente = true; return end
        local adb = _G._ECME_AceDB
        local prof = EllesmereUIDB and EllesmereUIDB.activeProfile
        if not (adb and adb.profile and type(adb.profile.cdmBars) == "table" and type(adb.profile.cdmBars.bars) == "table")
           or not (type(prof) == "string" and prof:find("^ElpingorUI ")) or not _G._ECME_GetBarFrame then return end
        local cambio = false
        for i, b in ipairs(adb.profile.cdmBars.bars) do
            local key = type(b) == "table" and (b.key or (i == 1 and "cooldowns") or (i == 2 and "utility"))
            local tope, fr = MAX[key], key and _G._ECME_GetBarFrame(key)
            if tope and fr and fr:IsShown() then
                local tam, sp = tonumber(b.iconSize) or tope, tonumber(b.spacing) or 2
                local w = fr:GetWidth()
                local n = math.floor((w + sp) / (tam + sp) + 0.5)
                -- Solo si el ancho cuadra con el tamaño guardado: si no, la fila aún no se ha redibujado
                -- con el último cambio (medirla así contaba iconos de más y los encogía sin parar).
                if n >= 1 and math.abs(w - (n * tam + (n - 1) * sp)) > 3 then
                    reintentos = reintentos + 1
                    if reintentos <= 5 then C_Timer.After(1, Ajustar) end
                    n = 0
                end
                if n >= 1 then
                    local nuevo = math.min(tope, math.floor((ANCHO - (n - 1) * sp) / n))
                    if nuevo >= 20 and nuevo ~= tam then b.iconSize = nuevo; cambio = true end
                end
            end
        end
        if cambio and _G._ECME_Apply then pcall(_G._ECME_Apply) end
    end
    local function Pronto() if not pendiente then pendiente = true; C_Timer.After(2, Ajustar) end end
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
                         "TRAIT_CONFIG_UPDATED", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_REGEN_ENABLED" and not pendiente then return end
        pendiente = false
        reintentos = 0
        Pronto()
    end)
end
