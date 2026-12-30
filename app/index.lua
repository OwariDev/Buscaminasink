-- Buscaminas / Minesweeper para InkApp (Xteink X4 Pro, 480x800)
-- v0.3.0. Tercera app de Romo y Yeudiel, tras Damas y Ajedrez
-- y Timbiriche. Identidad propia y mas simple: placa de campo
-- remachada, casillas tapadas con bisel de trama y numeros con
-- un tono/trama distinto cada uno (puntos con densidad, rayado,
-- cruzada, solido) porque la pantalla es blanco y negro.
-- Especificacion de Yeudiel (2026-12-30):
--  * Contador de minas tipo Windows: baja con cada bandera y
--    puede pasar de cero si pones de mas.
--  * Carita expresiva: preocupada normal, feliz un momento al
--    destapar seguro (y al ganar), calavera con ojos en X al
--    perder. Tocar la carita reinicia, como Windows.
--  * Un solo menu de 3 dificultades con nombre (Pradera,
--    Colina, Volcan), seleccion en dos toques con descripcion,
--    tamano de tablero sorteado en cada partida.
--  * Tope de numero segun dificultad: en Pradera ninguna
--    casilla pasa de 3 minas vecinas (nunca un 5), Colina
--    hasta 5, Volcan sin tope. Primer toque siempre seguro
--    y con apertura (sin minas en la casilla ni vecinas).
--  * Tableros resolubles con logica sin adivinar cuando se
--    puede: se generan candidatos y un solver basico los
--    verifica, con intentos y tiempo acotados; si ninguno
--    pasa, se acepta el que mas se acerco. Nunca bloquea.
--  * Modo bandera con boton y toque largo; destape en
--    cascada; tocar un numero con sus banderas puestas
--    destapa el resto (chord).
--  * Al ganar, Continuar sube de dificultad automaticamente
--    (en la maxima, tablero nuevo de la maxima).
--  * Temporizador y estadisticas persistentes por dificultad.
-- v0.2.0 (retroalimentacion en hardware de Yeudiel): botones
-- mas abajo y pequenos para dar mas campo al tablero, sin
-- texto de estado ni mensajes de animo en partida, simbolo de
-- mina junto al contador, boton de modo segmentado con pala y
-- bandera etiquetados, Pradera mas chica (6x5 a 8x9) y modo
-- oscuro manual con paleta disenada.
-- v0.3.0 (retroalimentacion en hardware): calavera sin nariz,
-- tableros rectangulares verticales que llenan la caja del
-- campo, tramas de numeros con saltos mas marcados (del 1 al
-- 2 se parecian) y tema que sigue al modo oscuro del sistema
-- Xteink: se sondea ctx.device:display().dark (API 2.41, visto
-- en la app publica OPDS Browser) y ctx.screen/display.dark;
-- si el sistema invierte la pantalla, la app dibuja
-- pre-invertida para que el resultado sea su paleta disenada.
-- Sin senal (inkemu 2.33 no la expone) queda el ciclo manual
-- Auto/Claro/Oscuro/Sistema en el menu, persistente.
-- Bilingue ES/EN siguiendo ctx.i18n.locale con selector manual
-- guardado. Todo dibujado con codigo, sin imagenes salvo icono.
-- Lecciones de hardware aplicadas: coordenadas enteras,
-- primitivas <600 por frame (tablero primero), texto medido
-- con font:measure y draw_fit, refresco parcial en
-- selecciones, semilla con entropia real nunca correlacionada
-- con la posicion del toque.

local W, H = 480, 800

----------------------------------------------------------------------
-- Bilingue ES/EN: textos en espanol, tr() traduce al dibujar
----------------------------------------------------------------------
local lang = "es"
local EN = {
  ["Buscaminas"] = "Minesweeper",
  ["La placa está sembrada"] = "The plate is seeded",
  ["Pradera"] = "Meadow",
  ["Colina"] = "Hill",
  ["Volcán"] = "Volcano",
  ["Para calentar la mano"] = "To warm up your hand",
  ["El clásico, con respeto"] = "The classic, with respect",
  ["Minas por todas partes"] = "Mines everywhere",
  ["Tablero chico al azar, números hasta 3"] =
    "Small random board, numbers up to 3",
  ["Tablero mediano al azar, números hasta 5"] =
    "Medium random board, numbers up to 5",
  ["Tablero grande al azar, sin tope de número"] =
    "Large random board, no number cap",
  ["Toca un campo para ver qué hace"] = "Tap a field to see it",
  ["Primer toque siempre seguro"] = "First tap always safe",
  ["Tócalo otra vez para confirmar"] = "Tap it again to confirm",
  ["Salir"] = "Exit", ["Menu"] = "Menu",
  ["Reiniciar"] = "Restart", ["Continuar"] = "Continue",
  ["Reintentar"] = "Try again",
  ["Bandera"] = "Flag", ["Destapar"] = "Reveal",
  ["Toca una casilla para empezar"] = "Tap a cell to start",
  ["Sembrando minas..."] = "Seeding mines...",
  ["¡BOOM! Era una mina"] = "BOOM! That was a mine",
  ["¡CAMPO LIMPIO!"] = "FIELD CLEARED!",
  ["Continuar sube de dificultad"] =
    "Continue raises the difficulty",
  ["Ya estás en la máxima"] = "Already at the top",
  ["minas"] = "mines",
  ["Partidas"] = "Games", ["ganadas"] = "won",
  ["mejor"] = "best",
  ["Toque largo: bandera"] = "Long press: flag",
  ["Modo oscuro"] = "Dark mode",
  ["Tema: Auto"] = "Theme: Auto",
  ["Tema: Claro"] = "Theme: Light",
  ["Tema: Oscuro"] = "Theme: Dark",
  ["Tema: Sistema"] = "Theme: System",
}
local function tr(t)
  if lang == "en" and t then return EN[t] or t end
  return t
end
local function detect_lang(ctx)
  local saved = ctx.state and ctx.state.lang
  if saved == "es" or saved == "en" then lang = saved return end
  local loc = ctx.i18n and ctx.i18n.locale
  if type(loc) == "string" and loc:sub(1, 2) == "en" then
    lang = "en"
  else
    lang = "es"
  end
end
local function save_state(ctx)
  if ctx.save_state then pcall(function() ctx:save_state() end) end
end
local function set_lang(ctx, l)
  lang = l
  if ctx.state then ctx.state.lang = l save_state(ctx) end
  ctx:invalidate("full")
end

----------------------------------------------------------------------
-- Paleta claro/oscuro disenada (no inversion automatica):
-- PAPER es el fondo e INK el trazo; en oscuro se intercambian
-- los valores y cada elemento se dibuja con su rol, asi los
-- tonos de los numeros, la carita y la placa se leen igual.
----------------------------------------------------------------------
local dark = false          -- paleta de dibujo oscura (roles)
local theme_setting = "auto" -- auto | light | dark | sys
local system_dark = nil     -- true/false si hay senal, nil si no
local PAPER, INK = 0, 15
-- El modo oscuro del Xteink invierte el framebuffer de la app.
-- Si la app lo sabe, dibuja pre-invertida (paleta contraria a
-- la deseada) y tras la inversion del sistema se ve su paleta
-- disenada, no una inversion a lo loco. Senales conocidas:
-- ctx.device:display().dark (API 2.41, app publica OPDS
-- Browser), ctx.screen.dark y ctx.display.dark en sondas
-- anteriores. En inkemu 2.33 ninguna existe: devuelve nil.
local function detect_system_dark(ctx)
  local probes = {
    function() return ctx.device:display().dark end,
    function() return ctx.screen and ctx.screen.dark end,
    function() return ctx.display and ctx.display.dark end,
  }
  for _, probe in ipairs(probes) do
    local ok, v = pcall(probe)
    if ok and v ~= nil then return v and true or false end
  end
  return nil
end
local function apply_theme(ctx)
  local saved = ctx.state and ctx.state.theme
  if saved == "auto" or saved == "light" or saved == "dark"
     or saved == "sys" then
    theme_setting = saved
  else
    theme_setting = "auto"
  end
  system_dark = detect_system_dark(ctx)
  local want_dark, sys_dark
  if theme_setting == "dark" then
    want_dark = true
    sys_dark = system_dark or false
  elseif theme_setting == "light" then
    want_dark = false
    sys_dark = system_dark or false
  elseif theme_setting == "sys" then
    -- El usuario declara que el oscuro del sistema esta
    -- activo (sin senal de la API): se quiere oscuro disenado
    -- y el sistema invertira, asi que se dibuja en claro.
    want_dark = true
    sys_dark = true
  else -- auto: seguir al sistema si hay senal; sin senal, claro
    sys_dark = system_dark or false
    want_dark = sys_dark
  end
  -- Dibujar pre-invertido cuando el sistema va a invertir:
  -- paleta de dibujo = deseada XOR inversion del sistema.
  dark = want_dark ~= sys_dark
  if dark then PAPER, INK = 15, 0 else PAPER, INK = 0, 15 end
end
local THEME_CYCLE = {"auto", "light", "dark", "sys"}
local function cycle_theme(ctx)
  local nxt = "auto"
  for i, v in ipairs(THEME_CYCLE) do
    if v == theme_setting then
      nxt = THEME_CYCLE[i % #THEME_CYCLE + 1]
    end
  end
  if ctx.state then
    ctx.state.theme = nxt
    save_state(ctx)
  end
  apply_theme(ctx)
  ctx:invalidate("full")
end
local function theme_label()
  if theme_setting == "light" then return "Tema: Claro" end
  if theme_setting == "dark" then return "Tema: Oscuro" end
  if theme_setting == "sys" then return "Tema: Sistema" end
  return "Tema: Auto"
end

----------------------------------------------------------------------
-- Texto que cabe: medir con font:measure y bajar de tamano
----------------------------------------------------------------------
local FONT_ORDER = {"large", "medium", "small"}
local function text_width(font, t)
  if font and font.measure then
    local ok, w = pcall(function() return font:measure(t) end)
    if ok and type(w) == "number" and w > 0 then return w end
  end
  return #t * 12
end
local function draw_fit(ctx, g, cx, y, t, level, max_w, opts)
  opts = opts or {}
  local start = (level == "large" and 1)
    or (level == "medium" and 2) or 3
  local chosen = 3
  for i = start, 3 do
    if text_width(ctx.fonts[FONT_ORDER[i]], t) * 1.08 <= max_w then
      chosen = i break
    end
  end
  g:text(cx, y + (chosen - start) * 3, t,
         {font = ctx.fonts[FONT_ORDER[chosen]], align = "center",
          bold = opts.bold, color = opts.color or INK})
end

----------------------------------------------------------------------
-- Entropia real para sembrar (leccion Timbiriche v0.3.5/0.3.6):
-- bytes del host, reloj y contador persistente. Nunca la
-- posicion de un toque.
----------------------------------------------------------------------
local function seed_rng(ctx)
  local ctr = 0
  if ctx.state then
    ctr = (tonumber(ctx.state.rng_ctr) or 0) + 1
    ctx.state.rng_ctr = ctr
    save_state(ctx)
  end
  local s = 987654
  local function mix(v)
    s = (s * 31 + (math.floor(v or 0) % 100003)) % 16777259
  end
  mix(ctr * 104729 + 7)
  pcall(function()
    local b = ctx.random:bytes(4)
    for i = 1, #b do mix(string.byte(b, i) * 257 + i * 13) end
  end)
  pcall(function()
    mix(ctx.clock:now().epoch_sec % 100003)
    mix(ctx.clock:millis() % 100003)
  end)
  math.randomseed(s)
  for _ = 1, 3 do math.random() end
end
local function now_ms(ctx)
  local v = nil
  pcall(function() v = ctx.clock:millis() end)
  return v
end

----------------------------------------------------------------------
-- Dificultades: un solo menu, 3 campos con nombre, tamano y
-- minas sorteados por partida, tope de numero por dificultad.
----------------------------------------------------------------------
local DIFFS = {
  {name = "Pradera", sub = "Para calentar la mano",
   desc = "Tablero chico al azar, números hasta 3",
   -- rectangular vertical (mas filas que columnas) para
   -- llenar la caja 432x596; celdas 35-77, minas ~12%
   sizes = {{5, 7}, {5, 8}, {5, 9}, {6, 8}, {6, 9},
            {6, 10}, {7, 10}, {7, 11}},
   mmin = 4, mmax = 9, cap = 3, tries = 30},
  {name = "Colina", sub = "El clásico, con respeto",
   desc = "Tablero mediano al azar, números hasta 5",
   cmin = 9, cmax = 10, rmin = 13, rmax = 14,
   mmin = 20, mmax = 26, cap = 5, tries = 20},
  {name = "Volcán", sub = "Minas por todas partes",
   desc = "Tablero grande al azar, sin tope de número",
   cmin = 10, cmax = 11, rmin = 14, rmax = 15,
   mmin = 30, mmax = 36, cap = 8, tries = 30},
}

local screen = "menu"     -- menu | game
local difficulty = 1
local sel = nil           -- opcion seleccionada (dos toques)
local S = nil             -- estado de la partida
local flag_mode = false
local face = "worried"    -- worried | happy | dead
local face_token = 0
local msg = nil
local back_consumed = false
local last_long = {r = -1, c = -1, t = 0}

local function idx(r, c) return (r - 1) * S.cols + c end
local function inside(r, c)
  return r >= 1 and r <= S.rows and c >= 1 and c <= S.cols
end
local function neighbors(r, c, fn)
  for dr = -1, 1 do for dc = -1, 1 do
    if not (dr == 0 and dc == 0) and inside(r + dr, c + dc) then
      fn(r + dr, c + dc)
    end
  end end
end

----------------------------------------------------------------------
-- Estadisticas persistentes (claves escalares en ctx.state)
----------------------------------------------------------------------
local function stat_get(ctx, key)
  if ctx.state then return tonumber(ctx.state[key]) or 0 end
  return 0
end
local function stat_set(ctx, key, v)
  if ctx.state then ctx.state[key] = v end
end

----------------------------------------------------------------------
-- Generacion de tablero: primer toque seguro con apertura,
-- tope de numero por dificultad y verificacion sin-adivinar
-- acotada (intentos + presupuesto de tiempo).
----------------------------------------------------------------------
local function shuffle(t)
  for i = #t, 2, -1 do
    local j = math.random(i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

-- Coloca minas al azar respetando el tope: ninguna casilla
-- puede superar `cap` minas vecinas. Devuelve set de minas
-- (indice -> true) y cuantas entraron.
local function place_mines(cols, rows, want, cap, safe)
  local cand = {}
  for r = 1, rows do for c = 1, cols do
    local i = (r - 1) * cols + c
    if not safe[i] then cand[#cand + 1] = i end
  end end
  for _ = 1, 24 do
    shuffle(cand)
    local mines, cnt = {}, {}
    for i = 1, cols * rows do cnt[i] = 0 end
    local placed = 0
    for _, i in ipairs(cand) do
      if placed >= want then break end
      local r = math.floor((i - 1) / cols) + 1
      local c = (i - 1) % cols + 1
      local ok = true
      for dr = -1, 1 do for dc = -1, 1 do
        local rr, cc = r + dr, c + dc
        if rr >= 1 and rr <= rows and cc >= 1 and cc <= cols then
          if cnt[(rr - 1) * cols + cc] + 1 > cap then
            ok = false break
          end
        end
      end if not ok then break end end
      if ok then
        mines[i] = true placed = placed + 1
        for dr = -1, 1 do for dc = -1, 1 do
          local rr, cc = r + dr, c + dc
          if rr >= 1 and rr <= rows and cc >= 1 and cc <= cols then
            local j = (rr - 1) * cols + cc
            cnt[j] = cnt[j] + 1
          end
        end end
      end
    end
    if placed >= want then return mines, placed, cnt end
  end
  return nil, 0, nil
end

-- Solver logico basico: desde la apertura inicial aplica
-- "si faltan tantas minas como casillas, todas son minas" y
-- "si ya estan las minas, el resto es seguro", en cascada,
-- mas la restriccion global de minas restantes. Devuelve
-- cuantas casillas seguras logro destapar de total_seguras.
local function solver_progress(cols, rows, mines, cnt, sr, sc)
  local total = cols * rows
  local mine_n = 0
  for _ in pairs(mines) do mine_n = mine_n + 1 end
  local rev, known = {}, {}
  local function reveal(r, c)
    local stack = {{r, c}}
    while #stack > 0 do
      local cur = table.remove(stack)
      local i = (cur[1] - 1) * cols + cur[2]
      if not rev[i] and not mines[i] then
        rev[i] = true
        if cnt[i] == 0 then
          for dr = -1, 1 do for dc = -1, 1 do
            local rr, cc = cur[1] + dr, cur[2] + dc
            if rr >= 1 and rr <= rows and cc >= 1 and cc <= cols
               and not rev[(rr - 1) * cols + cc] then
              stack[#stack + 1] = {rr, cc}
            end
          end end
        end
      end
    end
  end
  reveal(sr, sc)
  local changed = true
  local guard = 0
  while changed and guard < 60 do
    changed = false guard = guard + 1
    -- restriccion global
    local unknown, known_n = {}, 0
    for i = 1, total do
      if known[i] then known_n = known_n + 1
      elseif not rev[i] then unknown[#unknown + 1] = i end
    end
    local rem = mine_n - known_n
    if rem == 0 and #unknown > 0 then
      for _, i in ipairs(unknown) do
        reveal(math.floor((i - 1) / cols) + 1, (i - 1) % cols + 1)
      end
      changed = true
    elseif rem == #unknown and #unknown > 0 then
      for _, i in ipairs(unknown) do known[i] = true end
      changed = true
    end
    for r = 1, rows do for c = 1, cols do
      local i = (r - 1) * cols + c
      if rev[i] and cnt[i] > 0 then
        local unk, kn = {}, 0
        for dr = -1, 1 do for dc = -1, 1 do
          local rr, cc = r + dr, c + dc
          if rr >= 1 and rr <= rows and cc >= 1 and cc <= cols
             and not (dr == 0 and dc == 0) then
            local j = (rr - 1) * cols + cc
            if known[j] then kn = kn + 1
            elseif not rev[j] then unk[#unk + 1] = j end
          end
        end end
        local need = cnt[i] - kn
        if #unk > 0 and need == 0 then
          for _, j in ipairs(unk) do
            reveal(math.floor((j - 1) / cols) + 1,
                   (j - 1) % cols + 1)
          end
          changed = true
        elseif #unk > 0 and need == #unk then
          for _, j in ipairs(unk) do
            if not known[j] then known[j] = true changed = true end
          end
        end
      end
    end end
  end
  local got = 0
  for i = 1, total do if rev[i] then got = got + 1 end end
  return got, total - mine_n
end

local function generate(ctx, sr, sc)
  local d = DIFFS[difficulty]
  local safe = {}
  for dr = -1, 1 do for dc = -1, 1 do
    local r, c = sr + dr, sc + dc
    if inside(r, c) then safe[idx(r, c)] = true end
  end end
  local t0 = now_ms(ctx)
  local best = nil
  for attempt = 1, d.tries do
    local mines, placed, cnt = place_mines(
      S.cols, S.rows, S.mines_want, d.cap, safe)
    if mines then
      local got, need = solver_progress(
        S.cols, S.rows, mines, cnt, sr, sc)
      local cand = {mines = mines, placed = placed, cnt = cnt,
                    got = got, need = need, attempt = attempt}
      if got >= need then
        cand.solved = true
        return cand
      end
      if not best or got > best.got then best = cand end
    end
    local t = now_ms(ctx)
    if t and t0 and t - t0 > 300 then break end
  end
  if best then best.solved = false return best end
  -- Respaldo extremo: sin tope ni solver, solo primer toque
  -- seguro (no deberia pasar con estas densidades).
  local mines, placed, cnt = place_mines(
    S.cols, S.rows, S.mines_want, 8, safe)
  return {mines = mines or {}, placed = placed or 0,
          cnt = cnt or {}, got = 0, need = 0,
          attempt = 0, solved = false}
end

----------------------------------------------------------------------
-- Partida
----------------------------------------------------------------------
local function start_game(ctx)
  seed_rng(ctx)
  local d = DIFFS[difficulty]
  local cols, rows
  if d.sizes then
    local sz = d.sizes[math.random(#d.sizes)]
    cols, rows = sz[1], sz[2]
  else
    cols = math.random(d.cmin, d.cmax)
    rows = math.random(d.rmin, d.rmax)
  end
  local mines_want
  if d.sizes then
    mines_want = math.max(d.mmin, math.min(d.mmax,
      math.floor(cols * rows * 0.12 + 0.5)))
  else
    mines_want = math.random(d.mmin, d.mmax)
  end
  S = {
    cols = cols,
    rows = rows,
    mines_want = mines_want,
    mines = nil, cnt = nil, placed = 0,
    rev = {}, flag = {}, flags = 0, revealed = 0,
    started = false, over = false, won = false,
    boom = nil, t_start = nil, elapsed = 0,
    solved = nil, attempts = 0, maxnum = 0,
  }
  flag_mode = false
  face = "worried"
  face_token = face_token + 1
  msg = nil
  screen = "game"
  ctx:invalidate("full")
end

local function set_face(ctx, f, hold_ms)
  face = f
  face_token = face_token + 1
  if hold_ms then
    local token = face_token
    ctx:after(hold_ms, function()
      if face_token == token and S and not S.over then
        face = "worried"
        ctx:invalidate()
      end
    end)
  end
end

local function timer_tick(ctx)
  if not S or S.over or not S.started then return end
  local t = now_ms(ctx)
  if t and S.t_start then
    S.elapsed = math.floor((t - S.t_start) / 1000)
  end
  ctx:invalidate()
  ctx:after(1000, function() timer_tick(ctx) end)
end

local function reveal_cell(r, c)
  local stack = {{r, c}}
  local opened = 0
  while #stack > 0 do
    local cur = table.remove(stack)
    local i = idx(cur[1], cur[2])
    if not S.rev[i] and not S.flag[i] and not S.mines[i] then
      S.rev[i] = true
      S.revealed = S.revealed + 1
      opened = opened + 1
      if S.cnt[i] == 0 then
        neighbors(cur[1], cur[2], function(rr, cc)
          if not S.rev[idx(rr, cc)] then
            stack[#stack + 1] = {rr, cc}
          end
        end)
      end
    end
  end
  return opened
end

local function finish(ctx, won)
  S.over = true
  S.won = won
  local t = now_ms(ctx)
  if t and S.t_start then
    S.elapsed = math.floor((t - S.t_start) / 1000)
  end
  if won then
    set_face(ctx, "happy")
    msg = "¡CAMPO LIMPIO!"
    stat_set(ctx, "st_w" .. difficulty,
             stat_get(ctx, "st_w" .. difficulty) + 1)
    local best = stat_get(ctx, "st_b" .. difficulty)
    if best == 0 or S.elapsed < best then
      stat_set(ctx, "st_b" .. difficulty, S.elapsed)
    end
  else
    set_face(ctx, "dead")
    msg = "¡BOOM! Era una mina"
  end
  save_state(ctx)
  ctx:invalidate("full")
end

local function check_win(ctx)
  if S.revealed >= S.cols * S.rows - S.placed then
    -- Como Windows: las minas restantes se marcan solas
    for i in pairs(S.mines) do
      if not S.flag[i] then
        S.flag[i] = true S.flags = S.flags + 1
      end
    end
    finish(ctx, true)
    return true
  end
  return false
end

local function tap_reveal(ctx, r, c)
  local i = idx(r, c)
  if S.flag[i] then return end
  if not S.started then
    local gen = generate(ctx, r, c)
    S.mines, S.cnt, S.placed = gen.mines, gen.cnt, gen.placed
    S.solved, S.attempts = gen.solved, gen.attempt
    S.maxnum = 0
    for j = 1, S.cols * S.rows do
      if not S.mines[j] and (S.cnt[j] or 0) > S.maxnum then
        S.maxnum = S.cnt[j]
      end
    end
    S.started = true
    S.t_start = now_ms(ctx)
    stat_set(ctx, "st_p" .. difficulty,
             stat_get(ctx, "st_p" .. difficulty) + 1)
    save_state(ctx)
    ctx:after(1000, function() timer_tick(ctx) end)
  end
  if S.rev[i] then
    -- Chord: numero con sus banderas puestas destapa el resto
    if S.cnt[i] > 0 then
      local flags = 0
      neighbors(r, c, function(rr, cc)
        if S.flag[idx(rr, cc)] then flags = flags + 1 end
      end)
      if flags == S.cnt[i] then
        local boom = nil
        neighbors(r, c, function(rr, cc)
          local j = idx(rr, cc)
          if not S.rev[j] and not S.flag[j] then
            if S.mines[j] then boom = {rr, cc}
            else reveal_cell(rr, cc) end
          end
        end)
        if boom then
          S.boom = idx(boom[1], boom[2])
          finish(ctx, false)
          return
        end
        if check_win(ctx) then return end
        set_face(ctx, "happy", 900)
        ctx:invalidate()
      end
    end
    return
  end
  if S.mines[i] then
    S.boom = i
    finish(ctx, false)
    return
  end
  reveal_cell(r, c)
  if check_win(ctx) then return end
  set_face(ctx, "happy", 900)
  ctx:invalidate()
end

local function tap_flag(ctx, r, c)
  local i = idx(r, c)
  if S.rev[i] then return end
  if S.flag[i] then
    S.flag[i] = nil S.flags = S.flags - 1
  else
    S.flag[i] = true S.flags = S.flags + 1
  end
  ctx:invalidate()
end

----------------------------------------------------------------------
-- Geometria compartida dibujo/toques
----------------------------------------------------------------------
local BTN = {x = 48, w = 384, h = 84}
local function slot_rect(i)
  return {x = BTN.x, y = 180 + (i - 1) * 102, w = BTN.w, h = BTN.h}
end
local DESC_RECT = {x = 48, y = 486, w = 384, h = 80}
local function lang_rect(i)
  return {x = 64 + (i - 1) * 88, y = 580, w = 80, h = 42}
end
local THEME_RECT = {x = 244, y = 580, w = 172, h = 42}
local EXIT_RECT = {x = 140, y = 668, w = 200, h = 56}
local FACE = {x = 240, y = 64, r = 32}
local GAME_BTN_Y, GAME_BTN_H = 724, 48
local function in_rect(ev, r)
  return ev.x >= r.x and ev.x <= r.x + r.w
     and ev.y >= r.y and ev.y <= r.y + r.h
end
-- Tablero en la caja 432x596 (y 112..708): sin textos de
-- estado y con botones mas abajo, el campo crece (v0.2.0).
-- Casilla ENTERA.
local BOARD_W, BOARD_H, BOARD_Y = 432, 596, 112
local function cell()
  return math.min(BOARD_W // S.cols, BOARD_H // S.rows)
end
local function bx() return (W - S.cols * cell()) // 2 end
local function by() return BOARD_Y + (BOARD_H - S.rows * cell()) // 2 end
local function cell_at(x, y)
  local cs, x0, y0 = cell(), bx(), by()
  local c = math.floor((x - x0) / cs) + 1
  local r = math.floor((y - y0) / cs) + 1
  if inside(r, c) then return r, c end
  return nil
end
-- Banner de fin de partida
local BANNER = {x = 64, y = 300, w = 352, h = 210}
local function banner_btn(i)
  return {x = BANNER.x + 24 + (i - 1) * 164, y = BANNER.y + 142,
          w = 140, h = 54}
end
-- Botones de partida: Menu | modo segmentado | Reiniciar
local MENU_BTN = {x = 28, y = GAME_BTN_Y, w = 104, h = GAME_BTN_H}
local MODE_BTN = {x = 144, y = GAME_BTN_Y, w = 192, h = GAME_BTN_H}
local RESTART_BTN = {x = 348, y = GAME_BTN_Y, w = 104,
                     h = GAME_BTN_H}

----------------------------------------------------------------------
-- Dibujo: placa de campo remachada, biseles y tramas
----------------------------------------------------------------------
local function plate(g)
  g:clear(PAPER)
  g:pattern(0, 0, W, H, {kind = "line", color = INK})
  g:rect(18, 18, 444, 764, {radius = 12, fill = true, color = PAPER})
  g:rect(18, 18, 444, 764, {radius = 12, line_width = 3, color = INK})
  g:rect(26, 26, 428, 748, {radius = 9, line_width = 1, color = INK})
  -- remaches en las esquinas
  for _, p in ipairs({{38, 38}, {442, 38}, {38, 762}, {442, 762}}) do
    g:circle(p[1], p[2], 6, {fill = true, color = PAPER})
    g:circle(p[1], p[2], 6, {line_width = 2, color = INK})
    g:circle(p[1], p[2], 2, {fill = true, color = INK})
  end
end

local function draw_mine(g, cx, cy, r)
  for k = 0, 3 do
    local a = k * math.pi / 4
    local dx = math.floor(math.cos(a) * r + 0.5)
    local dy = math.floor(math.sin(a) * r + 0.5)
    g:line(cx - dx, cy - dy, cx + dx, cy + dy, {line_width = 3, color = INK})
  end
  g:circle(cx, cy, math.max(3, r - 3), {fill = true, color = INK})
  g:circle(cx - 2, cy - 2, 2, {fill = true, color = PAPER})
end

local function draw_flag(g, cx, cy, s)
  g:line(cx - 2, cy - s, cx - 2, cy + s, {line_width = 3, color = INK})
  g:line(cx - 2, cy - s, cx + s, cy - s + math.floor(s * 0.7),
         {line_width = 3, color = INK})
  g:line(cx + s, cy - s + math.floor(s * 0.7), cx - 2,
         cy - s + math.floor(s * 1.4), {line_width = 3, color = INK})
  g:line(cx - s + 2, cy + s, cx + s - 4, cy + s, {line_width = 3, color = INK})
end

-- Carita expresiva dibujada con codigo: preocupada / feliz /
-- calavera con ojos en X
local function draw_face(g, cx, cy, r, state)
  g:circle(cx, cy, r, {fill = true, color = PAPER})
  g:circle(cx, cy, r, {line_width = 3, color = INK})
  local ex = math.floor(r * 0.38)
  local ey = cy - math.floor(r * 0.18)
  if state == "dead" then
    -- ojos en X
    for _, sgn in ipairs({-1, 1}) do
      local x = cx + sgn * ex
      local d = math.floor(r * 0.18)
      g:line(x - d, ey - d, x + d, ey + d, {line_width = 4, color = INK})
      g:line(x - d, ey + d, x + d, ey - d, {line_width = 4, color = INK})
    end
    -- sin nariz (se veia fea en hardware): solo ojos en X
    -- y dientes de calavera
    local my = cy + math.floor(r * 0.45)
    g:rect(cx - 14, my - 6, 28, 12, {line_width = 2, color = INK})
    for k = -1, 1 do
      g:line(cx + k * 9, my - 6, cx + k * 9, my + 6,
             {line_width = 2, color = INK})
    end
  elseif state == "happy" then
    -- ojos cerrados felices (arcos) y sonrisa
    for _, sgn in ipairs({-1, 1}) do
      local x = cx + sgn * ex
      g:line(x - 8, ey + 3, x - 3, ey - 4, {line_width = 4, color = INK})
      g:line(x - 3, ey - 4, x + 3, ey - 4, {line_width = 4, color = INK})
      g:line(x + 3, ey - 4, x + 8, ey + 3, {line_width = 4, color = INK})
    end
    local my = cy + math.floor(r * 0.28)
    g:line(cx - 16, my, cx - 8, my + 8, {line_width = 4, color = INK})
    g:line(cx - 8, my + 8, cx + 8, my + 8, {line_width = 4, color = INK})
    g:line(cx + 8, my + 8, cx + 16, my, {line_width = 4, color = INK})
  else
    -- preocupada: cejas inclinadas, ojos, boca ondulada
    for _, sgn in ipairs({-1, 1}) do
      local x = cx + sgn * ex
      g:line(x - sgn * 9, ey - 13, x + sgn * 9, ey - 6,
             {line_width = 4, color = INK})
      g:circle(x, ey + 2, 4, {fill = true, color = INK})
    end
    local my = cy + math.floor(r * 0.45)
    g:line(cx - 14, my, cx - 7, my - 5, {line_width = 3, color = INK})
    g:line(cx - 7, my - 5, cx, my, {line_width = 3, color = INK})
    g:line(cx, my, cx + 7, my - 5, {line_width = 3, color = INK})
    g:line(cx + 7, my - 5, cx + 14, my, {line_width = 3, color = INK})
  end
end

-- Tono de cada numero: trama distinta por valor, con halo
-- blanco tras el digito para no perder legibilidad. El 8 va
-- solido con digito blanco.
-- Saltos marcados entre valores vecinos (en hardware el 1 y
-- el 2 de puntos se parecian): cada numero cambia de familia
-- de trama o de densidad por mucho, no por poco.
local NUM_PATTERN = {
  {kind = "dot", density = 5},        -- 1 puntos muy suaves
  {kind = "line"},                    -- 2 rayado horizontal
  {kind = "cross"},                   -- 3 cruzada
  {kind = "dot", density = 34},       -- 4 puntos densos
  {kind = "line", border = true},     -- 5 rayado con marco
  {kind = "cross", border = true},    -- 6 cruzada con marco
  {kind = "dot", density = 64, border = true}, -- 7 casi solido
  {kind = "solid"},                   -- 8 solido, digito papel
}

local function draw_board(ctx, g)
  local cs, x0, y0 = cell(), bx(), by()
  -- fondo del tablero y rejilla
  g:rect(x0 - 4, y0 - 4, S.cols * cs + 8, S.rows * cs + 8,
         {fill = true, color = PAPER})
  g:rect(x0 - 4, y0 - 4, S.cols * cs + 8, S.rows * cs + 8,
         {line_width = 3, color = INK})
  for c = 0, S.cols do
    g:line(x0 + c * cs, y0, x0 + c * cs, y0 + S.rows * cs,
           {line_width = 1, color = INK})
  end
  for r = 0, S.rows do
    g:line(x0, y0 + r * cs, x0 + S.cols * cs, y0 + r * cs,
           {line_width = 1, color = INK})
  end
  for r = 1, S.rows do for c = 1, S.cols do
    local i = idx(r, c)
    local x, y = x0 + (c - 1) * cs, y0 + (r - 1) * cs
    local cx, cy = x + cs // 2, y + cs // 2
    if S.rev[i] then
      local n = S.cnt[i] or 0
      if n > 0 then
        local p = NUM_PATTERN[n]
        if p.kind == "solid" then
          g:rect(x + 1, y + 1, cs - 2, cs - 2, {fill = true, color = INK})
        else
          g:pattern(x + 1, y + 1, cs - 2, cs - 2,
                    {kind = p.kind, density = p.density, color = INK})
          if p.border then
            g:rect(x + 2, y + 2, cs - 4, cs - 4, {line_width = 3, color = INK})
          end
        end
        if p.kind ~= "solid" and n >= 3 then
          local hw = math.max(9, cs // 3)
          g:rect(cx - hw // 2, cy - hw // 2 - 2, hw, hw + 4,
                 {fill = true, color = PAPER})
        end
        draw_fit(ctx, g, cx, cy - 11, tostring(n),
                 cs >= 40 and "large" or "medium", cs - 4,
                 {bold = true,
                  color = (p.kind == "solid") and PAPER or INK})
      end
    elseif S.over and S.mines and S.mines[i] and not S.flag[i] then
      if S.boom == i then
        g:pattern(x + 1, y + 1, cs - 2, cs - 2, {kind = "cross", color = INK})
        g:rect(x + 2, y + 2, cs - 4, cs - 4, {line_width = 3, color = INK})
      end
      draw_mine(g, cx, cy, math.max(6, cs // 3))
    else
      -- casilla tapada con bisel: sombra de trama abajo/derecha
      g:pattern(x + 3, y + cs - 7, cs - 5, 5, {kind = "cross", color = INK})
      g:rect(x + 2, y + 2, cs - 4, cs - 4, {line_width = 2, color = INK})
      if S.flag[i] then
        if S.over and S.mines and not S.mines[i] then
          -- bandera equivocada al perder: mina tachada
          draw_mine(g, cx, cy, math.max(6, cs // 3))
          g:line(x + 4, y + 4, x + cs - 4, y + cs - 4,
                 {line_width = 3, color = INK})
          g:line(x + cs - 4, y + 4, x + 4, y + cs - 4,
                 {line_width = 3, color = INK})
        else
          draw_flag(g, cx, cy, math.max(7, cs // 3))
        end
      end
    end
  end end
end

local function counter_text(v)
  if v < 0 then return string.format("-%02d", math.min(99, -v)) end
  return string.format("%03d", math.min(999, v))
end

local function draw_counter(ctx, g, cx, cy, text)
  g:rect(cx - 52, cy - 30, 104, 60,
         {radius = 6, fill = true, color = INK})
  draw_fit(ctx, g, cx, cy - 16, text, "large", 96,
           {bold = true, color = PAPER})
end

local function draw_button(ctx, g, r, label, opts)
  opts = opts or {}
  g:pattern(r.x + 6, r.y + 6, r.w, r.h, {kind = "cross", color = INK})
  g:rect(r.x, r.y, r.w, r.h,
         {radius = 10, fill = true, color = opts.dark and INK or PAPER})
  g:rect(r.x, r.y, r.w, r.h, {radius = 10, line_width = 3, color = INK})
  if opts.selected then
    g:rect(r.x + 6, r.y + 6, r.w - 12, r.h - 12,
           {radius = 7, line_width = 3, color = INK})
  end
  draw_fit(ctx, g, r.x + r.w // 2, r.y + r.h // 2 - 13,
           tr(label), "medium", r.w - 24,
           {bold = true, color = opts.dark and PAPER or INK})
end

-- Pala para destapar, dibujada con codigo; `col` es el trazo
local function draw_shovel(g, cx, cy, col)
  g:line(cx + 8, cy - 12, cx - 2, cy + 2, {line_width = 4, color = col})
  g:line(cx + 4, cy - 14, cx + 12, cy - 6, {line_width = 4, color = col})
  g:line(cx - 2, cy + 2, cx - 10, cy + 6, {line_width = 3, color = col})
  g:line(cx - 10, cy + 6, cx - 6, cy + 13, {line_width = 3, color = col})
  g:line(cx - 6, cy + 13, cx + 3, cy + 9, {line_width = 3, color = col})
  g:line(cx + 3, cy + 9, cx - 2, cy + 2, {line_width = 3, color = col})
end
local function draw_flag_col(g, cx, cy, s_, col)
  g:line(cx - 2, cy - s_, cx - 2, cy + s_, {line_width = 3, color = col})
  g:line(cx - 2, cy - s_, cx + s_, cy - s_ + 8, {line_width = 3, color = col})
  g:line(cx + s_, cy - s_ + 8, cx - 2, cy - s_ + 16,
         {line_width = 3, color = col})
  g:line(cx - s_ + 2, cy + s_, cx + s_ - 4, cy + s_,
         {line_width = 3, color = col})
end
-- Boton de modo segmentado: pala Destapar | bandera Bandera,
-- la mitad activa va rellena. Se entiende sin tocarlo.
local function draw_mode_button(ctx, g)
  local r = MODE_BTN
  local half = r.w // 2
  g:pattern(r.x + 6, r.y + 6, r.w, r.h, {kind = "cross", color = INK})
  g:rect(r.x, r.y, r.w, r.h, {radius = 10, fill = true, color = PAPER})
  local ax = flag_mode and (r.x + half) or r.x
  g:rect(ax + 3, r.y + 3, half - 6, r.h - 6,
         {radius = 7, fill = true, color = INK})
  g:rect(r.x, r.y, r.w, r.h, {radius = 10, line_width = 3, color = INK})
  g:line(r.x + half, r.y + 5, r.x + half, r.y + r.h - 5,
         {line_width = 2, color = INK})
  local c1 = flag_mode and INK or PAPER
  local c2 = flag_mode and PAPER or INK
  draw_shovel(g, r.x + half // 2, r.y + 15, c1)
  draw_fit(ctx, g, r.x + half // 2, r.y + 27, tr("Destapar"),
           "small", half - 12, {bold = true, color = c1})
  draw_flag_col(g, r.x + half + half // 2, r.y + 15, 11, c2)
  draw_fit(ctx, g, r.x + half + half // 2, r.y + 27,
           tr("Bandera"), "small", half - 12,
           {bold = true, color = c2})
end
-- Luna para el interruptor de modo oscuro
local function draw_moon(g, cx, cy, col, bg)
  g:circle(cx, cy, 11, {line_width = 3, color = col})
  g:circle(cx + 6, cy - 4, 9, {fill = true, color = bg})
end

local function draw_menu(ctx, g)
  plate(g)
  -- titulo con mina y bandera a los lados
  draw_mine(g, 84, 84, 20)
  draw_flag(g, 396, 84, 18)
  draw_fit(ctx, g, 240, 52, tr("Buscaminas"), "large", 280,
           {bold = true})
  draw_fit(ctx, g, 240, 102, tr("La placa está sembrada"),
           "medium", 360)
  draw_fit(ctx, g, 240, 140, tr("Toca un campo para ver qué hace"),
           "small", 380)
  for i = 1, 3 do
    local r = slot_rect(i)
    local d = DIFFS[i]
    g:pattern(r.x + 7, r.y + 7, r.w, r.h, {kind = "cross", color = INK})
    g:rect(r.x, r.y, r.w, r.h, {radius = 10, fill = true, color = PAPER})
    g:rect(r.x, r.y, r.w, r.h, {radius = 10, line_width = 3, color = INK})
    if sel == i then
      g:rect(r.x + 6, r.y + 6, r.w - 12, r.h - 12,
             {radius = 7, line_width = 3, color = INK})
    end
    -- medallon con minas segun dificultad
    local mx, my = r.x + 52, r.y + r.h // 2
    g:circle(mx, my, 32, {fill = true, color = PAPER})
    g:circle(mx, my, 32, {line_width = 3, color = INK})
    if i == 1 then
      draw_mine(g, mx, my, 13)
    elseif i == 2 then
      draw_mine(g, mx - 12, my - 8, 10)
      draw_mine(g, mx + 12, my + 9, 10)
    else
      draw_mine(g, mx, my - 13, 10)
      draw_mine(g, mx - 14, my + 11, 10)
      draw_mine(g, mx + 14, my + 11, 10)
    end
    draw_fit(ctx, g, r.x + 220, r.y + 14, tr(d.name), "large",
             260, {bold = true})
    draw_fit(ctx, g, r.x + 220, r.y + 50, tr(d.sub), "small", 260)
  end
  -- panel de descripcion (dos toques)
  g:rect(DESC_RECT.x, DESC_RECT.y, DESC_RECT.w, DESC_RECT.h,
         {radius = 10, fill = true, color = PAPER})
  g:rect(DESC_RECT.x, DESC_RECT.y, DESC_RECT.w, DESC_RECT.h,
         {radius = 10, line_width = 2, color = INK})
  if sel then
    draw_fit(ctx, g, 240, DESC_RECT.y + 12, tr(DIFFS[sel].desc),
             "medium", 360)
    draw_fit(ctx, g, 240, DESC_RECT.y + 44,
             tr("Tócalo otra vez para confirmar"), "small", 360,
             {bold = true})
  else
    draw_fit(ctx, g, 240, DESC_RECT.y + 12,
             tr("Primer toque siempre seguro"), "medium", 360)
    draw_fit(ctx, g, 240, DESC_RECT.y + 44,
             tr("Toque largo: bandera"), "small", 360)
  end
  -- selector de idioma
  for i, l in ipairs({"es", "en"}) do
    local r = lang_rect(i)
    local active = (lang == l)
    g:rect(r.x, r.y, r.w, r.h,
           {radius = 18, fill = true, color = active and INK or PAPER})
    g:rect(r.x, r.y, r.w, r.h, {radius = 18, line_width = 2, color = INK})
    draw_fit(ctx, g, r.x + r.w // 2, r.y + 10, string.upper(l),
             "small", 66, {bold = true, color = active and PAPER or INK})
  end
  -- tema: Auto sigue al oscuro del sistema si la API lo
  -- avisa; Sistema declara a mano que el oscuro del Xteink
  -- esta activo y dibuja pre-invertido para compensarlo
  local trr = THEME_RECT
  local pill_dark = theme_setting == "dark"
    or theme_setting == "sys"
    or (theme_setting == "auto" and system_dark)
  g:rect(trr.x, trr.y, trr.w, trr.h,
         {radius = 18, fill = true, color = pill_dark and INK or PAPER})
  g:rect(trr.x, trr.y, trr.w, trr.h,
         {radius = 18, line_width = 2, color = INK})
  draw_moon(g, trr.x + 26, trr.y + trr.h // 2,
            pill_dark and PAPER or INK, pill_dark and INK or PAPER)
  draw_fit(ctx, g, trr.x + trr.w // 2 + 14, trr.y + 10,
           tr(theme_label()), "small", trr.w - 56,
           {bold = true, color = pill_dark and PAPER or INK})
  -- estadisticas de la dificultad seleccionada o la actual
  local di = sel or difficulty
  local p = stat_get(ctx, "st_p" .. di)
  local wn = stat_get(ctx, "st_w" .. di)
  local best = stat_get(ctx, "st_b" .. di)
  local line = tr(DIFFS[di].name) .. ": " .. tr("Partidas") .. " "
    .. p .. " · " .. tr("ganadas") .. " " .. wn
  if best > 0 then
    line = line .. " · " .. tr("mejor") .. " "
      .. string.format("%d:%02d", best // 60, best % 60)
  end
  draw_fit(ctx, g, 240, 634, line, "small", 400)
  draw_button(ctx, g, EXIT_RECT, "Salir")
end

local function draw_game(ctx, g)
  -- tablero primero (presupuesto de primitivas)
  plate(g)
  draw_board(ctx, g)
  -- cabecera tipo Windows: mina+contador, carita, temporizador
  local mines_left = (S.started and S.placed or S.mines_want)
    - S.flags
  draw_mine(g, 46, FACE.y, 13)
  draw_counter(ctx, g, 122, FACE.y, counter_text(mines_left))
  draw_face(g, FACE.x, FACE.y, FACE.r, face)
  local el = S.elapsed or 0
  draw_counter(ctx, g, 364, FACE.y,
               string.format("%02d:%02d",
                             math.min(99, el // 60), el % 60))
  -- botones mas abajo y pequenos: Menu | modo | Reiniciar
  draw_button(ctx, g, MENU_BTN, "Menu")
  draw_mode_button(ctx, g)
  draw_button(ctx, g, RESTART_BTN, "Reiniciar")
  -- banner de fin
  if S.over then
    g:pattern(BANNER.x + 8, BANNER.y + 8, BANNER.w, BANNER.h,
              {kind = "cross", color = INK})
    g:rect(BANNER.x, BANNER.y, BANNER.w, BANNER.h,
           {radius = 14, fill = true, color = PAPER})
    g:rect(BANNER.x, BANNER.y, BANNER.w, BANNER.h,
           {radius = 14, line_width = 3, color = INK})
    draw_face(g, 240, BANNER.y + 46, 32, face)
    draw_fit(ctx, g, 240, BANNER.y + 86, tr(msg), "large", 320,
             {bold = true})
    if S.won then
      draw_fit(ctx, g, 240, BANNER.y + 118,
               tr(difficulty < 3
                  and "Continuar sube de dificultad"
                  or "Ya estás en la máxima"),
               "small", 320)
    end
    draw_button(ctx, g, banner_btn(1),
                S.won and "Continuar" or "Reintentar",
                {dark = true})
    draw_button(ctx, g, banner_btn(2), "Menu")
  end
end

function on_load(ctx)
  detect_lang(ctx)
  apply_theme(ctx)
  seed_rng(ctx)
  screen = "menu"
  sel = nil
end
function on_resume(ctx)
  detect_lang(ctx)
  apply_theme(ctx)
  ctx:invalidate("full")
end

function on_draw(ctx, g)
  apply_theme(ctx)
  if screen == "menu" then draw_menu(ctx, g)
  else draw_game(ctx, g) end
end

local function go_menu(ctx)
  screen = "menu"
  sel = nil
  ctx:invalidate("full")
end

function on_input(ctx, ev)
  if ev.type == "pointer" then
    local is_tap = ev.phase == "up" and ev.gesture == "tap"
    local is_long = ev.phase == "hold"
      or (ev.phase == "up" and ev.gesture == "long")
    if screen == "menu" then
      if not is_tap then return true end
      for i = 1, 3 do
        if in_rect(ev, slot_rect(i)) then
          if sel == i then
            difficulty = i sel = nil
            start_game(ctx)
          else
            sel = i ctx:invalidate()
          end
          return true
        end
      end
      if in_rect(ev, lang_rect(1)) then set_lang(ctx, "es")
      elseif in_rect(ev, lang_rect(2)) then set_lang(ctx, "en")
      elseif in_rect(ev, THEME_RECT) then cycle_theme(ctx)
      elseif in_rect(ev, EXIT_RECT) then ctx:quit() end
      return true
    end
    -- pantalla de juego
    if S.over then
      if is_tap then
        if in_rect(ev, banner_btn(1)) then
          if S.won and difficulty < 3 then
            difficulty = difficulty + 1
          end
          start_game(ctx)
        elseif in_rect(ev, banner_btn(2)) then
          go_menu(ctx)
        end
      end
      return true
    end
    if is_tap then
      -- carita: reinicia como Windows
      local dx, dy = ev.x - FACE.x, ev.y - FACE.y
      if dx * dx + dy * dy <= (FACE.r + 8) * (FACE.r + 8) then
        start_game(ctx)
        return true
      end
      if in_rect(ev, MENU_BTN) then go_menu(ctx) return true end
      if in_rect(ev, RESTART_BTN) then
        start_game(ctx) return true
      end
      if in_rect(ev, MODE_BTN) then
        local want_flag = ev.x >= MODE_BTN.x + MODE_BTN.w // 2
        if want_flag ~= flag_mode then
          flag_mode = want_flag
          ctx:invalidate()
        end
        return true
      end
      local r, c = cell_at(ev.x, ev.y)
      if r then
        if flag_mode then tap_flag(ctx, r, c)
        else tap_reveal(ctx, r, c) end
      end
      return true
    end
    if is_long then
      local r, c = cell_at(ev.x, ev.y)
      if r then
        local t = now_ms(ctx) or 0
        -- hold + up/long pueden llegar los dos: no alternar doble
        if not (last_long.r == r and last_long.c == c
                and t - last_long.t < 700) then
          last_long = {r = r, c = c, t = t}
          tap_flag(ctx, r, c)
        end
      end
      return true
    end
    return true
  end
  if ev.type == "key" and ev.key == "back" and ev.phase == "up"
     and back_consumed then
    back_consumed = false
    return true
  end
  if ev.type == "key" and ev.key == "back" and ev.phase == "down" then
    if screen == "game" then
      back_consumed = true
      go_menu(ctx)
      return true
    end
    return false
  end
  return false
end

-- Gancho de pruebas para inkemu (sin interfaz): permite a
-- tools/test_app.py verificar tope de numero, solver, carita
-- y ganar/perder sin adivinar posiciones desde la captura.
function __buscaminas_debug()
  if not S then
    return {screen = screen, dark = dark,
            theme = theme_setting,
            system_dark = tostring(system_dark)}
  end
  local mines = {}
  if S.mines then
    for i in pairs(S.mines) do mines[#mines + 1] = i end
    table.sort(mines)
  end
  local rev = {}
  for i = 1, S.cols * S.rows do
    if S.rev[i] then rev[#rev + 1] = i end
  end
  return {
    screen = screen, difficulty = difficulty,
    rev = table.concat(rev, ","),
    cols = S.cols, rows = S.rows, placed = S.placed,
    mines_want = S.mines_want, flags = S.flags,
    revealed = S.revealed, started = S.started,
    over = S.over, won = S.won, face = face,
    flag_mode = flag_mode, maxnum = S.maxnum,
    solved = S.solved, attempts = S.attempts,
    dark = dark, cell = cell(), mine_icon = true,
    theme = theme_setting,
    system_dark = tostring(system_dark),
    mines = table.concat(mines, ","),
  }
end

-- Vista de prueba (sin interfaz): tablero sintetico 8x8 con
-- los numeros 1-8 destapados, para capturar la escala de
-- tramas y verificar que cada valor se distingue.
function __buscaminas_numbers()
  S = {cols = 8, rows = 8, mines_want = 0, mines = {},
       cnt = {}, placed = 0, rev = {}, flag = {}, flags = 0,
       revealed = 64, started = true, over = false,
       won = false, boom = nil, t_start = nil, elapsed = 0,
       solved = true, attempts = 0, maxnum = 8}
  for r = 1, 8 do for c = 1, 8 do
    local i = idx(r, c)
    S.rev[i] = true
    S.cnt[i] = ((r + c) % 8) + 1
  end end
  face = "worried"
  screen = "game"
  return true
end
