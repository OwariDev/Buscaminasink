#!/usr/bin/env python3
"""Pruebas de Buscaminas v0.3.0 en el emulador inkemu.
Uso: /tmp/xtvenv/bin/python tools/test_app.py"""
import re, pathlib, sys
from inkemu import Emu

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "app"
SHOTS = ROOT / "shots"
SHOTS.mkdir(exist_ok=True)

SLOT = {1: (240, 222), 2: (240, 324), 3: (240, 426)}
ES_PILL, EN_PILL = (104, 601), (192, 601)
THEME_PILL = (330, 601)
FACE = (240, 64)
MENU_BTN, RESTART_BTN = (80, 748), (400, 748)
MODE_REVEAL, MODE_FLAG = (192, 748), (288, 748)
BANNER_1, BANNER_2 = (158, 469), (322, 469)

# rangos por dificultad: cols, rows, minas, tope de numero
RANGES = {
    1: ((5, 7), (7, 11), (4, 9), 3),
    2: ((9, 10), (13, 14), (20, 26), 5),
    3: ((10, 11), (14, 15), (30, 36), 8),
}

fails = []
def check(cond, label):
    print(("OK  " if cond else "FAIL") + " " + label)
    if not cond:
        fails.append(label)

def texts(emu):
    return " | ".join(t.get("text", "") for t in emu.texts())

def noerr(emu, label):
    check(emu.errors == [], f"sin errores Lua: {label} {emu.errors}")

def dbg(emu):
    return emu.lua_eval("return __buscaminas_debug()")

def choose(emu, i):
    emu.tap(*SLOT[i]); emu.tap(*SLOT[i])

def cell_xy(d, r, c):
    cs = min(432 // d["cols"], 596 // d["rows"])
    x0 = (480 - d["cols"] * cs) // 2
    y0 = 112 + (596 - d["rows"] * cs) // 2
    return (x0 + (c - 1) * cs + cs // 2,
            y0 + (r - 1) * cs + cs // 2)

def rc(d, i):
    return (i - 1) // d["cols"] + 1, (i - 1) % d["cols"] + 1

def mines_of(d):
    return [int(x) for x in d["mines"].split(",") if x]

def rev_of(d):
    return {int(x) for x in d["rev"].split(",") if x}

def first_tap(emu):
    d = dbg(emu)
    emu.tap(*cell_xy(d, d["rows"] // 2, d["cols"] // 2))
    return dbg(emu)

def in_range(d, diff):
    (c0, c1), (r0, r1), (m0, m1), _cap = RANGES[diff]
    ok = (c0 <= d["cols"] <= c1 and r0 <= d["rows"] <= r1
          and m0 <= d["mines_want"] <= m1)
    # rectangular vertical: mas filas que columnas siempre
    ok = ok and d["rows"] > d["cols"]
    if diff == 1:  # Pradera chica: 35-77 celdas
        ok = ok and 35 <= d["cols"] * d["rows"] <= 77
    return ok

# ---------- Menu: nombres, dos toques, idioma ----------
emu = Emu(APP, fresh=True, random_seed=7)
t = texts(emu)
check("Minesweeper" in t and "Meadow" in t and "Hill" in t
      and "Volcano" in t, "locale en: campos con nombre en ingles")
emu.save_shot(SHOTS / "01-menu-en.png")
emu.tap(*ES_PILL)
t = texts(emu)
check("Buscaminas" in t and "Pradera" in t and "Colina" in t
      and "Volcán" in t, "selector ES: Pradera/Colina/Volcan")
emu.tap(*SLOT[1])
t = texts(emu)
check("números hasta 3" in t
      and "Tócalo otra vez para confirmar" in t
      and "Toca una casilla" not in t,
      "primer toque Pradera: descripcion, sin avanzar")
emu.save_shot(SHOTS / "02-menu-es.png")
emu.tap(*SLOT[3])
check("sin tope de número" in texts(emu),
      "primer toque Volcan: cambia descripcion")
emu.tap(*SLOT[1]); emu.tap(*SLOT[1])  # describe y confirma Pradera
d = dbg(emu)
check(d["screen"] == "game" and d["difficulty"] == 1,
      "segundo toque: partida Pradera")
check(in_range(d, 1),
      f"Pradera sorteo {d['cols']}x{d['rows']} "
      f"{d['mines_want']} minas en rango")
check(d["face"] == "worried", "carita preocupada al inicio")
check(re.search(r"0\d\d", texts(emu)) is not None,
      "contador tipo Windows visible")
t = texts(emu)
check("Destapar" in t and "Bandera" in t,
      "boton de modo con ambas etiquetas visibles")
check("minas" not in t and "Sigue" not in t
      and "Toca una casilla" not in t,
      "sin texto de estado ni mensajes en partida")
check(d["mine_icon"], "simbolo de mina junto al contador")
noerr(emu, "menu dos toques")

# ---------- Primer toque seguro, cascada, carita feliz ----------
d = first_tap(emu)
check(d["started"] and not d["over"], "primer toque: no explota")
check(d["revealed"] > 1,
      f"primer toque con apertura en cascada: {d['revealed']}")
check(d["placed"] == d["mines_want"],
      f"minas colocadas {d['placed']}")
check(d["maxnum"] <= 3, f"Pradera tope numero: max {d['maxnum']} <= 3")
check(d["face"] == "happy", "clic exitoso: carita feliz")
emu.save_shot(SHOTS / "03-partida-feliz.png")
emu.wait(1400)
check(dbg(emu)["face"] == "worried",
      "carita vuelve a preocupada tras un momento")
emu.save_shot(SHOTS / "04-partida-preocupada.png")
print(f"     solver Pradera: solved={d['solved']} "
      f"intentos={d['attempts']}")
noerr(emu, "primer toque")

# ---------- Banderas: boton, contador baja, toque largo ----------
mine = mines_of(d)[0]
mr, mc = rc(d, mine)
emu.tap(*MODE_FLAG)
check(dbg(emu)["flag_mode"], "boton Bandera activa modo bandera")
emu.tap(*cell_xy(d, mr, mc))
d = dbg(emu)
check(d["flags"] == 1, "bandera puesta con modo bandera")
left = d["placed"] - 1
check(f"{left:03d}" in texts(emu),
      f"contador baja a {left:03d} con la bandera")
emu.save_shot(SHOTS / "05-bandera.png")
emu.tap(*cell_xy(d, mr, mc))
check(dbg(emu)["flags"] == 0, "bandera quitada")
emu.tap(*MODE_REVEAL)
check(not dbg(emu)["flag_mode"], "mitad Destapar vuelve a destapar")
# toque largo pone bandera sin modo bandera
emu.hold(*cell_xy(d, mr, mc), ms=800)
emu.wait(300)
check(dbg(emu)["flags"] == 1, "toque largo pone bandera")
emu.hold(*cell_xy(d, mr, mc), ms=800)
emu.wait(300)
check(dbg(emu)["flags"] == 0, "toque largo quita bandera")
# contador puede bajar de cero como Windows
emu.tap(*MODE_FLAG)
d = dbg(emu)
rev = rev_of(d)
need = d["placed"] + 2
put = 0
for i in range(1, d["cols"] * d["rows"] + 1):
    if put >= need:
        break
    if i not in rev:
        emu.tap(*cell_xy(d, *rc(d, i)))
        put += 1
d = dbg(emu)
check(d["flags"] > d["placed"], "banderas de mas puestas")
check(re.search(r"-\d\d", texts(emu)) is not None,
      "contador bajo cero como Windows")
emu.tap(*MODE_REVEAL)
noerr(emu, "banderas")

# ---------- Chord: numero con banderas destapa el resto ----------
emu.tap(*RESTART_BTN)
d = first_tap(emu)
mines = set(mines_of(d))
rev = rev_of(d)
def count_at(i):
    r, c = rc(d, i)
    n = 0
    for dr in (-1, 1, 0):
        for dc in (-1, 1, 0):
            rr, cc = r + dr, c + dc
            if 1 <= rr <= d["rows"] and 1 <= cc <= d["cols"]:
                if (rr - 1) * d["cols"] + cc in mines:
                    n += 1
    return n
chord = None
for i in rev:
    if count_at(i) == 0:
        continue
    r, c = rc(d, i)
    adj_mines, adj_hidden = [], []
    for dr in (-1, 0, 1):
        for dc in (-1, 0, 1):
            rr, cc = r + dr, c + dc
            if 1 <= rr <= d["rows"] and 1 <= cc <= d["cols"]:
                j = (rr - 1) * d["cols"] + cc
                if j in mines:
                    adj_mines.append(j)
                elif j not in rev:
                    adj_hidden.append(j)
    if adj_hidden:
        chord = (i, adj_mines)
        break
if chord:
    emu.tap(*MODE_FLAG)
    for j in chord[1]:
        emu.tap(*cell_xy(d, *rc(d, j)))
    emu.tap(*MODE_REVEAL)
    before = dbg(emu)["revealed"]
    emu.tap(*cell_xy(d, *rc(d, chord[0])))
    d2 = dbg(emu)
    check(d2["revealed"] > before and not d2["over"],
          "chord destapa vecinos seguros")
else:
    print("     chord: sin candidato en este tablero, se omite")
noerr(emu, "chord")

# ---------- Perder: calavera, banner, reintentar ----------
emu.tap(*RESTART_BTN)
d = first_tap(emu)
mine = mines_of(d)[0]
emu.tap(*cell_xy(d, *rc(d, mine)))
d = dbg(emu)
check(d["over"] and not d["won"], "tocar mina: derrota")
check(d["face"] == "dead", "derrota: carita calavera ojos X")
check("BOOM" in texts(emu), "banner de derrota")
emu.save_shot(SHOTS / "06-derrota.png")
print(f"     primitivas derrota: {emu.frame_commands}")
check(emu.frame_commands < 600, "derrota < 600 primitivas")
emu.tap(*BANNER_1)  # Reintentar
d = dbg(emu)
check(d["screen"] == "game" and not d["over"]
      and d["difficulty"] == 1, "Reintentar: tablero nuevo Pradera")
noerr(emu, "perder")

# ---------- Ganar y Continuar sube dificultad ----------
def win_current(emu):
    d = first_tap(emu)
    mines = set(mines_of(d))
    for i in range(1, d["cols"] * d["rows"] + 1):
        if i not in mines:
            emu.tap(*cell_xy(d, *rc(d, i)))
            if dbg(emu)["over"]:
                break
    return dbg(emu)

d = win_current(emu)
check(d["over"] and d["won"], "destapar todo lo seguro: victoria")
check(d["face"] == "happy", "victoria: carita feliz")
check("CAMPO LIMPIO" in texts(emu), "banner de victoria")
check(d["flags"] == d["placed"],
      "victoria marca las minas restantes como Windows")
emu.save_shot(SHOTS / "07-victoria.png")
print(f"     primitivas victoria: {emu.frame_commands}")
check(emu.frame_commands < 600, "victoria < 600 primitivas")
emu.tap(*BANNER_1)  # Continuar
d = dbg(emu)
check(d["difficulty"] == 2 and not d["over"],
      "Continuar sube a Colina")
check(in_range(d, 2),
      f"Colina sorteo {d['cols']}x{d['rows']} "
      f"{d['mines_want']} minas en rango")
d = win_current(emu)
check(d["won"] and d["maxnum"] <= 5,
      f"Colina ganada, tope numero max {d['maxnum']} <= 5")
emu.tap(*BANNER_1)
d = dbg(emu)
check(d["difficulty"] == 3, "Continuar sube a Volcan")
check(in_range(d, 3),
      f"Volcan sorteo {d['cols']}x{d['rows']} "
      f"{d['mines_want']} minas en rango")
check(d["cell"] > 32,
      f"campo mas grande que v0.1: casilla {d['cell']} > 32")
d = win_current(emu)
check(d["won"], "Volcan ganada")
emu.save_shot(SHOTS / "08-volcan.png")
print(f"     primitivas Volcan final: {emu.frame_commands}")
check(emu.frame_commands < 600, "Volcan final < 600 primitivas")
emu.tap(*BANNER_1)
d = dbg(emu)
check(d["difficulty"] == 3 and not d["over"],
      "Continuar en la maxima: tablero nuevo Volcan")
noerr(emu, "ganar y continuar")

# ---------- Carita reinicia; menu y Back ----------
d0 = first_tap(emu)
emu.tap(*FACE)
d = dbg(emu)
check(not d["started"] and d["revealed"] == 0,
      "tocar la carita reinicia como Windows")
emu.tap(*MENU_BTN)
check(dbg(emu)["screen"] == "menu", "boton Menu vuelve al menu")
choose(emu, 2)
check(dbg(emu)["difficulty"] == 2, "menu elige Colina")
emu.key("back")
check(dbg(emu)["screen"] == "menu", "Back en partida vuelve al menu")
noerr(emu, "carita y menu")

# ---------- Tope de numero y solver en muchos tableros ----------
for diff in (1, 2, 3):
    choose(emu, diff)
    solved = 0
    sizes = set()
    maxseen = 0
    for k in range(25):
        if k > 0:
            emu.tap(*RESTART_BTN)
        d = first_tap(emu)
        assert in_range(d, diff), (diff, d)
        assert d["placed"] == d["mines_want"], d
        assert d["maxnum"] <= RANGES[diff][3], (diff, d["maxnum"])
        assert not d["over"], d
        sizes.add((d["cols"], d["rows"]))
        maxseen = max(maxseen, d["maxnum"])
        if d["solved"]:
            solved += 1
    check(True, f"dificultad {diff}: 25 tableros, tope "
                f"{RANGES[diff][3]} respetado (max visto {maxseen}), "
                f"tamanos {sorted(sizes)}")
    print(f"     dificultad {diff}: sin-adivinar verificados "
          f"{solved}/25")
    check(len(sizes) >= 2,
          f"dificultad {diff}: tamano sorteado varia")
    emu.tap(*MENU_BTN)
noerr(emu, "muchos tableros")

# ---------- Ingles y persistencia ----------
emu.tap(*EN_PILL)
check("Meadow" in texts(emu), "selector EN")
choose(emu, 1)
d = first_tap(emu)
check("Reveal" in texts(emu) and "Flag" in texts(emu),
      "EN etiquetas del boton de modo")
emu.save_shot(SHOTS / "09-partida-en.png")
emu.tap(*MENU_BTN)
check("Games" in texts(emu), "EN estadisticas en menu")
emu2 = Emu(APP, state_dir=str(emu.state_dir))
check("Meadow" in texts(emu2), "idioma EN persistido")
check(re.search(r"Games [1-9]", texts(emu2)) is not None,
      "estadisticas persistidas entre sesiones")
noerr(emu2, "persistencia")

# ---------- Tema: Auto/Claro/Oscuro/Sistema ----------
# Sin senal en inkemu 2.33: Auto dibuja en claro
check(dbg(emu)["theme"] == "auto"
      and dbg(emu)["system_dark"] == "nil"
      and not dbg(emu)["dark"],
      "tema Auto sin senal del sistema: claro")
check("Theme: Auto" in texts(emu), "etiqueta Theme: Auto")
emu.tap(*THEME_PILL)  # auto -> light
check(dbg(emu)["theme"] == "light" and not dbg(emu)["dark"]
      and "Theme: Light" in texts(emu), "ciclo a Claro")
emu.tap(*THEME_PILL)  # light -> dark (paleta oscura de la app)
check(dbg(emu)["theme"] == "dark" and dbg(emu)["dark"]
      and "Theme: Dark" in texts(emu), "ciclo a Oscuro de la app")
emu.save_shot(SHOTS / "10-menu-oscuro.png")
choose(emu, 3)
d = first_tap(emu)
check(d["dark"] and not d["over"], "partida oscura jugable")
check(d["rows"] > d["cols"], "Volcan rectangular vertical")
emu.save_shot(SHOTS / "11-partida-oscura.png")
print(f"     primitivas Volcan oscuro: {emu.frame_commands}")
check(emu.frame_commands < 600, "oscuro < 600 primitivas")
emu.tap(*MENU_BTN)
emu.tap(*THEME_PILL)  # dark -> sys: pre-invertido
d = dbg(emu)
check(d["theme"] == "sys" and not d["dark"]
      and "Theme: System" in texts(emu),
      "Sistema: dibuja pre-invertido (claro) para compensar "
      "la inversion del oscuro del Xteink")
emu.tap(*THEME_PILL)  # sys -> auto
check(dbg(emu)["theme"] == "auto", "ciclo vuelve a Auto")
# Senal del sistema simulada (ctx.device:display().dark, API 2.41):
# en Auto la app la detecta y dibuja pre-invertida
emu.lua_eval("ctx.device.display = function(self) "
             "return {dark = true} end")
emu.tap(*SLOT[1])  # fuerza redibujo
d = dbg(emu)
check(d["system_dark"] == "true" and not d["dark"],
      "Auto detecta oscuro del sistema y pre-invierte")
emu.lua_eval("ctx.device.display = function(self) "
             "return {dark = false} end")
emu.tap(*SLOT[2])
d = dbg(emu)
check(d["system_dark"] == "false" and not d["dark"],
      "Auto con sistema en claro: paleta clara normal")
# persistencia del tema entre sesiones
emu.tap(*THEME_PILL); emu.tap(*THEME_PILL)  # auto->light->dark
emu3 = Emu(APP, state_dir=str(emu.state_dir))
check(dbg(emu3)["theme"] == "dark" and dbg(emu3)["dark"],
      "tema persistido entre sesiones")
noerr(emu3, "tema")

# ---------- Tramas de numeros 1-8 distinguibles ----------
lua = (APP / "index.lua").read_text()
start = lua.index("local NUM_PATTERN")
block = lua[start:lua.index("\n}", start)]
entries = re.findall(r'\{kind = "(\w+)"(?:, density = (\d+))?'
                     r'(, border = true)?\}', block)
check(len(entries) == 8, f"8 tramas de numero: {entries}")
check(len(set(entries)) == 8,
      "cada numero con combinacion de trama distinta")
dens = [int(e[1]) for e in entries if e[1]]
check(all(abs(a - b) >= 20 for i, a in enumerate(dens)
          for b in dens[i + 1:]),
      f"densidades de puntos separadas por >=20: {dens}")
check(entries[0][0] != entries[1][0],
      "1 y 2 de familias distintas (puntos vs rayado)")
emu.lua_eval("return __buscaminas_numbers()")
emu.tap(*MODE_REVEAL)  # redibujo sin cambiar estado
emu.save_shot(SHOTS / "12-numeros.png")
print(f"     primitivas vista numeros: {emu.frame_commands}")
check(emu.frame_commands < 600, "vista numeros < 600 primitivas")
noerr(emu, "numeros")

# ---------- Aperturas en frio: tableros varian ----------
boards = set()
for _ in range(8):
    e = Emu(APP, fresh=True)
    e.tap(*ES_PILL)
    choose(e, 1)
    d = first_tap(e)
    boards.add(d["mines"])
    noerr(e, "apertura en frio")
check(len(boards) >= 6,
      f"8 aperturas en frio: {len(boards)} tableros distintos")

print()
if fails:
    print(f"{len(fails)} FALLOS:")
    [print(" -", f) for f in fails]
    sys.exit(1)
print("TODAS LAS PRUEBAS PASARON")
