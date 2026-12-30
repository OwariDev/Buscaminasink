# Buscaminas / Minesweeper

**v0.3.0** · InkApp (`.xtapp`) en Lua para la **Xteink X4 Pro** (firmware stock XTOS Licorice). Buscaminas bilingüe con tres campos con nombre, tamaño al azar, primer toque siempre seguro, números con tono propio y la carita clásica preocupada/feliz/calavera. Todo dibujado con código.

Bilingual Minesweeper for the **Xteink X4 Pro** (stock XTOS Licorice), as a Lua InkApp (`.xtapp`): three named fields, random board size, always-safe first tap, each number with its own tone, and the classic worried/happy/skull face. All drawn in code.

![Menú](publish/screenshots/02-menu-es.png) ![Partida](publish/screenshots/04-partida-preocupada.png) ![Derrota](publish/screenshots/06-derrota.png) ![Oscuro](publish/screenshots/11-partida-oscura.png)

## Características / Features

- **Tres dificultades en un solo menú** —Pradera, Colina y Volcán— con selección en dos toques. Tablero rectangular vertical; tamaño y minas se sortean en cada partida.
- **Primer toque siempre seguro** y abre zona. Tope de número según dificultad: en Pradera ningún número pasa de 3, en Colina de 5, en Volcán sin tope.
- Tableros verificados con un solver para resolverse con lógica **sin adivinar** siempre que se puede.
- Contador de minas tipo Windows que baja con las banderas, carita expresiva que reinicia al tocarla, cada número con un gris o trama distinto.
- Modo bandera con botón segmentado pala/bandera o toque largo, destape en cascada y chord, temporizador y estadísticas. Al ganar, Continuar sube de dificultad.
- **Tema Auto/Claro/Oscuro/Sistema** que sigue al modo oscuro del Xteink cuando la API lo avisa y compensa su inversión, con paleta diseñada.
- **Bilingüe ES/EN** siguiendo el idioma del lector, con selector manual.

- **Three difficulties in one menu** — Meadow, Hill and Volcano — two-tap selection, vertical rectangular board, size and mines drawn at random every game.
- **Always-safe first tap** with an opening; number cap per difficulty (Meadow max 3, Hill 5, Volcano uncapped); boards checked solvable by logic without guessing when possible.
- Windows-style mine counter, expressive face that restarts when tapped, each number with its own grey or pattern, flag mode by segmented shovel/flag button or long press, cascade reveal and chording, timer and stats. On a win, Continue raises the difficulty.
- **Auto/Light/Dark/System theme** following the Xteink dark mode when the API reports it, compensating its inversion with a designed palette.
- **Bilingual ES/EN** following the reader's language, with a manual selector.

## Instalación / Install

1. Descarga `buscaminas.xtapp` / Download `buscaminas.xtapp`.
2. Conecta el lector por USB y copia `buscaminas.xtapp` a la raíz de la microSD. / Connect the reader in USB mode and copy `buscaminas.xtapp` to the microSD root.
3. Expulsa, abre **All Files** con el filtro **All**, toca `buscaminas.xtapp` y confirma **Install**. / Eject, open **All Files** with the **All** filter, tap `buscaminas.xtapp` and confirm **Install**.
4. Ábrelo desde **≡ → Ink App**. / Open it from **≡ → Ink App**.

Las actualizaciones se instalan encima y conservan los ajustes; no desinstales primero. / Updates install over the app and keep its settings; do not uninstall first.

## Compilar desde el código / Build from source

La app es `app/manifest.json` + `app/index.lua` (+ `app/icon.png`). El código del juego es el Lua; los JSON son solo metadatos. Empaqueta con la herramienta comunitaria [xtpack](https://github.com/omer-faruq-xteink/touch-licorice-apps):

The app is `app/manifest.json` + `app/index.lua` (+ `app/icon.png`). The game code is the Lua; the JSON files are just metadata. Package it with the community [xtpack](https://github.com/omer-faruq-xteink/touch-licorice-apps) tool:

```
python3 xtpack.py app -o dist/buscaminas.xtapp
```

Pruebas en el emulador [inkemu](https://ermakov-oleg.github.io/inkemu/docs/): `python3 tools/test_app.py` (requiere inkemu instalado).

## Licencia / License

MIT

## Binarios pendientes / Pending binaries

El icono (`app/icon.png`, `publish/icon-512.png`), las capturas (`publish/screenshots/`) y el paquete compilado (`dist/buscaminas.xtapp`) todavía no están en este repo: se subirán en una segunda pasada. El código fuente completo está en `app/index.lua` y se puede empaquetar como se indica abajo.

The icon (`app/icon.png`, `publish/icon-512.png`), screenshots (`publish/screenshots/`) and compiled package (`dist/buscaminas.xtapp`) are not in this repo yet: they will be added in a second pass. The full source is in `app/index.lua` and can be packaged as shown below.
