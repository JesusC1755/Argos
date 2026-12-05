#!/usr/bin/env python3
"""Genera los iconos de Argos (launcher, adaptativo, monocromo y notificación).

Una sola figura —una «A» con un ojo— dibujada aquí y exportada a todos los
tamaños que usa Android. Requiere `rsvg-convert` (librsvg).

    python3 design/icon/generar_iconos.py
"""

import subprocess
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
RES = RAIZ / "android/app/src/main/res"

FONDO_A, FONDO_B = "#5A47E0", "#1E1566"
CIAN_A, CIAN_B = "#6CF5E4", "#B7C2FF"
TINTA = "#0F0D2B"

# Figura en un lienzo de 512; el centro óptico queda en (256, 256).
A_TRAZO = 'M104 410L256 96L408 410'
A_GROSOR = 56
OJO = 'M176 352Q256 268 336 352Q256 436 176 352Z'
OJO_CENTRO = (256, 352)
OJO_PUPILA = 26

DEFS = f"""<defs>
<linearGradient id="fondo" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{FONDO_A}"/><stop offset="1" stop-color="{FONDO_B}"/></linearGradient>
<linearGradient id="cian" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{CIAN_A}"/><stop offset="1" stop-color="{CIAN_B}"/></linearGradient>
<linearGradient id="oro" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFD76A"/><stop offset="1" stop-color="#FF8A3D"/></linearGradient>
</defs>"""


def pupila(play: bool) -> str:
    """Trazado de la pupila: círculo, o triángulo de *play* para la versión dentro de la app."""
    cx, cy = OJO_CENTRO
    r = OJO_PUPILA
    if play:
        return f"M{cx - r * 0.7} {cy - r}L{cx + r * 1.05} {cy}L{cx - r * 0.7} {cy + r}Z"
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {r * 2} 0a{r} {r} 0 1 0 {-r * 2} 0Z"


def figura(trazo: str, ojo: str, relleno_pupila: str | None, play: bool = False) -> str:
    """La «A» y el ojo; `relleno_pupila=None` deja la pupila como hueco (siluetas)."""
    s = (
        f'<path d="{A_TRAZO}" fill="none" stroke="{trazo}" stroke-width="{A_GROSOR}" '
        'stroke-linecap="round" stroke-linejoin="round"/>'
    )
    if relleno_pupila:
        s += (
            f'<path d="{OJO}" fill="{ojo}"/><path d="{pupila(play)}" fill="{relleno_pupila}" '
            f'stroke="{relleno_pupila}" stroke-width="{8 if play else 0}" stroke-linejoin="round"/>'
        )
    else:
        s += f'<path fill-rule="evenodd" fill="{ojo}" d="{OJO} {pupila(False)}"/>'
    return s


def svg(lienzo: int, contenido: str, escala: float = 1.0) -> str:
    """Centra el contenido (de 512) en un lienzo cuadrado, con la escala dada."""
    k = lienzo / 512 * escala
    d = (lienzo - 512 * k) / 2
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{lienzo}" height="{lienzo}" '
        f'viewBox="0 0 {lienzo} {lienzo}">{DEFS}<g transform="translate({d} {d}) scale({k})">{contenido}</g></svg>'
    )


def png(codigo: str, destino: Path, lado: int) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["rsvg-convert", "-w", str(lado), "-h", str(lado), "-o", str(destino)],
        input=codigo.encode(),
        check=True,
    )


# Tamaños por densidad: launcher antiguo (48 dp), capas adaptativas (108 dp) y notificación (24 dp).
DENSIDADES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}

# Dentro de los 66 dp seguros de la capa adaptativa (de 108): la figura ocupa ~65 %.
ESCALA_ADAPTATIVA = 0.62


def main() -> None:
    color = figura("url(#cian)", "url(#oro)", TINTA)
    color_play = figura("url(#cian)", "url(#oro)", TINTA, play=True)
    fondo = f'<rect width="512" height="512" rx="112" fill="url(#fondo)"/>'
    silueta = figura("#000", "#000", None)
    notificacion = figura("#fff", "#fff", None)

    for nombre, f in DENSIDADES.items():
        # Launcher para Android 7 (sin capas): cuadrado redondeado completo.
        png(svg(512, fondo + color, 0.86), RES / f"mipmap-{nombre}/ic_launcher.png", round(48 * f))
        # Android 8+: primer plano y monocromo sobre lienzo de 108 dp.
        png(svg(512, color, ESCALA_ADAPTATIVA), RES / f"mipmap-{nombre}/ic_launcher_foreground.png", round(108 * f))
        png(svg(512, silueta, ESCALA_ADAPTATIVA), RES / f"mipmap-{nombre}/ic_launcher_monochrome.png", round(108 * f))
        # Notificación: silueta blanca que Android tiñe.
        png(svg(512, notificacion, 0.9), RES / f"drawable-{nombre}/ic_stat_notify.png", round(24 * f))

    # Vista previa en grande para README y reseñas.
    png(svg(512, fondo + color, 0.86), RAIZ / "design/icon/argos-512.png", 512)
    # Logo dentro de la app (barra superior), con el *play* como pupila, a 3x de los 32 dp con que se muestra.
    png(svg(512, fondo + color_play, 0.86), RAIZ / "assets/images/argos_logo.png", 96)

    # Fondo de la capa adaptativa: el mismo degradado que el icono.
    (RES / "drawable/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'    <gradient android:angle="315" android:startColor="{FONDO_A}" android:endColor="{FONDO_B}" android:type="linear" />\n'
        "</shape>\n"
    )


if __name__ == "__main__":
    main()
