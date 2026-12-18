#!/usr/bin/env python3
"""Genera el icono de Android y el logotipo de la cabecera con `rsvg-convert`.

    python3 design/icon/generar_iconos.py
"""

import subprocess
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
RES = RAIZ / "android/app/src/main/res"
FONDO = "#0B0B10"

# Cinta en cuatro planos. Los huecos del fotograma y el play son transparentes
# también en la versión monocroma del icono adaptativo.
PLANOS = (
    ("#2E0D8C", "M244 338Q244 322 251 315L450 388L243 488Z"),
    ("#CD90FC", "M251 316Q263 304 282 290L466 197L1056 414L747 505Z"),
    ("#3914A2", "M229 697L508 563L461 931L182 1034Z M294 722L375 702L366 782L284 802Z M277 863L359 841L350 921L267 942Z"),
    ("#A21BF4", "M1056 413L1005 763Q997 805 968 820L399 1029L466 637Q477 580 525 560Z M622 596L865 715L622 847Z"),
)

# Logotipo de la cabecera. Las letras son trazados para que la exportación no
# dependa de las fuentes instaladas en el equipo que genera los recursos.
LOGOTIPO = """
<path fill="#3B8A96" fill-rule="evenodd" d="
    M558 292C516 346 477 422 445 503C468 483 499 457 520 448
    C492 475 462 505 429 556C460 533 490 523 516 506
    C550 485 567 451 579 411C589 377 577 343 565 322Z
    M504 408Q528 365 567 366Q550 410 504 408Z"/>
<path fill="#7132A7" fill-rule="evenodd" d="
    M705 284C744 335 786 426 817 526C797 501 773 473 756 448
    C784 464 807 497 834 556C810 537 777 525 748 500
    C713 473 695 432 675 371C661 333 684 311 705 284Z
    M703 380Q745 373 766 412Q726 426 703 380Z"/>
<path fill="#B38FDB" d="
    M638 171C652 194 675 222 664 251C658 269 650 283 641 292
    C664 279 675 258 674 238C691 259 697 281 684 302
    C664 338 630 351 596 409C579 376 562 348 558 319
    C554 287 567 256 594 239C591 256 590 269 594 279
    C593 225 630 209 638 171Z"/>
<circle cx="536" cy="387" r="9.5" fill="#7410D5"/>
<circle cx="735" cy="397" r="9.5" fill="#7410D5"/>
<g fill="#F8F1E6">
  <path d="M609 415Q603 412 603 419V496Q603 504 609 500L673 463Q681 458 673 454Z"/>
  <path d="
    M840 271Q840 262 849 262H906V304C930 258 969 245 1012 262
    L993 325C955 310 908 327 908 386V519H840Z"/>
  <path fill-rule="evenodd" d="
    M1209 285V269Q1209 262 1217 262H1274V448C1274 540 1228 598 1151 598
    C1101 598 1055 591 1017 568L1049 516C1080 535 1110 544 1144 542
    C1181 537 1204 506 1204 465C1187 486 1162 492 1132 492
    C1060 492 1010 441 1010 374C1010 305 1064 255 1133 255C1168 255 1193 266 1209 285Z
    M1138 313C1102 313 1076 339 1076 373C1076 408 1102 434 1138 434
    C1174 434 1201 408 1201 373C1201 339 1174 313 1138 313Z"/>
  <path fill-rule="evenodd" d="
    M1420 255C1495 255 1552 311 1552 388C1552 463 1495 522 1420 522
    C1346 522 1289 463 1289 388C1289 312 1346 255 1420 255Z
    M1420 313C1383 313 1355 346 1355 388C1355 429 1383 464 1420 464
    C1458 464 1485 430 1485 388C1485 346 1458 313 1420 313Z"/>
  <path d="
    M1766 270L1730 322C1705 308 1677 308 1650 319C1634 326 1632 338 1645 346
    C1661 355 1697 357 1725 370C1757 384 1772 406 1772 435
    C1772 487 1731 521 1660 521C1616 521 1578 511 1549 495L1586 438
    C1610 453 1638 461 1665 461C1683 461 1696 454 1694 442
    C1692 430 1673 426 1644 421C1593 411 1567 389 1567 352
    C1567 299 1619 255 1682 255C1714 255 1741 261 1766 270Z"/>
</g>
"""


def svg(contenido: str, marco: str = "0 0 512 512") -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{marco}">{contenido}</svg>'


def cinta(escala: float, color: str | None = None) -> str:
    planos = "".join(
        f'<path fill="{color or relleno}" fill-rule="evenodd" d="{trazo}"/>'
        for relleno, trazo in PLANOS
    )
    return f'<g transform="translate(256 256) scale({escala}) translate(-619 -615)">{planos}</g>'


def png(codigo: str, destino: Path, ancho: int, alto: int | None = None) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["rsvg-convert", "-w", str(ancho), "-h", str(alto or ancho), "-o", str(destino)],
        input=codigo.encode(),
        check=True,
    )


DENSIDADES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}


def main() -> None:
    fondo = f'<rect width="512" height="512" rx="112" fill="{FONDO}"/>'
    launcher = svg(fondo + cinta(0.42))
    # La cinta queda dentro del círculo seguro de 66 dp en las capas de 108 dp.
    adaptativo = svg(cinta(0.24))
    monocromo = svg(cinta(0.24, "#000"))
    notificacion = svg(cinta(0.46, "#fff"))

    for nombre, f in DENSIDADES.items():
        png(launcher, RES / f"mipmap-{nombre}/ic_launcher.png", round(48 * f))
        png(adaptativo, RES / f"mipmap-{nombre}/ic_launcher_foreground.png", round(108 * f))
        png(monocromo, RES / f"mipmap-{nombre}/ic_launcher_monochrome.png", round(108 * f))
        png(notificacion, RES / f"drawable-{nombre}/ic_stat_notify.png", round(24 * f))

    png(launcher, RAIZ / "design/icon/argos-512.png", 512)
    png(svg(LOGOTIPO, "415 162 1372 453"), RAIZ / "assets/images/argos_logo.png", 360, 119)

    (RES / "drawable/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'    <solid android:color="{FONDO}" />\n'
        "</shape>\n"
    )


if __name__ == "__main__":
    main()
