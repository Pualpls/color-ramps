-- Rampas_de_Color.lua — Aseprite 1.3+
-- Suite unificada de Color para Pixel Art (sin parpadeos, cuadros fijos 16x16 px y ventanas autoajustadas/bloqueadas):
--   1) Ventana principal "Rampas de Color":
--        * Fusion de Color Shading v2.0 + Color Hue v1.0 + Color Shades
--        * 4 rampas de 1 color (Shade [Sol/Arco], Light, Hue [Paso/Armon]) + Puente FG<->BG [Suave/RGB/HSL]
--        * Historial + Pines dorados, vista de valores [Gris], Auto Pick inteligente y [+] a paleta con Ctrl+Z
--   2) Boton integrado [Paleta] -> "Mapa de Paleta":
--        * Puentes entre rampas ACTIVADOS por defecto (convergencia a sombra/luz raiz, grises con temperatura
--          y flujo cromatico hacia rampas vecinas en espacio perceptual; desactivable en 1 clic para comparar)
--        * Selector previo de familias (Gris, Tierra, Rojo, Oro, Verde, Agua, Azul, Viol.) con sub-variantes
--          automaticas cuando eliges pocas familias (ej. "Solo Rojos" genera Rojo Calido, Puro y Vino + Grises)
--        * Perfiles de estilo (Estandar, Cozy, Pastel, Intenso, Sombrio), controles deterministas + boton [Azar],
--          semilla desde FG o Pines, candado individual por rampa y aplicacion a la paleta del sprite con Ctrl+Z

if _G.__ESTUDIO_COLOR_DLG then
  local old = _G.__ESTUDIO_COLOR_DLG
  if _G.__ESTUDIO_COLOR_SAVE then pcall(_G.__ESTUDIO_COLOR_SAVE) end
  _G.__ESTUDIO_COLOR_DLG, _G.__ESTUDIO_COLOR_SAVE = nil, nil
  pcall(function() old:close() end)
end

if _G.__RAMPAS_COLOR_DLG then
  -- Un cierre y reapertura rapidos son normales. Reservar el rescate para dos ciclos.
  local now=os.time()
  local lastOpen=_G.__RAMPAS_COLOR_REOPENED
  _G.__RAMPAS_COLOR_CLOSED_AT=now
  _G.__RAMPAS_COLOR_RESCUE=lastOpen and now-lastOpen<=2
  _G.__RAMPAS_COLOR_REOPENED=nil
  local prev = _G.__RAMPAS_COLOR_DLG
  if _G.__RAMPAS_COLOR_SAVE then pcall(_G.__RAMPAS_COLOR_SAVE) end
  _G.__RAMPAS_COLOR_DLG, _G.__RAMPAS_COLOR_SAVE = nil, nil
  pcall(function() prev:close() end)
  return
end
local closedAt=_G.__RAMPAS_COLOR_CLOSED_AT
local quickOpen=closedAt and os.time()-closedAt<=2
local recoverWindow=quickOpen and _G.__RAMPAS_COLOR_RESCUE
_G.__RAMPAS_COLOR_REOPENED=quickOpen and not recoverWindow and os.time() or nil
_G.__RAMPAS_COLOR_CLOSED_AT=nil
_G.__RAMPAS_COLOR_RESCUE=nil


--------------------------------------------------------------------------------
-- Idioma compartido entre scripts de GoblinD (ES / EN)
--------------------------------------------------------------------------------
local LANG_FILE = (app.fs and app.fs.userConfigPath and app.fs.joinPath)
  and app.fs.joinPath(app.fs.userConfigPath, "goblind_lang.txt") or nil

local function readSharedLang()
  if not LANG_FILE then return "es" end
  local ok, f = pcall(io.open, LANG_FILE, "r")
  if ok and f then
    local txt = (f:read("*a") or ""):lower()
    f:close()
    if txt:find("en", 1, true) then return "en" end
    if txt:find("es", 1, true) then return "es" end
  end
  return nil
end

local function writeSharedLang(code)
  local v = (code == "en") and "en" or "es"
  if LANG_FILE then
    pcall(function()
      local f = io.open(LANG_FILE, "w")
      if f then f:write(v); f:close() end
    end)
  end
  return v
end

local LANG = readSharedLang()
if not LANG then
  local chosen = "es"
  local ld = Dialog{ title="Language / Idioma" }
  ld:label{ text="Choose your language / Elige tu idioma:" }
  ld:newrow()
  ld:button{ text="English", onclick=function() chosen = "en"; ld:close() end }
  ld:button{ text="Espanol", onclick=function() chosen = "es"; ld:close() end }
  ld:newrow()
  ld:label{ text="by GoblinD" }
  ld:show()
  LANG = writeSharedLang(chosen)
end

local function tr(es, en)
  return (LANG == "en") and en or es
end

local function layoutModeLabel(m)
  if LANG ~= "en" then return m end
  if m == "Red" then return "Web"
  elseif m == "Arbol" then return "Tree"
  elseif m == "Sueltas" then return "Rows"
  elseif m == "Vacio" then return "Empty" end
  return m
end

local function modeLabel(m)
  if LANG ~= "en" then return m end
  if m == "Sol" then return "Sun"
  elseif m == "Arco" then return "Arc"
  elseif m == "Paso" then return "Step"
  elseif m == "Armon" then return "Harm"
  elseif m == "Suave" then return "Soft" end
  return m
end

--------------------------------------------------------------------------------
-- Preferencias persistentes
--------------------------------------------------------------------------------
local PREF_KEY = "rampas_de_color"

local function plainTable(value)
  if type(value) ~= "table" and type(value) ~= "userdata" then return value end
  local result = {}
  local ok = pcall(function()
    for k, v in pairs(value) do result[k] = plainTable(v) end
  end)
  return ok and result or {}
end

local function allPrefs()
  if type(_G.__PAPERDOLL_WIN_PREFS) == "table" then return _G.__PAPERDOLL_WIN_PREFS end
  local preferences = {}
  pcall(function()
    local path = app.fs.joinPath(app.fs.userConfigPath, "paperdoll_windows.json")
    if app.fs.isFile(path) and json and json.decode then
      local file = io.open(path, "r")
      if file then
        local raw = file:read("*a")
        file:close()
        if raw and raw ~= "" then preferences = plainTable(json.decode(raw)) end
      end
    end
  end)
  if type(preferences) ~= "table" then preferences = {} end
  _G.__PAPERDOLL_WIN_PREFS = preferences
  return preferences
end

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function round(v)
  return math.floor(v + 0.5)
end

local prefsRoot = allPrefs()
local saved = prefsRoot[PREF_KEY] or prefsRoot["estudio_de_color"]
if type(saved) ~= "table" then saved = {} end

--------------------------------------------------------------------------------
-- Motor matematico de color (RGB, HSL, espacio perceptual Lab y Puentes de Rampas)
--------------------------------------------------------------------------------
local C = {}

function C.toRgb(col)
  if not col then return Color{r=128, g=128, b=128, a=255} end
  local ok, r, g, b, a = pcall(function()
    return col.red, col.green, col.blue, col.alpha
  end)
  if not ok or type(r) ~= "number" then
    return Color{r=128, g=128, b=128, a=255}
  end
  return Color{
    r=clamp(round(r), 0, 255),
    g=clamp(round(g), 0, 255),
    b=clamp(round(b), 0, 255),
    a=clamp(round(a or 255), 0, 255),
  }
end

function C.rgbKey(col)
  return (col.red * 65536) + (col.green * 256) + col.blue
end

function C.sameRgb(a, b)
  if not a or not b then return false end
  return a.red == b.red and a.green == b.green and a.blue == b.blue and a.alpha == b.alpha
end

function C.hex(col)
  return string.format("#%02X%02X%02X", col.red, col.green, col.blue)
end

function C.luma(col)
  return 0.2126 * col.red + 0.7152 * col.green + 0.0722 * col.blue
end

function C.toGray(col)
  local y = clamp(round(C.luma(col)), 0, 255)
  return Color{r=y, g=y, b=y, a=col.alpha}
end

function C.lerp(a, b, t)
  return a + (b - a) * t
end

function C.lerpRgb(c1, c2, t)
  return Color{
    r=clamp(round(C.lerp(c1.red, c2.red, t)), 0, 255),
    g=clamp(round(C.lerp(c1.green, c2.green, t)), 0, 255),
    b=clamp(round(C.lerp(c1.blue, c2.blue, t)), 0, 255),
    a=clamp(round(C.lerp(c1.alpha, c2.alpha, t)), 0, 255),
  }
end

function C.rgbToHsl(col)
  local r, g, b = col.red / 255, col.green / 255, col.blue / 255
  local maxC = math.max(r, g, b)
  local minC = math.min(r, g, b)
  local l = (maxC + minC) * 0.5
  local d = maxC - minC
  if d < 1e-6 then return 0, 0, l, false end
  local s = (l > 0.5) and (d / (2 - maxC - minC)) or (d / (maxC + minC))
  local h
  if maxC == r then h = ((g - b) / d) % 6
  elseif maxC == g then h = ((b - r) / d) + 2
  else h = ((r - g) / d) + 4 end
  return (h * 60) % 360, clamp(s, 0, 1), clamp(l, 0, 1), true
end

local function hue2rgb(p, q, t)
  t = t % 1
  if t < 1/6 then return p + (q - p) * 6 * t end
  if t < 1/2 then return q end
  if t < 2/3 then return p + (q - p) * (2/3 - t) * 6 end
  return p
end

function C.hslToRgb(h, s, l, a)
  h = ((h % 360) + 360) % 360
  s = clamp(s, 0, 1)
  l = clamp(l, 0, 1)
  local r, g, b
  if s < 1e-6 then
    r, g, b = l, l, l
  else
    local q = (l < 0.5) and (l * (1 + s)) or (l + s - l * s)
    local p = 2 * l - q
    local hk = h / 360
    r = hue2rgb(p, q, hk + 1/3)
    g = hue2rgb(p, q, hk)
    b = hue2rgb(p, q, hk - 1/3)
  end
  return Color{
    r=clamp(round(r * 255), 0, 255),
    g=clamp(round(g * 255), 0, 255),
    b=clamp(round(b * 255), 0, 255),
    a=clamp(round(a or 255), 0, 255),
  }
end

function C.lerpHsl(c1, c2, t)
  local h1, s1, l1, hasH1 = C.rgbToHsl(c1)
  local h2, s2, l2, hasH2 = C.rgbToHsl(c2)
  local h
  if not hasH1 and not hasH2 then h = 0
  elseif not hasH1 then h = h2
  elseif not hasH2 then h = h1
  else
    local dh = ((h2 - h1 + 540) % 360) - 180
    h = (h1 + dh * t) % 360
  end
  return C.hslToRgb(h, C.lerp(s1, s2, t), C.lerp(l1, l2, t), C.lerp(c1.alpha, c2.alpha, t))
end

local function srgbToLin(u)
  u = u / 255
  return (u <= 0.04045) and (u / 12.92) or (((u + 0.055) / 1.055) ^ 2.4)
end

local function linToSrgb(u)
  u = clamp(u, 0, 1)
  local s = (u <= 0.0031308) and (12.92 * u) or (1.055 * (u ^ (1 / 2.4)) - 0.055)
  return clamp(round(s * 255), 0, 255)
end

local function cbrtSigned(x)
  if x >= 0 then return x ^ (1 / 3) end
  return -((-x) ^ (1 / 3))
end

function C.rgbToLab(col)
  local r, g, b = srgbToLin(col.red), srgbToLin(col.green), srgbToLin(col.blue)
  local l = cbrtSigned(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  local m = cbrtSigned(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  local s = cbrtSigned(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
end

function C.labToRgb(L, a, b, alpha)
  local l_ = L + 0.3963377774 * a + 0.2158037573 * b
  local m_ = L - 0.1055613458 * a - 0.0638541728 * b
  local s_ = L - 0.0894841775 * a - 1.2914855480 * b
  local l, m, s = l_ * l_ * l_, m_ * m_ * m_, s_ * s_ * s_
  local r  =  4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
  local g  = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
  local bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
  return Color{
    r=linToSrgb(r), g=linToSrgb(g), b=linToSrgb(bl),
    a=clamp(round(alpha or 255), 0, 255),
  }
end

function C.lerpLab(c1, c2, t)
  if t <= 0 then return C.toRgb(c1) end
  if t >= 1 then return C.toRgb(c2) end
  local L1, a1, b1 = C.rgbToLab(c1)
  local L2, a2, b2 = C.rgbToLab(c2)
  return C.labToRgb(
    C.lerp(L1, L2, t), C.lerp(a1, a2, t), C.lerp(b1, b2, t),
    C.lerp(c1.alpha, c2.alpha, t)
  )
end

-- Ajusta la luminancia perceptual L de un color conservando su cromaticidad a,b
function C.withLabL(col, targetL)
  local _, a, b = C.rgbToLab(col)
  local atten = 1.0
  if targetL < 0.22 then atten = clamp(targetL / 0.22, 0.25, 1)
  elseif targetL > 0.88 then atten = clamp((1.02 - targetL) / 0.14, 0.15, 1) end
  return C.labToRgb(clamp(targetL, 0.04, 0.985), a * atten, b * atten, col.alpha)
end

local function shiftTowardHue(h, targetHue, maxDeg)
  local dh = ((targetHue - h + 540) % 360) - 180
  if math.abs(dh) <= maxDeg then return targetHue end
  return (h + (dh >= 0 and maxDeg or -maxDeg)) % 360
end

function C.shadeSun(base, u, hueAmt, satAmt, lightAmt)
  if u == 0 then return C.toRgb(base) end
  local h, s, l = C.rgbToHsl(base)
  local mag = math.abs(u)
  local curve = mag ^ 1.15
  local satBoost = mag * (satAmt / 100) * 0.65
  s = C.lerp(s, 1, clamp(satBoost, 0, 0.85))
  local lightDelta = curve * (lightAmt / 100) * (u < 0 and 0.82 or 0.72)
  if u < 0 then l = C.lerp(l, 0, clamp(lightDelta, 0, 0.92))
  else l = C.lerp(l, 1, clamp(lightDelta, 0, 0.90)) end
  local shifted = C.hslToRgb(h, s, l, base.alpha)
  local targetH = (u >= 0) and 50 or 215
  local _, ts, tl = C.rgbToHsl(shifted)
  local tint = C.hslToRgb(targetH, math.max(ts, 0.45), tl, base.alpha)
  local mix = clamp((mag ^ 1.05) * (hueAmt / 60) * 0.65, 0, 0.75)
  return C.lerpRgb(shifted, tint, mix)
end

function C.shadeArc(base, u, hueAmt, satAmt, lightAmt)
  if u == 0 then return C.toRgb(base) end
  local h, s, l, hasHue = C.rgbToHsl(base)
  local mag = math.abs(u)
  local deg = mag * hueAmt * 1.35
  if hasHue then h = shiftTowardHue(h, u < 0 and 240 or 60, deg)
  else h = (u < 0) and 225 or 55 end
  local satFactor = (satAmt / 100) * 0.65
  if u < 0 then
    s = C.lerp(s, math.min(1, s + 0.45), clamp(mag * satFactor, 0, 0.85))
    l = C.lerp(l, 0, clamp((mag ^ 1.1) * (lightAmt / 100) * 0.82, 0, 0.92))
  else
    local hiSat = (mag > 0.6) and C.lerp(s, 0, clamp((mag - 0.4) * satFactor, 0, 0.6))
      or C.lerp(s, 1, clamp(mag * satFactor * 0.4, 0, 0.5))
    s = hiSat
    l = C.lerp(l, 1, clamp((mag ^ 1.1) * (lightAmt / 100) * 0.78, 0, 0.92))
  end
  return C.hslToRgb(h, s, l, base.alpha)
end

local HARMONY_LEFT  = {-30, -120, -150, -60, -90, -165, -45}
local HARMONY_RIGHT = { 30,  120,  180,  60, 150,   90,  45}

function C.buildRamps(st)
  local base = (st.activeSlot == 2) and st.baseBg or st.baseFg
  local count = clamp(st.swatchCount, 3, 15)
  local centerIdx = math.floor(count / 2) + 1
  local leftSpan = math.max(1, centerIdx - 1)
  local rightSpan = math.max(1, count - centerIdx)
  local h, s, l = C.rgbToHsl(base)
  local shade, light, sat, hue = {}, {}, {}, {}

  for idx = 1, count do
    if idx == centerIdx then
      local copy = C.toRgb(base)
      shade[idx], light[idx], sat[idx], hue[idx] = copy, copy, copy, copy
    else
      local u = (idx < centerIdx) and ((idx - centerIdx) / leftSpan) or ((idx - centerIdx) / rightSpan)
      local mag = math.abs(u)
      if st.shadeMode == "Arco" then
        shade[idx] = C.shadeArc(base, u, st.hueShift, st.satShift, st.lightShift)
      else
        shade[idx] = C.shadeSun(base, u, st.hueShift, st.satShift, st.lightShift)
      end
      local lAmt = clamp((mag ^ 1.05) * (st.lightShift / 100) * 0.78, 0, 0.92)
      local nl = (u < 0) and C.lerp(l, 0, lAmt) or C.lerp(l, 1, lAmt)
      light[idx] = C.hslToRgb(h, s, nl, base.alpha)

      local sAmt = clamp(mag * math.max(0.25, st.satShift / 100) * 0.85, 0, 0.95)
      local ns = (u < 0) and C.lerp(s, 0, sAmt) or C.lerp(s, 1, sAmt)
      sat[idx] = C.hslToRgb(h, ns, l, base.alpha)

      if st.hueMode == "Armon" then
        local ang = (idx < centerIdx)
          and (HARMONY_LEFT[centerIdx - idx] or (-180 * (centerIdx - idx) / leftSpan))
          or (HARMONY_RIGHT[idx - centerIdx] or (180 * (idx - centerIdx) / rightSpan))
        hue[idx] = C.hslToRgb((h + ang) % 360, math.max(s, 0.22), clamp(l, 0.15, 0.85), base.alpha)
      else
        local hDeg = u * math.max(8, st.hueShift) * 1.6
        hue[idx] = C.hslToRgb((h + hDeg) % 360, math.max(s, 0.15), l, base.alpha)
      end
    end
  end

  local bridge = {}
  local totalBridge = st.bridgeSteps + 2
  for i = 1, totalBridge do
    local t = (i - 1) / (totalBridge - 1)
    if i == 1 then bridge[i] = C.toRgb(st.baseFg)
    elseif i == totalBridge then bridge[i] = C.toRgb(st.baseBg)
    elseif st.bridgeMode == "RGB" then bridge[i] = C.lerpRgb(st.baseFg, st.baseBg, t)
    elseif st.bridgeMode == "HSL" then bridge[i] = C.lerpHsl(st.baseFg, st.baseBg, t)
    else bridge[i] = C.lerpLab(st.baseFg, st.baseBg, t) end
  end

  return {shade=shade, light=light, sat=sat, hue=hue, bridge=bridge, centerIndex=centerIdx}
end

--------------------------------------------------------------------------------
-- Paleta UI y constantes fijas compartidas (16x16 px por muestra)
--------------------------------------------------------------------------------
local PAL = {
  surface=Color{r=37, g=37, b=37},
  bar=Color{r=50, g=50, b=50},
  button=Color{r=69, g=69, b=69},
  hover=Color{r=88, g=88, b=88},
  active=Color{r=62, g=124, b=204},
  bridgeOn=Color{r=48, g=138, b=104},
  line=Color{r=22, g=22, b=22},
  text=Color{r=234, g=234, b=234},
  dim=Color{r=172, g=172, b=172},
  input=Color{r=26, g=26, b=26},
  markDark=Color{r=20, g=20, b=20},
  markLight=Color{r=245, g=245, b=245},
  pinGold=Color{r=245, g=200, b=66},
}

local SWATCH_W = 16
local SWATCH_H = 16
local ROW_GAP = 3
local LABEL_COL_W = 72
local STRIP_X = LABEL_COL_W + 3
local PLUS_W = 16
local MIN_HEADER_W = 224
local MIN_COMPACT_H = 187
local SLIDER_TRACK_FIXED_W = 144
local MAX_CHIPS = 16

local function deserializeColors(list, maxItems)
  local out = {}
  if type(list) ~= "table" then return out end
  for _, item in ipairs(list) do
    if type(item) == "table" and type(item.r) == "number" then
      out[#out + 1] = Color{
        r=clamp(round(item.r), 0, 255),
        g=clamp(round(item.g or 0), 0, 255),
        b=clamp(round(item.b or 0), 0, 255),
        a=255,
      }
      if #out >= maxItems then break end
    end
  end
  return out
end

local function serializeColors(list)
  local out = {}
  for _, col in ipairs(list or {}) do
    out[#out + 1] = {r=col.red, g=col.green, b=col.blue}
  end
  return out
end

local DEFAULT_FAMS = {
  gray=true,  steel=false, earth=true,  sand=false,   skin=false,
  ochre=false, gold=true,  orange=false, coral=false, red=true,
  wine=false, pink=false,  lilac=false, violet=true,  indigo=false,
  blue=true,  cyan=false,  mint=false,  green=true,   olive=false,
}
local savedPal = type(saved.pal) == "table" and saved.pal or {}
local isPalV4 = (tonumber(savedPal.palVer) == 4)
local initFams = {}
for k, defVal in pairs(DEFAULT_FAMS) do
  if type(savedPal.fams) == "table" and savedPal.fams[k] ~= nil then
    initFams[k] = savedPal.fams[k] == true
  else
    initFams[k] = defVal
  end
end

local FAV_FILE = (app.fs and app.fs.userConfigPath and app.fs.joinPath)
  and app.fs.joinPath(app.fs.userConfigPath, "goblind_palettes.json") or nil
local FAV_BAK  = FAV_FILE and (FAV_FILE .. ".bak") or nil

local function normalizeFavTable(raw)
  local out = {}
  if type(raw) ~= "table" then return out end
  for i = 1, 12 do
    local e = raw[i] or raw[tostring(i)]
    if type(e) == "table" and type(e.cells) == "table" and #e.cells > 0 then
      out[i] = e
    end
  end
  return out
end

local function loadDedicatedFavorites(fallbackTable)
  if FAV_FILE and json and json.decode then
    for _, path in ipairs({FAV_FILE, FAV_BAK}) do
      if path then
        local ok, f = pcall(io.open, path, "r")
        if ok and f then
          local txt = f:read("*a")
          f:close()
          if txt and txt ~= "" then
            local decOk, parsed = pcall(json.decode, txt)
            if decOk and type(parsed) == "table" then
              local favs = normalizeFavTable(parsed.favorites or parsed)
              -- Una lista vacia guardada por el usuario tiene prioridad sobre .bak.
              if next(favs) ~= nil or (type(parsed.favorites) == "table"
                  and next(parsed.favorites) == nil) then return favs end
            end
          end
        end
      end
    end
  end
  return normalizeFavTable(fallbackTable)
end

local function saveDedicatedFavorites(favs)
  if not FAV_FILE or not (json and json.encode) then return end
  pcall(function()
    local payload = json.encode({version=1, favorites=favs or {}})
    if not payload or payload == "" then return end
    -- Respaldar copia previa valida en .bak antes de sobrescribir
    local rf = io.open(FAV_FILE, "r")
    if rf then
      local prev = rf:read("*a")
      rf:close()
      if prev and #prev > 2 then
        local bf = io.open(FAV_BAK, "w")
        if bf then bf:write(prev); bf:close() end
      end
    end
    local wf = io.open(FAV_FILE, "w")
    if wf then wf:write(payload); wf:close() end
  end)
end

local initFavorites = loadDedicatedFavorites(savedPal.favorites)
if next(initFavorites) ~= nil and FAV_FILE then
  local okExist, ef = pcall(io.open, FAV_FILE, "r")
  if okExist and ef then ef:close() else saveDedicatedFavorites(initFavorites) end
end

local state = {
  baseFg = C.toRgb(app.fgColor),
  baseBg = C.toRgb(app.bgColor),
  activeSlot = (tonumber(saved.activeSlot) == 2) and 2 or 1,
  autoPick = saved.autoPick ~= false,
  grayPreview = false,
  showSettings = saved.showSettings == true,
  shadeMode = (saved.shadeMode == "Arco") and "Arco" or "Sol",
  hueMode = (saved.hueMode == "Armon") and "Armon" or "Paso",
  bridgeMode = (saved.bridgeMode == "RGB" or saved.bridgeMode == "HSL") and saved.bridgeMode or "Suave",
  swatchCount = clamp(round(tonumber(saved.swatchCount) or 7), 3, 15),
  bridgeSteps = clamp(round(tonumber(saved.bridgeSteps) or 4), 1, 14),
  hueShift = clamp(round(tonumber(saved.hueShift) or 28), 0, 60),
  satShift = clamp(round(tonumber(saved.satShift) or 35), 0, 100),
  lightShift = clamp(round(tonumber(saved.lightShift) or 62), 10, 100),
  pinned = deserializeColors(saved.pinned, 8),
  history = deserializeColors(saved.history, 16),
  ramps = nil,
  hoverInfo = nil,
  hoverZone = nil,
  -- Estado del Mapa de Paleta procedural (v4: total de colores + familias elegibles + red editable)
  pal = {
    layoutMode = (isPalV4 and type(savedPal.layoutMode) == "string") and savedPal.layoutMode or "Red",
    tool = "pick", -- "pick" | "bridge" | "branch" | "erase"
    grayView = false,
    totalColors = isPalV4 and clamp(round(tonumber(savedPal.totalColors) or 24), 3, 64) or 24,
    bridgePct = isPalV4 and clamp(round(tonumber(savedPal.bridgePct) or 65), 0, 100) or 65,
    bridgeLen = clamp(round(tonumber(savedPal.bridgeLen) or 3), 1, 8),
    hueOffset = isPalV4 and clamp(round(tonumber(savedPal.hueOffset) or 0), -180, 180) or 0,
    satScale = isPalV4 and clamp(round(tonumber(savedPal.satScale) or 100), 20, 160) or 100,
    contrast = isPalV4 and clamp(round(tonumber(savedPal.contrast) or 100), 40, 130) or 100,
    seed = isPalV4 and clamp(round(tonumber(savedPal.seed) or 1), 1, 9999) or 1,
    fams = initFams,
    baseGrid = {},
    grid = {},
    undo = {},
    redo = {},
    anchor = nil,
    lastBridge = nil,
    uniqueCount = 0,
    customEdited = false,
    favorites = initFavorites,
    importedPalette = nil,
  },
}

local dlg, palDlg, boundsTimer, fgListener, bgListener, siteListener, spriteListener
local watchedSprite = nil
local closing, internalColorSet = false, false
-- Una posicion fuera del editor puede corresponder a un segundo monitor.
local function fitSavedWindow(win, recover)
  local ok,single=pcall(function() return app.preferences.experimental.multiple_windows==false end)
  if not recover and not (ok and single) then return end
  local b=win.bounds
  local w,h=app.window.width,app.window.height
  if not b or w<=0 or h<=0 then return end
  if b.x>=0 and b.y>=0 and b.x+b.width<=w and b.y+b.height<=h then return end
  win.bounds=Rectangle(math.max(0,(w-b.width)//2),math.max(0,(h-b.height)//2),b.width,b.height)
end
local savedPos = (type(saved.x) == "number" and type(saved.y) == "number"
  and math.abs(saved.x) <= 16000 and math.abs(saved.y) <= 16000)
  and {x=round(saved.x), y=round(saved.y)} or nil
local savedPalPos = (type(savedPal.x) == "number" and type(savedPal.y) == "number"
  and math.abs(savedPal.x) <= 16000 and math.abs(savedPal.y) <= 16000)
  and {x=round(savedPal.x), y=round(savedPal.y)} or nil
local chromeW, chromeH = nil, nil
local palChromeW, palChromeH = nil, nil
local boundsDirty = 0
local zones = {}
local layoutKey = nil
local palCache = {sprite=nil, dirty=true, map={}}
local sliderDrag = nil
local editState = nil

local F = {}
local P = {}

local function contains(x, y, r)
  return r and x >= r.x and y >= r.y and x < r.x + r.width and y < r.y + r.height
end

local function drawArrow(gc, cx, cy, up)
  gc.color = PAL.text
  if up then
    gc:fillRect(Rectangle(cx, cy - 2, 1, 1))
    gc:fillRect(Rectangle(cx - 1, cy - 1, 3, 1))
    gc:fillRect(Rectangle(cx - 2, cy, 5, 1))
    gc:fillRect(Rectangle(cx - 3, cy + 1, 7, 1))
  else
    gc:fillRect(Rectangle(cx - 3, cy - 2, 7, 1))
    gc:fillRect(Rectangle(cx - 2, cy - 1, 5, 1))
    gc:fillRect(Rectangle(cx - 1, cy, 3, 1))
    gc:fillRect(Rectangle(cx, cy + 1, 1, 1))
  end
end

local function drawBtn(gc, rect, label, active, hover, customActiveCol)
  gc.color = active and (customActiveCol or PAL.active) or (hover and PAL.hover or PAL.button)
  gc:fillRect(rect)
  gc.color = PAL.line
  gc:strokeRect(rect)
  if label and label ~= "" then
    local sz = gc:measureText(label)
    gc.color = PAL.text
    gc:fillText(label, rect.x + math.floor((rect.width - sz.width) / 2), rect.y + math.floor((rect.height - sz.height) / 2))
  end
end

local function drawStarIcon(gc, cx, cy, col)
  gc.color = col
  -- Estrella pixel-art 9x9 nitida (sin depender de emojis Unicode)
  local rows = {
    {0, 0},
    {0, 0},
    {-1, 1},
    {-4, 4},
    {-3, 3},
    {-2, 2},
    {-2, -1},
    {-3, -2},
  }
  gc:fillRect(Rectangle(cx, cy - 4, 1, 2))
  gc:fillRect(Rectangle(cx - 1, cy - 2, 3, 1))
  gc:fillRect(Rectangle(cx - 4, cy - 1, 9, 1))
  gc:fillRect(Rectangle(cx - 3, cy, 7, 1))
  gc:fillRect(Rectangle(cx - 2, cy + 1, 5, 1))
  gc:fillRect(Rectangle(cx - 2, cy + 2, 2, 1))
  gc:fillRect(Rectangle(cx + 1, cy + 2, 2, 1))
  gc:fillRect(Rectangle(cx - 3, cy + 3, 2, 1))
  gc:fillRect(Rectangle(cx + 2, cy + 3, 2, 1))
end

--------------------------------------------------------------------------------
-- Mapa de Paleta Procedural e Interactivo (P) — Total de colores + Familias + Red 18x11
--------------------------------------------------------------------------------
local GRID_COLS = 18
local GRID_ROWS = 11
local CELL_SZ = 16
local GRID_W = GRID_COLS * CELL_SZ + 2 -- 290 px
local GRID_H = GRID_ROWS * CELL_SZ + 2 -- 178 px
local FAV_BAR_W = 22
local PAL_MIN_W = GRID_W + 6 + FAV_BAR_W -- 318 px (cuadricula + barra lateral de favoritos)

local LAYOUT_MODES = {"Red", "Arbol", "Sueltas", "Vacio"}
local TOOLS = {
  {id="pick",   es="Elegir", en="Pick"},
  {id="bridge", es="Puente", en="Bridge"},
  {id="branch", es="Rama",   en="Branch"},
  {id="erase",  es="Borrar", en="Erase"},
}

local FAMILIES = {
  -- Fila 1: Neutros / Organicos
  {id="gray",   es="Gris",    en="Gray"},
  {id="steel",  es="Acero",   en="Steel"},
  {id="earth",  es="Tierra",  en="Earth"},
  {id="sand",   es="Arena",   en="Sand"},
  {id="skin",   es="Piel",    en="Skin"},
  -- Fila 2: Calidos
  {id="ochre",  es="Ocre",    en="Ochre"},
  {id="gold",   es="Oro",     en="Gold"},
  {id="orange", es="Naranj.", en="Orange"},
  {id="coral",  es="Coral",   en="Coral"},
  {id="red",    es="Rojo",    en="Red"},
  -- Fila 3: Rojos oscuros / Violetas
  {id="wine",   es="Vino",    en="Wine"},
  {id="pink",   es="Rosa",    en="Pink"},
  {id="lilac",  es="Lila",    en="Lilac"},
  {id="violet", es="Viol.",   en="Viol."},
  {id="indigo", es="Indigo",  en="Indigo"},
  -- Fila 4: Frios / Vegetales
  {id="blue",   es="Azul",    en="Blue"},
  {id="cyan",   es="Agua",    en="Cyan"},
  {id="mint",   es="Menta",   en="Mint"},
  {id="green",  es="Verde",   en="Green"},
  {id="olive",  es="Oliva",   en="Moss"},
}

local function labInSrgb(L, a, b)
  local l_ = L + 0.3963377774 * a + 0.2158037573 * b
  local m_ = L - 0.1055613458 * a - 0.0638541728 * b
  local s_ = L - 0.0894841775 * a - 1.2914855480 * b
  local l, m, s = l_ * l_ * l_, m_ * m_ * m_, s_ * s_ * s_
  local r  =  4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
  local g  = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
  local bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
  return r >= 0 and r <= 1 and g >= 0 and g <= 1 and bl >= 0 and bl <= 1
end

local function gamutLabColor(targetL, a, b, headroom)
  local L = clamp(targetL, 0.05, 0.985)
  local hr = headroom or 0.96
  if labInSrgb(L, a, b) then
    return C.labToRgb(L, a * hr, b * hr, 255)
  end
  local lo, hi = 0.0, 1.0
  for _ = 1, 10 do
    local mid = (lo + hi) * 0.5
    if labInSrgb(L, a * mid, b * mid) then lo = mid else hi = mid end
  end
  local k = lo * hr
  return C.labToRgb(L, a * k, b * k, 255)
end

-- Ajusta la luminancia perceptual de 'col' para lograr exactamente la luma en escala de grises targetY (0..255)
-- conservando su matiz y croma dentro del gamut sRGB real.
local function withTargetLuma(col, targetY)
  local ty = clamp(targetY, 6, 250)
  local _, a, b = C.rgbToLab(col)
  local lo, hi = 0.04, 0.99
  local best = col
  local bestErr = math.huge
  for _ = 1, 11 do
    local mid = (lo + hi) * 0.5
    local cand = gamutLabColor(mid, a, b, 0.99)
    local y = C.luma(cand)
    local err = math.abs(y - ty)
    if err < bestErr then bestErr, best = err, cand end
    if y < ty then lo = mid else hi = mid end
  end
  return best
end

-- Ajuste directo no destructivo en espacio perceptual: Matiz (-180..180), Saturacion (20..160%), Contraste (40..130%).
-- Los polos extremos (el negro mas oscuro y el blanco mas claro de la paleta) se amortiguan suavemente
-- para que sigan funcionando como anclas utilizables incluso al bajar Contraste.
local function gradeColor(col, hueOffset, satScale, contrast)
  if hueOffset == 0 and satScale == 100 and contrast == 100 then
    return C.toRgb(col)
  end
  local L, a, b = C.rgbToLab(col)
  local cFac = contrast / 100
  local edgeW = 0
  if L < 0.24 then edgeW = clamp((0.24 - L) / 0.12, 0, 1)
  elseif L > 0.90 then edgeW = clamp((L - 0.90) / 0.08, 0, 1) end
  local effC = C.lerp(cFac, 1.0 + (cFac - 1.0) * 0.35, edgeW)
  local L2 = clamp(0.54 + (L - 0.54) * effC, 0.06, 0.985)
  local rad = math.rad(hueOffset)
  local cs, sn = math.cos(rad), math.sin(rad)
  local a1 = a * cs - b * sn
  local b1 = a * sn + b * cs
  local sc = satScale / 100
  return gamutLabColor(L2, a1 * sc, b1 * sc, 0.98)
end

local function cellKey(x, y) return y * 100 + x end

local function cloneGrid(g)
  local out = {}
  for k, col in pairs(g or {}) do
    out[k] = C.toRgb(col)
  end
  return out
end

--==============================================================================
-- MOTOR "CAMINO POR EL CIRCULO" (LCH perceptual)
--  * La luz de cada tono medio la dicta su matiz (amarillo claro, azul/violeta oscuro).
--  * Dos polos compartidos de croma bajo: Oscuro (negro tintado) y Claro (crema).
--  * Ruta fria:   Oscuro -> Azul -> Agua -> Verde -> Claro
--    Ruta calida: Claro -> Oro -> (Naranja) -> Rojo -> Violeta -> Oscuro
--    Tierra (cafe): rama independiente para no enlodar Oro/Rojo/Violeta (o arco principal si es la unica calida).
--  * Muestreo a distancia perceptual pareja (mismo "tamano de paso" en toda la red).
--  * Familias opuestas solo se unen por los polos; si falta una familia intermedia
--    el tramo se desatura (no inventa colores vivos de familias no elegidas).
--==============================================================================
local FAM_ANCHORS = {
  steel  = {h=232, L=0.56, C=0.044},
  earth  = {h=48,  L=0.47, C=0.078},
  sand   = {h=94,  L=0.87, C=0.036},
  skin   = {h=46,  L=0.76, C=0.080},
  ochre  = {h=72,  L=0.61, C=0.116},
  gold   = {h=92,  L=0.83, C=0.160},
  orange = {h=52,  L=0.70, C=0.178},
  coral  = {h=36,  L=0.68, C=0.168},
  red    = {h=24,  L=0.52, C=0.208},
  wine   = {h=10,  L=0.33, C=0.125},
  pink   = {h=348, L=0.71, C=0.158},
  lilac  = {h=296, L=0.74, C=0.102},
  violet = {h=305, L=0.46, C=0.132},
  indigo = {h=276, L=0.35, C=0.134},
  blue   = {h=258, L=0.50, C=0.152},
  cyan   = {h=195, L=0.68, C=0.118},
  mint   = {h=164, L=0.80, C=0.112},
  green  = {h=140, L=0.68, C=0.168},
  olive  = {h=126, L=0.54, C=0.090},
}
local FAM_ORDER  = {
  "steel", "earth", "sand", "skin", "ochre", "gold", "orange", "coral", "red", "wine",
  "pink", "lilac", "violet", "indigo", "blue", "cyan", "mint", "green", "olive",
}
local COOL_ORDER = {"indigo", "blue", "cyan", "mint", "green"}
local WARM_ORDER = {"gold", "ochre", "orange", "coral", "red", "wine"}
local DIRS4 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local function seededRng(seed)
  local s = ((seed or 1) * 7919 + 104729) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return function()
    s = (s * 48271) % 2147483647
    return s / 2147483647
  end
end

local function lchColor(L, Cc, H)
  local r = math.rad(H)
  return gamutLabColor(L, Cc * math.cos(r), Cc * math.sin(r), 0.99)
end

local function colorLch(col)
  local L, a, b = C.rgbToLab(col)
  return L, math.sqrt(a * a + b * b), (math.deg(math.atan(b, a)) % 360)
end

-- Siguiente matiz siempre "bajando" por el circulo (sentido del anillo); tolera subidas pequenas
local function unwrapDown(prev, h)
  local d = (prev - h) % 360
  if d > 335 then d = d - 360 end
  return prev - d
end

-- Trayectoria fina entre keyframes {L, C, H}; devuelve puntos y distancia acumulada perceptual.
-- Si faltan familias intermedias (gap grande), interpola por cuerda (a,b) para NO inventar matices no elegidos.
-- Tinte dirigido: cada tono pertenece a una rampa, no al color mas cercano
-- de toda la paleta. Los polos compartidos se conservan como referencias.
function P.tintSettings(raw)
  local cfg = {enabled=false, limit=45, links={}}
  if type(raw) ~= "table" then return cfg end
  cfg.enabled = raw.enabled == true
  cfg.target, cfg.source = raw.target, raw.source
  cfg.limit = clamp(round(tonumber(raw.limit) or 45), 0, 100)
  if type(raw.links) == "table" then
    for dst, row in pairs(raw.links) do
      if DEFAULT_FAMS[dst] ~= nil and type(row) == "table" then
        for src, zones in pairs(row) do
          if src ~= dst and DEFAULT_FAMS[src] ~= nil and type(zones) == "table" then
            local v = {}
            for j = 1, 3 do v[j] = clamp(round(tonumber(zones[j] or zones[tostring(j)]) or 0), 0, 100) end
            if v[1]+v[2]+v[3] > 0 then
              cfg.links[dst] = cfg.links[dst] or {}
              cfg.links[dst][src] = v
            end
          end
        end
      end
    end
  end
  return cfg
end
state.pal.tint = P.tintSettings(savedPal.tint)

-- Guardar el origen de cada muestra antes de la consolidacion de ramas.
function P.tagTones(data, colors, family, keys, indices, partner)
  if not data.tones then return end
  for i = 1, #colors do
    local owner, distance = family, math.huge
    if indices then
      for j, key in ipairs(keys) do
        local d = indices[j] and math.abs(indices[j] - i)
        if key.fam and d and d < distance then owner, distance = key.fam, d end
      end
    elseif partner then
      local L = C.rgbToLab(colors[i])
      if math.abs(L - FAM_ANCHORS[partner].L) < math.abs(L - FAM_ANCHORS[family].L) then
        owner = partner
      end
    end
    if owner then
      data.tones[#data.tones+1] = {row=colors, index=i, family=owner}
    end
  end
end

-- Interpolar los tres controles a lo largo del valor real de la familia.
-- Todas las fuentes parten de la misma base. La suma se limita una sola vez.
function P.tintColor(col, zone, links, limit)
  if not links or limit == 0 then return col end
  local L, a, b = C.rgbToLab(col)
  local sum, da, db = 0, 0, 0
  for _, def in ipairs(FAMILIES) do
    local amounts = links[def.id]
    if amounts then
      local w = zone < 0 and C.lerp(amounts[2], amounts[1], -zone)
                          or C.lerp(amounts[2], amounts[3], zone)
      local anchor = FAM_ANCHORS[def.id]
      local hue = anchor and math.rad(anchor.h) or 0
      local chroma = anchor and anchor.C or 0
      da = da + w * (chroma * math.cos(hue) - a)
      db = db + w * (chroma * math.sin(hue) - b)
      sum = sum + w
    end
  end
  if sum == 0 then return col end
  local scale = math.min(sum, limit) / (100 * sum)
  return withTargetLuma(gamutLabColor(L, a + da * scale, b + db * scale, 1), C.luma(col))
end

function P.tintSet(data, tint)
  if not data.tones then return data end
  local ranges, used = {}, {}
  for _, tone in ipairs(data.tones) do
    local col = tone.base or tone.row[tone.index]
    tone.row[tone.index] = col
    tone.base = col
    tone.y = C.luma(col)
    used[C.rgbKey(col)] = true
    local r = ranges[tone.family] or {lo=255, hi=0}
    r.lo, r.hi = math.min(r.lo, tone.y), math.max(r.hi, tone.y)
    ranges[tone.family] = r
  end
  for _, pole in ipairs({data.dark, data.light}) do used[C.rgbKey(pole)] = true end
  for _, tone in ipairs(data.tones) do
    local r = ranges[tone.family]
    local span = r.hi - r.lo
    tone.zone = span > 1 and (2 * (tone.y - r.lo) / span - 1) or 0
    local col = tint.enabled and P.tintColor(tone.base, tone.zone, tint.links[tone.family], tint.limit) or tone.base
    -- Si dos tonos se redondean al mismo RGB, conservar el tono original.
    if not used[C.rgbKey(col)] then
      tone.row[tone.index] = col
      used[C.rgbKey(col)] = true
    end
  end
  return data
end

local function buildFinePath(keys)
  local pts = {}
  local SUB = 36
  for k = 1, #keys - 1 do
    local k1, k2 = keys[k], keys[k + 1]
    local gap = math.abs(k2.H - k1.H)
    local isRedViolet = (k1.fam == "red" and k2.fam == "violet")
    local isRedDark = (k1.fam == "red" and k2.fam == nil)
    -- Solo omitir cuerda en Rojo->Violeta y Rojo->Oscuro (carmesi); en gaps grandes hacia polos (ej. Azul->Claro sin Verde)
    -- usar cuerda perceptual para NO inventar verdes, cianes, duraznos ni cafes de familias no seleccionadas!
    local wChord = (isRedViolet or isRedDark) and 0 or clamp((gap - 64) / 36, 0, 1)
    local r1, r2 = math.rad(k1.H), math.rad(k2.H)
    local a1, b1 = k1.C * math.cos(r1), k1.C * math.sin(r1)
    local a2, b2 = k2.C * math.cos(r2), k2.C * math.sin(r2)
    local j0 = (k == 1) and 0 or 1
    for j = j0, SUB do
      local t = j / SUB
      local L = C.lerp(k1.L, k2.L, t)
      local col
      if wChord <= 0 then
        col = lchColor(L, C.lerp(k1.C, k2.C, t), C.lerp(k1.H, k2.H, t))
      else
        local Cc = C.lerp(k1.C, k2.C, t)
        local Hr = math.rad(C.lerp(k1.H, k2.H, t))
        local ap, bp = Cc * math.cos(Hr), Cc * math.sin(Hr)
        local ac, bc = C.lerp(a1, a2, t), C.lerp(b1, b2, t)
        col = gamutLabColor(L, C.lerp(ap, ac, wChord), C.lerp(bp, bc, wChord), 0.99)
      end
      local l2, oa, ob = C.rgbToLab(col)
      local keyId = nil
      if j == SUB then keyId = k + 1 elseif k == 1 and j == 0 then keyId = 1 end
      pts[#pts + 1] = {col=col, L=l2, a=oa, b=ob, key=keyId}
    end
  end
  local cum = {0}
  for i = 2, #pts do
    local p, q = pts[i - 1], pts[i]
    cum[i] = cum[i - 1] + math.sqrt((p.L - q.L) ^ 2 + (p.a - q.a) ^ 2 + (p.b - q.b) ^ 2)
  end
  return pts, cum
end

local function pickAt(pts, cum, s)
  local lo, hi = 1, #pts
  while hi - lo > 1 do
    local mid = (lo + hi) // 2
    if cum[mid] < s then lo = mid else hi = mid end
  end
  local i = (math.abs(cum[lo] - s) <= math.abs(cum[hi] - s)) and lo or hi
  return pts[i].col
end

-- n colores interiores a distancia pareja (sin incluir los extremos)
local function sampleInterior(keys, n, positions)
  local out, keyIdx = {}, {}
  local pts, cum = buildFinePath(keys)
  local total = cum[#cum]
  if n <= 0 then return out, keyIdx, total end
  local sPos = {}
  for k = 1, n do
    sPos[k] = total * k / (n + 1)
    out[k] = pickAt(pts, cum, sPos[k])
  end
  for i = 1, #pts do
    if pts[i].key then
      local best, bd = 1, math.huge
      for k = 1, n do
        local d = math.abs(sPos[k] - cum[i])
        if d < bd then bd, best = d, k end
      end
      keyIdx[pts[i].key] = best
      if positions and total > 0 then positions[pts[i].key] = cum[i] * (n + 1) / total end
    end
  end
  return out, keyIdx, total
end

-- n colores incluyendo ambos extremos
local function sampleInclusive(keys, n, positions)
  local pts, cum = buildFinePath(keys)
  local total = cum[#cum]
  local out = {}
  if positions then
    for i, pt in ipairs(pts) do
      if pt.key then positions[pt.key] = (n == 1 or total == 0) and 1 or 1 + (n - 1) * cum[i] / total end
    end
  end
  if n == 1 then
    out[1] = pickAt(pts, cum, total * 0.5)
    return out
  end
  for k = 1, n do out[k] = pickAt(pts, cum, total * (k - 1) / (n - 1)) end
  return out
end

-- Fase 1: conjunto exacto de N colores (independiente del layout Red/Arbol/Sueltas)
local function generatePaletteSet(totalColors, famsMap, seed, bridgePct, tint)
  local N = clamp(round(totalColors or 24), 3, 64)
  local bPct = clamp(round(bridgePct or 65), 0, 100)
  local conn = bPct / 100
  local directed = tint and tint.enabled
  local rnd = seededRng(seed)
  local first = (seed or 1) == 1
  local hasGray   = famsMap.gray == true
  local hasSteel  = famsMap.steel == true
  local hasEarth  = famsMap.earth == true
  local hasSand   = famsMap.sand == true
  local hasSkin   = famsMap.skin == true
  local hasOchre  = famsMap.ochre == true
  local hasOrange = famsMap.orange == true
  local hasCoral  = famsMap.coral == true
  local hasWine   = famsMap.wine == true
  local hasPink   = famsMap.pink == true
  local hasLilac  = famsMap.lilac == true
  local hasViolet = famsMap.violet == true
  local hasIndigo = famsMap.indigo == true
  local hasMint   = famsMap.mint == true
  local hasOlive  = famsMap.olive == true
  -- Fuerza de influencia armonica escala con Conexion % (bajo = familias mas puras/separadas; alto = mundo muy cohesionado)
  local infl = 0.35 + 0.85 * conn
  local baseDarkH = hasWine and 338 or (hasViolet and 290 or (hasIndigo and 276 or (hasPink and 274 or (hasSteel and 242 or (hasOlive and 246 or 262)))))
  local baseLightH = hasPink and 82 or (hasLilac and 86 or ((hasSkin or hasSand or hasCoral) and 88 or (hasViolet and 92 or (hasOrange and 95 or (hasMint and 114 or (hasOlive and 110 or 104))))))
  local prof = {
    darkH  = first and baseDarkH or ((baseDarkH - 10) + rnd() * 26),
    lightH = first and baseLightH or ((baseLightH - 8) + rnd() * 18),
    darkL  = first and 0.17  or (0.155 + rnd() * 0.035),
    lightL = first and 0.962 or (0.945 + rnd() * 0.025),
    darkC  = first and ((hasViolet or hasIndigo or hasWine) and 0.036 or ((hasPink or hasSteel) and 0.032 or 0.028))
             or (((hasViolet or hasIndigo or hasWine) and 0.028 or (hasPink and 0.024 or 0.020)) + rnd() * 0.024),
    lightC = first and ((hasSkin or hasPink or hasSand or hasLilac) and 0.038 or 0.034) or (0.022 + rnd() * 0.028),
    satMul = first and 1.0   or (0.82 + rnd() * 0.32),
  }
  local fam = {}
  for _, id in ipairs(FAM_ORDER) do
    local d = FAM_ANCHORS[id]
    local jh = first and 0 or ((rnd() - 0.5) * 12)
    local jl = first and 0 or ((rnd() - 0.5) * 0.05)
    -- Influencia armonica entre familias (escalada por Conexion %)
    local hShift, cMul, lShift = 0, 1.0, 0
    -- En modo dirigido, Conexion distribuye tonos sin sumar los tintes clasicos.
    if not directed then
      if hasViolet then
        if id == "blue" then hShift = hShift + 10 * infl
        elseif id == "red" then hShift = hShift - 6 * infl end
      end
      if hasIndigo then
        if id == "blue" then hShift = hShift + 12 * infl
        elseif id == "violet" then hShift = hShift - 8 * infl end
      end
      if hasSteel then
        if id == "blue" then hShift = hShift - 6 * infl; cMul = cMul * C.lerp(1.0, 0.88, conn)
        elseif id == "cyan" then hShift = hShift + 6 * infl; cMul = cMul * C.lerp(1.0, 0.90, conn) end
      end
      if hasMint then
        if id == "cyan" then hShift = hShift - 10 * infl
        elseif id == "green" then hShift = hShift + 10 * infl end
      end
      if hasOlive then
        if id == "green" then hShift = hShift - 14 * infl; cMul = cMul * C.lerp(1.0, 0.84, conn)
        elseif id == "gold" then hShift = hShift - 6 * infl; cMul = cMul * C.lerp(1.0, 0.90, conn)
        elseif id == "earth" then hShift = hShift + 8 * infl
        elseif id == "cyan" then hShift = hShift - 8 * infl; cMul = cMul * C.lerp(1.0, 0.90, conn) end
      end
      if hasSand then
        if id == "earth" then hShift = hShift + 6 * infl; cMul = cMul * C.lerp(1.0, 0.92, conn)
        elseif id == "gold" then hShift = hShift - 5 * infl; cMul = cMul * C.lerp(1.0, 0.90, conn) end
      end
      if hasSkin then
        if id == "earth" then hShift = hShift - 6 * infl; cMul = cMul * C.lerp(1.0, 0.92, conn)
        elseif id == "red" then hShift = hShift + 5 * infl; cMul = cMul * C.lerp(1.0, 0.94, conn)
        elseif id == "gold" then hShift = hShift - 8 * infl; cMul = cMul * C.lerp(1.0, 0.93, conn) end
      end
      if hasOchre then
        if id == "gold" then hShift = hShift - 8 * infl; cMul = cMul * C.lerp(1.0, 0.90, conn)
        elseif id == "earth" then hShift = hShift + 8 * infl; cMul = cMul * C.lerp(1.0, 1.06, conn) end
      end
      if hasOrange then
        if id == "gold" then hShift = hShift - 10 * infl
        elseif id == "red" then hShift = hShift + 8 * infl
        elseif id == "earth" then hShift = hShift - 7 * infl end
      end
      if hasCoral then
        if id == "pink" then hShift = hShift + 14 * infl
        elseif id == "orange" then hShift = hShift - 6 * infl
        elseif id == "red" then hShift = hShift + 6 * infl end
      end
      if hasWine then
        if id == "red" then hShift = hShift - 8 * infl; lShift = lShift - 0.03 * conn
        elseif id == "violet" then hShift = hShift + 8 * infl end
      end
      if hasPink then
        if id == "red" then hShift = hShift - 10 * infl
        elseif id == "violet" then hShift = hShift + 12 * infl
        elseif id == "blue" then hShift = hShift + 6 * infl end
      end
      if hasLilac then
        if id == "violet" then hShift = hShift + 4 * infl; lShift = lShift + 0.03 * conn
        elseif id == "blue" then hShift = hShift + 8 * infl end
      end
    end
    fam[id] = {id=id, h=(d.h + hShift + jh) % 360, L=clamp(d.L + jl + lShift, 0.30, 0.90), C=d.C * prof.satMul * cMul}
  end

  -- Familias hermanas unificadas en 1 sola rampa continua:
  --  * Organicos: Tierra + Piel + Arena -> 1 rampa (cafe -> tierra -> piel -> arena)
  --  * Violetas:  Viol. + Rosa + Lila  -> 1 rampa (violeta -> orquidea -> rosa -> lila)
  --  * Vegetales: Verde + Oliva        -> 1 rama bosque/oliva cuando conviven con frios
  --  * Metalico:  Acero                -> tine Gris a pizarra metalica (o rama propia si Gris esta OFF)
  local mergeAccents = (conn >= 0.80)
  local cool, warm = {}, {}
  for _, id in ipairs(COOL_ORDER) do if famsMap[id] then cool[#cool + 1] = fam[id] end end
  local hasGreenCool = (famsMap.green == true)
  local hasBlueOrCyanCool = (famsMap.blue == true or famsMap.cyan == true or famsMap.indigo == true or famsMap.mint == true)
  local oliveIntoForest = hasOlive and hasGreenCool and hasBlueOrCyanCool
  local oliveSeparate = hasOlive and (#cool > 0) and not mergeAccents and not oliveIntoForest
  if hasOlive and (#cool == 0 or (mergeAccents and not oliveIntoForest)) then cool[#cool + 1] = fam.olive end
  local steelSeparate = hasSteel and not hasGray and (#cool > 0) and not mergeAccents
  if hasSteel and not hasGray and (#cool == 0 or mergeAccents) then table.insert(cool, 1, fam.steel) end

  local hasCoreWarm = (famsMap.gold == true or famsMap.ochre == true or famsMap.orange == true or famsMap.coral == true or famsMap.red == true or famsMap.wine == true)
  local hasOrganicGroup = hasEarth or hasSkin or hasSand
  local earthWithSkin = hasEarth and (hasSkin or hasSand)
  local hasVioletGroup = hasViolet or hasPink or hasLilac
  local violetWithPink = hasViolet and (hasPink or hasLilac)

  if famsMap.gold then warm[#warm + 1] = fam.gold end
  if hasSand and not hasCoreWarm then warm[#warm + 1] = fam.sand end
  if hasSkin and (not hasCoreWarm or (mergeAccents and not hasEarth)) then warm[#warm + 1] = fam.skin end
  if famsMap.ochre then warm[#warm + 1] = fam.ochre end
  if famsMap.orange then warm[#warm + 1] = fam.orange end
  if famsMap.coral then warm[#warm + 1] = fam.coral end
  if famsMap.red then warm[#warm + 1] = fam.red end
  if famsMap.wine then warm[#warm + 1] = fam.wine end
  if hasPink and (not hasCoreWarm or (mergeAccents and not hasViolet)) then warm[#warm + 1] = fam.pink end
  if hasLilac and not hasCoreWarm and not hasPink then warm[#warm + 1] = fam.lilac end

  -- 1 sola bandera de rama por grupo hermano cuando conviven con calidos base
  local earthSeparate  = hasEarth and hasCoreWarm
  local skinSeparate   = (hasSkin or hasSand) and hasCoreWarm and not hasEarth and not mergeAccents
  local violetSeparate = hasViolet and hasCoreWarm
  local pinkSeparate   = (hasPink or hasLilac) and hasCoreWarm and not hasViolet and not mergeAccents
  if hasEarth and not hasCoreWarm then warm[#warm + 1] = fam.earth end
  if hasViolet and not hasCoreWarm then warm[#warm + 1] = fam.violet end
  local nChrom = #cool + #warm
  local dark  = {L=prof.darkL,  C=prof.darkC,  H=prof.darkH}
  local light = {L=prof.lightL, C=prof.lightC, H=prof.lightH}
  local data = {mode="ring", N=N, tones=(directed or (tint and tint.preview)) and {} or nil}

  local seen = {}
  local seenLabs = {}
  -- Distancia perceptual minima equilibrada: evita duplicados reales sin romper nunca el orden de valor de las rampas
  local minDist = (N <= 16) and 0.046 or ((N <= 28) and 0.038 or ((N <= 44) and 0.032 or 0.024))
  local minDistSq = minDist * minDist
  local function nearestDistSq(L, a, b)
    local best = math.huge
    for i = 1, #seenLabs do
      local s = seenLabs[i]
      local dL, da, db = L - s[1], a - s[2], b - s[3]
      local d2 = dL * dL + da * da + db * db
      if d2 < best then best = d2 end
    end
    return best
  end
  local function isTooClose(col, k)
    if seen[k] then return true end
    local L, a, b = C.rgbToLab(col)
    return nearestDistSq(L, a, b) < minDistSq
  end
  local function uniq(col)
    local k = C.rgbKey(col)
    if isTooClose(col, k) then
      local L0, a0, b0 = C.rgbToLab(col)
      local C0 = math.sqrt(a0 * a0 + b0 * b0)
      local bestCol, bestK, bestD2 = col, k, nearestDistSq(L0, a0, b0)
      local found = false
      -- Busqueda suave que preserva la jerarquia de valor (dL acotado <= 0.024) y ajusta croma/matiz para no invertir grises
      local dLs = {0, 0.012, -0.012, 0.022, -0.022}
      local cMuls = (C0 < 0.04) and {1.0, 1.35, 0.65, 1.75} or {1.0, 1.18, 0.80, 1.36, 0.64}
      local hDegs = {0, 8, -8, 16, -16, 26, -26}
      for _, dL in ipairs(dLs) do
        for _, cm in ipairs(cMuls) do
          for _, hDeg in ipairs(hDegs) do
            if not (hDeg == 0 and cm == 1.0 and dL == 0) then
              local rad = math.rad(hDeg)
              local cs, sn = math.cos(rad), math.sin(rad)
              local ca, cb = (a0 * cs - b0 * sn) * cm, (a0 * sn + b0 * cs) * cm
              local cand = gamutLabColor(clamp(L0 + dL, 0.04, 0.985), ca, cb, 1.0)
              local ck = C.rgbKey(cand)
              if not seen[ck] then
                local cL, cA, cB = C.rgbToLab(cand)
                local d2 = nearestDistSq(cL, cA, cB)
                if d2 >= minDistSq then
                  col, k, found = cand, ck, true
                  break
                elseif d2 > bestD2 then
                  bestCol, bestK, bestD2 = cand, ck, d2
                end
              end
            end
          end
          if found then break end
        end
        if found then break end
      end
      if not found then col, k = bestCol, bestK end
    end
    seen[k] = true
    local L, a, b = C.rgbToLab(col)
    seenLabs[#seenLabs + 1] = {L, a, b}
    return col
  end
  local function uniqList(list) for i = 1, #list do list[i] = uniq(list[i]) end end

  -- Modo independiente: rampas separadas que no comparten colores (Conexion 0% o muy pocos colores)
  local function independent()
    data.mode = "loose"
    local list = {}
    if hasGray then list[#list + 1] = {id="gray"} end
    for _, f in ipairs(cool) do list[#list + 1] = f end
    if steelSeparate then list[#list + 1] = fam.steel end
    if oliveSeparate then list[#list + 1] = fam.olive end
    for _, f in ipairs(warm) do
      if not ((earthWithSkin and (f.id == "skin" or f.id == "sand"))
           or (violetWithPink and (f.id == "pink" or f.id == "lilac"))) then
        list[#list + 1] = f
      end
    end
    if earthSeparate then list[#list + 1] = fam.earth end
    if skinSeparate then list[#list + 1] = hasSkin and fam.skin or fam.sand end
    if pinkSeparate then list[#list + 1] = hasPink and fam.pink or fam.lilac end
    if violetSeparate then list[#list + 1] = fam.violet end
    if #list == 0 then list[1] = {id="gray"} end
    while #list > N do table.remove(list) end
    local per, extra = N // #list, N % #list
    data.ramps = {}
    for i, f in ipairs(list) do
      local n = per + ((i <= extra) and 1 or 0)
      local keys
      if f.id == "gray" then
        local cols = {}
        local lEnd = unwrapDown(dark.H, light.H)
        for k = 1, n do
          local t = (n == 1) and 0.5 or ((k - 1) / (n - 1))
          local L = C.lerp(dark.L + 0.02, light.L - 0.01, t)
          local Cc = C.lerp(0.022, 0.018, t)
          local H = C.lerp(dark.H, lEnd, t)
          cols[k] = lchColor(L, Cc, H)
        end
        P.tagTones(data, cols, f.id)
        uniqList(cols)
        data.ramps[#data.ramps + 1] = cols
      elseif f.id == "earth" and earthWithSkin then
        local sf = hasSkin and fam.skin or fam.sand
        keys = {
          {L=dark.L + 0.05, C=f.C * 0.52, H=f.h - 14},
          {L=f.L, C=f.C, H=f.h},
          {L=sf.L, C=sf.C * 0.96, H=sf.h},
          {L=0.88, C=sf.C * 0.72, H=sf.h + 10},
        }
        local cols = sampleInclusive(keys, n)
        P.tagTones(data, cols, f.id, nil, nil, sf.id)
        uniqList(cols)
        data.ramps[#data.ramps + 1] = cols
      elseif f.id == "violet" and violetWithPink then
        local pf = hasPink and fam.pink or fam.lilac
        keys = {
          {L=dark.L + 0.06, C=f.C * 0.68, H=(f.h - 12) % 360},
          {L=f.L, C=f.C, H=(f.h + 10) % 360},
          {L=pf.L, C=pf.C * 0.96, H=pf.h},
          {L=0.88, C=pf.C * 0.58, H=(pf.h + 6) % 360},
        }
        local cols = sampleInclusive(keys, n)
        P.tagTones(data, cols, f.id, nil, nil, pf.id)
        uniqList(cols)
        data.ramps[#data.ramps + 1] = cols
      else
        local dd = ((dark.H - f.h + 540) % 360) - 180
        local dl = ((light.H - f.h + 540) % 360) - 180
        keys = {
          {L=dark.L + 0.04, C=f.C * 0.30, H=f.h + dd * 0.35},
          {L=f.L, C=f.C, H=f.h},
          {L=light.L - 0.03, C=f.C * 0.30, H=f.h + dl * 0.35},
        }
        local cols = sampleInclusive(keys, n)
        P.tagTones(data, cols, f.id)
        uniqList(cols)
        data.ramps[#data.ramps + 1] = cols
      end
    end
    return P.tintSet(data, tint)
  end

  if bPct == 0 or nChrom == 0 then return independent() end

  -- Reparto del presupuesto realmente controlado por Conexion % (conn = 0.01..1.0):
  -- Bajo % -> anillo compacto + mayoria en ramas independientes limpias.
  -- Alto % -> anillo amplio que absorbe hasta el 100% de los colores evitando ramas redundantes/duplicadas.
  local avail = N - 2
  local grayFrac = C.lerp(0.06, 0.22, conn)
  local G = hasGray and clamp(round(avail * grayFrac), 1, 9) or 0
  local ringShare = C.lerp(0.24, 1.00, conn)
  local ringBudget = math.max(0, avail - G) * ringShare
  local Ad = (#cool > 0) and (ringBudget * #cool / nChrom) or 0
  local Bd = (#warm > 0) and (ringBudget * #warm / nChrom) or 0
  local W = G
  if not hasGray then
    local mn = math.huge
    if Ad > 0 then mn = math.min(mn, Ad) end
    if Bd > 0 then mn = math.min(mn, Bd) end
    W = clamp(round(mn * C.lerp(0.32, 0.56, conn)), 1, 12)
  end
  local kMin = 1
  local capA = (#warm == 0) and 8 or 5
  local capB = (#cool == 0) and 8 or 5
  local kA = (#cool > 0) and clamp(round((Ad - W) / 2), kMin, capA) or 0
  local kB = (#warm > 0) and clamp(round((Bd - W) / 2), kMin, capB) or 0
  while kA + kB > 10 do
    if kA >= kB then kA = kA - 1 else kB = kB - 1 end
  end
  local function ringSize()
    return 2 + G + ((kA > 0) and (2 * kA + W) or 0) + ((kB > 0) and (2 * kB + W) or 0)
  end
  -- Si Conexion % es muy alto (>= 85%), expandir el anillo todo lo posible para evitar sobrantes duplicados
  if conn >= 0.85 then
    local targetRing = round(N * C.lerp(0.86, 1.0, (conn - 0.85) / 0.15))
    while ringSize() < targetRing do
      local grew = false
      if kA > 0 and kA < capA and (kA + kB < 10) and (kB == 0 or kA <= kB) and (ringSize() + 2 <= targetRing) then
        kA = kA + 1; grew = true
      elseif kB > 0 and kB < capB and (kA + kB < 10) and (ringSize() + 2 <= targetRing) then
        kB = kB + 1; grew = true
      else
        local stepW = (hasGray and 1 or 0) + ((kA > 0) and 1 or 0) + ((kB > 0) and 1 or 0)
        local maxW = hasGray and 9 or 12
        if W < maxW and (ringSize() + stepW <= targetRing) then
          W = W + 1
          if hasGray then G = W end
          grew = true
        end
      end
      if not grew then
        -- Ajuste fino de paridad (+1 neto: -1 en W/G [-3] y +2 en kA/kB [+4]) para evitar rama suelta de 1 color al 100%
        if hasGray and W > 2 and (ringSize() + 1 == targetRing) and (kA + kB + 2 <= 10) then
          local canA = (kA > 0 and kA + 1 <= capA)
          local canB = (kB > 0 and kB + 1 <= capB)
          if canA and canB then
            W = W - 1; G = W; kA = kA + 1; kB = kB + 1
          elseif kA > 0 and kA + 2 <= capA then
            W = W - 1; G = W; kA = kA + 2
          elseif kB > 0 and kB + 2 <= capB then
            W = W - 1; G = W; kB = kB + 2
          end
        end
        break
      end
    end
  end
  while ringSize() > N do
    if kA > kMin and kA >= kB then kA = kA - 1
    elseif kB > kMin then kB = kB - 1
    elseif kA > kMin then kA = kA - 1
    elseif W > 1 then
      W = W - 1
      if hasGray then G = W end
    else break end
  end
  if ringSize() > N then
    -- Para micro-paletas conectadas (ej. 3 a 5 colores con Conexion > 0), crear 1 tira continua armonica
    if bPct > 0 and nChrom > 0 then
      local chain = {{L=dark.L, C=dark.C, H=dark.H}}
      local prev = dark.H
      for _, f in ipairs(cool) do
        local hh = unwrapDown(prev, f.h)
        chain[#chain + 1] = {L=f.L, C=f.C, H=hh, fam=f.id}
        prev = hh
      end
      if #cool > 0 and #warm > 0 then
        local lh = unwrapDown(prev, light.H)
        chain[#chain + 1] = {L=light.L, C=light.C, H=lh}
        prev = lh
      end
      for _, f in ipairs(warm) do
        local hh = unwrapDown(prev, f.h)
        chain[#chain + 1] = {L=f.L, C=f.C, H=hh, fam=f.id}
        prev = hh
      end
      if #warm == 0 or #cool == 0 then
        chain[#chain + 1] = {L=light.L, C=light.C, H=unwrapDown(prev, light.H)}
      end
      local positions = {}
      local cols = sampleInclusive(chain, N, positions)
      P.tagTones(data, cols, nil, chain, positions)
      uniqList(cols)
      data.mode = "loose"
      data.ramps = {cols}
      return P.tintSet(data, tint)
    end
    return independent()
  end

  -- Reservar espacio para ramas independientes inversamente proporcional a Conexion %
  local coreSep   = (earthSeparate and 1 or 0) + (violetSeparate and 1 or 0)
  local accentSep = (skinSeparate and 1 or 0) + (oliveSeparate and 1 or 0) + (pinkSeparate and 1 or 0) + (steelSeparate and 1 or 0)
  local sepCount  = coreSep + accentSep
  local wantRes   = (conn >= 0.85) and 0 or (coreSep * 3 + accentSep * 2)
  local maxResFrac = C.lerp(0.55, 0.0, clamp((conn - 0.15) / 0.70, 0, 1))
  local minBranchReserve = (N >= 14 and sepCount > 0 and wantRes > 0) and math.min(wantRes, math.floor(N * maxResFrac)) or 0
  while ringSize() > (N - minBranchReserve) and (N - minBranchReserve) >= 6 do
    if kA > kMin and kA >= kB then kA = kA - 1
    elseif kB > kMin then kB = kB - 1
    elseif kA > kMin then kA = kA - 1
    elseif W > 1 then
      W = W - 1
      if hasGray then G = W end
    else break end
  end

  local A = (kA > 0) and (2 * kA + W) or 0
  local B = (kB > 0) and (2 * kB + W) or 0
  local branchTotal = N - (2 + G + A + B)

  local function routeKeys(startPole, famList, endPole)
    local keys = {{L=startPole.L, C=startPole.C, H=startPole.H}}
    local prev = startPole.H
    -- Si Viol. ocupa el arco calido solo (ej. Azul + Viol.), anadir luz rosada entre Claro y Violeta
    if startPole == light and #famList == 1 and famList[1].id == "violet" then
      local vf = famList[1]
      local pinkH = unwrapDown(prev, 344)
      keys[#keys + 1] = {L=0.78, C=vf.C * 0.68, H=pinkH, fam="violet"}
      prev = pinkH
    end
    for _, f in ipairs(famList) do
      local hh = unwrapDown(prev, f.h)
      keys[#keys + 1] = {L=f.L, C=f.C, H=hh, fam=f.id}
      prev = hh
    end
    local lastH = prev
    local endH = unwrapDown(prev, endPole.H)
    -- Si el ultimo nodo es Rojo yendo al polo oscuro, curvar suave hacia carmesi/vino (mas berry si Viol. esta activo)
    if #famList > 0 and famList[#famList].id == "red" and endPole == dark then
      endH = prev - (hasViolet and 48 or 34)
    end
    keys[#keys + 1] = {L=endPole.L, C=endPole.C, H=endH}
    return keys
  end

  data.dark  = uniq(lchColor(dark.L, dark.C, dark.H))
  data.light = uniq(lchColor(light.L, light.C, light.H))
  local darkY  = C.luma(data.dark)
  local lightY = C.luma(data.light)
  data.kA, data.kB, data.W = kA, kB, W
  data.cool, data.warm, data.gray, data.branches = {}, {}, {}, {}
  data.famNode = {}
  local stepSum, stepCnt = 0, 0

  if A > 0 then
    local keys = routeKeys(dark, cool, light)
    local positions = directed and {} or nil
    local cols, keyIdx, total = sampleInterior(keys, A, positions)
    -- Jerarquia estricta de valor en escala de grises (frios ligeramente mas profundos: curva t^1.12)
    for i = 1, A do
      local t = i / (A + 1)
      local targetY = C.lerp(darkY, lightY, t ^ 1.12)
      cols[i] = withTargetLuma(cols[i], targetY)
    end
    P.tagTones(data, cols, nil, keys, positions or keyIdx)
    uniqList(cols)
    data.cool = cols
    stepSum, stepCnt = stepSum + total, stepCnt + (A + 1)
    for ki, kd in ipairs(keys) do
      if kd.fam and keyIdx[ki] then data.famNode[kd.fam] = {route="cool", idx=keyIdx[ki]} end
    end
  end
  if B > 0 then
    local keys = routeKeys(light, warm, dark)
    local positions = directed and {} or nil
    local cols, keyIdx, total = sampleInterior(keys, B, positions)
    -- Jerarquia estricta de valor en escala de grises (calidos ligeramente mas claros que frios, sin lavar el rojo a salmon)
    for i = 1, B do
      local tFromDark = (B + 1 - i) / (B + 1) -- i=1 cerca de luz, i=B cerca de oscuro
      local targetY = C.lerp(darkY, lightY, tFromDark ^ 1.0)
      cols[i] = withTargetLuma(cols[i], targetY)
    end
    P.tagTones(data, cols, nil, keys, positions or keyIdx)
    uniqList(cols)
    data.warm = cols
    stepSum, stepCnt = stepSum + total, stepCnt + (B + 1)
    for ki, kd in ipairs(keys) do
      if kd.fam and keyIdx[ki] then data.famNode[kd.fam] = {route="warm", idx=keyIdx[ki]} end
    end
  end
  local ringStep = (stepCnt > 0) and (stepSum / stepCnt) or 0.11

  if G > 0 then
    -- Grises armonicos con temperatura sutil continua (si Acero esta activo, tinte pizarra-metalico azulado)
    local cols = {}
    local gDarkH  = hasSteel and 236 or dark.H
    local gLightH = hasSteel and 220 or light.H
    local lEnd = unwrapDown(gDarkH, gLightH)
    for i = 1, G do
      local t = i / (G + 1)
      local Cc = hasSteel and C.lerp(0.036, 0.026, t) or C.lerp(0.022, 0.018, t)
      local H  = C.lerp(gDarkH, lEnd, t)
      local rawG = lchColor(C.lerp(dark.L, light.L, t), Cc, H)
      cols[i] = withTargetLuma(rawG, C.lerp(darkY, lightY, t))
    end
    P.tagTones(data, cols, "gray")
    uniqList(cols)
    data.gray = cols
  end

  -- Ramas independientes: Tierra(+Piel/Arena), Viol.(+Rosa/Lila), Acero, Oliva y Verde bosque oscuro
  if branchTotal > 0 then
    local fams = {}
    local hasGreen, hasBlueOrCyan = false, false
    for _, f in ipairs(cool) do
      if f.id == "green" then hasGreen = true end
      if f.id == "blue" or f.id == "cyan" or f.id == "indigo" or f.id == "mint" then hasBlueOrCyan = true end
    end
    local needDarkForest = hasGreen and hasBlueOrCyan

    if earthSeparate then fams[#fams + 1] = fam.earth end
    if violetSeparate then fams[#fams + 1] = fam.violet end
    if needDarkForest then
      for _, f in ipairs(cool) do if f.id == "green" then fams[#fams + 1] = f end end
    end
    if steelSeparate then fams[#fams + 1] = fam.steel end
    if skinSeparate then fams[#fams + 1] = hasSkin and fam.skin or fam.sand end
    if oliveSeparate then fams[#fams + 1] = fam.olive end
    if pinkSeparate then fams[#fams + 1] = hasPink and fam.pink or fam.lilac end
    for _, f in ipairs(cool) do
      if not (needDarkForest and f.id == "green") then fams[#fams + 1] = f end
    end
    for _, f in ipairs(warm) do fams[#fams + 1] = f end
    local slots = {}
    for pass = 1, 4 do
      for _, f in ipairs(fams) do slots[#slots + 1] = {f=f, pass=pass} end
    end
    local minNeeded = math.max(#fams, sepCount + (needDarkForest and 1 or 0))
    local nb = clamp(math.max(math.ceil(branchTotal / 3), math.min(minNeeded, math.floor(branchTotal / 2))), 1, #slots)
    while nb < #slots and math.ceil(branchTotal / nb) > 9 do nb = nb + 1 end
    -- Reparto ponderado: acentos (Piel/Oliva/Rosa) reciben maximo 2 colores (3 si N >= 28) para ser sutiles y no invasivos
    local counts = {}
    local per, extra = branchTotal // nb, branchTotal % nb
    for b = 1, nb do counts[b] = per + ((b <= extra) and 1 or 0) end
    local accentCap = (N >= 28) and 3 or 2
    local overflow = 0
    local isAccSlot = {}
    for b = 1, nb do
      local fid = slots[b].f.id
      isAccSlot[b] = (fid == "skin" or fid == "sand" or fid == "olive" or fid == "pink" or fid == "lilac" or fid == "steel")
      if isAccSlot[b] and counts[b] > accentCap then
        overflow = overflow + (counts[b] - accentCap)
        counts[b] = accentCap
      end
    end
    if overflow > 0 then
      local nonAcc = {}
      for b = 1, nb do if not isAccSlot[b] then nonAcc[#nonAcc + 1] = b end end
      if #nonAcc > 0 then
        local idxR = 1
        while overflow > 0 do
          local bi = nonAcc[idxR]
          counts[bi] = counts[bi] + 1
          overflow = overflow - 1
          idxR = (idxR % #nonAcc) + 1
        end
      else
        local idxR = 1
        while overflow > 0 do
          counts[idxR] = counts[idxR] + 1
          overflow = overflow - 1
          idxR = (idxR % nb) + 1
        end
      end
    end
    -- Helper: busca el mejor nodo real en el anillo (primero vecinos naturales; si faltan, el mas cercano perceptual)
    local function labDistSq3(L1, a1, b1, L2, a2, b2)
      local dL, da, db = L1 - L2, a1 - a2, b1 - b2
      return dL * dL + da * da + db * db
    end
    local function findClosestRingNode(prefIds, endA, endB)
      if prefIds then
        for _, pid in ipairs(prefIds) do
          if data.famNode[pid] then return data.famNode[pid] end
        end
      end
      local bestNode, bestD = nil, math.huge
      local function checkList(routeName, list)
        for i = 1, #list do
          local Lc, ac, bc = C.rgbToLab(list[i])
          for _, ep in ipairs({endA, endB}) do
            if ep then
              local er = math.rad(ep.H)
              local d = labDistSq3(Lc, ac, bc, ep.L, ep.C * math.cos(er), ep.C * math.sin(er))
              if d < bestD then
                bestD = d
                bestNode = {route=routeName, idx=i}
              end
            end
          end
        end
      end
      if #data.cool > 0 then checkList("cool", data.cool) end
      if #data.warm > 0 then checkList("warm", data.warm) end
      return bestNode
    end
    -- Orienta una rama especial para que el extremo pegado al nodo del anillo coincida en luz y conecte suave
    local function orientAndBridge(rawKeys, nodeCol, nSteps)
      local L0, C0, H0 = colorLch(nodeCol)
      local firstK, lastK = rawKeys[1], rawKeys[#rawKeys]
      local kList = {}
      if math.abs(L0 - lastK.L) < math.abs(L0 - firstK.L) then
        for i = #rawKeys, 1, -1 do kList[#kList + 1] = rawKeys[i] end
      else
        for i = 1, #rawKeys do kList[#kList + 1] = rawKeys[i] end
      end
      if nSteps >= 2 then
        table.insert(kList, 1, {L=L0, C=C0, H=H0})
      else
        -- 1 solo color: acerca suavemente al nodo sin perder el matiz propio
        local mid = kList[math.ceil(#kList / 2)]
        kList = {
          {L=L0, C=C0, H=H0},
          {L=C.lerp(L0, mid.L, 0.72), C=C.lerp(C0, mid.C, 0.78), H=shiftTowardHue(H0, mid.H, 48)},
        }
      end
      return kList
    end

    local chromaByPass = {0.84, 0.78, 0.58, 0.42}
    local driftByPass = {0, 0, 10, -10}
    for b = 1, nb do
      local sl = slots[b]
      local n = counts[b]
      if n > 0 then
        local isEarthBrown  = (sl.f.id == "earth" and sl.pass == 1 and earthSeparate)
        local isSkinTone    = ((sl.f.id == "skin" or sl.f.id == "sand") and sl.pass == 1 and skinSeparate)
        local isSteelSlate  = (sl.f.id == "steel" and sl.pass == 1 and steelSeparate)
        local isOliveMoss   = (sl.f.id == "olive" and sl.pass == 1 and oliveSeparate)
        local isPinkRose    = ((sl.f.id == "pink" or sl.f.id == "lilac") and sl.pass == 1 and pinkSeparate)
        local isVioletClean = (sl.f.id == "violet" and sl.pass == 1 and violetSeparate)
        local isDarkForest  = (sl.f.id == "green" and sl.pass == 1 and needDarkForest)
        local isSpecial = isEarthBrown or isSkinTone or isSteelSlate or isOliveMoss or isPinkRose or isVioletClean or isDarkForest

        -- Primero construir las claves base de la familia especial para elegir el mejor nodo de anclaje real
        local specialRaw = nil
        local prefIds = nil
        if isEarthBrown then
          local ef = fam.earth
          prefIds = {"ochre", "gold", "orange", "coral", "red"}
          if earthWithSkin then
            local sf = hasSkin and fam.skin or fam.sand
            specialRaw = {
              {L=0.87, C=sf.C * 0.76, H=sf.h + 10},
              {L=sf.L, C=sf.C * 0.96, H=sf.h},
              {L=ef.L + 0.02, C=ef.C, H=ef.h},
              {L=dark.L + 0.05, C=math.max(dark.C, ef.C * 0.52), H=ef.h - 14},
            }
          else
            specialRaw = {
              {L=0.78, C=math.min(0.086, ef.C * 1.02), H=ef.h + 16},
              {L=ef.L + 0.02, C=ef.C, H=ef.h},
              {L=dark.L + 0.05, C=math.max(dark.C, ef.C * 0.52), H=ef.h - 14},
            }
          end
        elseif isSkinTone then
          local sf = hasSkin and fam.skin or fam.sand
          prefIds = {"ochre", "gold", "orange", "coral", "red"}
          specialRaw = {
            {L=0.87, C=sf.C * 0.76, H=sf.h + 10},
            {L=sf.L, C=sf.C * 0.96, H=sf.h},
            {L=0.50, C=sf.C * 0.84, H=sf.h - 14},
          }
        elseif isSteelSlate then
          local stf = fam.steel
          prefIds = {"blue", "indigo", "cyan"}
          specialRaw = {
            {L=0.34, C=stf.C * 0.95, H=stf.h + 8},
            {L=stf.L, C=stf.C, H=stf.h},
            {L=0.80, C=stf.C * 0.72, H=stf.h - 12},
          }
        elseif isOliveMoss then
          local of = fam.olive
          prefIds = {"green", "mint", "gold", "ochre", "cyan"}
          specialRaw = {
            {L=0.75, C=of.C * 0.90, H=of.h - 6},
            {L=of.L, C=of.C * 0.98, H=of.h},
            {L=0.31, C=of.C * 0.68, H=of.h + 10},
          }
        elseif isPinkRose then
          local pf = hasPink and fam.pink or fam.lilac
          prefIds = {"red", "coral", "wine", "orange"}
          specialRaw = {
            {L=0.46, C=pf.C * 0.92, H=(pf.h - 10) % 360},
            {L=pf.L, C=pf.C * 0.98, H=pf.h},
            {L=0.87, C=pf.C * 0.62, H=(pf.h + 6) % 360},
          }
        elseif isVioletClean then
          local vf = fam.violet
          local deepH = shiftTowardHue((vf.h - 12) % 360, dark.H, 18)
          prefIds = {"indigo", "blue", "wine", "red"}
          if violetWithPink then
            local pf = hasPink and fam.pink or fam.lilac
            specialRaw = {
              {L=0.28, C=vf.C * 0.74, H=deepH},
              {L=0.50, C=vf.C * 0.98, H=(vf.h + 14) % 360},
              {L=pf.L, C=pf.C * 0.98, H=pf.h},
              {L=0.87, C=pf.C * 0.60, H=(pf.h + 6) % 360},
            }
          else
            local hasWarmChrom = (famsMap.red == true or famsMap.gold == true or famsMap.orange == true)
            local midH  = (vf.h + 12) % 360
            local pinkH = hasWarmChrom and 354 or 346
            specialRaw = {
              {L=0.28, C=vf.C * 0.72, H=deepH},
              {L=0.52, C=vf.C * 0.96, H=midH},
              {L=0.83, C=vf.C * 0.72, H=pinkH},
            }
          end
        end

        local node = data.famNode[sl.f.id]
        if specialRaw then
          node = findClosestRingNode(prefIds, specialRaw[1], specialRaw[#specialRaw])
        end
        local route = node and node.route or ((A > 0) and "cool" or "warm")
        local list = data[route]
        local idx = node and node.idx or math.max(1, #list // 2)
        if not isSpecial then
          if sl.pass == 3 then idx = idx - 2 elseif sl.pass == 4 then idx = idx + 2 end
        end
        idx = clamp(idx, 1, #list)
        local nodeCol = list[idx]
        local L0, C0, H0 = colorLch(nodeCol)
        local towardDark = isDarkForest and true or (L0 >= 0.56)
        if not isSpecial and (sl.pass == 2 or sl.pass == 4) then towardDark = not towardDark end
        local pole = towardDark and dark or light
        local dh = ((pole.H - H0 + 540) % 360) - 180
        local endL = towardDark and (pole.L + 0.05) or (pole.L - 0.05)
        local cm = isDarkForest and 0.72 or chromaByPass[sl.pass]
        local keys
        if isDarkForest then
          local midH = oliveIntoForest and fam.olive.h or shiftTowardHue(H0, 168, 24)
          local midC = oliveIntoForest and (fam.olive.C * 1.05) or (C0 * 0.70)
          local darkBlueH = (dark.H >= 195 and dark.H <= 275) and dark.H or 236
          local endH = shiftTowardHue(midH, darkBlueH, oliveIntoForest and 62 or 74)
          keys = {
            {L=L0, C=C0, H=H0},
            {L=C.lerp(L0, endL, 0.45), C=midC, H=midH},
            {L=pole.L + 0.03, C=math.max(pole.C, C0 * 0.44), H=endH},
          }
        elseif specialRaw then
          keys = orientAndBridge(specialRaw, nodeCol, n)
        else
          -- Variante intermedia propia de cada familia seleccionada compartiendo los mismos polos Oscuro y Claro
          -- (ej. Azul, Agua y Verde viven en ramas distintas con sus propios tonos intermedios, sin inventar familias apagadas)
          local maxStepH
          if towardDark then
            if H0 >= 120 and H0 <= 215 then
              -- Verde/Menta/Agua oscureciendo: curva natural hacia bosque/petroleo/azul oscuro
              maxStepH = clamp(dh * 0.36, 10, 34)
            elseif H0 >= 45 and H0 <= 115 then
              -- Oro/Ocre/Naranja oscureciendo: curva calida hacia ambar/siena (nunca hacia verde)
              maxStepH = -20
            elseif H0 < 45 or H0 >= 330 then
              -- Coral/Rojo/Vino oscureciendo: curva hacia carmesi/vino profundo
              maxStepH = -16
            else
              maxStepH = clamp(dh * 0.28, -18, 18)
            end
          else
            if H0 >= 190 and H0 <= 310 then
              -- Azul/Indigo/Viol. aclarando: hacia cielo/hielo/lavanda sin cruzar por verde ni durazno
              maxStepH = (H0 >= 285) and 14 or -12
            elseif H0 >= 120 and H0 < 190 then
              -- Verde/Menta/Agua aclarando: hacia lima/aguamarina fresca
              maxStepH = clamp(dh * 0.30, -22, 16)
            else
              -- Calidos aclarando: hacia durazno/crema-dorado
              maxStepH = clamp(dh * 0.32, -16, 22)
            end
          end
          local dr = driftByPass[sl.pass] * 0.5
          local midC = math.max(C0 * cm, sl.f.C * (sl.pass == 1 and 0.88 or 0.72))
          local tipC = math.max(pole.C * 1.15, midC * (towardDark and 0.58 or 0.52))
          keys = {
            {L=L0, C=C0, H=H0},
            {L=C.lerp(L0, endL, 0.50), C=midC, H=(H0 + maxStepH * 0.5 + dr) % 360},
            {L=endL, C=tipC, H=(H0 + maxStepH + dr) % 360},
          }
        end
        local pts, cum = buildFinePath(keys)
        local total = cum[#cum]
        local stepB = isSpecial and (total / n) or math.min(total / n, ringStep)
        local cols = {}
        local startY = C.luma(nodeCol)
        local targetEndY
        if isDarkForest then
          targetEndY = math.max(darkY + 14, math.min(startY - n * 44, 58))
        elseif specialRaw then
          -- Valor final continuo y monotonico desde el nodo del anillo hacia la punta de la rama
          local tipL = keys[#keys].L
          local tipEstY = C.luma(lchColor(tipL, keys[#keys].C, keys[#keys].H))
          if tipL < L0 then
            targetEndY = math.max(darkY + 14, math.min(startY - n * 24, tipEstY))
          else
            targetEndY = math.min(lightY - 10, math.max(startY + n * 24, tipEstY))
          end
        elseif towardDark then
          targetEndY = math.max(darkY + 14, startY - n * 34)
        else
          targetEndY = math.min(lightY - 12, startY + n * 34)
        end
        for k = 1, n do
          local rawC = pickAt(pts, cum, stepB * k)
          cols[k] = withTargetLuma(rawC, C.lerp(startY, targetEndY, k / n))
        end
        local partner
        if isEarthBrown and earthWithSkin then partner = hasSkin and "skin" or "sand" end
        if isVioletClean and violetWithPink then partner = hasPink and "pink" or "lilac" end
        P.tagTones(data, cols, sl.f.id, nil, nil, partner)
        uniqList(cols)
        data.branches[#data.branches + 1] = {route=route, idx=idx, colors=cols}
      end
    end
  end

  -- Fase 1.5: Consolidacion armonica COMPLETA (anillo<->rama, frio<->calido, gris<->cromatico y rama<->rama)
  do
    local mergeThresh = (N <= 28) and 0.052 or ((N <= 44) and 0.042 or 0.032)
    local mergeThreshSq = mergeThresh * mergeThresh
    local function labD2(c1, c2)
      local L1, a1, b1 = C.rgbToLab(c1)
      local L2, a2, b2 = C.rgbToLab(c2)
      local dL, da, db = L1 - L2, a1 - a2, b1 - b2
      return dL * dL + da * da + db * db
    end
    local function minDistToOthers(cand, skipBr, skipCi)
      local best = math.huge
      local ck = C.rgbKey(cand)
      local function chk(c)
        if C.rgbKey(c) == ck then return 0 end
        local d2 = labD2(cand, c)
        if d2 < best then best = d2 end
        return best
      end
      if chk(data.dark) == 0 then return 0 end
      if chk(data.light) == 0 then return 0 end
      for i = 1, #data.cool do if chk(data.cool[i]) == 0 then return 0 end end
      for i = 1, #data.warm do if chk(data.warm[i]) == 0 then return 0 end end
      for i = 1, #data.gray do if chk(data.gray[i]) == 0 then return 0 end end
      for bi = 1, #data.branches do
        local cols = data.branches[bi].colors
        for ci = 1, #cols do
          if not (bi == skipBr and ci == skipCi) then
            if chk(cols[ci]) == 0 then return 0 end
          end
        end
      end
      return best
    end

    -- A) Separar colisiones Frio <-> Calido (ej. verde muy claro vs oro muy claro cerca de Claro) preservando escala de grises
    for ci = 1, #data.cool do
      for wi = 1, #data.warm do
        if labD2(data.cool[ci], data.warm[wi]) < mergeThreshSq then
          local cL, cC, cH = colorLch(data.cool[ci])
          local wL, wC, wH = colorLch(data.warm[wi])
          local cY, wY = C.luma(data.cool[ci]), C.luma(data.warm[wi])
          -- Empujar frio ligeramente mas frio/fresco y calido ligeramente mas calido/dorado sin cambiar sus valores en gris
          data.cool[ci] = withTargetLuma(lchColor(cL, math.min(0.18, math.max(cC * 1.25, 0.055)), (cH + 14) % 360), cY)
          data.warm[wi] = withTargetLuma(lchColor(wL, math.min(0.19, math.max(wC * 1.25, 0.065)), (wH - 12) % 360), wY)
        end
      end
    end

    -- B) Separar colisiones Gris <-> Frio/Calido (manteniendo gris neutro y avivando ligeramente el cromatico)
    for gi = 1, #data.gray do
      for _, list in ipairs({data.cool, data.warm}) do
        for ri = 1, #list do
          if labD2(data.gray[gi], list[ri]) < mergeThreshSq then
            local rL, rC, rH = colorLch(list[ri])
            local rY = C.luma(list[ri])
            list[ri] = withTargetLuma(lchColor(rL, math.min(0.20, math.max(rC * 1.45, 0.068)), rH), rY)
          end
        end
      end
    end

    -- C) Consolidar colisiones Rama <-> Anillo y Rama <-> Rama (punto medio + propagacion armonica + reubicacion util)
    if #data.branches > 0 then
      for _ = 1, 2 do
        local changed = false
        for bi = 1, #data.branches do
          local cols = data.branches[bi].colors
          for ci = 1, #cols do
            local B = cols[ci]
            local bestList, bestIdx, bestD2 = nil, nil, math.huge
            for _, list in ipairs({data.cool, data.warm, data.gray}) do
              for ri = 1, #list do
                local d2 = labD2(B, list[ri])
                if d2 < bestD2 then bestD2, bestList, bestIdx = d2, list, ri end
              end
            end
            local tooCloseOtherBr = false
            for bi2 = 1, #data.branches do
              local cols2 = data.branches[bi2].colors
              for ci2 = 1, #cols2 do
                if not (bi2 == bi and ci2 == ci) and not (bi2 == bi and math.abs(ci2 - ci) == 1) then
                  if labD2(B, cols2[ci2]) < mergeThreshSq then tooCloseOtherBr = true; break end
                end
              end
              if tooCloseOtherBr then break end
            end
            if (bestList and bestD2 < mergeThreshSq) or tooCloseOtherBr then
              if bestList and bestD2 < mergeThreshSq then
                local R = bestList[bestIdx]
                local mid = withTargetLuma(C.lerpLab(R, B, 0.45), C.luma(R))
                bestList[bestIdx] = mid
                if bestIdx > 1 then
                  local nb = bestList[bestIdx - 1]
                  bestList[bestIdx - 1] = withTargetLuma(C.lerpLab(nb, mid, 0.22), C.luma(nb))
                end
                if bestIdx < #bestList then
                  local nb = bestList[bestIdx + 1]
                  bestList[bestIdx + 1] = withTargetLuma(C.lerpLab(nb, mid, 0.22), C.luma(nb))
                end
              end
              local L0, a0, b0 = C.rgbToLab(B)
              local bestCand, bestCandD2 = B, minDistToOthers(B, bi, ci)
              local dLs = {-0.08, 0.08, -0.14, 0.14, -0.20, 0.20, 0}
              local cMuls = {0.62, 1.35, 0.42, 1.0, 1.60}
              local hDegs = {0, -8, 8}
              for _, dL in ipairs(dLs) do
                for _, cm in ipairs(cMuls) do
                  for _, hDeg in ipairs(hDegs) do
                    local rad = math.rad(hDeg)
                    local cs, sn = math.cos(rad), math.sin(rad)
                    local ca, cb = (a0 * cs - b0 * sn) * cm, (a0 * sn + b0 * cs) * cm
                    local cand = gamutLabColor(clamp(L0 + dL, 0.14, 0.94), ca, cb, 1.0)
                    local d2 = minDistToOthers(cand, bi, ci)
                    if d2 > bestCandD2 then
                      bestCand, bestCandD2 = cand, d2
                    end
                  end
                end
                if bestCandD2 >= mergeThreshSq * 1.15 then break end
              end
              cols[ci] = bestCand
              changed = true
            end
          end
        end
        if not changed then break end
      end
    end
  end

  return P.tintSet(data, tint)
end

-- Fase 2: acomoda el MISMO conjunto de colores segun el layout.
-- Regla: dos cuadros solo quedan pegados si son pasos consecutivos de una misma rampa.
local function buildProceduralGrid(totalColors, famsMap, layoutMode, seed, bridgePct, tint, impacts)
  local g = {}
  if layoutMode == "Vacio" then return g end
  local data = generatePaletteSet(totalColors, famsMap, seed, bridgePct, tint)
  if impacts and data.tones then
    for _, tone in ipairs(data.tones) do
      local links = tint.links[tone.family]
      local mixed = tone.row[tone.index]
      if links and C.rgbKey(mixed) ~= C.rgbKey(tone.base) then
        local others = plainTable(links)
        for id, rule in pairs(links) do
          others[id] = nil
          local without = P.tintColor(tone.base, tone.zone, others, tint.limit)
          others[id] = rule
          if C.rgbKey(without) ~= C.rgbKey(mixed) then
            impacts[id] = impacts[id] or {}
            impacts[id][C.rgbKey(mixed)] = true
          end
        end
      end
    end
  end

  local function inb(x, y) return x >= 1 and x <= GRID_COLS and y >= 1 and y <= GRID_ROWS end
  local function occ(x, y) return inb(x, y) and g[cellKey(x, y)] ~= nil end
  local function put(x, y, col) if inb(x, y) then g[cellKey(x, y)] = col end end

  -- Coloca una rampa suelta en un tramo horizontal libre con margen vacio alrededor
  local function placeLoose(cols)
    local n = #cols
    local i0 = 1
    while i0 <= n do
      local len = math.min(GRID_COLS, n - i0 + 1)
      local placed = false
      for tryLen = len, 1, -1 do
        for y = 1, GRID_ROWS do
          for x = 1, GRID_COLS - tryLen + 1 do
            local ok = not (occ(x - 1, y) or occ(x + tryLen, y))
            if ok then
              for k = 0, tryLen - 1 do
                local cx = x + k
                if occ(cx, y) or occ(cx, y - 1) or occ(cx, y + 1) then ok = false; break end
              end
            end
            if ok then
              for k = 0, tryLen - 1 do put(x + k, y, cols[i0 + k]) end
              i0 = i0 + tryLen
              placed = true
              break
            end
          end
          if placed then break end
        end
        if placed then break end
      end
      if not placed then
        for y = 1, GRID_ROWS do
          for x = 1, GRID_COLS do
            if i0 <= n and not occ(x, y) then put(x, y, cols[i0]); i0 = i0 + 1 end
          end
        end
        break
      end
    end
  end

  -- Hace crecer una rama desde un nodo: cada celda nueva solo puede tocar a su celda previa
  local function growPath(sx, sy, cols, prefDirs)
    local n = #cols
    local path, tent = {}, {}
    local budget = 3000
    local function okT(x, y, px, py)
      if not inb(x, y) or occ(x, y) or tent[cellKey(x, y)] then return false end
      for _, d in ipairs(DIRS4) do
        local nx, ny = x + d[1], y + d[2]
        if not (nx == px and ny == py) and (occ(nx, ny) or tent[cellKey(nx, ny)]) then return false end
      end
      return true
    end
    local function dfs(px, py, dir, depth)
      if depth > n then return true end
      budget = budget - 1
      if budget <= 0 then return false end
      local order = {}
      if dir then order[1] = dir end
      for _, d in ipairs(prefDirs) do if d ~= dir then order[#order + 1] = d end end
      for _, d in ipairs(order) do
        local x, y = px + d[1], py + d[2]
        if okT(x, y, px, py) then
          tent[cellKey(x, y)] = true
          path[depth] = {x, y}
          if dfs(x, y, d, depth + 1) then return true end
          tent[cellKey(x, y)] = nil
          path[depth] = nil
        end
      end
      return false
    end
    if dfs(sx, sy, nil, 1) then
      for i, c in ipairs(path) do put(c[1], c[2], cols[i]) end
      return true
    end
    return false
  end

  -- Coloca una lista de rampas sueltas centradas cada una en su propia fila con margen limpio
  local function placeLooseBatch(listOfRamps)
    local rows = {}
    for _, cols in ipairs(listOfRamps) do
      local i0 = 1
      while i0 <= #cols do
        local chunk = {}
        local take = math.min(GRID_COLS - 2, #cols - i0 + 1)
        for k = 0, take - 1 do chunk[#chunk + 1] = cols[i0 + k] end
        rows[#rows + 1] = chunk
        i0 = i0 + take
      end
    end
    local nR = #rows
    if nR == 0 then return end
    if nR <= GRID_ROWS then
      local stepY = (nR <= 6) and 2 or 1
      while (nR - 1) * stepY + 1 > GRID_ROWS and stepY > 1 do stepY = stepY - 1 end
      local startY = math.max(1, (GRID_ROWS - ((nR - 1) * stepY + 1)) // 2 + 1)
      for rIdx, chunk in ipairs(rows) do
        local y = startY + (rIdx - 1) * stepY
        local x0 = math.max(1, (GRID_COLS - #chunk) // 2 + 1)
        for k, c in ipairs(chunk) do put(x0 + k - 1, y, c) end
      end
    else
      for _, chunk in ipairs(rows) do placeLoose(chunk) end
    end
  end

  --============================================================================
  -- Rampas independientes (Conexion 0%) o layout "Sueltas"
  --============================================================================
  if data.mode == "loose" then
    placeLooseBatch(data.ramps)
    return g
  end

  if layoutMode == "Sueltas" then
    local batch = {}
    local main = {}
    if #data.cool > 0 then
      main[1] = data.dark
      for _, c in ipairs(data.cool) do main[#main + 1] = c end
      main[#main + 1] = data.light
      batch[#batch + 1] = main
      if #data.warm > 0 then
        local rev = {}
        for i = #data.warm, 1, -1 do rev[#rev + 1] = data.warm[i] end
        batch[#batch + 1] = rev
      end
    else
      main[1] = data.dark
      for i = #data.warm, 1, -1 do main[#main + 1] = data.warm[i] end
      main[#main + 1] = data.light
      batch[#batch + 1] = main
    end
    if #data.gray > 0 then batch[#batch + 1] = data.gray end
    for _, br in ipairs(data.branches) do batch[#batch + 1] = br.colors end
    placeLooseBatch(batch)
    return g
  end

  --============================================================================
  -- "Arbol" (tronco central vertical + ramas abiertas izq/der) vs "Red" (anillo cerrado)
  --============================================================================
  local W, kA, kB = data.W, data.kA, data.kB
  local cells = {cool={}, warm={}}
  local cx, cy

  if layoutMode == "Arbol" then
    local trunkH = #data.gray + 2
    local yt = clamp((GRID_ROWS - trunkH) // 2 + 1, 1, GRID_ROWS - trunkH + 1)
    local yb = yt + trunkH - 1
    local xc = math.floor(GRID_COLS / 2) -- columna central 9 (8 celdas izq, 9 der)
    put(xc, yb, data.dark)
    put(xc, yt, data.light)
    for i, col in ipairs(data.gray) do put(xc, yb - i, col) end

    -- Selecciona filas espaciadas para ramas horizontales abiertas (con aire entre ramas)
    local function pickLimbRows(nItems, maxSideCols, bottomToTop)
      if nItems <= 0 then return {} end
      local minB = math.max(1, math.ceil(nItems / maxSideCols))
      local idealB = clamp(math.ceil(nItems / 4), minB, 5)
      -- Preferir filas del tronco con separacion >= 2; si faltan, expandir al lienzo 1..GRID_ROWS
      local rows = {}
      local function collectSpaced(yStart, yEnd, step)
        local out = {}
        for y = yStart, yEnd, step do out[#out + 1] = y end
        return out
      end
      local cand = bottomToTop and collectSpaced(yb, yt, -2) or collectSpaced(yt, yb, 2)
      if #cand < idealB then
        cand = bottomToTop and collectSpaced(math.min(GRID_ROWS, yb + 1), math.max(1, yt - 1), -2)
                           or collectSpaced(math.max(1, yt - 1), math.min(GRID_ROWS, yb + 1), 2)
      end
      if #cand < idealB then
        cand = bottomToTop and collectSpaced(GRID_ROWS, 1, -2) or collectSpaced(1, GRID_ROWS, 2)
      end
      if #cand < minB then
        cand = bottomToTop and collectSpaced(GRID_ROWS, 1, -1) or collectSpaced(1, GRID_ROWS, 1)
      end
      local nb = math.min(idealB, #cand)
      for i = 1, nb do
        local idx = (nb == 1) and math.ceil(#cand / 2) or (1 + round((i - 1) * (#cand - 1) / (nb - 1)))
        rows[i] = cand[idx]
      end
      return rows
    end

    -- Frios brotan como ramas horizontales abiertas hacia la IZQUIERDA (de abajo oscuro a arriba claro)
    if #data.cool > 0 then
      local leftMax = xc - 1
      local rows = pickLimbRows(#data.cool, leftMax, true)
      local nb = #rows
      local per, extra = #data.cool // nb, #data.cool % nb
      local pos = 1
      for b = 1, nb do
        local len = per + ((b <= extra) and 1 or 0)
        local y = rows[b]
        for k = 1, len do
          cells.cool[pos] = {xc - k, y}
          pos = pos + 1
        end
      end
    end

    -- Calidos brotan como ramas horizontales abiertas hacia la DERECHA (de abajo oscuro a arriba claro, suave al tronco)
    if #data.warm > 0 then
      local rightMax = GRID_COLS - xc
      local rows = pickLimbRows(#data.warm, rightMax, true)
      local nb = #rows
      local per, extra = #data.warm // nb, #data.warm % nb
      local pos = #data.warm
      for b = 1, nb do
        local len = per + ((b <= extra) and 1 or 0)
        local y = rows[b]
        for k = 1, len do
          cells.warm[pos] = {xc + k, y}
          pos = pos - 1
        end
      end
    end

    cx, cy = xc, (yt + yb) / 2
  else
    local w = W + 2
    local h = kA + kB + 1
    local x0 = (GRID_COLS - w) // 2 + 1
    local x1 = x0 + w - 1
    local y0 = (GRID_ROWS - h) // 2 + 1
    local ym = y0 + kA
    local y1 = ym + kB
    put(x0, ym, data.dark)
    put(x1, ym, data.light)
    if kA > 0 then
      for y = ym - 1, y0, -1 do cells.cool[#cells.cool + 1] = {x0, y} end
      for x = x0 + 1, x1 - 1 do cells.cool[#cells.cool + 1] = {x, y0} end
      for y = y0, ym - 1 do cells.cool[#cells.cool + 1] = {x1, y} end
    end
    if kB > 0 then
      for y = ym + 1, y1 do cells.warm[#cells.warm + 1] = {x1, y} end
      for x = x1 - 1, x0 + 1, -1 do cells.warm[#cells.warm + 1] = {x, y1} end
      for y = y1, ym + 1, -1 do cells.warm[#cells.warm + 1] = {x0, y} end
    end
    for i, col in ipairs(data.gray) do put(x0 + i, ym, col) end
    cx, cy = (x0 + x1) / 2, ym
  end

  for i, c in ipairs(cells.cool) do put(c[1], c[2], data.cool[i]) end
  for i, c in ipairs(cells.warm) do put(c[1], c[2], data.warm[i]) end

  for _, br in ipairs(data.branches) do
    local list = cells[br.route]
    local placed = false
    for _, off in ipairs({0, 1, -1, 2, -2, 3, -3}) do
      local c = list[br.idx + off]
      if c then
        local ox, oy = c[1] - cx, c[2] - cy
        local dirs = {}
        for _, d in ipairs(DIRS4) do dirs[#dirs + 1] = d end
        table.sort(dirs, function(a, b) return (a[1] * ox + a[2] * oy) > (b[1] * ox + b[2] * oy) end)
        if growPath(c[1], c[2], br.colors, dirs) then placed = true; break end
      end
    end
    if not placed then placeLoose(br.colors) end
  end

  return g
end

-- Calcula ruta entre (x1,y1) y (x2,y2). Si avoidGrid se pasa (modo Puente), busca el camino mas corto
-- y con menos giros rodeando celdas ocupadas sin sobreescribir colores existentes!
local function pathCells(x1, y1, x2, y2, avoidGrid)
  if avoidGrid then
    local dirs = {{1,0}, {-1,0}, {0,1}, {0,-1}}
    local bestCost = {}
    local parent = {}
    -- Cola simple ordenada por costo (pasos * 100 + giros * 5) sobre cuadricula pequena 18x11
    local open = {{x=x1, y=y1, dir=0, cost=0}}
    bestCost[cellKey(x1, y1) * 10] = 0
    local foundState = nil

    while #open > 0 do
      local bestI = 1
      for i = 2, #open do
        if open[i].cost < open[bestI].cost then bestI = i end
      end
      local cur = table.remove(open, bestI)
      if cur.x == x2 and cur.y == y2 then
        foundState = cur
        break
      end
      for dIdx, d in ipairs(dirs) do
        local nx, ny = cur.x + d[1], cur.y + d[2]
        if nx >= 1 and nx <= GRID_COLS and ny >= 1 and ny <= GRID_ROWS then
          local isEnd = (nx == x2 and ny == y2)
          if isEnd or not avoidGrid[cellKey(nx, ny)] then
            local turnPen = (cur.dir ~= 0 and cur.dir ~= dIdx) and 5 or 0
            local nCost = cur.cost + 100 + turnPen
            local sKey = cellKey(nx, ny) * 10 + dIdx
            if not bestCost[sKey] or nCost < bestCost[sKey] then
              bestCost[sKey] = nCost
              parent[sKey] = {x=cur.x, y=cur.y, dir=cur.dir}
              open[#open + 1] = {x=nx, y=ny, dir=dIdx, cost=nCost}
            end
          end
        end
      end
    end

    if foundState then
      local rev = {}
      local cx, cy, cd = foundState.x, foundState.y, foundState.dir
      while true do
        rev[#rev + 1] = {x=cx, y=cy}
        if cx == x1 and cy == y1 then break end
        local p = parent[cellKey(cx, cy) * 10 + cd]
        if not p then break end
        cx, cy, cd = p.x, p.y, p.dir
      end
      local pts = {}
      for i = #rev, 1, -1 do pts[#pts + 1] = rev[i] end
      return pts
    end
  end

  -- Respaldo recto o en L (para Rama o si el destino esta completamente encerrado)
  local pts = {}
  local function pushStep(ax, ay, bx, by, skipFirst)
    local dx, dy = bx - ax, by - ay
    local n = math.max(math.abs(dx), math.abs(dy))
    local startI = skipFirst and 1 or 0
    for i = startI, n do
      local t = (n == 0) and 0 or (i / n)
      pts[#pts + 1] = {x=round(ax + dx * t), y=round(ay + dy * t)}
    end
  end
  if x1 == x2 or y1 == y2 then
    pushStep(x1, y1, x2, y2, false)
  else
    pushStep(x1, y1, x2, y1, false)
    pushStep(x2, y1, x2, y2, true)
  end
  return pts
end

-- Busca una tira corta limpia de 'stepsNeeded' celdas vacias (L tonos + 1 falso duplicado)
-- saliendo desde (x1,y1) en direccion a (tx,ty), evitando pegarse a otras rampas cuando hay espacio
local function shortPortalPath(x1, y1, tx, ty, stepsNeeded, grid)
  local ox, oy = tx - x1, ty - y1
  local pref = {{1,0}, {-1,0}, {0,1}, {0,-1}}
  table.sort(pref, function(a, b) return (a[1] * ox + a[2] * oy) > (b[1] * ox + b[2] * oy) end)

  local function search(strictIsolation)
    local bestPath = nil
    local bestLen = 0
    local visited = {[cellKey(x1, y1)] = true}
    local curPath = {{x=x1, y=y1}}
    local budget = 1500

    local function validCell(nx, ny, px, py)
      if nx < 1 or nx > GRID_COLS or ny < 1 or ny > GRID_ROWS then return false end
      local nk = cellKey(nx, ny)
      if grid[nk] or visited[nk] then return false end
      if strictIsolation then
        for _, d in ipairs(DIRS4) do
          local ax, ay = nx + d[1], ny + d[2]
          if not (ax == px and ay == py) then
            local ak = cellKey(ax, ay)
            if (ax >= 1 and ax <= GRID_COLS and ay >= 1 and ay <= GRID_ROWS) and (grid[ak] or visited[ak]) then
              return false
            end
          end
        end
      end
      return true
    end

    local function dfs(px, py, prevDir)
      local depth = #curPath - 1
      if depth > bestLen then
        bestLen = depth
        bestPath = {}
        for i, p in ipairs(curPath) do bestPath[i] = {x=p.x, y=p.y} end
      end
      if depth >= stepsNeeded then return true end
      budget = budget - 1
      if budget <= 0 then return false end
      local order = {}
      if prevDir then order[1] = prevDir end
      for _, d in ipairs(pref) do if d ~= prevDir then order[#order + 1] = d end end
      for _, d in ipairs(order) do
        local nx, ny = px + d[1], py + d[2]
        if validCell(nx, ny, px, py) then
          visited[cellKey(nx, ny)] = true
          curPath[#curPath + 1] = {x=nx, y=ny}
          if dfs(nx, ny, d) then return true end
          curPath[#curPath] = nil
          visited[cellKey(nx, ny)] = nil
        end
      end
      return false
    end

    if dfs(x1, y1, nil) then return bestPath end
    return (bestLen >= 2) and bestPath or nil
  end

  local isolated = search(true)
  if isolated and (#isolated - 1) >= stepsNeeded then return isolated end
  local relaxed = search(false)
  if relaxed and (not isolated or #relaxed > #isolated) then return relaxed end
  return isolated or relaxed
end

local function computeActionPreview(tool, anchor, tx, ty, invertBranchDir)
  if not anchor then return nil end
  local gx1, gy1 = anchor.x, anchor.y
  if gx1 == tx and gy1 == ty then return nil end
  local pst = state.pal
  local startCol = pst.grid[cellKey(gx1, gy1)] or state.baseFg

  local out = {}
  if tool == "bridge" then
    local targetCellCol = pst.grid[cellKey(tx, ty)]
    local endCol = targetCellCol or (C.sameRgb(startCol, state.baseBg) and state.baseFg or state.baseBg)
    local bLen = clamp(pst.bridgeLen or 3, 1, 8)
    local pts
    if targetCellCol then
      -- Si el color destino esta lejos (> bLen cuadros vacios), crear puente corto de 'bLen' tonos + 1 falso duplicado!
      local direct = pathCells(gx1, gy1, tx, ty, pst.grid)
      local directHasObstacles = false
      for i = 2, #direct - 1 do
        if pst.grid[cellKey(direct[i].x, direct[i].y)] then directHasObstacles = true; break end
      end
      if not directHasObstacles and #direct >= 2 and (#direct - 2) <= bLen then
        pts = direct
      else
        pts = shortPortalPath(gx1, gy1, tx, ty, bLen + 1, pst.grid) or direct
      end
    else
      pts = pathCells(gx1, gy1, tx, ty, pst.grid)
    end
    if not pts or #pts < 2 then return nil end
    for i, pt in ipairs(pts) do
      local t = (i - 1) / (#pts - 1)
      local c = (i == 1) and C.toRgb(startCol) or ((i == #pts) and C.toRgb(endCol) or C.lerpLab(startCol, endCol, t))
      out[#out + 1] = {x=pt.x, y=pt.y, color=c, isPortal=(targetCellCol ~= nil and i == #pts and (pt.x ~= tx or pt.y ~= ty))}
    end
  elseif tool == "branch" then
    local pts = pathCells(gx1, gy1, tx, ty, nil)
    if #pts < 2 then return nil end
    local dx, dy = tx - gx1, ty - gy1
    local goLight = (math.abs(dx) >= math.abs(dy)) and (dx > 0) or (dy < 0)
    if invertBranchDir then goLight = not goLight end
    local n = #pts
    for i, pt in ipairs(pts) do
      if i == 1 then
        out[#out + 1] = {x=pt.x, y=pt.y, color=C.toRgb(startCol)}
      else
        local u = ((i - 1) / (n - 1)) * (goLight and 1 or -1)
        local col = (state.shadeMode == "Arco")
          and C.shadeArc(startCol, u, 28, 30, 74)
          or  C.shadeSun(startCol, u, 28, 30, 74)
        out[#out + 1] = {x=pt.x, y=pt.y, color=col}
      end
    end
  end
  return out
end

local function makeSnap(pst)
  return {
    baseGrid = cloneGrid(pst.baseGrid),
    hueOffset = pst.hueOffset,
    satScale = pst.satScale,
    contrast = pst.contrast,
    bridgePct = pst.bridgePct,
    totalColors = pst.totalColors,
    tint = P.tintSettings(pst.tint), tintMask = pst.tintMask,
    layoutMode = pst.layoutMode, seed = pst.seed, fams = plainTable(pst.fams),
    importedPalette = pst.importedPalette,
    customEdited = pst.customEdited,
  }
end

local function applySnap(pst, snap)
  pst.baseGrid = snap.baseGrid
  pst.hueOffset = snap.hueOffset
  pst.satScale = snap.satScale
  pst.contrast = snap.contrast
  if snap.bridgePct ~= nil then pst.bridgePct = snap.bridgePct end
  if snap.totalColors ~= nil then pst.totalColors = snap.totalColors end
  pst.tint, pst.tintMask = snap.tint, snap.tintMask
  pst.seed, pst.fams, pst.layoutMode = snap.seed, snap.fams, snap.layoutMode
  pst.importedPalette = snap.importedPalette
  pst.customEdited = snap.customEdited
  pst.anchor = nil
  pst.lastBridge = nil
end

function P.pushUndo()
  local pst = state.pal
  pst.undo[#pst.undo + 1] = makeSnap(pst)
  pst.redo = {}
  while #pst.undo > 20 do table.remove(pst.undo, 1) end
end

function P.popUndo()
  local pst = state.pal
  if #pst.undo == 0 then return end
  pst.redo[#pst.redo + 1] = makeSnap(pst)
  while #pst.redo > 20 do table.remove(pst.redo, 1) end
  applySnap(pst, table.remove(pst.undo))
  P.rebuild(false)
end

function P.popRedo()
  local pst = state.pal
  if #pst.redo == 0 then return end
  pst.undo[#pst.undo + 1] = makeSnap(pst)
  while #pst.undo > 20 do table.remove(pst.undo, 1) end
  applySnap(pst, table.remove(pst.redo))
  P.rebuild(false)
end

function P.bakeGrading()
  local pst = state.pal
  if pst.hueOffset == 0 and pst.satScale == 100 and pst.contrast == 100 then return end
  pst.baseGrid = cloneGrid(pst.grid)
  pst.hueOffset = 0
  pst.satScale = 100
  pst.contrast = 100
end

function P.generateGrid(pst)
  pst.tintMask = {}
  return buildProceduralGrid(pst.totalColors, pst.fams, pst.layoutMode, pst.seed, pst.bridgePct, pst.tint, pst.tintMask)
end

function P.regenerate(saveUndo)
  local pst = state.pal
  if saveUndo and next(pst.baseGrid) ~= nil then P.pushUndo() end
  pst.importedPalette = nil
  pst.baseGrid = P.generateGrid(pst)
  pst.customEdited = false
  pst.anchor = nil
  pst.lastBridge = nil
  boundsDirty = 2
  P.rebuild(false)
end

function P.buildPalette()
  local pst = state.pal
  if not pst.customEdited and next(pst.baseGrid) == nil and pst.layoutMode ~= "Vacio" then
    pst.baseGrid = P.generateGrid(pst)
  end
  local grid = {}
  local seen = {}
  local unique = 0
  for k, col in pairs(pst.baseGrid) do
    local gCol = gradeColor(col, pst.hueOffset, pst.satScale, pst.contrast)
    grid[k] = gCol
    local rk = C.rgbKey(gCol)
    if not seen[rk] then
      seen[rk] = true
      unique = unique + 1
    end
  end
  pst.grid = grid
  pst.uniqueCount = unique
  return grid
end

function P.randomize()
  local pst = state.pal
  if pst.layoutMode == "Vacio" then pst.layoutMode = "Red" end
  P.pushUndo()
  local nextSeed = pst.seed + math.random(1, 53)
  if nextSeed > 9000 then nextSeed = (nextSeed % 53) + 2 end
  pst.seed = nextSeed
  pst.hueOffset = 0
  pst.satScale = 100
  pst.contrast = 100
  pst.baseGrid = P.generateGrid(pst)
  pst.customEdited = false
  pst.anchor = nil
  pst.lastBridge = nil
  boundsDirty = 2
  P.rebuild(false)
end

-- Azar libre (Mix): propone paletas realmente distintas en cantidad (6..34), familias, saturacion, contraste y matiz
function P.randomizeWild()
  local pst = state.pal
  if pst.layoutMode == "Vacio" then pst.layoutMode = "Red" end
  P.pushUndo()

  local function rInt(lo, hi) return math.random(lo, hi) end
  local chromIds = {
    "steel", "earth", "sand", "skin", "ochre", "gold", "orange", "coral", "red", "wine",
    "pink", "lilac", "violet", "indigo", "blue", "cyan", "mint", "green", "olive",
  }
  local archetypes = {
    -- 1. Duotono + gris
    function()
      local f = {gray=(rInt(1, 100) <= 75)}
      local a = chromIds[rInt(1, #chromIds)]
      local b = chromIds[rInt(1, #chromIds)]
      while b == a do b = chromIds[rInt(1, #chromIds)] end
      f[a], f[b] = true, true
      return rInt(8, 18), f, rInt(84, 114), rInt(90, 108), rInt(25, 85), (rInt(1, 100) <= 45) and rInt(-14, 14) or 0
    end,
    -- 2. Pastel suave
    function()
      local f = {gray=true}
      local k = rInt(3, 5)
      for _ = 1, k do f[chromIds[rInt(1, #chromIds)]] = true end
      return rInt(10, 26), f, rInt(64, 86), rInt(86, 100), rInt(30, 80), (rInt(1, 100) <= 40) and rInt(-12, 12) or 0
    end,
    -- 3. Retro vibrante
    function()
      local f = {gray=(rInt(1, 100) <= 60)}
      local k = rInt(4, 6)
      for _ = 1, k do f[chromIds[rInt(1, #chromIds)]] = true end
      return rInt(12, 32), f, rInt(100, 122), rInt(96, 110), rInt(40, 90), (rInt(1, 100) <= 45) and rInt(-14, 14) or 0
    end,
    -- 4. Bosque y tierra
    function()
      local f = {gray=(rInt(1, 100) <= 70), green=true, earth=true, gold=(rInt(1, 100) <= 80)}
      if rInt(1, 100) <= 75 then f.blue = true else f.cyan = true end
      if rInt(1, 100) <= 45 then f.olive = true end
      if rInt(1, 100) <= 40 then f.red = true end
      return rInt(14, 30), f, rInt(80, 110), rInt(92, 108), rInt(35, 80), rInt(-12, 12)
    end,
    -- 5. Nocturno / Fantasia fria
    function()
      local f = {gray=(rInt(1, 100) <= 60), blue=true, violet=true, cyan=(rInt(1, 100) <= 80)}
      if rInt(1, 100) <= 45 then f.indigo = true end
      if rInt(1, 100) <= 45 then f.lilac = true end
      if rInt(1, 100) <= 55 then f.gold = true end
      return rInt(10, 28), f, rInt(86, 116), rInt(94, 110), rInt(35, 80), rInt(-14, 14)
    end,
    -- 6. Calido / Atardecer / Volcanico
    function()
      local f = {gray=(rInt(1, 100) <= 50), gold=true, red=true, earth=(rInt(1, 100) <= 75), violet=(rInt(1, 100) <= 70)}
      if rInt(1, 100) <= 50 then f.orange = true end
      if rInt(1, 100) <= 40 then f.coral = true end
      return rInt(10, 26), f, rInt(86, 116), rInt(92, 108), rInt(30, 80), rInt(-12, 12)
    end,
    -- 7. Monocromo / Analogo compacto
    function()
      local f = {gray=(rInt(1, 100) <= 80)}
      local idx = rInt(1, #chromIds)
      f[chromIds[idx]] = true
      if rInt(1, 100) <= 65 then f[chromIds[(idx % #chromIds) + 1]] = true end
      return rInt(6, 16), f, rInt(82, 114), rInt(90, 108), rInt(20, 85), (rInt(1, 100) <= 45) and rInt(-14, 14) or 0
    end,
    -- 8. Completa variada (hasta 34 colores)
    function()
      local f = {gray=(rInt(1, 100) <= 85)}
      for _, id in ipairs(chromIds) do
        if rInt(1, 100) <= 45 then f[id] = true end
      end
      return rInt(18, 34), f, rInt(82, 114), rInt(90, 108), rInt(25, 85), (rInt(1, 100) <= 40) and rInt(-14, 14) or 0
    end,
  }

  local pick = archetypes[rInt(1, #archetypes)]
  local nCol, fMap, sat, con, bPct, hOff = pick()
  local anyFam = false
  for _, fm in ipairs(FAMILIES) do
    local v = (fMap[fm.id] == true)
    pst.fams[fm.id] = v
    if v then anyFam = true end
  end
  if not anyFam then pst.fams.blue = true; pst.fams.gold = true end

  pst.totalColors = clamp(nCol, 6, 34)
  pst.satScale    = clamp(sat, 20, 160)
  pst.contrast    = clamp(con, 40, 130)
  pst.bridgePct   = clamp(bPct, 0, 100)
  pst.hueOffset   = clamp(hOff, -180, 180)
  pst.seed        = (pst.seed or 1) + 7 + math.random(1, 199)
  pst.baseGrid    = P.generateGrid(pst)
  pst.customEdited = false
  pst.anchor      = nil
  pst.lastBridge  = nil
  boundsDirty     = 2
  P.rebuild(false)
end

-- Actualiza en vivo Largo del puente; si acabas de trazar un Puente, lo redimensiona al instante sin dar Enter!
function P.applyBridgeLen(newLen)
  local pst = state.pal
  local v = clamp(round(newLen or 3), 1, 8)
  pst.bridgeLen = v
  if pst.lastBridge and not pst.anchor then
    local lb = pst.lastBridge
    pst.baseGrid = cloneGrid(lb.preGrid)
    P.buildPalette()
    local prev = computeActionPreview("bridge", {x=lb.ax, y=lb.ay}, lb.bx, lb.by, false)
    if prev then
      for _, p in ipairs(prev) do
        pst.baseGrid[cellKey(p.x, p.y)] = C.toRgb(p.color)
      end
      pst.customEdited = true
    end
    boundsDirty = 2
    P.rebuild(false)
  else
    boundsDirty = 2
    P.repaint()
  end
end

-- Descompone cualquier conjunto de colores (generado o importado) en rampas conectadas por matiz,
-- ordenadas de oscuro a claro respetando familias y conexiones naturales (polo oscuro -> frios -> polo claro, calidos, grises, tierra, violetas).
local function decomposeEntriesIntoRamps(entries)
  local res = {dark=nil, light=nil, gray={}, cool={}, warm={}, earth={}, violet={}}
  if not entries or #entries == 0 then return res end

  local pool = {}
  for i, e in ipairs(entries) do pool[i] = e end

  -- Extraer polo oscuro y polo claro si hay >= 5 colores
  if #pool >= 5 then
    local darkIdx, minY = nil, 999
    for i, e in ipairs(pool) do
      local y = C.luma(e.col)
      local _, cc = colorLch(e.col)
      if y < 62 and cc < 0.085 and y < minY then minY, darkIdx = y, i end
    end
    if darkIdx then
      res.dark = table.remove(pool, darkIdx)
    end
    local lightIdx, maxY = nil, -1
    for i, e in ipairs(pool) do
      local y = C.luma(e.col)
      local _, cc = colorLch(e.col)
      if y > 205 and cc < 0.095 and y > maxY then maxY, lightIdx = y, i end
    end
    if lightIdx then
      res.light = table.remove(pool, lightIdx)
    end
  end

  for _, e in ipairs(pool) do
    local _, cc, hh = colorLch(e.col)
    if cc < 0.036 then
      res.gray[#res.gray + 1] = e
    elseif hh >= 115 and hh < 270 then
      res.cool[#res.cool + 1] = e
    elseif hh >= 270 and hh < 335 then
      res.violet[#res.violet + 1] = e
    elseif hh >= 18 and hh < 76 and cc < 0.095 then
      res.earth[#res.earth + 1] = e
    else
      res.warm[#res.warm + 1] = e
    end
  end

  local function sortByLumaAsc(t)
    table.sort(t, function(a, b)
      local ya, yb = C.luma(a.col), C.luma(b.col)
      if math.abs(ya - yb) > 1.0 then return ya < yb end
      local _, _, ha = colorLch(a.col)
      local _, _, hb = colorLch(b.col)
      return ha < hb
    end)
  end
  sortByLumaAsc(res.gray)
  sortByLumaAsc(res.cool)
  sortByLumaAsc(res.warm)
  sortByLumaAsc(res.earth)
  sortByLumaAsc(res.violet)
  return res
end

-- Ordena una lista de colores para exportar (Reemplazar / + Agregar):
-- por familias conectadas y siempre de mas oscuro a mas claro dentro de cada rampa!
local function sortColorsHueConnected(list)
  local entries = {}
  for i, col in ipairs(list) do entries[i] = {col=col, idx=i} end
  local d = decomposeEntriesIntoRamps(entries)
  local out = {}
  local function push(e) if e then out[#out + 1] = e.col end end
  local function pushList(t) for _, e in ipairs(t) do out[#out + 1] = e.col end end
  push(d.dark)
  pushList(d.cool)
  push(d.light)
  pushList(d.warm)
  pushList(d.gray)
  pushList(d.earth)
  pushList(d.violet)
  for i = 1, #out do list[i] = out[i] end
end

-- Acomoda una paleta importada en cualquiera de los 4 ordenes (Red, Arbol, Sueltas, Vacio)
-- preservando exactamente sus colores e indices del sprite!
local function layoutImportedPalette(entries, layoutMode)
  local g, idxMap = {}, {}
  if not entries or #entries == 0 or layoutMode == "Vacio" then return g, idxMap end
  local function inb(x, y) return x >= 1 and x <= GRID_COLS and y >= 1 and y <= GRID_ROWS end
  local function occ(x, y) return inb(x, y) and g[cellKey(x, y)] ~= nil end
  local function putE(x, y, e)
    if inb(x, y) and e then
      local ck = cellKey(x, y)
      g[ck] = e.col
      if e.idx ~= nil then idxMap[ck] = e.idx end
      return true
    end
    return false
  end
  local function placeRowLoose(list)
    local n, i0 = #list, 1
    while i0 <= n do
      local len = math.min(GRID_COLS, n - i0 + 1)
      local placed = false
      for tryLen = len, 1, -1 do
        for y = 1, GRID_ROWS do
          for x = 1, GRID_COLS - tryLen + 1 do
            local ok = not (occ(x - 1, y) or occ(x + tryLen, y))
            if ok then
              for k = 0, tryLen - 1 do
                if occ(x + k, y) or occ(x + k, y - 1) or occ(x + k, y + 1) then ok = false; break end
              end
            end
            if ok then
              for k = 0, tryLen - 1 do putE(x + k, y, list[i0 + k]) end
              i0 = i0 + tryLen
              placed = true
              break
            end
          end
          if placed then break end
        end
        if placed then break end
      end
      if not placed then
        for y = 1, GRID_ROWS do
          for x = 1, GRID_COLS do
            if i0 <= n and not occ(x, y) then putE(x, y, list[i0]); i0 = i0 + 1 end
          end
        end
        break
      end
    end
  end

  local d = decomposeEntriesIntoRamps(entries)
  if layoutMode == "Sueltas" then
    local rows = {}
    local main = {}
    if d.dark then main[#main + 1] = d.dark end
    for _, e in ipairs(d.cool) do main[#main + 1] = e end
    if d.light then main[#main + 1] = d.light end
    if #main > 0 then rows[#rows + 1] = main end
    if #d.warm > 0 then rows[#rows + 1] = d.warm end
    if #d.gray > 0 then rows[#rows + 1] = d.gray end
    if #d.earth > 0 then rows[#rows + 1] = d.earth end
    if #d.violet > 0 then rows[#rows + 1] = d.violet end
    -- Centrar filas verticalmente con 1 fila vacia entre ellas si caben
    local totalH = #rows * 2 - 1
    local y = (totalH <= GRID_ROWS) and (math.floor((GRID_ROWS - totalH) / 2) + 1) or 1
    local stepY = (totalH <= GRID_ROWS) and 2 or 1
    for _, row in ipairs(rows) do
      if #row <= GRID_COLS and y <= GRID_ROWS then
        local x0 = math.floor((GRID_COLS - #row) / 2) + 1
        local clean = true
        for k = 1, #row do if occ(x0 + k - 1, y) then clean = false; break end end
        if clean then
          for k = 1, #row do putE(x0 + k - 1, y, row[k]) end
          y = y + stepY
        else
          placeRowLoose(row)
        end
      else
        placeRowLoose(row)
      end
    end
    return g, idxMap
  elseif layoutMode == "Arbol" then
    local trunk = {}
    if d.dark then trunk[#trunk + 1] = d.dark end
    for _, e in ipairs(d.gray) do trunk[#trunk + 1] = e end
    if d.light then trunk[#trunk + 1] = d.light end
    local xc = math.floor(GRID_COLS / 2)
    local tLen = math.min(GRID_ROWS, #trunk)
    local yt = math.floor((GRID_ROWS - tLen) / 2) + 1
    local yb = yt + math.max(1, tLen) - 1
    for i = 1, tLen do putE(xc, yb - (i - 1), trunk[i]) end
    local leftover = {}
    for i = tLen + 1, #trunk do leftover[#leftover + 1] = trunk[i] end

    local function placeSide(list, dirX, maxCols)
      if #list == 0 then return end
      local nb = clamp(math.ceil(#list / 4), 1, 5)
      local per, extra = #list // nb, #list % nb
      local pos = 1
      for b = 1, nb do
        local len = per + ((b <= extra) and 1 or 0)
        local y = (nb == 1) and math.floor((yt + yb) / 2) or clamp(yb - round((b - 1) * (yb - yt) / (nb - 1)), 1, GRID_ROWS)
        local placed = 0
        for k = 1, math.min(len, maxCols) do
          if not occ(xc + dirX * k, y) then
            putE(xc + dirX * k, y, list[pos]); pos = pos + 1; placed = placed + 1
          end
        end
        for _ = placed + 1, len do
          leftover[#leftover + 1] = list[pos]; pos = pos + 1
        end
      end
    end
    local leftAll, rightAll = {}, {}
    for _, e in ipairs(d.cool) do leftAll[#leftAll + 1] = e end
    for _, e in ipairs(d.violet) do leftAll[#leftAll + 1] = e end
    for _, e in ipairs(d.warm) do rightAll[#rightAll + 1] = e end
    for _, e in ipairs(d.earth) do rightAll[#rightAll + 1] = e end
    placeSide(leftAll, -1, xc - 1)
    placeSide(rightAll, 1, GRID_COLS - xc)
    if #leftover > 0 then placeRowLoose(leftover) end
    return g, idxMap
  else
    -- "Red": anillo horizontal (Oscuro izq -> Grises centro -> Claro der, Frios arriba, Calidos abajo)
    local W = clamp(math.max(#d.gray, math.ceil(math.max(#d.cool, #d.warm) * 0.5)), 2, 10)
    local w = W + 2
    local x0 = math.floor((GRID_COLS - w) / 2) + 1
    local x1 = x0 + w - 1
    local ym = math.floor(GRID_ROWS / 2) + 1
    if d.dark then putE(x0, ym, d.dark) end
    if d.light then putE(x1, ym, d.light) end
    local leftover = {}
    for i, e in ipairs(d.gray) do
      if i <= W then putE(x0 + i, ym, e) else leftover[#leftover + 1] = e end
    end
    local function fillArc(list, dySign)
      if #list == 0 then return end
      local kH = clamp(math.ceil(math.max(0, #list - W) / 2), 1, 4)
      local yEdge = clamp(ym + dySign * kH, 1, GRID_ROWS)
      local slots = {}
      local step = dySign
      for y = ym + step, yEdge, step do slots[#slots + 1] = {x0, y} end
      for x = x0 + 1, x1 - 1 do slots[#slots + 1] = {x, yEdge} end
      for y = yEdge, ym + step, -step do slots[#slots + 1] = {x1, y} end
      for i, e in ipairs(list) do
        local s = slots[i]
        if s and not occ(s[1], s[2]) then putE(s[1], s[2], e)
        else leftover[#leftover + 1] = e end
      end
    end
    fillArc(d.cool, -1)
    fillArc(d.warm, 1)
    if #d.earth > 0 then placeRowLoose(d.earth) end
    if #d.violet > 0 then placeRowLoose(d.violet) end
    if #leftover > 0 then placeRowLoose(leftover) end
    return g, idxMap
  end
end

function P.relayoutImported()
  local pst = state.pal
  if not pst.importedPalette or #pst.importedPalette == 0 then return end
  P.pushUndo()
  local g = layoutImportedPalette(pst.importedPalette, pst.layoutMode)
  pst.baseGrid = g
  pst.customEdited = true
  pst.anchor = nil
  pst.lastBridge = nil
  boundsDirty = 2
  P.rebuild(false)
end

function P.importFromSprite(sortedMode)
  local spr = app.activeSprite
  if not spr or not spr.palettes or not spr.palettes[1] then
    app.alert(tr("Abre un sprite primero para traer su paleta.", "Open a sprite first to import its palette."))
    return
  end
  local pst = state.pal
  local pal = spr.palettes[1]
  local entries, seen = {}, {}
  local maxCells = GRID_COLS * GRID_ROWS
  for i = 0, #pal - 1 do
    local col = pal:getColor(i)
    if col and col.alpha > 0 then
      local rgb = C.toRgb(col)
      local rk = C.rgbKey(rgb)
      if not seen[rk] then
        seen[rk] = true
        entries[#entries + 1] = {col=rgb, idx=i}
        if #entries >= maxCells then break end
      end
    end
  end
  if #entries == 0 then
    app.alert(tr("La paleta del sprite no tiene colores visibles.", "The sprite palette has no visible colors."))
    return
  end
  P.pushUndo()
  pst.importedPalette = entries
  if sortedMode then
    local mode = (pst.layoutMode == "Vacio") and "Sueltas" or pst.layoutMode
    pst.layoutMode = mode
    pst.baseGrid = layoutImportedPalette(entries, mode)
  else
    pst.baseGrid = {}
    local colsPerRow = (#entries <= 144) and (GRID_COLS - 2) or GRID_COLS
    local startX = (#entries <= 144) and 2 or 1
    local startY = (#entries <= 144) and 2 or 1
    for idx, e in ipairs(entries) do
      local rx = (idx - 1) % colsPerRow
      local ry = math.floor((idx - 1) / colsPerRow)
      local gx, gy = startX + rx, startY + ry
      if gx <= GRID_COLS and gy <= GRID_ROWS then
        pst.baseGrid[cellKey(gx, gy)] = e.col
      end
    end
  end
  pst.hueOffset = 0
  pst.satScale = 100
  pst.contrast = 100
  pst.customEdited = true
  pst.anchor = nil
  pst.lastBridge = nil
  boundsDirty = 2
  P.rebuild(false)
end

local collectOrderedGridColors

function P.saveFavoriteSlot(slotIdx)
  local pst = state.pal
  local cells = {}
  for y = 1, GRID_ROWS do
    for x = 1, GRID_COLS do
      local col = pst.grid[cellKey(x, y)]
      if col then
        cells[#cells + 1] = {x=x, y=y, r=col.red, g=col.green, b=col.blue}
      end
    end
  end
  if #cells == 0 then return nil end
  local ordered = collectOrderedGridColors(pst, {})
  local preview = {}
  for _, col in ipairs(ordered) do
    preview[#preview + 1] = {r=col.red, g=col.green, b=col.blue}
  end
  pst.favorites[slotIdx] = { count=#preview, cells=cells, preview=preview }
  saveDedicatedFavorites(pst.favorites)
  F.savePrefs()
  P.repaint()
  return slotIdx
end

function P.exportFavoritesJson()
  if not (json and json.encode) then return end
  local defPath = "goblind_palettes.json"
  pcall(function()
    local home = os.getenv("USERPROFILE") or os.getenv("HOME") or ""
    if home ~= "" then
      local desk = app.fs.joinPath(home, "Desktop")
      if app.fs.isDirectory(desk) then defPath = app.fs.joinPath(desk, defPath) end
    end
  end)
  local d = Dialog{ title=tr("Exportar respaldo de Favoritas", "Export Favorites backup") }
  d:file{ id="path", label=tr("Archivo", "File"), filename=defPath, save=true, filetypes={"json"} }
  d:button{ id="ok", text=tr("Exportar", "Export") }
  d:button{ id="cancel", text=tr("Cancelar", "Cancel") }
  d:show{ wait=true }
  if not (d.data and d.data.ok and d.data.path and d.data.path ~= "") then return end
  local out = d.data.path
  if out:lower():sub(-5) ~= ".json" then out = out .. ".json" end
  local ok, err = pcall(function()
    local f = assert(io.open(out, "w"))
    f:write(json.encode({version=1, favorites=state.pal.favorites or {}}))
    f:close()
  end)
  if ok then
    app.alert(tr("Favoritas exportadas:\n", "Favorites exported:\n") .. out)
  else
    app.alert(tr("No se pudo exportar: ", "Export failed: ") .. tostring(err))
  end
end

function P.importFavoritesJson()
  if not (json and json.decode) then return end
  local d = Dialog{ title=tr("Importar respaldo de Favoritas", "Import Favorites backup") }
  d:file{ id="path", label=tr("Archivo", "File"), open=true, filetypes={"json"} }
  d:button{ id="ok", text=tr("Importar", "Import") }
  d:button{ id="cancel", text=tr("Cancelar", "Cancel") }
  d:show{ wait=true }
  if not (d.data and d.data.ok and d.data.path and d.data.path ~= "") then return end
  local ok, loaded = pcall(function()
    local f = assert(io.open(d.data.path, "r"))
    local raw = f:read("*a")
    f:close()
    local parsed = json.decode(raw)
    return normalizeFavTable(parsed and (parsed.favorites or parsed))
  end)
  if not ok or type(loaded) ~= "table" or next(loaded) == nil then
    app.alert(tr("Archivo de favoritas invalido o vacio.", "Invalid or empty favorites file."))
    return
  end
  state.pal.favorites = loaded
  saveDedicatedFavorites(loaded)
  F.savePrefs()
  P.repaint()
end

function P.exportSlotGpl(slotIdx)
  local entry = state.pal.favorites[slotIdx]
  if not entry or not entry.preview or #entry.preview == 0 then return end
  local defPath = "paleta_fav_" .. tostring(slotIdx) .. ".gpl"
  pcall(function()
    local home = os.getenv("USERPROFILE") or os.getenv("HOME") or ""
    if home ~= "" then
      local desk = app.fs.joinPath(home, "Desktop")
      if app.fs.isDirectory(desk) then defPath = app.fs.joinPath(desk, defPath) end
    end
  end)
  local d = Dialog{ title=tr("Exportar paleta (.gpl)", "Export palette (.gpl)") }
  d:file{ id="path", label=tr("Archivo", "File"), filename=defPath, save=true, filetypes={"gpl"} }
  d:button{ id="ok", text=tr("Guardar .gpl", "Save .gpl") }
  d:button{ id="cancel", text=tr("Cancelar", "Cancel") }
  d:show{ wait=true }
  if not (d.data and d.data.ok and d.data.path and d.data.path ~= "") then return end
  local out = d.data.path
  if out:lower():sub(-4) ~= ".gpl" then out = out .. ".gpl" end
  local lines = {"GIMP Palette", "Name: GoblinD Fav " .. tostring(slotIdx), "#"}
  for _, c in ipairs(entry.preview) do
    lines[#lines + 1] = string.format("%3d %3d %3d\t#%02X%02X%02X", c.r, c.g, c.b, c.r, c.g, c.b)
  end
  local ok, err = pcall(function()
    local f = assert(io.open(out, "w"))
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
  end)
  if ok then
    app.alert(tr("Paleta .gpl guardada:\n", ".gpl palette saved:\n") .. out)
  else
    app.alert(tr("No se pudo guardar: ", "Save failed: ") .. tostring(err))
  end
end

local MAX_FAVS = 12

function P.quickSaveFavorite()
  local pst = state.pal
  local target = MAX_FAVS
  for i = 1, MAX_FAVS do
    if not pst.favorites[i] then target = i; break end
  end
  return P.saveFavoriteSlot(target)
end

function P.loadFavoriteSlot(slotIdx)
  local pst = state.pal
  local entry = pst.favorites[slotIdx]
  if not entry or not entry.cells then return false end
  P.pushUndo()
  pst.baseGrid = {}
  pst.importedPalette = nil
  for _, c in ipairs(entry.cells) do
    if c.x and c.y then
      pst.baseGrid[cellKey(c.x, c.y)] = Color{r=c.r or 0, g=c.g or 0, b=c.b or 0, a=255}
    end
  end
  pst.hueOffset = 0
  pst.satScale = 100
  pst.contrast = 100
  pst.customEdited = true
  pst.anchor = nil
  pst.lastBridge = nil
  boundsDirty = 2
  P.rebuild(false)
  return true
end

-- Vista de solo lectura. Usar exclusivamente coincidencias RGB de la cel activa.
function P.tintCelPreview()
  local cel = app.activeCel
  if not cel or (cel.layer and cel.layer.isTilemap) then return end
  local src = cel.image
  if not src or src.width * src.height > 65536 then return end
  local w, h = src.width, src.height
  local original = Image(w, h, ColorMode.RGB)
  original:clear(0)
  local indexed = src.colorMode == ColorMode.INDEXED
  local sprite = app.activeSprite
  local palette = indexed and sprite.palettes[1]
  if indexed then
    for _, pal in ipairs(sprite.palettes) do
      if pal.frame and pal.frame.frameNumber <= cel.frame.frameNumber then palette = pal end
    end
  end
  if not indexed and src.colorMode ~= ColorMode.RGB then return end
  local pc = app.pixelColor
  local groups = {}
  for pixel in src:pixels() do
    local value = pixel()
    if indexed then
      local opaque = cel.layer and cel.layer.isBackground
      local c = (opaque or value ~= sprite.transparentColor) and value < #palette and palette:getColor(value)
      value = c and pc.rgba(c.red, c.green, c.blue, c.alpha) or 0
    end
    local alpha = pc.rgbaA(value)
    if alpha > 0 then
      original:drawPixel(pixel.x, pixel.y, value)
      local key = C.rgbKey(Color{r=pc.rgbaR(value), g=pc.rgbaG(value), b=pc.rgbaB(value)})
      groups[key] = groups[key] or {}
      table.insert(groups[key], {pixel.x, pixel.y, alpha})
    end
  end
  return function(mapping)
    local result, count = nil, 0
    for key, col in pairs(mapping) do
      if groups[key] and C.rgbKey(col) ~= key then
        if not result then result = Image(original) end
        for _, p in ipairs(groups[key]) do
          result:drawPixel(p[1], p[2], pc.rgba(col.red, col.green, col.blue, p[3]))
          count = count + 1
        end
      end
    end
    return original, result or original, count
  end
end

function P.openTint()
  local pst = state.pal
  if pst.customEdited or pst.layoutMode == "Vacio" then
    app.alert(tr("Tinte usa familias generadas. Guarda este mapa en Favoritas y genera una paleta con Azar para usarlo.",
                 "Tint uses generated families. Save this map to Favorites and use Rand to generate a palette first."))
    return
  end
  local cfg = P.tintSettings(pst.tint)
  local function generate(opts)
    return generatePaletteSet(pst.totalColors, pst.fams, pst.seed, pst.bridgePct, opts)
  end
  local base = generate({enabled=true, limit=0, links={}})
  local classic = generate({preview=true, enabled=false})
  local original = pst.tint.enabled and generate(pst.tint) or classic
  local function grade(col)
    return gradeColor(col, pst.hueOffset, pst.satScale, pst.contrast)
  end
  local names, ids, targets, sources = {}, {}, {}, {}
  local counts = {}
  for _, tone in ipairs(base.tones) do counts[tone.family] = (counts[tone.family] or 0) + 1 end
  for _, def in ipairs(FAMILIES) do
    local name = tr(def.es, def.en)
    if def.id == "violet" then name = tr("Violeta", "Violet") end
    names[def.id], ids[name] = name, def.id
    sources[#sources+1] = name
    if counts[def.id] then targets[#targets+1] = name end
  end
  if #targets == 0 then
    app.alert(tr("Sube Colores para crear una rampa.", "Increase Colors to create a ramp."))
    return
  end
  local dst = counts[cfg.target] and cfg.target or (counts.skin and "skin" or ids[targets[1]])
  local src = names[cfg.source] and cfg.source or "violet"
  if src == dst then src = dst == "gold" and "blue" or "gold" end
  local dlg = Dialog{title=tr("Tinte por familia", "Family tint")}
  local busy, mute = false, false
  local keys = {"shadow", "mid", "light"}
  local before, after, samples, changed, linkCount
  local ok, celPreview = pcall(P.tintCelPreview)
  if not ok then celPreview = nil end

  local function update()
    local row = cfg.links[dst] or {}
    local selected = row[src]
    if mute then row[src] = nil end
    local preview = cfg.enabled and P.tintSet(base, cfg) or classic
    if mute then row[src] = selected end
    samples, linkCount = {}, 0
    local mapping = {}
    for _, rule in pairs(row) do
      if rule[1]+rule[2]+rule[3] > 0 then linkCount = linkCount + 1 end
    end
    for i, tone in ipairs(base.tones) do
      local old = original.tones[i]
      local new = preview.tones[i]
      if old and new then
        local a, b = grade(old.row[old.index]), grade(new.row[new.index])
        mapping[C.rgbKey(a)] = b
        if tone.family == dst then
          samples[#samples+1] = {a, b, tone.y}
        end
      end
    end
    table.sort(samples, function(a,b) return a[3] < b[3] end)
    if celPreview then before, after, changed = celPreview(mapping) end
    dlg:modify{id="apply", enabled=not mute}
    dlg:repaint()
  end

  local function sync()
    busy = true
    local v = (cfg.links[dst] or {})[src] or {0,0,0}
    dlg:modify{id="source", option=names[src]}
    dlg:modify{id="target", option=names[dst]}
    for j, key in ipairs(keys) do dlg:modify{id=key, value=v[j]} end
    dlg:modify{id="manual", selected=cfg.enabled}
    dlg:modify{id="mute", selected=false, enabled=cfg.enabled and v[1]+v[2]+v[3]>0}
    mute, busy = false, false
    update()
  end

  local function onSlide()
    if busy then return end
    local data = dlg.data
    cfg.links[dst] = cfg.links[dst] or {}
    cfg.links[dst][src] = {data.shadow, data.mid, data.light}
    cfg.limit = data.limit
    cfg.enabled = true
    busy = true
    dlg:modify{id="manual", selected=true}
    dlg:modify{id="mute", selected=false, enabled=data.shadow+data.mid+data.light>0}
    busy, mute = false, false
    update()
  end

  dlg:combobox{id="target", label=tr("Recibe", "Target"), options=targets, option=names[dst],
    onchange=function()
      if busy then return end
      dst = ids[dlg.data.target]
      for _, def in ipairs(FAMILIES) do
        local rule = (cfg.links[dst] or {})[def.id]
        if rule and rule[1]+rule[2]+rule[3] > 0 then src = def.id; break end
      end
      if dst == src then src = dst == "gold" and "blue" or "gold" end
      sync()
    end}
  dlg:newrow()
  dlg:combobox{id="source", label=tr("Tinte de", "Tint from"), options=sources, option=names[src],
    onchange=function()
      if busy then return end
      local nextId = ids[dlg.data.source]
      if nextId ~= dst then src = nextId end
      sync()
    end}
  local labels = {tr("Sombras %", "Shadows %"), tr("Medios %", "Midtones %"), tr("Luces %", "Lights %")}
  for j, key in ipairs(keys) do
    dlg:newrow()
    dlg:slider{id=key, label=labels[j], min=0, max=100, value=0, onchange=onSlide}
  end
  dlg:newrow()
  dlg:slider{id="limit", label=tr("Tope total %", "Total cap %"), min=0, max=100, value=cfg.limit, onchange=onSlide}
  dlg:newrow()
  dlg:check{id="manual", text=tr("Mezcla dirigida", "Directed mixing"), selected=cfg.enabled,
    onclick=function() if not busy then cfg.enabled = dlg.data.manual; sync() end end}
  dlg:check{id="mute", text=tr("Sin este tinte", "Mute this tint"), selected=false,
    onclick=function() if not busy then mute = dlg.data.mute; update() end end}
  dlg:newrow()
  dlg:canvas{id="comparison", width=276, height=celPreview and 121 or 56,
    onpaint=function(ev)
      local gc = ev.context
      local w = gc.width
      gc.color = PAL.surface
      gc:fillRect(Rectangle(0,0,w,gc.height))
      if not samples then return end
      gc.color = PAL.text
      local message = cfg.enabled and (names[dst] .. "  " .. tr("Tintes: ", "Tints: ") .. linkCount)
                                  or tr("Clasico - influencia por Conexion", "Classic - influence by Connect")
      if cfg.enabled and #samples == 1 then message = message .. tr("  Solo medios", "  Midtones only") end
      if cfg.enabled and #samples == 2 then message = message .. tr("  Sombras y luces", "  Shadows and lights") end
      gc:fillText(message,4,3)
      for row=1,2 do
        local y = 18 + (row-1)*17
        gc.color = PAL.text
        gc:fillText(row==1 and tr("Antes", "Before") or tr("Ahora", "After"),4,y+2)
        for i, pair in ipairs(samples) do
          local x = 50 + math.floor((w-54)*(i-1)/#samples)
          local x2 = 50 + math.floor((w-54)*i/#samples)
          gc.color = pst.grayView and C.toGray(pair[row]) or pair[row]
          gc:fillRect(Rectangle(x,y,x2-x,16))
        end
      end
      if before and changed > 0 then
        local half = w // 2
        local scale = math.min((half-4)/before.width, 62/before.height)
        if scale >= 1 then scale = math.floor(scale) end
        local iw, ih = math.max(1, math.floor(0.5+before.width*scale)), math.max(1, math.floor(0.5+before.height*scale))
        for i, img in ipairs({before,after}) do
          gc:drawImage(img, 0, 0, img.width, img.height, (i-1)*half+(half-iw)//2, 55+(62-ih)//2, iw, ih)
        end
      elseif before then
        gc.color = PAL.dim
        gc:fillText(tr("La cel activa conserva sus colores.", "The active cel keeps its colors."),4,69)
        gc:fillText(tr("La vista usa coincidencias RGB exactas.", "Preview uses exact RGB matches."),4,85)
      end
    end}
  dlg:newrow()
  dlg:button{text=tr("Quitar par", "Clear pair"), onclick=function()
    if cfg.links[dst] then cfg.links[dst][src] = nil end
    sync()
  end}
  dlg:button{text=tr("Limpiar tintes", "Clear tints"), onclick=function()
    cfg.links, cfg.enabled = {}, true
    sync()
  end}
  dlg:button{text=tr("Ejemplo piel", "Skin preset"), enabled=counts.skin ~= nil, onclick=function()
    dst, src = "skin", "violet"
    cfg.enabled = true
    cfg.links.skin = cfg.links.skin or {}
    cfg.links.skin.violet = {30,8,0}
    cfg.links.skin.gold = {0,5,20}
    sync()
  end}
  dlg:newrow()
  dlg:button{id="apply", text=tr("Aplicar al mapa", "Apply to map"), focus=true}
  dlg:button{id="cancel", text=tr("Cancelar", "Cancel")}
  sync()
  dlg:show{wait=true}
  if dlg.data.apply then
    P.pushUndo()
    cfg.target, cfg.source = dst, src
    pst.tint = P.tintSettings(cfg)
    P.regenerate(false)
    F.savePrefs()
  end
end

function P.openFavoritesPopup()
  local pst = state.pal
  local favDlg
  local zonesF = {}
  local W, H = 316, 178
  local VISIBLE_ROWS = 6
  local scrollOff = 0
  local maxScroll = MAX_FAVS - VISIBLE_ROWS
  local sbRect = nil
  local sbDrag = false

  local function saveSlot(slotIdx)
    P.saveFavoriteSlot(slotIdx)
    if favDlg then favDlg:repaint() end
  end
  local function loadSlot(slotIdx)
    if P.loadFavoriteSlot(slotIdx) and favDlg then favDlg:close() end
  end

  favDlg = Dialog{ title=tr("Paletas Favoritas (12 ranuras)", "Favorite Palettes (12 slots)") }
  favDlg:canvas{
    id="favCanvas", width=W, height=H, hexpand=true, vexpand=false,
    onpaint=function(ev)
      local gc = ev.context
      local cw, ch = gc.width, gc.height
      zonesF = {}
      gc.color = PAL.surface
      gc:fillRect(Rectangle(0, 0, cw, ch))
      local sbW = 10
      local bodyW = cw - sbW - 4
      local rowH = 26
      for vis = 1, VISIBLE_ROWS do
        local i = scrollOff + vis
        if i <= MAX_FAVS then
          local ry = 6 + (vis - 1) * (rowH + 2)
          local entry = pst.favorites[i]
          gc.color = PAL.bar
          gc:fillRect(Rectangle(4, ry, bodyW - 4, rowH))
          gc.color = PAL.line
          gc:strokeRect(Rectangle(4, ry, bodyW - 4, rowH))
          gc.color = PAL.dim
          local numTxt = tostring(i)
          gc:fillText(numTxt, (i < 10) and 10 or 7, ry + 8)

          local saveR = Rectangle(bodyW - 138, ry + 4, 46, 18)
          local loadR = Rectangle(bodyW - 90,  ry + 4, 42, 18)
          local gplR  = Rectangle(bodyW - 46,  ry + 4, 28, 18)
          local delR  = Rectangle(bodyW - 16,  ry + 4, 14, 18)
          zonesF[vis] = {slot=i, save=saveR, load=loadR, gpl=gplR, del=delR}

          local stripX = 24
          local countW = 24
          local stripW = math.max(30, saveR.x - stripX - countW - 4)
          if entry and entry.preview and #entry.preview > 0 then
            local nTotal = #entry.preview
            -- Mostrar el 100% de la gama completa en el espacio disponible sin recortar ningun color
            for k = 1, nTotal do
              local x1 = stripX + math.floor((k - 1) * stripW / nTotal)
              local x2 = stripX + math.floor(k * stripW / nTotal)
              local sw = math.max(1, x2 - x1)
              local pc = entry.preview[k]
              gc.color = Color{r=pc.r, g=pc.g, b=pc.b, a=255}
              gc:fillRect(Rectangle(x1, ry + 6, sw, 14))
            end
            gc.color = PAL.line
            gc:strokeRect(Rectangle(stripX - 1, ry + 5, stripW + 2, 16))
            gc.color = PAL.dim
            gc:fillText(tostring(entry.count or nTotal), stripX + stripW + 4, ry + 8)
          else
            gc.color = PAL.dim
            gc:fillText(tr("(Vacio)", "(Empty)"), stripX + 4, ry + 8)
          end

          drawBtn(gc, saveR, tr("Guardar", "Save"), false, false)
          drawBtn(gc, loadR, tr("Cargar", "Load"), false, false, entry and PAL.active or PAL.surface)
          drawBtn(gc, gplR,  "GPL", false, false)
          drawBtn(gc, delR,  "x", false, false)
        end
      end

      -- Barra de desplazamiento vertical para las 12 favoritas
      local trackH = VISIBLE_ROWS * (rowH + 2) - 2
      sbRect = Rectangle(bodyW + 2, 6, sbW, trackH)
      gc.color = PAL.bar
      gc:fillRect(sbRect)
      gc.color = PAL.line
      gc:strokeRect(sbRect)
      local thumbH = math.max(20, math.floor(trackH * VISIBLE_ROWS / MAX_FAVS))
      local thumbY = sbRect.y + math.floor((trackH - thumbH) * (scrollOff / math.max(1, maxScroll)))
      gc.color = sbDrag and PAL.active or PAL.button
      gc:fillRect(Rectangle(sbRect.x + 1, thumbY + 1, sbRect.width - 2, thumbH - 2))
    end,
    onmousedown=function(ev)
      if sbRect and contains(ev.x, ev.y, sbRect) then
        sbDrag = true
        local t = clamp((ev.y - sbRect.y) / math.max(1, sbRect.height), 0, 1)
        scrollOff = clamp(round(t * maxScroll), 0, maxScroll)
        if favDlg then favDlg:repaint() end
      end
    end,
    onmousemove=function(ev)
      if sbDrag and sbRect then
        local t = clamp((ev.y - sbRect.y) / math.max(1, sbRect.height), 0, 1)
        local nxt = clamp(round(t * maxScroll), 0, maxScroll)
        if nxt ~= scrollOff then
          scrollOff = nxt
          if favDlg then favDlg:repaint() end
        end
      end
    end,
    onmouseup=function(ev)
      if sbDrag then sbDrag = false; if favDlg then favDlg:repaint() end; return end
      for _, z in ipairs(zonesF) do
        if z then
          if contains(ev.x, ev.y, z.save) then saveSlot(z.slot); return
          elseif contains(ev.x, ev.y, z.load) then loadSlot(z.slot); return
          elseif contains(ev.x, ev.y, z.gpl) then P.exportSlotGpl(z.slot); return
          elseif contains(ev.x, ev.y, z.del) then
            pst.favorites[z.slot] = nil
            saveDedicatedFavorites(pst.favorites)
            F.savePrefs()
            if favDlg then favDlg:repaint() end
            return
          end
        end
      end
    end,
    onwheel=function(ev)
      local d = ev.deltaY or 0
      if d ~= 0 then
        local nxt = clamp(scrollOff + (d > 0 and 1 or -1), 0, maxScroll)
        if nxt ~= scrollOff then
          scrollOff = nxt
          if favDlg then favDlg:repaint() end
        end
      end
    end,
  }
  favDlg:button{
    id="expJson",
    text=tr("Exportar respaldo (.json)", "Export backup (.json)"),
    onclick=function() P.exportFavoritesJson() end,
  }
  favDlg:button{
    id="impJson",
    text=tr("Importar respaldo (.json)", "Import backup (.json)"),
    onclick=function() P.importFavoritesJson(); if favDlg then favDlg:repaint() end end,
  }
  favDlg:show{wait=true}
end

-- Extrae los colores de la cuadricula respetando las rampas conectadas y su flujo visual:
--  * Si la paleta es procedural sin editar: usa el orden exacto de rampas conectadas
--    (Oscuro -> Frios -> Claro -> Calidos [claro->oscuro] -> Grises -> Ramas),
--    conectando cada rampa sin mezclar ni desordenar tonos!
--  * Si fue editada o importada: recorre cada rampa conectada directamente en la cuadricula,
--    orientando cada nueva rampa por el extremo perceptualmente mas cercano al color anterior.
collectOrderedGridColors = function(pst, seenInit)
  local list = {}
  local seen = {}
  for k, v in pairs(seenInit or {}) do seen[k] = v end
  local function pushCol(col)
    if not col then return end
    local rgb = C.toRgb(col)
    local rk = C.rgbKey(rgb)
    if not seen[rk] then
      seen[rk] = true
      list[#list + 1] = rgb
    end
  end
  local function grade(col)
    return gradeColor(col, pst.hueOffset, pst.satScale, pst.contrast)
  end

  if not pst.customEdited and pst.layoutMode ~= "Vacio" then
    local data = generatePaletteSet(pst.totalColors, pst.fams, pst.seed, pst.bridgePct, pst.tint)
    if data.mode == "loose" then
      for _, ramp in ipairs(data.ramps or {}) do
        for _, col in ipairs(ramp) do pushCol(grade(col)) end
      end
    else
      if data.dark then pushCol(grade(data.dark)) end
      for _, col in ipairs(data.cool or {}) do pushCol(grade(col)) end
      if data.light then pushCol(grade(data.light)) end
      -- data.warm ya va de claro -> oscuro, conectando directo desde Claro (crema -> amarillo -> naranja -> rojo -> oscuro)!
      for _, col in ipairs(data.warm or {}) do pushCol(grade(col)) end
      for _, col in ipairs(data.gray or {}) do pushCol(grade(col)) end
      for _, br in ipairs(data.branches or {}) do
        for _, col in ipairs(br.colors or {}) do pushCol(grade(col)) end
      end
    end
    -- Salvaguarda: incluir cualquier celda restante de pst.grid por si hubiera diferencia
    for y = 1, GRID_ROWS do
      for x = 1, GRID_COLS do
        pushCol(pst.grid[cellKey(x, y)])
      end
    end
    return list
  end

  -- Paleta editada o importada: trazar rampas conectadas por vecindad en la cuadricula (fila por fila / cadena)
  local visited = {}
  local chains = {}
  local function hasCell(x, y)
    return x >= 1 and x <= GRID_COLS and y >= 1 and y <= GRID_ROWS
      and pst.grid[cellKey(x, y)] ~= nil and not visited[cellKey(x, y)]
  end
  local function labDistSq(c1, c2)
    local L1, a1, b1 = C.rgbToLab(c1)
    local L2, a2, b2 = C.rgbToLab(c2)
    local dL, da, db = L1 - L2, a1 - a2, b1 - b2
    return dL * dL + da * da + db * db
  end
  for y = 1, GRID_ROWS do
    for x = 1, GRID_COLS do
      if hasCell(x, y) then
        -- Trazar cadena siguiendo vecinos (prioridad derecha, abajo, izquierda, arriba)
        local chain = {}
        local cx, cy = x, y
        while hasCell(cx, cy) do
          local ck = cellKey(cx, cy)
          visited[ck] = true
          chain[#chain + 1] = pst.grid[ck]
          local nx, ny = nil, nil
          for _, d in ipairs({{1,0}, {0,1}, {-1,0}, {0,-1}}) do
            if hasCell(cx + d[1], cy + d[2]) then nx, ny = cx + d[1], cy + d[2]; break end
          end
          if not nx then break end
          cx, cy = nx, ny
        end
        chains[#chains + 1] = chain
      end
    end
  end
  -- Conectar cada cadena orientandola para fluir suavemente desde el ultimo color exportado
  local lastCol = nil
  for _, ch in ipairs(chains) do
    if #ch >= 2 then
      if lastCol then
        if labDistSq(lastCol, ch[#ch]) < labDistSq(lastCol, ch[1]) then
          for i = #ch, 1, -1 do pushCol(ch[i]) end
        else
          for i = 1, #ch do pushCol(ch[i]) end
        end
      else
        -- Primera cadena: empezar por el extremo mas oscuro
        if C.luma(ch[#ch]) < C.luma(ch[1]) then
          for i = #ch, 1, -1 do pushCol(ch[i]) end
        else
          for i = 1, #ch do pushCol(ch[i]) end
        end
      end
    elseif #ch == 1 then
      pushCol(ch[1])
    end
    if #list > 0 then lastCol = list[#list] end
  end
  return list
end

function P.applyFullPalette(replaceExisting)
  local spr = app.activeSprite
  if not spr or not spr.palettes or not spr.palettes[1] then
    app.alert(tr("Abre un sprite primero para aplicar la paleta.", "Open a sprite first to apply the palette."))
    return
  end
  local pst = state.pal
  local seenInit = replaceExisting and {} or F.paletteLookup()
  local list = collectOrderedGridColors(pst, seenInit)
  if #list == 0 then return end
  app.transaction(replaceExisting and "Reemplazar paleta" or "Agregar paleta del mapa", function()
    local pal = spr.palettes[1]
    if replaceExisting then
      local transparent = spr.colorMode == ColorMode.INDEXED and spr.transparentColor or nil
      local size = #list
      if transparent then
        size = math.max(size + 1, transparent + 1)
      end
      pal:resize(size)
      if transparent then pal:setColor(transparent, Color{r=0, g=0, b=0, a=0}) end
      local index = 0
      for _, col in ipairs(list) do
        if index == transparent then index = index + 1 end
        pal:setColor(index, col)
        index = index + 1
      end
    else
      local startIdx = #pal
      pal:resize(startIdx + #list)
      for i, col in ipairs(list) do
        pal:setColor(startIdx + i - 1, col)
      end
    end
  end)
  palCache.dirty = true
  app.refresh()
  F.repaint()
  P.repaint()
end

--------------------------------------------------------------------------------
-- Ventana del Mapa de Paleta (16x16 fijo, selector de familias + total de colores + red)
--------------------------------------------------------------------------------
local palZones = {}
local palLayoutKey = nil
local palSliderDrag = nil
local palEditState = nil
local palHoverZone = nil
local palHoverCell = nil
local palDragCell = nil
local palBridgeDrag = nil
local palErasingDrag = false
local palErasePushedUndo = false
local palTooltipWait = 0
local palTooltipVisible = false
local mainTooltipWait = 0
local mainTooltipVisible = false

function P.requiredSize()
  local reqW = PAL_MIN_W
  local gridTop = 114
  local slidersTop = gridTop + GRID_H + 5
  local nSliders = (state.pal.tool == "bridge") and 6 or 5
  local reqH = slidersTop + nSliders * 16 + 24
  return reqW, reqH
end

function P.enforceLockedSize()
  if not palDlg or closing or not palChromeW or not palChromeH then return end
  local reqW, reqH = P.requiredSize()
  local tw, th = reqW + palChromeW, reqH + palChromeH
  local ok, b = pcall(function() return palDlg.bounds end)
  if ok and b then
    savedPalPos = {x=b.x, y=b.y}
    if b.width ~= tw or b.height ~= th then
      pcall(function() palDlg.bounds = Rectangle(b.x, b.y, tw, th) end)
    end
  end
end

function P.repaint()
  if palDlg and not closing then palDlg:repaint() end
end

function P.rebuild(fitNow)
  P.buildPalette()
  palLayoutKey = nil
  if fitNow ~= false then P.enforceLockedSize() end
  P.repaint()
end

function P.commitEdit()
  if not palEditState then return end
  local es = palEditState
  palEditState = nil
  local v = tonumber(es.buf)
  if v then
    es.apply(clamp(round(v), es.min, es.max))
    boundsDirty = 2
  end
  P.rebuild(false)
end

function P.ensureLayout(w, h)
  local showBridgeLen = (state.pal.tool == "bridge")
  local key = string.format("%dx%d:%s:%s", w, h, LANG, showBridgeLen and "b" or "n")
  if palLayoutKey == key then return end
  palLayoutKey = key

  palZones = {fams={}, tools={}, sliders={}, favSlots={}}
  -- Fila 1: [Red/Arbol/Sueltas/Vacio] [Azar] [Mix] [Gris] + estado a la derecha
  local x = 3
  palZones.modeBtn = Rectangle(x, 3, 56, 16); x = x + 58
  palZones.randBtn = Rectangle(x, 3, 38, 16); x = x + 40
  palZones.wildBtn = Rectangle(x, 3, 32, 16); x = x + 34
  palZones.grayBtn = Rectangle(x, 3, 34, 16); x = x + 36
  palZones.tintBtn = Rectangle(x, 3, 43, 16); x = x + 45
  palZones.hintX   = x

  -- Filas 2..5: Selector de 20 familias de color (4 filas x 5 columnas)
  local chipW = math.floor((PAL_MIN_W - 6 - 8) / 5)
  for idx, fam in ipairs(FAMILIES) do
    local col = (idx - 1) % 5
    local row = math.floor((idx - 1) / 5)
    local cx = 3 + col * (chipW + 2)
    local cy = 24 + row * 17
    palZones.fams[#palZones.fams + 1] = {
      id=fam.id, label=tr(fam.es, fam.en),
      rect=Rectangle(cx, cy, chipW, 15),
    }
  end

  -- Fila 6: 4 herramientas directas sobre la red
  local toolW = math.floor((PAL_MIN_W - 6 - 6) / 4)
  for idx, td in ipairs(TOOLS) do
    local tx = 3 + (idx - 1) * (toolW + 2)
    palZones.tools[#palZones.tools + 1] = {
      id=td.id, label=tr(td.es, td.en),
      rect=Rectangle(tx, 94, toolW, 16),
    }
  end

  -- Cuadricula visual 18x11 de cuadros fijos 16x16 px + barra lateral derecha limpia ([+] arriba de [★ estrella])
  local gridTop = 114
  palZones.gridRect = Rectangle(3, gridTop, GRID_W, GRID_H)
  local fx = 3 + GRID_W + 3
  local fw = FAV_BAR_W - 3
  palZones.favAddBtn = Rectangle(fx, gridTop, fw, 18)
  palZones.favBtn    = Rectangle(fx, gridTop + 20, fw, 18)

  -- Barras globales (5) + barra contextual 'Largo puente' solo cuando la herramienta Puente esta activa
  local slidersTop = gridTop + GRID_H + 5
  local sDefs = {}
  if showBridgeLen then
    sDefs[#sDefs + 1] = {key="bridgeLen", label=tr("Largo puente", "Bridge len"), min=1, max=8}
  end
  sDefs[#sDefs + 1] = {key="totalColors", label=tr("Colores",    "Colors"),    min=3,    max=64}
  sDefs[#sDefs + 1] = {key="bridgePct",   label=tr("Conexion %", "Connect %"), min=0,    max=100}
  sDefs[#sDefs + 1] = {key="hueOffset",   label=tr("Matiz",      "Hue"),       min=-180, max=180}
  sDefs[#sDefs + 1] = {key="satScale",    label=tr("Satur. %",   "Sat. %"),    min=20,   max=160}
  sDefs[#sDefs + 1] = {key="contrast",    label=tr("Contraste",  "Contrast"),  min=40,   max=130, hasReset=true}
  local labelW, boxW, sGap, trackW = 68, 32, 3, PAL_MIN_W - 68 - 32 - 12
  local resetW = 42
  for idx, sd in ipairs(sDefs) do
    local ry = slidersTop + (idx - 1) * 16
    local barX = 4 + labelW
    local tw = sd.hasReset and (trackW - resetW - 3) or trackW
    local bx = barX + tw + sGap
    palZones.sliders[#palZones.sliders + 1] = {
      key=sd.key, label=sd.label, ry=ry, min=sd.min, max=sd.max,
      barRect=Rectangle(barX, ry, tw, 14),
      boxRect=Rectangle(bx, ry, boxW, 14),
    }
    if sd.hasReset then
      palZones.resetBtn = Rectangle(bx + boxW + 3, ry, resetW, 14)
    end
  end

  -- Botones inferiores: [<- Importar] [Reemplazar (N)] [+ Agregar (N)]
  local actY = slidersTop + #sDefs * 16 + 3
  local impW = 88
  local repW = 112
  local appW = PAL_MIN_W - 6 - impW - repW - 6
  palZones.importBtn  = Rectangle(3, actY, impW, 18)
  palZones.replaceBtn = Rectangle(3 + impW + 3, actY, repW, 18)
  palZones.appendBtn  = Rectangle(3 + impW + 3 + repW + 3, actY, appW, 18)
end

local function cellFromPoint(mx, my)
  local gr = palZones.gridRect
  if not gr then return nil, nil end
  local rx, ry = mx - (gr.x + 1), my - (gr.y + 1)
  if rx < 0 or ry < 0 or rx >= GRID_COLS * CELL_SZ or ry >= GRID_ROWS * CELL_SZ then
    return nil, nil
  end
  return math.floor(rx / CELL_SZ) + 1, math.floor(ry / CELL_SZ) + 1
end

-- Cuadro flotante informativo compartido (con ajuste automatico de lineas para cualquier ancho de ventana)
local TOOLTIP_INFO = {
  tint = function()
    return tr("Tinte por familia", "Family tint"), {
      tr("Elige quien recibe color y de que familia.", "Choose a target and a tint source."),
      tr("Pasa el cursor por una familia para ver su efecto.", "Hover over a family to see its effect."),
      tr("Desactiva Mezcla dirigida para volver al modo clasico.", "Uncheck Directed mixing to restore classic mode."),
    }
  end,
  mode = function(pst)
    return tr("Orden: ", "Layout: ") .. layoutModeLabel(pst.layoutMode) .. tr(" (clic cambia)", " (click to cycle)"), {
      tr("Red: Anillo horizontal unido en polos oscuro y claro.", "Web: Horizontal ring joined at dark and light poles."),
      tr("Arbol: Tronco vertical con ramas abiertas a izquierda (frios) y derecha (calidos).", "Tree: Vertical trunk with open branches left (cool) and right (warm)."),
      tr("Sueltas: Los mismos colores en filas separadas.", "Rows: The exact same colors laid out in separate rows."),
      tr("Vacio: Lienzo limpio para plantar colores o traer la paleta con <- Importar.", "Empty: Blank canvas to drop colors or import with <- Import."),
    }
  end,
  rand = function()
    return tr("Azar (variacion armonica)", "Rand (harmonic variation)"), {
      tr("Genera otra variacion respetando tus familias y cantidad actual de Colores.", "Generates another variation keeping your current families and color count."),
    }
  end,
  wild = function()
    return tr("Mix (azar total, max 34)", "Mix (full random, max 34)"), {
      tr("Propone paletas distintas cada vez: cambia Colores (6 a 34), familias, saturacion, contraste y matiz.", "Proposes fresh palettes every click: varies Colors (6-34), families, saturation, contrast, and hue."),
    }
  end,
  gray = function()
    return tr("Gris (escala de valores)", "Gray (value check)"), {
      tr("Muestra la paleta en grises para verificar jerarquia de luz y contraste.", "Previews the palette in grayscale to check value hierarchy and contrast."),
    }
  end,
  favAdd = function()
    return tr("+ Guardar en Favoritas", "+ Add to Favorites"), {
      tr("Guarda la paleta actual en la siguiente ranura libre de Favoritas (1 a 12).", "Saves the current palette into the next free Favorites slot (1 to 12)."),
    }
  end,
  fav = function()
    return tr("Estrella (Paletas Favoritas)", "Star (Favorite Palettes)"), {
      tr("Abre el gestor con scroll para ver la gama completa, cargar o borrar tus 12 paletas favoritas.", "Opens the scrollable manager to view full strips, load, or delete your 12 favorite palettes."),
    }
  end,
  import = function()
    return tr("<- Importar (traer paleta del sprite)", "<- Import (from active sprite)"), {
      tr("Clic izq: orden exacto del sprite. Clic der: ordenar de oscuro a claro por familias.", "Left-click: exact sprite order. Right-click: sort dark-to-light by hue family."),
    }
  end,
  ["tool:pick"] = function()
    return tr("Elegir (tomar, plantar o mover)", "Pick (sample, drop, or drag)"), {
      tr("Clic izq: Principal. Clic der: Secundario. Arrastrar cuadro: mover o intercambiar.", "Left-click: Primary. Right-click: Secondary. Drag cell: move or swap."),
      tr("Clic izq en celda vacia: plantar Principal. Boton medio: borrar.", "Left-click empty cell: drop Primary. Middle-click: erase."),
    }
  end,
  ["tool:bridge"] = function()
    return tr("Puente (conectar 2 colores)", "Bridge (connect 2 colors)"), {
      tr("Clic izq: Principal | Clic der: Secundario | Arrastra de A a B para unirlos.", "Left-click: Primary | Right-click: Secondary | Drag A to B to connect."),
      tr("Si estan lejos, crea 'Largo puente' tonos + 1 falso duplicado de B sin inflar el total.", "For distant cells, creates 'Bridge len' tones + 1 portal copy of B without inflating unique count."),
    }
  end,
  ["tool:branch"] = function()
    return tr("Rama (sacar rampa desde 1 color)", "Branch (sprout from 1 color)"), {
      tr("Clic en color base y clic en destino. Der/Arriba = luz | Izq/Abajo = sombra.", "Click base color then target. Right/Up = light | Left/Down = shadow."),
      tr("Clic derecho en destino invierte luz/sombra.", "Right-click target to invert light/shadow."),
    }
  end,
  ["tool:erase"] = function()
    return tr("Borrar (vaciar celdas)", "Erase (clear cells)"), {
      tr("Clic o arrastrar para borrar cuadros (Ctrl+Z deshace, Ctrl+Shift+Z rehace).", "Click or drag to clear cells (Ctrl+Z undo, Ctrl+Shift+Z redo)."),
    }
  end,
  ["psl:totalColors"] = function()
    return tr("Colores (3 a 64)", "Colors (3 to 64)"), {
      tr("Cantidad exacta de colores unicos que genera el mapa.", "Exact number of unique colors generated in the map."),
    }
  end,
  ["psl:bridgePct"] = function()
    return tr("Conexion % (0 a 100)", "Connect % (0 to 100)"), {
      tr("Cuanto de la paleta forma una red conectada vs. ramas sueltas (0% = independientes).", "How much of the palette forms a connected web vs. separate rows (0% = independent)."),
    }
  end,
  ["psl:bridgeLen"] = function()
    return tr("Largo puente (1 a 8)", "Bridge len (1 to 8)"), {
      tr("Tonos intermedios al conectar colores lejanos con Puente. Cambia en vivo el ultimo puente.", "Intermediate tones when bridging distant colors. Resizes the last bridge live."),
    }
  end,
  ["psl:hueOffset"] = function()
    return tr("Matiz (-180 a 180)", "Hue (-180 to 180)"), {
      tr("Gira todos los colores del mapa alrededor del circulo cromatico.", "Rotates all colors in the map around the hue wheel."),
    }
  end,
  ["psl:satScale"] = function()
    return tr("Saturacion % (20 a 160)", "Saturation % (20 to 160)"), {
      tr("Aumenta o suaviza la intensidad de color de toda la paleta.", "Boosts or softens color intensity across the whole palette."),
    }
  end,
  ["psl:contrast"] = function()
    return tr("Contraste (40 a 130)", "Contrast (40 to 130)"), {
      tr("Expande o suaviza el contraste manteniendo tus polos oscuro y claro.", "Expands or softens contrast while preserving your dark and light poles."),
    }
  end,
  reset = function()
    return "Reset", {
      tr("Restablece Conexion %, Matiz, Saturacion y Contraste.", "Resets Connect %, Hue, Saturation, and Contrast."),
    }
  end,
}

local function wrapTooltipLines(gc, rawLines, maxW)
  local out = {}
  for _, line in ipairs(rawLines or {}) do
    if gc:measureText(line).width <= maxW then
      out[#out + 1] = line
    else
      local cur = ""
      for word in line:gmatch("%S+") do
        local cand = (cur == "") and word or (cur .. " " .. word)
        if gc:measureText(cand).width <= maxW or cur == "" then
          cur = cand
        else
          out[#out + 1] = cur
          cur = word
        end
      end
      if cur ~= "" then out[#out + 1] = cur end
    end
  end
  return out
end

local function drawFloatingTooltip(gc, w, h, anchorRect, title, rawLines)
  if not anchorRect or not title or not rawLines then return end
  local padX, padY, lineGap = 6, 5, 2
  local maxTextW = math.max(80, w - 8 - padX * 2)
  local lines = wrapTooltipLines(gc, rawLines, maxTextW)
  local tsz = gc:measureText(title)
  local lineH = math.max(10, tsz.height)
  local maxW = math.min(maxTextW, tsz.width)
  for _, ln in ipairs(lines) do
    local sz = gc:measureText(ln)
    if sz.width > maxW then maxW = sz.width end
  end
  local bw = math.min(w - 8, maxW + padX * 2)
  local bh = padY * 2 + lineH + 3 + (#lines * (lineH + lineGap)) - lineGap
  local bx = clamp(anchorRect.x, 4, math.max(4, w - bw - 4))
  local by = anchorRect.y + anchorRect.height + 4
  if by + bh > h - 4 then by = math.max(4, anchorRect.y - bh - 4) end

  gc.color = Color{r=12, g=12, b=15, a=255}
  gc:fillRect(Rectangle(bx + 2, by + 2, bw, bh))
  local box = Rectangle(bx, by, bw, bh)
  gc.color = Color{r=25, g=28, b=36, a=255}
  gc:fillRect(box)
  gc.color = PAL.pinGold
  gc:strokeRect(box)

  local cy = by + padY
  gc.color = PAL.pinGold
  gc:fillText(title, bx + padX, cy)
  cy = cy + lineH + 3
  gc.color = PAL.text
  for _, ln in ipairs(lines) do
    gc:fillText(ln, bx + padX, cy)
    cy = cy + lineH + lineGap
  end
end

function P.onPaint(ev)
  local gc = ev.context
  local w, h = gc.width, gc.height
  if not palChromeW and palDlg then
    local ok, b = pcall(function() return palDlg.bounds end)
    if ok and b and w > 0 and h > 0 then
      palChromeW = math.max(0, b.width - w)
      palChromeH = math.max(0, b.height - h)
    end
  end

  P.ensureLayout(w, h)
  local pst = state.pal
  local palMap = F.paletteLookup()

  gc.color = PAL.surface
  gc:fillRect(Rectangle(0, 0, w, h))

  -- 1. Barra superior limpia (sin boton Deshacer)
  gc.color = PAL.bar
  gc:fillRect(Rectangle(0, 0, w, 22))
  drawBtn(gc, palZones.modeBtn, layoutModeLabel(pst.layoutMode), false,           palHoverZone == "mode")
  drawBtn(gc, palZones.randBtn, tr("Azar", "Rand"),              false,           palHoverZone == "rand")
  drawBtn(gc, palZones.wildBtn, "Mix",                           false,           palHoverZone == "wild")
  drawBtn(gc, palZones.grayBtn, tr("Gris", "Gray"),              pst.grayView,    palHoverZone == "gray")

  drawBtn(gc, palZones.tintBtn, tr("Tinte", "Tint"), pst.tint.enabled, palHoverZone == "tint")
  local hintTxt
  if pst.anchor then
    hintTxt = (pst.tool == "bridge") and (tr("Fin (", "End (") .. (pst.bridgeLen or 3) .. ")") or tr("Destino (Der:inv)", "Target (R:inv)")
  elseif palHoverCell then
    local hc = pst.grid[cellKey(palHoverCell.x, palHoverCell.y)]
    hintTxt = hc and C.hex(hc) or tr("Vacio (clic=Princ.)", "Empty (click=Drop)")
  else
    hintTxt = tostring(pst.uniqueCount or 0) .. tr(" colores", " colors")
  end
  local hsz = gc:measureText(hintTxt)
  gc.color = pst.anchor and PAL.pinGold or PAL.dim
  if w - hsz.width - 4 < palZones.hintX then hintTxt = "" end
  gc:fillText(hintTxt, w - hsz.width - 4, 3 + math.floor((16 - hsz.height) / 2))

  -- 2. Chips de seleccion de familias con muestra real de su color (clic der = solo esa familia)
  for idx, fm in ipairs(palZones.fams) do
    local active = pst.fams[fm.id] == true
    local hov = (palHoverZone == ("fam:" .. fm.id))
    local r = fm.rect
    gc.color = active and PAL.active or (hov and PAL.hover or PAL.surface)
    gc:fillRect(r)
    local fdef = FAMILIES[idx]
    local fok = fdef and FAM_ANCHORS[fdef.id]
    local rawDot = fok and lchColor(fok.L, fok.C, fok.h) or Color{r=150,g=154,b=162,a=255}
    local dotCol = gradeColor(rawDot, pst.hueOffset, pst.satScale, 100)
    gc.color = pst.grayView and C.toGray(dotCol) or dotCol
    gc:fillRect(Rectangle(r.x + 2, r.y + 2, 6, r.height - 4))
    gc.color = PAL.line
    gc:strokeRect(Rectangle(r.x + 2, r.y + 2, 6, r.height - 4))
    gc.color = active and PAL.text or PAL.line
    gc:strokeRect(r)
    local tsz = gc:measureText(fm.label)
    gc.color = active and PAL.text or PAL.dim
    gc:fillText(fm.label, r.x + 11, r.y + math.floor((r.height - tsz.height) / 2))
  end

  -- 3. Barra de herramientas directas
  for _, tl in ipairs(palZones.tools) do
    local isAct = (pst.tool == tl.id)
    local actCol = (tl.id == "bridge" or tl.id == "branch") and PAL.bridgeOn or PAL.active
    drawBtn(gc, tl.rect, tl.label, isAct, palHoverZone == ("tool:" .. tl.id), actCol)
  end

  -- 4. Cuadricula visual de red de paleta (fondo gris neutro)
  local gr = palZones.gridRect
  gc.color = Color{r=118, g=118, b=118, a=255}
  gc:fillRect(gr)
  gc.color = Color{r=106, g=106, b=106, a=255}
  for gx = 1, GRID_COLS - 1 do
    gc:fillRect(Rectangle(gr.x + 1 + gx * CELL_SZ, gr.y + 1, 1, GRID_ROWS * CELL_SZ))
  end
  for gy = 1, GRID_ROWS - 1 do
    gc:fillRect(Rectangle(gr.x + 1, gr.y + 1 + gy * CELL_SZ, GRID_COLS * CELL_SZ, 1))
  end

  -- Contar duplicados en la cuadricula (falsos duplicados de puentes) para marcarlos y enlazarlos al pasar el cursor
  local gridCounts = {}
  for _, col in pairs(pst.grid) do
    local rk = C.rgbKey(col)
    gridCounts[rk] = (gridCounts[rk] or 0) + 1
  end
  local hovDupKey = nil
  local hovLab = nil
  local hovKey = nil
  if palHoverCell then
    local hc = pst.grid[cellKey(palHoverCell.x, palHoverCell.y)]
    if hc then
      local hk = C.rgbKey(hc)
      hovKey = hk
      local hL, ha, hb = C.rgbToLab(hc)
      hovLab = {hL, ha, hb}
      if (gridCounts[hk] or 0) >= 2 or (pst.anchor and pst.tool == "bridge") then
        hovDupKey = hk
      end
    end
  end

  local dupRects = {}
  local nearDupRects = {}
  local source = palHoverZone and palHoverZone:match("^fam:(.+)$")
  local affected = not pst.customEdited and pst.tint.enabled and pst.tintMask and pst.tintMask[source]
  for gy = 1, GRID_ROWS do
    for gx = 1, GRID_COLS do
      local col = pst.grid[cellKey(gx, gy)]
      if col then
        local rk = C.rgbKey(col)
        local cx = gr.x + 1 + (gx - 1) * CELL_SZ
        local cy = gr.y + 1 + (gy - 1) * CELL_SZ
        local cRect = Rectangle(cx, cy, CELL_SZ, CELL_SZ)
        gc.color = pst.grayView and C.toGray(col) or col
        gc:fillRect(cRect)
        if affected and affected[C.rgbKey(pst.baseGrid[cellKey(gx, gy)])] then
          gc.color = Color{r=20, g=20, b=20}
          gc:strokeRect(cRect)
          gc.color = PAL.pinGold
          gc:strokeRect(Rectangle(cx+1, cy+1, CELL_SZ-2, CELL_SZ-2))
        end
        local ink = (C.luma(col) > 140) and PAL.markDark or PAL.markLight
        -- Marca superior-izquierda si es un falso duplicado (conector a distancia)
        if (gridCounts[rk] or 0) >= 2 then
          gc.color = ink
          gc:strokeRect(Rectangle(cx + 1, cy + 1, 4, 4))
        end
        if palMap[rk] then
          gc.color = ink
          gc:fillRect(Rectangle(cx + CELL_SZ - 3, cy + CELL_SZ - 3, 2, 2))
        end
        if hovDupKey and rk == hovDupKey then
          dupRects[#dupRects + 1] = cRect
        elseif hovLab and rk ~= hovKey and palHoverCell and (math.abs(gx - palHoverCell.x) + math.abs(gy - palHoverCell.y) > 1) then
          local cL, ca, cb = C.rgbToLab(col)
          local dL, da, db = cL - hovLab[1], ca - hovLab[2], cb - hovLab[3]
          if (dL * dL + da * da + db * db) < (0.042 * 0.042) then
            nearDupRects[#nearDupRects + 1] = cRect
          end
        end
      end
    end
  end

  for _, dr in ipairs(dupRects) do
    gc.color = PAL.pinGold
    gc:strokeRect(dr)
    gc:strokeRect(Rectangle(dr.x + 1, dr.y + 1, CELL_SZ - 2, CELL_SZ - 2))
  end
  for _, nr in ipairs(nearDupRects) do
    gc.color = Color{r=110, g=220, b=245, a=255}
    gc:strokeRect(nr)
  end

  -- Vista previa al arrastrar/mover o intercambiar una celda en modo Elegir
  if palDragCell and palDragCell.moved and palDragCell.tx and palDragCell.ty then
    local sx = gr.x + 1 + (palDragCell.sx - 1) * CELL_SZ
    local sy = gr.y + 1 + (palDragCell.sy - 1) * CELL_SZ
    local tx = gr.x + 1 + (palDragCell.tx - 1) * CELL_SZ
    local ty = gr.y + 1 + (palDragCell.ty - 1) * CELL_SZ
    gc.color = PAL.dim
    gc:strokeRect(Rectangle(sx, sy, CELL_SZ, CELL_SZ))
    gc.color = pst.grayView and C.toGray(palDragCell.col) or palDragCell.col
    gc:fillRect(Rectangle(tx + 2, ty + 2, CELL_SZ - 4, CELL_SZ - 4))
    gc.color = PAL.pinGold
    gc:strokeRect(Rectangle(tx, ty, CELL_SZ, CELL_SZ))
  end

  -- Vista previa fantasma al crear Puente o Rama
  if pst.anchor and palHoverCell and (pst.tool == "bridge" or pst.tool == "branch") then
    local prev = computeActionPreview(pst.tool, pst.anchor, palHoverCell.x, palHoverCell.y, false)
    if prev then
      for _, p in ipairs(prev) do
        local cx = gr.x + 1 + (p.x - 1) * CELL_SZ
        local cy = gr.y + 1 + (p.y - 1) * CELL_SZ
        gc.color = pst.grayView and C.toGray(p.color) or p.color
        gc:fillRect(Rectangle(cx + 2, cy + 2, CELL_SZ - 4, CELL_SZ - 4))
        gc.color = PAL.pinGold
        gc:strokeRect(Rectangle(cx, cy, CELL_SZ, CELL_SZ))
      end
    end
  end

  if pst.anchor then
    local ax = gr.x + 1 + (pst.anchor.x - 1) * CELL_SZ
    local ay = gr.y + 1 + (pst.anchor.y - 1) * CELL_SZ
    gc.color = PAL.pinGold
    gc:strokeRect(Rectangle(ax, ay, CELL_SZ, CELL_SZ))
    gc:strokeRect(Rectangle(ax + 1, ay + 1, CELL_SZ - 2, CELL_SZ - 2))
  end
  if palHoverCell then
    local hx = gr.x + 1 + (palHoverCell.x - 1) * CELL_SZ
    local hy = gr.y + 1 + (palHoverCell.y - 1) * CELL_SZ
    gc.color = PAL.text
    gc:strokeRect(Rectangle(hx, hy, CELL_SZ, CELL_SZ))
  end

  gc.color = PAL.line
  gc:strokeRect(gr)

  -- 4b. Barra lateral derecha limpia de Favoritos: [+] arriba y [★ estrella] debajo (+ contador discreto)
  if palZones.favAddBtn then
    drawBtn(gc, palZones.favAddBtn, "+", false, palHoverZone == "favAdd")
  end
  if palZones.favBtn then
    local fr = palZones.favBtn
    drawBtn(gc, fr, "", false, palHoverZone == "fav")
    drawStarIcon(gc, fr.x + math.floor(fr.width / 2), fr.y + math.floor(fr.height / 2), PAL.pinGold)
    local fCnt = 0
    for i = 1, MAX_FAVS do if pst.favorites and pst.favorites[i] then fCnt = fCnt + 1 end end
    if fCnt > 0 then
      local cs = tostring(fCnt)
      local csz = gc:measureText(cs)
      gc.color = PAL.dim
      gc:fillText(cs, fr.x + math.floor((fr.width - csz.width) / 2), fr.y + fr.height + 3)
    end
  end

  -- Guia visual cuando el mapa esta vacio (modo Vacio o todo borrado)
  if (pst.uniqueCount or 0) == 0 and not pst.anchor then
    local emptyLines = {
      tr("Lienzo vacio - arma tu mapa:", "Empty canvas - build your map:"),
      tr("Clic izq (Elegir): plantar Principal", "Left-click (Pick): drop Primary"),
      tr("o pulsa '<- Importar' para traer tu paleta", "or click '<- Import' to load sprite palette"),
    }
    local lineStep = 16
    local boxW = gr.width - 20
    local boxH = 12 + (#emptyLines * lineStep)
    local bx = gr.x + math.floor((gr.width - boxW) / 2)
    local by = gr.y + math.floor((gr.height - boxH) / 2)
    gc.color = Color{r=32, g=34, b=40, a=225}
    gc:fillRect(Rectangle(bx, by, boxW, boxH))
    gc.color = PAL.line
    gc:strokeRect(Rectangle(bx, by, boxW, boxH))
    for idx, ln in ipairs(emptyLines) do
      local sz = gc:measureText(ln)
      local ty = by + 7 + (idx - 1) * lineStep
      gc.color = (idx == 1) and PAL.pinGold or PAL.text
      gc:fillText(ln, bx + math.floor((boxW - sz.width) / 2), ty)
    end
  end

  -- 5. Los 4 controles directos + Reset
  for _, sl in ipairs(palZones.sliders) do
    local val = pst[sl.key] or 0
    local lsz = gc:measureText(sl.label)
    gc.color = PAL.dim
    gc:fillText(sl.label, 5, sl.ry + math.floor((14 - lsz.height) / 2))

    gc.color = PAL.surface
    gc:fillRect(sl.barRect)
    if sl.min < 0 then
      local zeroX = sl.barRect.x + math.floor(sl.barRect.width / 2)
      local t = clamp((val - sl.min) / (sl.max - sl.min), 0, 1)
      local vx = sl.barRect.x + 1 + round((sl.barRect.width - 2) * t)
      local x1, x2 = math.min(zeroX, vx), math.max(zeroX, vx)
      if x2 > x1 then
        gc.color = (palSliderDrag and palSliderDrag.key == sl.key) and PAL.active or PAL.button
        gc:fillRect(Rectangle(x1, sl.barRect.y + 1, x2 - x1, sl.barRect.height - 2))
      end
      gc.color = PAL.dim
      gc:fillRect(Rectangle(zeroX, sl.barRect.y + 1, 1, sl.barRect.height - 2))
    else
      local t = clamp((val - sl.min) / math.max(1, sl.max - sl.min), 0, 1)
      local fillW = round((sl.barRect.width - 2) * t)
      if fillW > 0 then
        gc.color = (palSliderDrag and palSliderDrag.key == sl.key) and PAL.active or PAL.button
        gc:fillRect(Rectangle(sl.barRect.x + 1, sl.barRect.y + 1, fillW, sl.barRect.height - 2))
      end
    end
    gc.color = PAL.line
    gc:strokeRect(sl.barRect)

    local isEd = palEditState and palEditState.key == sl.key
    gc.color = PAL.input
    gc:fillRect(sl.boxRect)
    gc.color = isEd and PAL.active or PAL.line
    gc:strokeRect(sl.boxRect)
    local txt = isEd and (palEditState.buf .. "|") or tostring(val)
    local tsz = gc:measureText(txt)
    gc.color = PAL.text
    gc:fillText(txt, sl.boxRect.x + math.max(2, math.floor((sl.boxRect.width - tsz.width) / 2)),
      sl.ry + math.floor((14 - tsz.height) / 2))
  end
  if palZones.resetBtn then
    drawBtn(gc, palZones.resetBtn, "Reset", false, palHoverZone == "reset")
  end

  -- 6. Acciones sobre la paleta del sprite (Importar / Reemplazar / Agregar)
  local uCnt = (pst.uniqueCount and pst.uniqueCount > 0) and (" (" .. pst.uniqueCount .. ")") or ""
  drawBtn(gc, palZones.importBtn,  tr("<- Importar", "<- Import"),      false, palHoverZone == "import")
  drawBtn(gc, palZones.replaceBtn, tr("Reemplazar", "Replace") .. uCnt, false, palHoverZone == "replace")
  drawBtn(gc, palZones.appendBtn,  tr("+ Agregar", "+ Add") .. uCnt,    false, palHoverZone == "append")

  -- 7. Cuadro flotante descriptivo (aparece solo tras mantener el cursor encima un momento)
  if palTooltipVisible and palHoverZone and not palSliderDrag then
    local fn = TOOLTIP_INFO[palHoverZone]
    if fn then
      local anchorR = nil
      if palHoverZone == "mode" then anchorR = palZones.modeBtn
      elseif palHoverZone == "rand" then anchorR = palZones.randBtn
      elseif palHoverZone == "wild" then anchorR = palZones.wildBtn
      elseif palHoverZone == "tint" then anchorR = palZones.tintBtn
      elseif palHoverZone == "gray" then anchorR = palZones.grayBtn
      elseif palHoverZone == "favAdd" then anchorR = palZones.favAddBtn
      elseif palHoverZone == "fav" then anchorR = palZones.favBtn
      elseif palHoverZone == "import" then anchorR = palZones.importBtn
      elseif palHoverZone == "reset" then anchorR = palZones.resetBtn
      elseif palHoverZone:sub(1, 5) == "tool:" then
        for _, tl in ipairs(palZones.tools) do
          if palHoverZone == ("tool:" .. tl.id) then anchorR = tl.rect; break end
        end
      elseif palHoverZone:sub(1, 4) == "psl:" then
        local sk = palHoverZone:sub(5)
        for _, sl in ipairs(palZones.sliders) do
          if sl.key == sk then anchorR = Rectangle(4, sl.ry, w - 8, 14); break end
        end
      end
      local title, lines = fn(pst)
      drawFloatingTooltip(gc, w, h, anchorR, title, lines)
    end
  end
end

local function palSliderValFromX(sl, mx)
  local t = clamp((mx - sl.barRect.x) / math.max(1, sl.barRect.width), 0, 1)
  return round(sl.min + t * (sl.max - sl.min))
end

function P.onMouseDown(ev)
  local pst = state.pal
  palTooltipVisible = false
  palTooltipWait = 0
  if palEditState then
    local keep = false
    for _, sl in ipairs(palZones.sliders or {}) do
      if sl.key == palEditState.key and contains(ev.x, ev.y, sl.boxRect) then keep = true; break end
    end
    if not keep then P.commitEdit() end
  end

  if contains(ev.x, ev.y, palZones.modeBtn) then
    local idx = 1
    for i, nm in ipairs(LAYOUT_MODES) do if nm == pst.layoutMode then idx = i; break end end
    pst.layoutMode = LAYOUT_MODES[(idx % #LAYOUT_MODES) + 1]
    if pst.importedPalette and #pst.importedPalette > 0 then
      P.relayoutImported()
    else
      P.regenerate(true)
    end
    return
  elseif contains(ev.x, ev.y, palZones.randBtn) then
    pst.importedPalette = nil
    P.randomize()
    return
  elseif palZones.wildBtn and contains(ev.x, ev.y, palZones.wildBtn) then
    pst.importedPalette = nil
    P.randomizeWild()
    return
  elseif contains(ev.x, ev.y, palZones.tintBtn) then
    P.openTint()
    return
  elseif contains(ev.x, ev.y, palZones.grayBtn) then
    pst.grayView = not pst.grayView
    P.repaint()
    return
  elseif palZones.favAddBtn and contains(ev.x, ev.y, palZones.favAddBtn) then
    P.quickSaveFavorite()
    return
  elseif palZones.favBtn and contains(ev.x, ev.y, palZones.favBtn) then
    P.openFavoritesPopup()
    return
  elseif palZones.importBtn and contains(ev.x, ev.y, palZones.importBtn) then
    P.importFromSprite(ev.button == MouseButton.RIGHT)
    return
  elseif palZones.resetBtn and contains(ev.x, ev.y, palZones.resetBtn) then
    if pst.hueOffset ~= 0 or pst.satScale ~= 100 or pst.contrast ~= 100 or pst.bridgePct ~= 65 then
      P.pushUndo()
      local needRegen = (pst.bridgePct ~= 65)
      pst.bridgePct = 65
      pst.hueOffset = 0
      pst.satScale = 100
      pst.contrast = 100
      boundsDirty = 2
      if needRegen and not pst.customEdited then P.regenerate(false) else P.rebuild(false) end
    end
    return
  elseif contains(ev.x, ev.y, palZones.replaceBtn) then
    P.applyFullPalette(true)
    return
  elseif contains(ev.x, ev.y, palZones.appendBtn) then
    P.applyFullPalette(false)
    return
  end

  for i = 1, 6 do
    local sr = palZones.favSlots and palZones.favSlots[i]
    if sr and contains(ev.x, ev.y, sr) then
      if ev.button == MouseButton.RIGHT then P.saveFavoriteSlot(i) else P.loadFavoriteSlot(i) end
      return
    end
  end

  for _, fm in ipairs(palZones.fams or {}) do
    if contains(ev.x, ev.y, fm.rect) then
      if ev.button == MouseButton.RIGHT then
        -- Clic derecho: aislar SOLO esta familia (si ya era la unica, restaurar seleccion por defecto)
        local onlyThis = (pst.fams[fm.id] == true)
        if onlyThis then
          for k, v in pairs(pst.fams) do
            if k ~= fm.id and v then onlyThis = false; break end
          end
        end
        if onlyThis then
          for k, defV in pairs(DEFAULT_FAMS) do pst.fams[k] = defV end
        else
          for k, _ in pairs(pst.fams) do pst.fams[k] = (k == fm.id) end
        end
      else
        pst.fams[fm.id] = not pst.fams[fm.id]
        local any = false
        for _, v in pairs(pst.fams) do if v then any = true; break end end
        if not any then pst.fams[fm.id] = true end
      end
      -- Si Matiz estaba rotado lejos (>35 grados), restaurar a 0 para que Rojo siga siendo Rojo al elegir familias
      if math.abs(pst.hueOffset) > 35 then pst.hueOffset = 0 end
      if pst.layoutMode == "Vacio" then pst.layoutMode = "Red" end
      P.regenerate(true)
      return
    end
  end

  for _, tl in ipairs(palZones.tools or {}) do
    if contains(ev.x, ev.y, tl.rect) then
      local toolChanged = (pst.tool ~= tl.id)
      pst.tool = tl.id
      pst.anchor = nil
      if toolChanged then
        palLayoutKey = nil
        P.enforceLockedSize()
      end
      P.repaint()
      return
    end
  end

  -- Interaccion directa sobre la cuadricula 18x11
  local gx, gy = cellFromPoint(ev.x, ev.y)
  if gx and gy then
    local ck = cellKey(gx, gy)
    local curCol = pst.grid[ck]

    if pst.tool == "erase" or ev.button == MouseButton.MIDDLE or (ev.button == MouseButton.RIGHT and ev.shiftKey) then
      pst.lastBridge = nil
      palErasingDrag = true
      palErasePushedUndo = false
      if curCol then
        P.pushUndo()
        palErasePushedUndo = true
        pst.baseGrid[ck] = nil
        pst.customEdited = true
        pst.anchor = nil
        P.rebuild(false)
      end
      return
    elseif pst.tool == "pick" then
      if curCol then
        if ev.button == MouseButton.RIGHT then
          F.applyNewBase(curCol, 2)
        elseif ev.button == MouseButton.LEFT then
          palDragCell = {sx=gx, sy=gy, tx=gx, ty=gy, col=curCol, moved=false}
        end
      elseif ev.button == MouseButton.LEFT then
        P.pushUndo()
        P.bakeGrading()
        pst.lastBridge = nil
        pst.baseGrid[ck] = C.toRgb(state.baseFg)
        pst.customEdited = true
        P.rebuild(false)
      end
      return
    elseif pst.tool == "bridge" then
      if ev.button == MouseButton.RIGHT then
        pst.anchor = nil
        palBridgeDrag = nil
        if curCol then F.applyNewBase(curCol, 2) end
        P.repaint()
        return
      elseif ev.button == MouseButton.LEFT then
        pst.lastBridge = nil
        local planted = false
        local startCol = curCol
        if not startCol then
          P.pushUndo()
          P.bakeGrading()
          startCol = C.toRgb(state.baseFg)
          pst.baseGrid[ck] = startCol
          pst.customEdited = true
          planted = true
          P.buildPalette()
        end
        pst.anchor = {x=gx, y=gy}
        palBridgeDrag = {sx=gx, sy=gy, tx=gx, ty=gy, col=startCol, moved=false, planted=planted}
        P.repaint()
      end
      return
    elseif pst.tool == "branch" then
      if not pst.anchor then
        if ev.button == MouseButton.RIGHT then return end
        pst.lastBridge = nil
        if not curCol then
          P.pushUndo()
          P.bakeGrading()
          pst.baseGrid[ck] = C.toRgb(state.baseFg)
          pst.customEdited = true
          P.buildPalette()
        end
        pst.anchor = {x=gx, y=gy}
        P.repaint()
      else
        if gx == pst.anchor.x and gy == pst.anchor.y then
          pst.anchor = nil
          P.repaint()
          return
        end
        local invertDir = (ev.button == MouseButton.RIGHT)
        local prev = computeActionPreview("branch", pst.anchor, gx, gy, invertDir)
        if prev then
          P.pushUndo()
          P.bakeGrading()
          for _, p in ipairs(prev) do
            pst.baseGrid[cellKey(p.x, p.y)] = C.toRgb(p.color)
          end
          pst.customEdited = true
          pst.lastBridge = nil
        end
        pst.anchor = nil
        P.rebuild(false)
      end
      return
    end
  end

  local function applyPalSliderLive(key, val)
    if key == "bridgeLen" then
      P.applyBridgeLen(val)
    elseif key == "totalColors" or key == "bridgePct" then
      pst[key] = val
      if pst.layoutMode == "Vacio" then pst.layoutMode = "Red" end
      P.regenerate(false)
    else
      pst[key] = val
      boundsDirty = 2
      P.rebuild(false)
    end
  end

  for _, sl in ipairs(palZones.sliders or {}) do
    if contains(ev.x, ev.y, sl.barRect) then
      palSliderDrag = sl
      applyPalSliderLive(sl.key, palSliderValFromX(sl, ev.x))
      return
    elseif contains(ev.x, ev.y, sl.boxRect) then
      palEditState = {
        key=sl.key, buf=tostring(pst[sl.key] or 0), replace=true,
        min=sl.min, max=sl.max, orig=pst[sl.key],
        apply=function(v) applyPalSliderLive(sl.key, v) end,
      }
      P.repaint()
      return
    end
  end
end

function P.onMouseMove(ev)
  if palSliderDrag then
    local nextV = palSliderValFromX(palSliderDrag, ev.x)
    if nextV ~= state.pal[palSliderDrag.key] then
      if palSliderDrag.key == "bridgeLen" then
        P.applyBridgeLen(nextV)
      elseif palSliderDrag.key == "totalColors" or palSliderDrag.key == "bridgePct" then
        state.pal[palSliderDrag.key] = nextV
        if state.pal.layoutMode == "Vacio" then state.pal.layoutMode = "Red" end
        P.regenerate(false)
      else
        state.pal[palSliderDrag.key] = nextV
        boundsDirty = 2
        P.rebuild(false)
      end
    end
    return
  end

  local gx, gy = cellFromPoint(ev.x, ev.y)
  if palDragCell and gx and gy then
    if gx ~= palDragCell.tx or gy ~= palDragCell.ty then
      palDragCell.tx, palDragCell.ty = gx, gy
      if gx ~= palDragCell.sx or gy ~= palDragCell.sy then palDragCell.moved = true end
      P.repaint()
    end
    return
  end
  if palBridgeDrag and gx and gy then
    palHoverCell = {x=gx, y=gy}
    if gx ~= palBridgeDrag.tx or gy ~= palBridgeDrag.ty then
      palBridgeDrag.tx, palBridgeDrag.ty = gx, gy
      if gx ~= palBridgeDrag.sx or gy ~= palBridgeDrag.sy then palBridgeDrag.moved = true end
      P.repaint()
    end
    return
  end
  if palErasingDrag and gx and gy then
    local ck = cellKey(gx, gy)
    if state.pal.baseGrid[ck] then
      if not palErasePushedUndo then
        P.pushUndo()
        palErasePushedUndo = true
      end
      state.pal.baseGrid[ck] = nil
      state.pal.customEdited = true
      P.rebuild(false)
    end
  end

  local cellChanged = false
  if gx and gy then
    if not palHoverCell or palHoverCell.x ~= gx or palHoverCell.y ~= gy then
      palHoverCell = {x=gx, y=gy}
      cellChanged = true
    end
  elseif palHoverCell then
    palHoverCell = nil
    cellChanged = true
  end

  local hz = nil
  if contains(ev.x, ev.y, palZones.modeBtn) then hz = "mode"
  elseif contains(ev.x, ev.y, palZones.randBtn) then hz = "rand"
  elseif palZones.wildBtn and contains(ev.x, ev.y, palZones.wildBtn) then hz = "wild"
  elseif contains(ev.x, ev.y, palZones.tintBtn) then hz = "tint"
  elseif contains(ev.x, ev.y, palZones.grayBtn) then hz = "gray"
  elseif palZones.favAddBtn and contains(ev.x, ev.y, palZones.favAddBtn) then hz = "favAdd"
  elseif palZones.favBtn and contains(ev.x, ev.y, palZones.favBtn) then hz = "fav"
  elseif palZones.importBtn and contains(ev.x, ev.y, palZones.importBtn) then hz = "import"
  elseif palZones.resetBtn and contains(ev.x, ev.y, palZones.resetBtn) then hz = "reset"
  elseif contains(ev.x, ev.y, palZones.replaceBtn) then hz = "replace"
  elseif contains(ev.x, ev.y, palZones.appendBtn) then hz = "append"
  end
  if not hz then
    for i = 1, 6 do
      if palZones.favSlots and palZones.favSlots[i] and contains(ev.x, ev.y, palZones.favSlots[i]) then
        hz = "favslot:" .. i; break
      end
    end
  end
  if not hz then
    for i = 1, 6 do
    local sr = palZones.favSlots and palZones.favSlots[i]
    if sr and contains(ev.x, ev.y, sr) then
      if ev.button == MouseButton.RIGHT then P.saveFavoriteSlot(i) else P.loadFavoriteSlot(i) end
      return
    end
  end

  for _, fm in ipairs(palZones.fams or {}) do
      if contains(ev.x, ev.y, fm.rect) then hz = "fam:" .. fm.id; break end
    end
  end
  if not hz then
    for _, tl in ipairs(palZones.tools or {}) do
      if contains(ev.x, ev.y, tl.rect) then hz = "tool:" .. tl.id; break end
    end
  end
  if not hz then
    for _, sl in ipairs(palZones.sliders or {}) do
      if ev.y >= sl.ry and ev.y < sl.ry + 15 and ev.x >= 4 and ev.x < sl.barRect.x then
        hz = "psl:" .. sl.key
        break
      end
    end
  end

  if hz ~= palHoverZone or cellChanged then
    if hz ~= palHoverZone then
      palTooltipVisible = false
      palTooltipWait = (hz and TOOLTIP_INFO[hz]) and 4 or 0 -- ~0.7s de espera antes de mostrar
    end
    palHoverZone = hz
    P.repaint()
  end
end

function P.onMouseUp()
  if palBridgeDrag then
    local bd = palBridgeDrag
    palBridgeDrag = nil
    local pst = state.pal
    if not bd.moved or (bd.tx == bd.sx and bd.ty == bd.sy) then
      pst.anchor = nil
      if bd.col and not bd.planted then
        F.applyNewBase(bd.col, 1)
      end
      P.repaint()
    else
      local prev = computeActionPreview("bridge", {x=bd.sx, y=bd.sy}, bd.tx, bd.ty, false)
      if prev then
        P.pushUndo()
        P.bakeGrading()
        local preSnap = cloneGrid(pst.baseGrid)
        for _, p in ipairs(prev) do
          pst.baseGrid[cellKey(p.x, p.y)] = C.toRgb(p.color)
        end
        pst.customEdited = true
        pst.lastBridge = {ax=bd.sx, ay=bd.sy, bx=bd.tx, by=bd.ty, preGrid=preSnap}
        pst.anchor = nil
        P.rebuild(false)
      else
        pst.anchor = nil
        P.repaint()
      end
    end
  end
  if palDragCell then
    local dc = palDragCell
    palDragCell = nil
    local pst = state.pal
    if not dc.moved or (dc.tx == dc.sx and dc.ty == dc.sy) then
      F.applyNewBase(dc.col, 1)
    else
      local sk, tk = cellKey(dc.sx, dc.sy), cellKey(dc.tx, dc.ty)
      P.pushUndo()
      P.bakeGrading()
      pst.baseGrid[sk], pst.baseGrid[tk] = pst.baseGrid[tk], pst.baseGrid[sk]
      pst.customEdited = true
      pst.lastBridge = nil
      P.rebuild(false)
    end
  end
  palErasingDrag = false
  palErasePushedUndo = false
  if palSliderDrag then
    palSliderDrag = nil
    P.enforceLockedSize()
  end
end

function P.onWheel(ev)
  local d = ev.deltaY or 0
  if d == 0 then return end
  local dir = (d < 0) and 1 or -1
  local pst = state.pal
  -- Rueda mientras se apunta un Puente ajusta el largo del puente en vivo
  if pst.tool == "bridge" and pst.anchor and contains(ev.x, ev.y, palZones.gridRect) then
    P.applyBridgeLen((pst.bridgeLen or 3) + dir)
    return
  end
  for _, sl in ipairs(palZones.sliders or {}) do
    if contains(ev.x, ev.y, sl.barRect) or contains(ev.x, ev.y, sl.boxRect) then
      if palEditState then P.commitEdit() end
      local step = (sl.key == "bridgeLen" or sl.key == "totalColors") and 1 or (ev.shiftKey and 1 or 5)
      local nv = clamp((pst[sl.key] or 0) + dir * step, sl.min, sl.max)
      if sl.key == "bridgeLen" then
        P.applyBridgeLen(nv)
      elseif sl.key == "totalColors" or sl.key == "bridgePct" then
        pst[sl.key] = nv
        if pst.layoutMode == "Vacio" then pst.layoutMode = "Red" end
        P.regenerate(false)
      else
        pst[sl.key] = nv
        boundsDirty = 2
        P.rebuild(false)
      end
      return
    end
  end
end

function P.onKeyDown(ev)
  if palEditState then
    local function tryLiveApply()
      local v = tonumber(palEditState.buf)
      if v and v >= palEditState.min and v <= palEditState.max then
        palEditState.apply(round(v))
      else
        P.repaint()
      end
    end
    if ev.code == "Enter" or ev.code == "NumpadEnter" then
      P.commitEdit()
    elseif ev.code == "Escape" then
      local es = palEditState
      palEditState = nil
      if es.orig ~= nil then es.apply(es.orig) else P.repaint() end
    elseif ev.code == "Backspace" then
      if palEditState.replace then palEditState.buf = "" else palEditState.buf = palEditState.buf:sub(1, -2) end
      palEditState.replace = false
      tryLiveApply()
    elseif (ev.code == "Minus" or ev.code == "NumpadSubtract" or ev.key == "-") and palEditState.min < 0 then
      if palEditState.replace or palEditState.buf == "" then
        palEditState.buf = "-"
        palEditState.replace = false
      elseif palEditState.buf:sub(1, 1) == "-" then
        palEditState.buf = palEditState.buf:sub(2)
      else
        palEditState.buf = "-" .. palEditState.buf
      end
      tryLiveApply()
    else
      local digit = ev.code and (ev.code:match("^Digit(%d)$") or ev.code:match("^Numpad(%d)$"))
      if not digit and type(ev.key) == "string" and ev.key:match("^%d$") then digit = ev.key end
      if digit then
        if palEditState.replace then
          palEditState.buf = digit
          palEditState.replace = false
        elseif #palEditState.buf < 4 then
          palEditState.buf = palEditState.buf .. digit
        end
        tryLiveApply()
      else
        return
      end
    end
    pcall(function() ev:stopPropagation() end)
    return
  end

  if ev.code == "Escape" and state.pal.anchor then
    state.pal.anchor = nil
    P.repaint()
    pcall(function() ev:stopPropagation() end)
  elseif ev.ctrlKey and (ev.code == "KeyZ" or ev.key == "z" or ev.key == "Z" or ev.key == "\26") then
    if ev.shiftKey then P.popRedo() else P.popUndo() end
    pcall(function() ev:stopPropagation() end)
  elseif ev.ctrlKey and (ev.code == "KeyY" or ev.key == "y" or ev.key == "Y" or ev.key == "\25") then
    P.popRedo()
    pcall(function() ev:stopPropagation() end)
  end
end

function P.closeWindow()
  if not palDlg then return end
  if palEditState then P.commitEdit() end
  pcall(function()
    local b = palDlg.bounds
    if b then savedPalPos = {x=b.x, y=b.y} end
  end)
  local d = palDlg
  palDlg = nil
  pcall(function() d:close() end)
  F.repaint()
end

function P.toggleWindow()
  if palDlg then
    P.closeWindow()
    return
  end
  P.buildPalette()
  palLayoutKey = nil
  palChromeW, palChromeH = nil, nil

  local reqW, reqH = P.requiredSize()
  local sub
  sub = Dialog{
    title=tr("Mapa de Paleta", "Palette Map"),
    onclose=function()
      if palDlg == sub then
        pcall(function()
          local b = sub.bounds
          if b then savedPalPos = {x=b.x, y=b.y} end
        end)
        palDlg = nil
        boundsDirty = 2
        F.repaint()
      end
    end,
  }
  sub:canvas{
    id="palCanvas",
    width=reqW,
    height=reqH,
    hexpand=true, vexpand=true, focus=true,
    onpaint=P.onPaint,
    onmousedown=P.onMouseDown,
    onmousemove=P.onMouseMove,
    onmouseup=P.onMouseUp,
    onwheel=P.onWheel,
    onkeydown=P.onKeyDown,
    onmouseleave=function()
      palSliderDrag = nil
      palErasingDrag = false
      palTooltipVisible = false
      palTooltipWait = 0
      if palHoverZone or palHoverCell then
        palHoverZone, palHoverCell = nil, nil
        P.repaint()
      end
    end,
  }
  palDlg = sub
  sub:show{wait=false, autoscrollbars=false}
  pcall(function()
    local b = sub.bounds
    if b then
      palChromeW = math.max(0, b.width - reqW)
      palChromeH = math.max(0, b.height - reqH)
      local px, py
      if savedPalPos then
        px, py = savedPalPos.x, savedPalPos.y
      elseif dlg then
        local okM, mb = pcall(function() return dlg.bounds end)
        px = (okM and mb) and (mb.x + mb.width + 8) or (b.x + 40)
        py = (okM and mb) and mb.y or b.y
      else
        px, py = b.x, b.y
      end
      savedPalPos = {x=px, y=py}
      sub.bounds = Rectangle(px, py, reqW + palChromeW, reqH + palChromeH)
      pcall(fitSavedWindow,sub,recoverWindow)
    end
  end)
  F.repaint()
end

--------------------------------------------------------------------------------
-- Ventana principal: Rampas de Color (F)
--------------------------------------------------------------------------------
function F.requiredContentSize()
  local maxSwatches = math.max(state.swatchCount, state.bridgeSteps + 2)
  local stripsRight = STRIP_X + (maxSwatches * SWATCH_W) + 2 + 3 + PLUS_W + 4
  local reqW = math.max(MIN_HEADER_W, stripsRight)
  local reqH = MIN_COMPACT_H + (state.showSettings and 80 or 0)
  return reqW, reqH
end

function F.enforceLockedWindowSize()
  if not dlg or closing or not chromeW or not chromeH then return end
  local reqW, reqH = F.requiredContentSize()
  local targetW = reqW + chromeW
  local targetH = reqH + chromeH
  local ok, b = pcall(function() return dlg.bounds end)
  if ok and b then
    savedPos = {x=b.x, y=b.y}
    if b.width ~= targetW or b.height ~= targetH then
      pcall(function() dlg.bounds = Rectangle(b.x, b.y, targetW, targetH) end)
    end
  end
end

function F.pushHistory(col)
  if not col then return end
  local rgb = C.toRgb(col)
  local k = C.rgbKey(rgb)
  for _, p in ipairs(state.pinned) do
    if C.rgbKey(p) == k then return end
  end
  for i = #state.history, 1, -1 do
    if C.rgbKey(state.history[i]) == k then table.remove(state.history, i) end
  end
  table.insert(state.history, 1, rgb)
  while #state.history > MAX_CHIPS do table.remove(state.history) end
end

function F.togglePin(col)
  if not col then return end
  local rgb = C.toRgb(col)
  local k = C.rgbKey(rgb)
  for i, p in ipairs(state.pinned) do
    if C.rgbKey(p) == k then
      table.remove(state.pinned, i)
      table.insert(state.history, 1, rgb)
      boundsDirty = 2
      layoutKey = nil
      F.repaint()
      return
    end
  end
  if #state.pinned >= 8 then
    local unpinned = table.remove(state.pinned)
    table.insert(state.history, 1, unpinned)
  end
  for i = #state.history, 1, -1 do
    if C.rgbKey(state.history[i]) == k then table.remove(state.history, i) end
  end
  table.insert(state.pinned, 1, rgb)
  boundsDirty = 2
  layoutKey = nil
  F.repaint()
end

F.pushHistory(state.baseBg)
F.pushHistory(state.baseFg)
state.ramps = C.buildRamps(state)

function F.repaint()
  if dlg and not closing then dlg:repaint() end
end

function F.rebuild(fitNow)
  state.ramps = C.buildRamps(state)
  layoutKey = nil
  if fitNow ~= false then F.enforceLockedWindowSize() end
  F.repaint()
end

function F.watchActiveSprite()
  local spr = app.activeSprite
  if spr == watchedSprite then return end
  if spriteListener and watchedSprite then
    pcall(function() watchedSprite.events:off(spriteListener) end)
  end
  spriteListener = nil
  watchedSprite = spr
  palCache.dirty = true
  if spr then
    pcall(function()
      spriteListener = spr.events:on("change", function() palCache.dirty = true end)
    end)
  end
end

function F.paletteLookup()
  local spr = app.activeSprite
  if spr ~= palCache.sprite then
    palCache.sprite = spr
    palCache.dirty = true
  end
  if not palCache.dirty then return palCache.map end
  local map = {}
  if spr and spr.palettes and spr.palettes[1] then
    local pal = spr.palettes[1]
    for i = 0, #pal - 1 do
      local c = pal:getColor(i)
      if c then map[C.rgbKey(c)] = true end
    end
  end
  palCache.map = map
  palCache.dirty = false
  return map
end

function F.savePrefs()
  if dlg and not closing then
    pcall(function()
      local b = dlg.bounds
      if b then savedPos = {x=b.x, y=b.y} end
    end)
  end
  if palDlg and not closing then
    pcall(function()
      local pb = palDlg.bounds
      if pb then savedPalPos = {x=pb.x, y=pb.y} end
    end)
  end
  local pst = state.pal
  local prefs = allPrefs()
  local palEntry = {
    palVer=4, layoutMode=pst.layoutMode, totalColors=pst.totalColors, bridgePct=pst.bridgePct,
    bridgeLen=pst.bridgeLen,
    hueOffset=pst.hueOffset, satScale=pst.satScale, contrast=pst.contrast,
    seed=pst.seed, fams=pst.fams, tint=pst.tint, favorites=pst.favorites,
  }
  if savedPalPos then palEntry.x, palEntry.y = savedPalPos.x, savedPalPos.y end

  local entry = {
    activeSlot=state.activeSlot, autoPick=state.autoPick, showSettings=state.showSettings,
    shadeMode=state.shadeMode, hueMode=state.hueMode, bridgeMode=state.bridgeMode,
    swatchCount=state.swatchCount, bridgeSteps=state.bridgeSteps,
    hueShift=state.hueShift, satShift=state.satShift, lightShift=state.lightShift,
    pinned=serializeColors(state.pinned), history=serializeColors(state.history),
    pal=palEntry,
  }
  if savedPos then entry.x, entry.y = savedPos.x, savedPos.y end
  prefs[PREF_KEY] = entry
  pcall(function()
    local path = app.fs.joinPath(app.fs.userConfigPath, "paperdoll_windows.json")
    if json and json.encode then
      local file = io.open(path, "w")
      if file then file:write(json.encode(prefs)); file:close() end
    end
  end)
end

function F.addRampToPalette(colors, allowDuplicates)
  local spr = app.activeSprite
  if not spr or not spr.palettes or not spr.palettes[1] then
    app.alert(tr("Abre un sprite primero para agregar colores a su paleta.", "Open a sprite first to add colors to its palette."))
    return
  end
  if not colors or #colors == 0 then return end
  local existing = allowDuplicates and {} or F.paletteLookup()
  local toAdd = {}
  local seenLocal = {}
  for _, col in ipairs(colors) do
    local key = C.rgbKey(col)
    if allowDuplicates or (not existing[key] and not seenLocal[key]) then
      toAdd[#toAdd + 1] = C.toRgb(col)
      seenLocal[key] = true
    end
  end
  if #toAdd == 0 then return end
  app.transaction("Agregar rampa a paleta", function()
    local pal = spr.palettes[1]
    local startIdx = #pal
    pal:resize(startIdx + #toAdd)
    for i, col in ipairs(toAdd) do
      pal:setColor(startIdx + i - 1, col)
    end
  end)
  palCache.dirty = true
  app.refresh()
  F.repaint()
  P.repaint()
end

function F.setAppColor(isBg, col)
  internalColorSet = true
  pcall(function()
    if isBg then app.bgColor = C.toRgb(col) else app.fgColor = C.toRgb(col) end
  end)
  internalColorSet = false
end

function F.commitEdit()
  if not editState then return end
  local es = editState
  editState = nil
  local v = tonumber(es.buf)
  if v then
    es.apply(clamp(round(v), es.min, es.max))
    boundsDirty = 2
  end
  F.rebuild(true)
end

local function drawHeroColorCard(gc, rect, title, col, isSelected, hover)
  gc.color = isSelected and Color{r=48, g=74, b=110} or (hover and PAL.hover or PAL.bar)
  gc:fillRect(rect)
  local swW = (rect.width >= 112) and 22 or 16
  local sw = Rectangle(rect.x + 3, rect.y + 3, swW, rect.height - 6)
  gc.color = state.grayPreview and C.toGray(col) or col
  gc:fillRect(sw)
  gc.color = PAL.line
  gc:strokeRect(sw)
  gc.color = isSelected and PAL.active or PAL.line
  gc:strokeRect(rect)
  if isSelected then
    gc:strokeRect(Rectangle(rect.x + 1, rect.y + 1, rect.width - 2, rect.height - 2))
  end
  local sz = gc:measureText(title)
  gc.color = isSelected and PAL.text or PAL.dim
  gc:fillText(title, sw.x + sw.width + 4, rect.y + math.floor((rect.height - sz.height) / 2))
  if isSelected then
    gc.color = PAL.pinGold
    gc:fillRect(Rectangle(rect.x + rect.width - 5, rect.y + math.floor(rect.height / 2) - 1, 3, 3))
  end
end

local function getSliderValue(key) return state[key] or 0 end
local function setSliderValue(key, v) state[key] = v end

function F.ensureLayout(w, h)
  local chipsCount = math.min(MAX_CHIPS, #state.pinned + #state.history)
  local key = string.format("%dx%d:%s:%d:%d:%d",
    w, h, tostring(state.showSettings), state.swatchCount, state.bridgeSteps, chipsCount)
  if layoutKey == key then return end
  layoutKey = key

  zones = {swatches={}, plusBtns={}, sliders={}, chips={}, rows={}}
  -- Fila 1 compacta (cabe en el nuevo ancho minimo MIN_HEADER_W = 224 px):
  -- [Get] [Auto] [Gris] ... [Paleta] [Ajustes v]
  local x = 3
  local optW = 54
  local palW = 42
  zones.getBtn  = Rectangle(x, 3, 25, 16); x = x + 27
  zones.autoBtn = Rectangle(x, 3, 31, 16); x = x + 33
  zones.grayBtn = Rectangle(x, 3, 27, 16); x = x + 30
  zones.optBtn  = Rectangle(w - optW - 3, 3, optW, 16)
  zones.palBtn  = Rectangle(zones.optBtn.x - palW - 2, 3, palW, 16)
  zones.infoX   = x

  -- Fila 2 protagonica exclusiva: [ Principal ] [<>] [ Secundario ]
  local heroY, heroH = 25, 22
  local swapW, hGap = 18, 2
  local cardW = math.floor((w - 6 - swapW - hGap * 2) / 2)
  zones.fgPill  = Rectangle(3, heroY, cardW, heroH)
  zones.swapBtn = Rectangle(3 + cardW + hGap, heroY, swapW, heroH)
  local bgX = zones.swapBtn.x + swapW + hGap
  zones.bgPill  = Rectangle(bgX, heroY, w - 3 - bgX, heroH)

  local chipsY = 51
  local chipList = {}
  for _, p in ipairs(state.pinned) do
    if #chipList < MAX_CHIPS then chipList[#chipList + 1] = {color=p, pinned=true} end
  end
  for _, hc in ipairs(state.history) do
    if #chipList < MAX_CHIPS then chipList[#chipList + 1] = {color=hc, pinned=false} end
  end
  zones.chipsLabelX = 4
  zones.chipsY = chipsY
  local chipStartX = 34
  for i, item in ipairs(chipList) do
    local cx = chipStartX + (i - 1) * 14
    if cx + 12 <= w - 3 then
      zones.chips[#zones.chips + 1] = {
        rect=Rectangle(cx, chipsY, 12, 12),
        color=item.color, pinned=item.pinned, index=i,
      }
    end
  end

  local rampsTop = 67
  local ramps = state.ramps
  local rowDefs = {
    {id="shade",  label="Shade",  colors=ramps.shade,  center=ramps.centerIndex, modeKey="shadeMode"},
    {id="light",  label="Light",  colors=ramps.light,  center=ramps.centerIndex},
    {id="hue",    label="Hue",    colors=ramps.hue,    center=ramps.centerIndex, modeKey="hueMode"},
    {id="bridge", label=tr("Puente", "Bridge"), colors=ramps.bridge, center=nil,               modeKey="bridgeMode"},
  }

  for rIdx, rd in ipairs(rowDefs) do
    local y = rampsTop + (rIdx - 1) * (SWATCH_H + ROW_GAP)
    local mRect = nil
    if rd.modeKey then
      local mW, mH = 35, 14
      mRect = Rectangle(LABEL_COL_W - mW, y + 1, mW, mH)
      zones[rd.modeKey] = mRect
    end
    local swList = {}
    local n = #rd.colors
    local stripBorderRect = Rectangle(STRIP_X, y, n * SWATCH_W + 2, SWATCH_H + 2)
    for i = 1, n do
      local sx = STRIP_X + 1 + (i - 1) * SWATCH_W
      local swRect = Rectangle(sx, y + 1, SWATCH_W, SWATCH_H)
      local entry = {
        rect=swRect, color=rd.colors[i], rowId=rd.id, index=i,
        isAnchor=(rd.center == i) or (rd.id == "bridge" and (i == 1 or i == n)),
      }
      swList[#swList + 1] = entry
      zones.swatches[#zones.swatches + 1] = entry
    end
    local plusRect = Rectangle(stripBorderRect.x + stripBorderRect.width + 3, y + 1, PLUS_W, SWATCH_H)
    zones.plusBtns[#zones.plusBtns + 1] = {rect=plusRect, colors=rd.colors, id=rd.id}
    zones.rows[#zones.rows + 1] = {
      id=rd.id, label=rd.label, y=y, rowH=SWATCH_H + 2,
      stripBorderRect=stripBorderRect,
      modeKey=rd.modeKey, modeRect=mRect, swatches=swList, plusRect=plusRect,
    }
  end

  zones.bridgeRowRect = Rectangle(0, rampsTop + 3 * (SWATCH_H + ROW_GAP), w, SWATCH_H + 2)

  local barsTop = rampsTop + 4 * SWATCH_H + 3 * ROW_GAP + 7
  local function addSliderZone(key, label, ry, lo, hi, trackW)
    local labelW, boxW, sGap = 40, 28, 3
    local barX = 4 + labelW
    local barW = trackW or SLIDER_TRACK_FIXED_W
    zones.sliders[#zones.sliders + 1] = {
      key=key, label=label, ry=ry,
      barRect=Rectangle(barX, ry, barW, 14),
      boxRect=Rectangle(barX + barW + sGap, ry, boxW, 14),
      min=lo, max=hi,
    }
  end

  addSliderZone("swatchCount", tr("Tonos",  "Tones"),  barsTop,      3, 15, SLIDER_TRACK_FIXED_W)
  addSliderZone("bridgeSteps", tr("Puente", "Bridge"), barsTop + 17, 1, 14, SLIDER_TRACK_FIXED_W)

  if state.showSettings then
    local sy = barsTop + 35
    zones.settingsBox = Rectangle(3, sy, MIN_HEADER_W - 6, 76)
    local cy = sy + 4
    addSliderZone("hueShift",   tr("Matiz",  "Hue"),   cy,      0,  60, SLIDER_TRACK_FIXED_W - 6)
    addSliderZone("satShift",   tr("Satur.", "Sat."),  cy + 17, 0, 100, SLIDER_TRACK_FIXED_W - 6)
    addSliderZone("lightShift", tr("Luz",    "Light"), cy + 34, 10, 100, SLIDER_TRACK_FIXED_W - 46)
    zones.resetBtn = Rectangle(MIN_HEADER_W - 45, cy + 34, 38, 14)
    zones.langBtn  = Rectangle(6, cy + 53, 66, 14)
    zones.creditY  = cy + 53
  end
end

-- Descripciones flotantes para cada opcion, modo y barra de la ventana principal Rampas de Color
local MAIN_TOOLTIPS = {
  get = function() return tr("Get (capturar)", "Get (sample)"), {tr("Toma el color Principal y Secundario actuales de Aseprite.", "Samples the current Foreground and Background colors from Aseprite.")} end,
  auto = function() return tr("Auto (sincronizar)", "Auto (sync)"), {tr("Actualiza las rampas automaticamente cuando cambias de color en Aseprite.", "Automatically updates ramps whenever you pick a color in Aseprite.")} end,
  gray = function() return tr("Gris (valores)", "Gray (values)"), {tr("Muestra todas las rampas en escala de grises para revisar contraste.", "Previews all ramps in grayscale to check value contrast.")} end,
  pal = function() return tr("Mapa de Paleta", "Palette Map"), {tr("Abre o cierra el generador visual de paletas conectadas.", "Opens or closes the visual connected palette generator.")} end,
  opt = function() return tr("Ajustes finos", "Settings"), {tr("Despliega Matiz, Saturacion, Luz e idioma ES/EN.", "Expands Hue, Saturation, Light, and ES/EN language.")} end,
  fg = function() return tr("Color Principal", "Primary Color"), {tr("Clic izq: usarlo como base de las rampas. Clic der: capturar de Aseprite.", "Left-click: use as ramp base. Right-click: sample from Aseprite.")} end,
  bg = function() return tr("Color Secundario", "Secondary Color"), {tr("Clic izq: usarlo como base de las rampas. Clic der: capturar de Aseprite.", "Left-click: use as ramp base. Right-click: sample from Aseprite.")} end,
  swap = function() return tr("Intercambiar", "Swap"), {tr("Invierte el color Principal y el Secundario.", "Swaps Primary and Secondary colors.")} end,
  shadeMode = function()
    return tr("Modo Shade (", "Shade Mode (") .. modeLabel(state.shadeMode) .. ")", {
      tr("Sol: Ilumina hacia amarillo calido y sombrea hacia azul frio.", "Sun: Lights toward warm yellow and shades toward cool blue."),
      tr("Arco: Gira el matiz en arco suave hacia sombras frias y luces calidas.", "Arc: Shifts hue smoothly along an arc toward cool shadows and warm lights."),
    }
  end,
  hueMode = function()
    return tr("Modo Hue (", "Hue Mode (") .. modeLabel(state.hueMode) .. ")", {
      tr("Paso: Recorre matices vecinos paso a paso (analogos).", "Step: Steps through neighboring hues (analogous)."),
      tr("Armon: Salta a angulos armonicos (analogos, triadas y complementarios).", "Harm: Jumps across harmonic angles (analogous, triadic, complementary)."),
    }
  end,
  bridgeMode = function()
    return tr("Modo Puente (", "Bridge Mode (") .. modeLabel(state.bridgeMode) .. ")", {
      tr("Suave: Mezcla perceptual pareja sin tonos grises lodosos en el centro.", "Soft: Smooth perceptual blend without muddy gray midtones."),
      tr("RGB: Mezcla directa de canales rojo/verde/azul.", "RGB: Direct red/green/blue channel interpolation."),
      tr("HSL: Recorre el circulo cromatico (efecto arcoiris).", "HSL: Travels around the hue wheel (rainbow blend)."),
    }
  end,
  ["msl:swatchCount"] = function() return tr("Tonos (3 a 15)", "Tones (3 to 15)"), {tr("Cantidad de cuadros en Shade, Light y Hue.", "Number of swatches in Shade, Light, and Hue.")} end,
  ["msl:bridgeSteps"] = function() return tr("Puente (1 a 14)", "Bridge (1 to 14)"), {tr("Tonos intermedios entre Principal y Secundario.", "Intermediate tones between Primary and Secondary.")} end,
  ["msl:hueShift"]    = function() return tr("Matiz (hue-shift)", "Hue shift"), {tr("Cuanto gira el matiz en sombras y luces dentro de Shade y Hue.", "How much hue shifts in shadows and highlights for Shade and Hue.")} end,
  ["msl:satShift"]    = function() return tr("Saturacion", "Saturation"), {tr("Cuanto cambia la intensidad del color hacia sombras y luces.", "How much saturation changes toward shadows and highlights.")} end,
  ["msl:lightShift"]  = function() return tr("Luz", "Light"), {tr("Amplitud total entre el tono mas oscuro y el mas claro.", "Total brightness range between darkest and lightest tones.")} end,
  reset = function() return "Reset", {tr("Restablece Matiz, Saturacion y Luz a sus valores base.", "Resets Hue, Saturation, and Light to defaults.")} end,
  lang  = function() return tr("Idioma (ES / EN)", "Language (ES / EN)"), {tr("Cambia entre Espanol e Ingles para todos los scripts de GoblinD.", "Switches between Spanish and English for all GoblinD scripts.")} end,
}

local function mainTooltipRect(hz, w)
  if hz == "get" then return zones.getBtn
  elseif hz == "auto" then return zones.autoBtn
  elseif hz == "gray" then return zones.grayBtn
  elseif hz == "pal" then return zones.palBtn
  elseif hz == "opt" then return zones.optBtn
  elseif hz == "fg" then return zones.fgPill
  elseif hz == "bg" then return zones.bgPill
  elseif hz == "swap" then return zones.swapBtn
  elseif hz == "shadeMode" then return zones.shadeMode
  elseif hz == "hueMode" then return zones.hueMode
  elseif hz == "bridgeMode" then return zones.bridgeMode
  elseif hz == "reset" then return zones.resetBtn
  elseif hz == "lang" then return zones.langBtn
  elseif hz and hz:sub(1, 4) == "msl:" then
    local sk = hz:sub(5)
    for _, sl in ipairs(zones.sliders or {}) do
      if sl.key == sk then return Rectangle(4, sl.ry, w - 8, 14) end
    end
  end
  return nil
end

function F.onPaint(ev)
  local gc = ev.context
  local w, h = gc.width, gc.height
  if not chromeW and dlg then
    local ok, b = pcall(function() return dlg.bounds end)
    if ok and b and w > 0 and h > 0 then
      chromeW = math.max(0, b.width - w)
      chromeH = math.max(0, b.height - h)
    end
  end

  F.ensureLayout(w, h)
  local palMap = F.paletteLookup()

  gc.color = PAL.surface
  gc:fillRect(Rectangle(0, 0, w, h))

  -- 1. Barra superior limpia de opciones
  gc.color = PAL.bar
  gc:fillRect(Rectangle(0, 0, w, 22))
  drawBtn(gc, zones.getBtn, "Get", false, state.hoverZone == "get")
  drawBtn(gc, zones.autoBtn, "Auto", state.autoPick, state.hoverZone == "auto")
  drawBtn(gc, zones.grayBtn, tr("Gris", "Gray"), state.grayPreview, state.hoverZone == "gray")
  drawBtn(gc, zones.palBtn, tr("Paleta", "Palette"), palDlg ~= nil, state.hoverZone == "pal", PAL.bridgeOn)

  -- 1b. Fila protagonica dedicada: Color Principal y Color Secundario
  drawHeroColorCard(gc, zones.fgPill, tr("Principal", "Primary"),   state.baseFg, state.activeSlot == 1, state.hoverZone == "fg")
  drawBtn(gc, zones.swapBtn, "<>", false, state.hoverZone == "swap")
  drawHeroColorCard(gc, zones.bgPill, tr("Secundario", "Secondary"), state.baseBg, state.activeSlot == 2, state.hoverZone == "bg")

  local optRect = zones.optBtn
  gc.color = state.showSettings and PAL.active or (state.hoverZone == "opt" and PAL.hover or PAL.button)
  gc:fillRect(optRect)
  gc.color = PAL.line
  gc:strokeRect(optRect)
  local optLbl = tr("Ajustes", "Settings")
  local osz = gc:measureText(optLbl)
  gc.color = PAL.text
  gc:fillText(optLbl, optRect.x + 3, 3 + math.floor((16 - osz.height) / 2))
  drawArrow(gc, optRect.x + optRect.width - 7, 11, state.showSettings)

  if state.hoverInfo and zones.palBtn.x - zones.infoX >= 40 then
    local hsz = gc:measureText(state.hoverInfo)
    gc.color = PAL.dim
    gc:fillText(state.hoverInfo, zones.infoX, 3 + math.floor((16 - hsz.height) / 2))
  end

  -- 2. Historial + Pines
  gc.color = PAL.dim
  gc:fillText("Hist", zones.chipsLabelX, zones.chipsY + 2)
  for _, ch in ipairs(zones.chips) do
    gc.color = state.grayPreview and C.toGray(ch.color) or ch.color
    gc:fillRect(ch.rect)
    local isHov = (state.hoverZone == ("chip:" .. ch.index))
    gc.color = isHov and PAL.text or PAL.line
    gc:strokeRect(ch.rect)
    if ch.pinned then
      gc.color = PAL.pinGold
      gc:fillRect(Rectangle(ch.rect.x + 1, ch.rect.y + 1, 3, 3))
    end
  end

  -- 3. Las 4 rampas
  local modeLabels = {
    shadeMode=modeLabel(state.shadeMode),
    hueMode=modeLabel(state.hueMode),
    bridgeMode=modeLabel(state.bridgeMode),
  }
  for _, row in ipairs(zones.rows) do
    local lsz = gc:measureText(row.label)
    gc.color = PAL.dim
    gc:fillText(row.label, 4, row.y + math.floor((row.rowH - lsz.height) / 2))
    if row.modeKey and row.modeRect then
      drawBtn(gc, row.modeRect, modeLabels[row.modeKey], false, state.hoverZone == row.modeKey)
    end
    local hoveredSw = nil
    for _, sw in ipairs(row.swatches) do
      local col = sw.color
      gc.color = state.grayPreview and C.toGray(col) or col
      gc:fillRect(sw.rect)
      if state.hoverZone == (sw.rowId .. ":" .. sw.index) then hoveredSw = sw end
      local bright = C.luma(col) > 140
      if sw.isAnchor then
        gc.color = bright and PAL.markDark or PAL.markLight
        local mx = sw.rect.x + math.floor(SWATCH_W / 2)
        gc:fillRect(Rectangle(mx - 1, sw.rect.y + 1, 3, 2))
      end
      if palMap[C.rgbKey(col)] then
        gc.color = bright and PAL.markDark or PAL.markLight
        gc:fillRect(Rectangle(sw.rect.x + SWATCH_W - 3, sw.rect.y + SWATCH_H - 3, 2, 2))
      end
    end
    gc.color = PAL.line
    gc:strokeRect(row.stripBorderRect)
    if hoveredSw then
      gc.color = PAL.text
      gc:strokeRect(hoveredSw.rect)
    end
    drawBtn(gc, row.plusRect, "+", false, state.hoverZone == ("plus:" .. row.id))
  end

  -- 4. Caja de Ajustes
  if state.showSettings and zones.settingsBox then
    gc.color = PAL.bar
    gc:fillRect(zones.settingsBox)
    gc.color = PAL.line
    gc:strokeRect(zones.settingsBox)
    if zones.resetBtn then
      drawBtn(gc, zones.resetBtn, "Reset", false, state.hoverZone == "reset")
    end
    if zones.langBtn then
      drawBtn(gc, zones.langBtn, tr("Idioma: ES", "Lang: EN"), false, state.hoverZone == "lang")
    end
    if zones.creditY then
      local cred = tr("por GoblinD", "by GoblinD")
      local csz = gc:measureText(cred)
      gc.color = Color{r=126, g=130, b=138, a=255}
      gc:fillText(cred, zones.settingsBox.x + zones.settingsBox.width - csz.width - 5,
        zones.creditY + math.floor((14 - csz.height) / 2))
    end
  end

  -- 5. Barras deslizables
  for _, sl in ipairs(zones.sliders) do
    local val = getSliderValue(sl.key)
    local lsz = gc:measureText(sl.label)
    gc.color = PAL.dim
    gc:fillText(sl.label, 6, sl.ry + math.floor((14 - lsz.height) / 2))

    gc.color = PAL.surface
    gc:fillRect(sl.barRect)
    local t = clamp((val - sl.min) / math.max(1, sl.max - sl.min), 0, 1)
    local fillW = round((sl.barRect.width - 2) * t)
    if fillW > 0 then
      local draggingThis = sliderDrag and sliderDrag.key == sl.key
      gc.color = draggingThis and PAL.active or PAL.button
      gc:fillRect(Rectangle(sl.barRect.x + 1, sl.barRect.y + 1, fillW, sl.barRect.height - 2))
    end
    gc.color = PAL.line
    gc:strokeRect(sl.barRect)

    local isEditing = editState and editState.key == sl.key
    gc.color = PAL.input
    gc:fillRect(sl.boxRect)
    gc.color = isEditing and PAL.active or PAL.line
    gc:strokeRect(sl.boxRect)
    local txt = isEditing and (editState.buf .. "|") or tostring(val)
    local tsz = gc:measureText(txt)
    gc.color = PAL.text
    gc:fillText(txt, sl.boxRect.x + math.max(2, math.floor((sl.boxRect.width - tsz.width) / 2)),
      sl.ry + math.floor((14 - tsz.height) / 2))
  end

  -- 6. Cuadro flotante informativo con retardo en Rampas de Color
  if mainTooltipVisible and state.hoverZone and not sliderDrag then
    local fn = MAIN_TOOLTIPS[state.hoverZone]
    if fn then
      local title, lines = fn()
      drawFloatingTooltip(gc, w, h, mainTooltipRect(state.hoverZone, w), title, lines)
    end
  end
end

local function sliderValFromX(sl, mx)
  local t = clamp((mx - sl.barRect.x) / math.max(1, sl.barRect.width), 0, 1)
  return round(sl.min + t * (sl.max - sl.min))
end

function F.applyNewBase(col, targetSlot)
  local rgb = C.toRgb(col)
  F.pushHistory(rgb)
  if targetSlot == 2 then
    state.baseBg = rgb
    F.setAppColor(true, rgb)
  else
    state.baseFg = rgb
    F.setAppColor(false, rgb)
  end
  boundsDirty = 2
  F.rebuild(false)
end

function F.onMouseDown(ev)
  mainTooltipVisible = false
  mainTooltipWait = 0
  if editState then
    local keep = false
    for _, sl in ipairs(zones.sliders or {}) do
      if sl.key == editState.key and contains(ev.x, ev.y, sl.boxRect) then keep = true; break end
    end
    if not keep then F.commitEdit() end
  end

  if contains(ev.x, ev.y, zones.fgPill) then
    if ev.button == MouseButton.RIGHT then
      state.baseFg = C.toRgb(app.fgColor)
      F.pushHistory(state.baseFg)
    else
      state.activeSlot = 1
    end
    boundsDirty = 2
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.bgPill) then
    if ev.button == MouseButton.RIGHT then
      state.baseBg = C.toRgb(app.bgColor)
      F.pushHistory(state.baseBg)
    else
      state.activeSlot = 2
    end
    boundsDirty = 2
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.swapBtn) then
    state.baseFg, state.baseBg = state.baseBg, state.baseFg
    F.setAppColor(false, state.baseFg)
    F.setAppColor(true, state.baseBg)
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.getBtn) then
    state.baseFg = C.toRgb(app.fgColor)
    state.baseBg = C.toRgb(app.bgColor)
    F.pushHistory(state.baseBg)
    F.pushHistory(state.baseFg)
    boundsDirty = 2
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.autoBtn) then
    state.autoPick = not state.autoPick
    boundsDirty = 2
    F.repaint()
    return
  elseif contains(ev.x, ev.y, zones.grayBtn) then
    state.grayPreview = not state.grayPreview
    F.repaint()
    return
  elseif contains(ev.x, ev.y, zones.palBtn) then
    P.toggleWindow()
    return
  elseif contains(ev.x, ev.y, zones.optBtn) then
    state.showSettings = not state.showSettings
    layoutKey = nil
    boundsDirty = 2
    F.enforceLockedWindowSize()
    F.repaint()
    return
  elseif contains(ev.x, ev.y, zones.shadeMode) then
    state.shadeMode = (state.shadeMode == "Sol") and "Arco" or "Sol"
    boundsDirty = 2
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.hueMode) then
    state.hueMode = (state.hueMode == "Paso") and "Armon" or "Paso"
    boundsDirty = 2
    F.rebuild(false)
    return
  elseif contains(ev.x, ev.y, zones.bridgeMode) then
    if state.bridgeMode == "Suave" then state.bridgeMode = "RGB"
    elseif state.bridgeMode == "RGB" then state.bridgeMode = "HSL"
    else state.bridgeMode = "Suave" end
    boundsDirty = 2
    F.rebuild(false)
    return
  end

  for _, ch in ipairs(zones.chips or {}) do
    if contains(ev.x, ev.y, ch.rect) then
      if ev.button == MouseButton.RIGHT then F.togglePin(ch.color)
      else F.applyNewBase(ch.color, state.activeSlot) end
      return
    end
  end

  for _, sw in ipairs(zones.swatches or {}) do
    if contains(ev.x, ev.y, sw.rect) then
      if ev.button == MouseButton.MIDDLE or ev.altKey then
        F.applyNewBase(sw.color, (ev.button == MouseButton.RIGHT) and 2 or state.activeSlot)
      elseif ev.button == MouseButton.RIGHT then
        F.setAppColor(true, sw.color)
      else
        F.setAppColor(false, sw.color)
      end
      return
    end
  end

  for _, pb in ipairs(zones.plusBtns or {}) do
    if contains(ev.x, ev.y, pb.rect) then
      F.addRampToPalette(pb.colors, ev.shiftKey == true)
      return
    end
  end

  if state.showSettings and contains(ev.x, ev.y, zones.resetBtn) then
    state.swatchCount = 7
    state.bridgeSteps = 4
    state.hueShift = 28
    state.satShift = 35
    state.lightShift = 62
    boundsDirty = 2
    F.rebuild(true)
    return
  elseif state.showSettings and zones.langBtn and contains(ev.x, ev.y, zones.langBtn) then
    LANG = writeSharedLang((LANG == "en") and "es" or "en")
    layoutKey = nil
    palLayoutKey = nil
    F.repaint()
    P.repaint()
    return
  end

  for _, sl in ipairs(zones.sliders or {}) do
    if contains(ev.x, ev.y, sl.barRect) then
      sliderDrag = sl
      setSliderValue(sl.key, sliderValFromX(sl, ev.x))
      boundsDirty = 2
      F.rebuild(true)
      return
    elseif contains(ev.x, ev.y, sl.boxRect) then
      editState = {
        key=sl.key, buf=tostring(getSliderValue(sl.key)), replace=true,
        min=sl.min, max=sl.max,
        apply=function(v) setSliderValue(sl.key, v) end,
      }
      F.repaint()
      return
    end
  end
end

function F.onMouseMove(ev)
  if sliderDrag then
    local nextVal = sliderValFromX(sliderDrag, ev.x)
    if nextVal ~= getSliderValue(sliderDrag.key) then
      setSliderValue(sliderDrag.key, nextVal)
      boundsDirty = 2
      F.rebuild(true)
    end
    return
  end

  local hz, hinfo = nil, nil
  if contains(ev.x, ev.y, zones.fgPill) then hz = "fg"; hinfo = C.hex(state.baseFg)
  elseif contains(ev.x, ev.y, zones.bgPill) then hz = "bg"; hinfo = C.hex(state.baseBg)
  elseif contains(ev.x, ev.y, zones.swapBtn) then hz = "swap"
  elseif contains(ev.x, ev.y, zones.getBtn) then hz = "get"
  elseif contains(ev.x, ev.y, zones.autoBtn) then hz = "auto"
  elseif contains(ev.x, ev.y, zones.grayBtn) then hz = "gray"
  elseif contains(ev.x, ev.y, zones.palBtn) then hz = "pal"
  elseif contains(ev.x, ev.y, zones.optBtn) then hz = "opt"
  elseif contains(ev.x, ev.y, zones.shadeMode) then hz = "shadeMode"
  elseif contains(ev.x, ev.y, zones.hueMode) then hz = "hueMode"
  elseif contains(ev.x, ev.y, zones.bridgeMode) then hz = "bridgeMode"
  elseif state.showSettings and contains(ev.x, ev.y, zones.resetBtn) then hz = "reset"
  elseif state.showSettings and zones.langBtn and contains(ev.x, ev.y, zones.langBtn) then hz = "lang"
  end

  if not hz then
    for _, ch in ipairs(zones.chips or {}) do
      if contains(ev.x, ev.y, ch.rect) then
        hz = "chip:" .. ch.index
        hinfo = C.hex(ch.color)
        break
      end
    end
  end
  if not hz then
    for _, sw in ipairs(zones.swatches or {}) do
      if contains(ev.x, ev.y, sw.rect) then
        hz = sw.rowId .. ":" .. sw.index
        hinfo = C.hex(sw.color)
        break
      end
    end
  end
  if not hz then
    for _, pb in ipairs(zones.plusBtns or {}) do
      if contains(ev.x, ev.y, pb.rect) then hz = "plus:" .. pb.id; break end
    end
  end
  if not hz then
    for _, sl in ipairs(zones.sliders or {}) do
      if ev.y >= sl.ry and ev.y < sl.ry + 15 and ev.x >= 4 and ev.x < sl.barRect.x then
        hz = "msl:" .. sl.key
        break
      end
    end
  end

  if hz ~= state.hoverZone or hinfo ~= state.hoverInfo then
    if hz ~= state.hoverZone then
      mainTooltipVisible = false
      mainTooltipWait = (hz and MAIN_TOOLTIPS[hz]) and 4 or 0
    end
    state.hoverZone = hz
    state.hoverInfo = hinfo
    F.repaint()
  end
end

function F.onMouseUp()
  if sliderDrag then
    sliderDrag = nil
    F.enforceLockedWindowSize()
  end
end

function F.onWheel(ev)
  local d = ev.deltaY or 0
  if d == 0 then return end
  local dir = (d < 0) and 1 or -1
  for _, sl in ipairs(zones.sliders or {}) do
    if contains(ev.x, ev.y, sl.barRect) or contains(ev.x, ev.y, sl.boxRect) then
      if editState then F.commitEdit() end
      local cur = getSliderValue(sl.key)
      local isCount = (sl.key == "bridgeSteps" or sl.key == "swatchCount")
      local step = isCount and 1 or (ev.shiftKey and 1 or 3)
      setSliderValue(sl.key, clamp(cur + dir * step, sl.min, sl.max))
      boundsDirty = 2
      F.rebuild(isCount)
      return
    end
  end
  if contains(ev.x, ev.y, zones.bridgeRowRect) then
    state.bridgeSteps = clamp(state.bridgeSteps + dir, 1, 14)
    boundsDirty = 2
    F.rebuild(true)
  end
end

function F.onKeyDown(ev)
  if not editState then return end
  local function tryLiveMainApply()
    local v = tonumber(editState.buf)
    if v and v >= editState.min and v <= editState.max then
      editState.apply(round(v))
      boundsDirty = 2
      F.rebuild(true)
    else
      F.repaint()
    end
  end
  if ev.code == "Enter" or ev.code == "NumpadEnter" then
    F.commitEdit()
  elseif ev.code == "Escape" then
    editState = nil
    F.repaint()
  elseif ev.code == "Backspace" then
    if editState.replace then editState.buf = "" else editState.buf = editState.buf:sub(1, -2) end
    editState.replace = false
    tryLiveMainApply()
  else
    local digit = ev.code and (ev.code:match("^Digit(%d)$") or ev.code:match("^Numpad(%d)$"))
    if not digit and type(ev.key) == "string" and ev.key:match("^%d$") then digit = ev.key end
    if digit then
      if editState.replace then
        editState.buf = digit
        editState.replace = false
      elseif #editState.buf < 3 then
        editState.buf = editState.buf .. digit
      end
      tryLiveMainApply()
    else
      return
    end
  end
  pcall(function() ev:stopPropagation() end)
end

function F.onFgChanged()
  if closing or internalColorSet or not state.autoPick then return end
  local nextFg = C.toRgb(app.fgColor)
  if not C.sameRgb(nextFg, state.baseFg) then
    state.baseFg = nextFg
    F.pushHistory(nextFg)
    boundsDirty = 2
    F.rebuild(false)
  end
end

function F.onBgChanged()
  if closing or internalColorSet or not state.autoPick then return end
  local nextBg = C.toRgb(app.bgColor)
  if not C.sameRgb(nextBg, state.baseBg) then
    state.baseBg = nextBg
    F.pushHistory(nextBg)
    boundsDirty = 2
    F.rebuild(false)
  end
end

function F.onSiteChanged()
  if closing then return end
  F.watchActiveSprite()
  F.repaint()
  P.repaint()
end

function F.finish()
  if closing then return end
  if editState then F.commitEdit() end
  if palEditState then P.commitEdit() end
  pcall(function()
    if palDlg and palDlg.bounds then savedPalPos = {x=palDlg.bounds.x, y=palDlg.bounds.y} end
  end)
  closing = true
  if palDlg then
    local pd = palDlg
    palDlg = nil
    pcall(function() pd:close() end)
  end
  if boundsTimer then pcall(function() boundsTimer:stop() end) end
  if fgListener then pcall(function() app.events:off(fgListener) end) end
  if bgListener then pcall(function() app.events:off(bgListener) end) end
  if siteListener then pcall(function() app.events:off(siteListener) end) end
  if spriteListener and watchedSprite then
    pcall(function() watchedSprite.events:off(spriteListener) end)
  end
  spriteListener, watchedSprite = nil, nil
  F.savePrefs()
end

math.randomseed(os.time())
F.watchActiveSprite()

dlg = Dialog{
  title=tr("Rampas de Color", "Color Ramps"),
  onclose=function()
    F.finish()
    if _G.__RAMPAS_COLOR_DLG == dlg then
      _G.__RAMPAS_COLOR_DLG = nil
      _G.__RAMPAS_COLOR_SAVE = nil
    end
    dlg = nil
  end,
}

dlg:canvas{
  id="studio",
  width=MIN_HEADER_W,
  height=MIN_COMPACT_H,
  hexpand=true, vexpand=true, focus=true,
  onpaint=F.onPaint,
  onmousedown=F.onMouseDown,
  onmousemove=F.onMouseMove,
  onmouseup=F.onMouseUp,
  onwheel=F.onWheel,
  onkeydown=F.onKeyDown,
  onmouseleave=function()
    sliderDrag = nil
    mainTooltipVisible = false
    mainTooltipWait = 0
    if state.hoverZone or state.hoverInfo then
      state.hoverZone, state.hoverInfo = nil, nil
      F.repaint()
    end
  end,
}

pcall(function() fgListener = app.events:on("fgcolorchange", F.onFgChanged) end)
pcall(function() bgListener = app.events:on("bgcolorchange", F.onBgChanged) end)
pcall(function() siteListener = app.events:on("sitechange", F.onSiteChanged) end)

_G.__RAMPAS_COLOR_DLG = dlg
_G.__RAMPAS_COLOR_SAVE = function() F.finish() end

dlg:show{wait=false, autoscrollbars=false}
pcall(function()
  local b = dlg.bounds
  if b then
    chromeW = math.max(0, b.width - MIN_HEADER_W)
    chromeH = math.max(0, b.height - MIN_COMPACT_H)
    local reqW, reqH = F.requiredContentSize()
    local x = savedPos and savedPos.x or b.x
    local y = savedPos and savedPos.y or b.y
    savedPos = {x=x, y=y}
    dlg.bounds = Rectangle(x, y, reqW + chromeW, reqH + chromeH)
    pcall(fitSavedWindow,dlg,recoverWindow)
  end
end)

boundsTimer = Timer{
  interval=0.2,
  ontick=function()
    if closing or not dlg then return end
    pcall(function()
      local b = dlg.bounds
      if b then
        if not savedPos or b.x ~= savedPos.x or b.y ~= savedPos.y then
          savedPos = {x=b.x, y=b.y}
          boundsDirty = 2
        end
        if chromeW and chromeH and not sliderDrag then
          local reqW, reqH = F.requiredContentSize()
          local tw, th = reqW + chromeW, reqH + chromeH
          if b.width ~= tw or b.height ~= th then
            dlg.bounds = Rectangle(b.x, b.y, tw, th)
          end
        end
      end
      if palDlg and palChromeW and palChromeH and not palSliderDrag then
        local pb = palDlg.bounds
        if pb then
          if not savedPalPos or pb.x ~= savedPalPos.x or pb.y ~= savedPalPos.y then
            savedPalPos = {x=pb.x, y=pb.y}
            boundsDirty = 2
          end
          local pw, ph = P.requiredSize()
          local ptw, pth = pw + palChromeW, ph + palChromeH
          if pb.width ~= ptw or pb.height ~= pth then
            palDlg.bounds = Rectangle(pb.x, pb.y, ptw, pth)
          end
        end
      end
    end)
    if not closing and dlg and state.hoverZone and not mainTooltipVisible and mainTooltipWait > 0 and not sliderDrag then
      mainTooltipWait = mainTooltipWait - 1
      if mainTooltipWait == 0 then
        mainTooltipVisible = true
        F.repaint()
      end
    end
    if palDlg and palHoverZone and not palTooltipVisible and palTooltipWait > 0 and not palSliderDrag then
      palTooltipWait = palTooltipWait - 1
      if palTooltipWait == 0 then
        palTooltipVisible = true
        P.repaint()
      end
    end
    if boundsDirty > 0 then
      boundsDirty = boundsDirty - 1
      if boundsDirty == 0 then F.savePrefs() end
    end
  end,
}
boundsTimer:start()
