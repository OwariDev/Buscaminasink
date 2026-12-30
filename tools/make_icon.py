#!/usr/bin/env python3
"""Icono de Buscaminas: placa remachada, casillas con bisel,
una mina, una bandera y la carita preocupada.
Genera app/icon.png (96) y publish/icon-512.png (512)."""
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent

def draw(size):
    img = Image.new("L", (size, size), 255)
    d = ImageDraw.Draw(img)
    s = size / 96.0
    def X(v): return v * s
    # placa con remaches
    d.rectangle([X(6), X(6), X(90), X(90)], fill=255,
                outline=0, width=max(2, int(3 * s)))
    for cx, cy in [(13, 13), (83, 13), (13, 83), (83, 83)]:
        d.ellipse([X(cx - 3), X(cy - 3), X(cx + 3), X(cy + 3)],
                  fill=255, outline=0, width=max(1, int(2 * s)))
        d.ellipse([X(cx - 1), X(cy - 1), X(cx + 1), X(cy + 1)], fill=0)
    # rejilla 3x3 de casillas con bisel
    x0, y0, cs = 18, 34, 20
    for r in range(3):
        for c in range(3):
            x, y = x0 + c * cs, y0 + r * cs
            d.rectangle([X(x), X(y), X(x + cs), X(y + cs)],
                        outline=0, width=max(1, int(1.5 * s)))
            d.rectangle([X(x + 2), X(y + 2), X(x + cs - 2),
                         X(y + cs - 2)],
                        outline=0, width=max(1, int(1.5 * s)))
            # sombra de trama abajo
            for i in range(int(X(x + 3)), int(X(x + cs - 3)),
                           max(2, int(3 * s))):
                d.line([i, X(y + cs - 4), i, X(y + cs - 2)], fill=0)
    # mina en la casilla central
    cx, cy = x0 + cs + cs // 2, y0 + cs + cs // 2
    for dx, dy in [(8, 0), (-8, 0), (0, 8), (0, -8),
                   (6, 6), (-6, -6), (6, -6), (-6, 6)]:
        d.line([X(cx - dx), X(cy - dy), X(cx + dx), X(cy + dy)],
               fill=0, width=max(2, int(2.5 * s)))
    d.ellipse([X(cx - 6), X(cy - 6), X(cx + 6), X(cy + 6)], fill=0)
    d.ellipse([X(cx - 3), X(cy - 3), X(cx - 1), X(cy - 1)], fill=255)
    # bandera en la esquina superior derecha de la rejilla
    fx, fy = x0 + 2 * cs + cs // 2, y0 + cs // 2
    d.line([X(fx - 2), X(fy - 7), X(fx - 2), X(fy + 7)],
           fill=0, width=max(2, int(2.5 * s)))
    d.polygon([(X(fx - 2), X(fy - 7)), (X(fx + 7), X(fy - 3)),
               (X(fx - 2), X(fy + 1))], fill=0)
    d.line([X(fx - 6), X(fy + 7), X(fx + 5), X(fy + 7)],
           fill=0, width=max(2, int(2.5 * s)))
    # numero 3 con trama de puntos en la esquina inferior
    nx, ny = x0 + cs // 2, y0 + 2 * cs + cs // 2
    for yy in range(int(X(ny - 7)), int(X(ny + 8)), max(2, int(4 * s))):
        for xx in range(int(X(nx - 7)), int(X(nx + 8)),
                        max(2, int(4 * s))):
            d.point((xx, yy), fill=0)
    d.rectangle([X(nx - 4), X(ny - 6), X(nx + 4), X(ny + 6)], fill=255)
    d.text((X(nx - 3), X(ny - 6)), "3", fill=0)
    # carita preocupada arriba
    fx, fy, fr = 48, 20, 10
    d.ellipse([X(fx - fr), X(fy - fr), X(fx + fr), X(fy + fr)],
              fill=255, outline=0, width=max(2, int(2.5 * s)))
    d.line([X(fx - 7), X(fy - 6), X(fx - 2), X(fy - 3)],
           fill=0, width=max(2, int(2 * s)))
    d.line([X(fx + 7), X(fy - 6), X(fx + 2), X(fy - 3)],
           fill=0, width=max(2, int(2 * s)))
    d.ellipse([X(fx - 5), X(fy - 2), X(fx - 3), X(fy)], fill=0)
    d.ellipse([X(fx + 3), X(fy - 2), X(fx + 5), X(fy)], fill=0)
    d.line([X(fx - 5), X(fy + 5), X(fx - 2), X(fy + 3),
            X(fx + 1), X(fy + 5), X(fx + 5), X(fy + 3)],
           fill=0, width=max(1, int(2 * s)))
    return img.convert("1")

if __name__ == "__main__":
    draw(96).save(ROOT / "app" / "icon.png")
    draw(512).save(ROOT / "publish" / "icon-512.png")
    print("iconos generados")
