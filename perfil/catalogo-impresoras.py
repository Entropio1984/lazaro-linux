#!/usr/bin/env python3
"""Arma el catálogo de impresoras de Lázaro Impresoras (impresoras.tsv)
con los modelos que traen los controladores de Alpine.

  python3 perfil/catalogo-impresoras.py CARPETA > impresoras.tsv

CARPETA tiene un subdirectorio por paquete, con el paquete descomprimido
(hplip, hplip-ppd, epson-inkjet-printer-escpr, brlaser, splix,
gutenprint-cups) y, si existe, gutenprint.txt, la salida de
"gutenprint.5.3 list". Lo usa
perfil/catalogo-impresoras.sh (al compilar la ISO y el paquete
lazaro-herramientas).

Una línea por modelo (separado por tabuladores):
  marca  modelo  nivel  alternativas  escáner  nota
nivel: total (controlador propio), basico (Gutenprint) o atencion (HP que
pide el complemento cerrado de HP, que no funciona en Alpine/musl).
alternativas: "paquete|nombre del controlador" separadas por ";", de la
mejor a la última (el plan B de la ventana).
"""

import configparser
import glob
import gzip
import os
import re
import shlex
import sys

# Las mismas reglas de nombres que la ventana.
import importlib.machinery  # noqa: E402
import importlib.util  # noqa: E402

_ruta = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "live", "usr", "sbin", "lazaro-impresoras")
_cargador = importlib.machinery.SourceFileLoader("lazaro_impresoras", _ruta)
_spec = importlib.util.spec_from_loader("lazaro_impresoras", _cargador)
li = importlib.util.module_from_spec(_spec)
_cargador.exec_module(li)

# Controlador propio de cada marca (primero) y Gutenprint (después).
PROPIO = {
    "HP": ["hplip", "hplip-ppd"],
    "Epson": ["epson-inkjet-printer-escpr"],
    "Brother": ["brlaser"],
    "Samsung": ["splix"],
    "Xerox": ["splix"],
    "Dell": ["splix"],
}
MINIMOS = {"hplip": 300, "epson-inkjet-printer-escpr": 50, "brlaser": 10, "splix": 10,
           "gutenprint-cups": 500}
# Nombres que indican impresora con escáner.
# Epson serie L: las L3xxx a L6xxx, L2xx, L35x-L39x, L4xx y L5xx tienen
# escáner; L1xx, L1xxx, L31x y L8xx solo imprimen.
MULTIFUNCION = re.compile(r"all-in-one|\bmfp\b|\bmfc-|\bdcp-|\bscx-|\bclx-.*fn|officejet|"
                          r"pixma (mg|mx|ts|tr|g\d)|\bet-\d|ecotank|workforce|"
                          r"\bl([3-6]\d{3}|2\d\d|3[5-9]\d|[45]\d\d)\b", re.I)


def limpiar(nombre):
    n = re.sub(r"\s+-\s+CUPS\+Gutenprint.*$", "", nombre, flags=re.I)
    n = n.split(",")[0]
    n = re.sub(r"\s+(Simplified|Foomatic.*)$", "", n, flags=re.I)
    return " ".join(n.split())


def abrir(ruta):
    if ruta.endswith(".gz"):
        return gzip.open(ruta, "rt", encoding="utf-8", errors="replace")
    return open(ruta, encoding="utf-8", errors="replace")


def modelos_ppd(carpeta):
    """(fabricante, nombre) de cada PPD del paquete."""
    r = []
    for ruta in glob.glob(os.path.join(carpeta, "**", "*.ppd*"), recursive=True):
        fab = nick = modelo = ""
        try:
            with abrir(ruta) as f:
                for linea in f:
                    m = re.match(r'\*(Manufacturer|NickName|ModelName):\s*"([^"]*)"', linea)
                    if m:
                        if m.group(1) == "Manufacturer":
                            fab = m.group(2)
                        elif m.group(1) == "NickName":
                            nick = m.group(2)
                        else:
                            modelo = m.group(2)
                    if fab and nick and modelo:
                        break
        except (OSError, EOFError):
            continue
        if nick or modelo:
            r.append((fab, limpiar(nick or modelo)))
    return r


def sin_comentario(linea):
    """La línea de un .drv sin su comentario "//", sin tocar lo que está
    entre comillas (por ejemplo "http://...")."""
    comillas = False
    escapado = False
    for i, c in enumerate(linea):
        if escapado:
            escapado = False
        elif c == "\\" and comillas:
            escapado = True  # \" dentro de un texto no lo cierra
        elif c == '"':
            comillas = not comillas
        elif c == "/" and not comillas and linea[i + 1:i + 2] == "/":
            return linea[:i]
    return linea


# Un texto entre comillas de un .drv, con sus \" adentro.
_TEXTO = r'"((?:\\.|[^"\\])*)"'
DIRECTIVA = re.compile(r'^\s*(Manufacturer|ModelName|NickName)\s+' + _TEXTO)
ATRIBUTO = re.compile(r'^\s*Attribute\s+"NickName"\s+' + _TEXTO + r'\s+' + _TEXTO)


def sin_escapes(texto):
    return re.sub(r"\\(.)", r"\1", texto)


def modelos_drv(carpeta):
    """(fabricante, nombre) de los archivos .drv (la descripción de
    controladores de CUPS: bloques { } que heredan el fabricante)."""
    r = []
    for ruta in glob.glob(os.path.join(carpeta, "**", "*.drv"), recursive=True):
        pila = [{}]
        try:
            f = open(ruta, encoding="utf-8", errors="replace")
        except OSError:
            continue
        with f:
            for linea in f:
                linea = sin_comentario(linea)
                m = DIRECTIVA.match(linea)
                if m:
                    pila[-1][m.group(1)] = sin_escapes(m.group(2))
                m = ATRIBUTO.match(linea)
                if m:
                    pila[-1]["NickName"] = sin_escapes(m.group(2))
                sin_texto = re.sub(r'"(?:\\.|[^"\\])*"', "", linea)
                for c in sin_texto:
                    if c == "{":
                        pila.append({})
                    elif c == "}" and len(pila) > 1:
                        b = pila.pop()
                        if "ModelName" in b:
                            fab = b.get("Manufacturer") or next(
                                (x["Manufacturer"] for x in reversed(pila) if "Manufacturer" in x), "")
                            nombre = b.get("NickName") or b["ModelName"]
                            if fab and not nombre.lower().startswith(fab.lower()[:2]):
                                nombre = fab + " " + nombre
                            r.append((fab, limpiar(nombre)))
    return r


def modelos_gutenprint(ruta):
    r = []
    try:
        f = open(ruta, encoding="utf-8", errors="replace")
    except OSError:
        return r
    with f:
        for linea in f:
            try:
                c = shlex.split(linea)
            except ValueError:
                continue
            if len(c) < 4 or c[0].endswith("/expert"):
                continue
            r.append((c[2], limpiar(c[3])))
    return r


def hp_complemento(carpeta):
    """Modelos de HP que piden el complemento cerrado (plugin=1) y los que
    tienen escáner, según models.dat de hplip."""
    plugin, escaner = set(), set()
    for ruta in glob.glob(os.path.join(carpeta, "**", "models.dat"), recursive=True):
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            with open(ruta, encoding="utf-8", errors="replace") as f:
                cp.read_file(f)
        except (OSError, configparser.Error):
            continue
        for s in cp.sections():
            d = cp[s]
            nombres = [s] + [v for k, v in d.items() if re.fullmatch(r"model\d+", k)]
            claves = {clave_hp(n.replace("_", " ")) for n in nombres}
            if d.get("plugin", "0").strip() == "1":
                plugin |= claves
            if d.get("scan-type", "0").strip() not in ("0", ""):
                escaner |= claves
    return plugin, escaner


def clave_hp(nombre):
    """El modelo de HP sin la marca ni "series": "HP DeskJet 2130 Series"
    y "deskjet_2130_series" dan lo mismo."""
    c = li.compacto(nombre)
    for p in ("hewlettpackard", "hp"):
        if c.startswith(p):
            c = c[len(p):]
    return re.sub(r"(series|serie)$", "", c)


def main(carpeta):
    fuentes = {
        "hplip": modelos_drv(os.path.join(carpeta, "hplip")) + modelos_ppd(os.path.join(carpeta, "hplip")),
        "hplip-ppd": modelos_ppd(os.path.join(carpeta, "hplip-ppd")),
        "epson-inkjet-printer-escpr": modelos_ppd(os.path.join(carpeta, "epson-inkjet-printer-escpr")),
        "brlaser": modelos_drv(os.path.join(carpeta, "brlaser")) + modelos_ppd(os.path.join(carpeta, "brlaser")),
        "splix": modelos_ppd(os.path.join(carpeta, "splix")) + modelos_drv(os.path.join(carpeta, "splix")),
        "gutenprint-cups": modelos_gutenprint(os.path.join(carpeta, "gutenprint.txt"))
        + [m for m in modelos_ppd(os.path.join(carpeta, "gutenprint-cups"))],
    }
    errores = []
    for p, minimo in MINIMOS.items():
        n = len(fuentes[p])
        print("%s: %d modelos" % (p, n), file=sys.stderr)
        if n < int(os.environ.get("LAZARO_CATALOGO_MINIMO", minimo)):
            errores.append("%s: %d modelos (se esperaban al menos %d)" % (p, n, minimo))
    if errores:
        for e in errores:
            print("ERROR: " + e, file=sys.stderr)
        return 1
    plugin, escaner_hp = hp_complemento(os.path.join(carpeta, "hplip"))

    # Los fabricantes que declaran los controladores: solo una de estas
    # marcas puede cambiar la marca por la primera palabra del nombre.
    fabricantes = set(li.MARCAS) | {li.normalizar_marca(f) for lista in fuentes.values() for f, _n in lista if f}
    fabricantes -= {"", "Generic"}  # "Generic PCL..." no es una marca
    modelos = {}
    for paquete, lista in fuentes.items():
        for fab, nombre in lista:
            if not nombre.split():
                continue
            marca = li.normalizar_marca(fab)
            primera = li.normalizar_marca(nombre.split()[0])
            # "Generic" (PCL, PostScript...) no es una marca de impresora:
            # un controlador genérico solo entra si el nombre trae una marca
            # conocida.
            if marca == "Generic":
                if primera not in fabricantes:
                    continue
                marca = ""
            primera = "" if primera == "Generic" else primera
            if primera in fabricantes and primera != marca and \
                    not (marca == "HP" and nombre.lower().startswith("hewlett")):
                # El nombre es de otra marca conocida (pasa en Gutenprint
                # con equipos de marca blanca): manda el nombre. Un nombre
                # sin marca ("ML-2160") no la cambia.
                marca = primera
            marca = marca or primera
            if not marca:
                continue
            base = li.compacto(nombre)
            for prefijo in (li.compacto(marca), "hewlettpackard"):
                if base.startswith(prefijo):
                    base = base[len(prefijo):]
            base = re.sub(r"(series|serie)$", "", base)
            if not base:
                continue
            e = modelos.setdefault((marca, base), {"marca": marca, "nombres": {}, "alt": []})
            e["nombres"].setdefault(paquete, nombre)
            if (paquete, nombre) not in e["alt"]:
                e["alt"].append((paquete, nombre))

    lineas = []
    for (marca, base), e in modelos.items():
        propios = PROPIO.get(marca, [])
        orden = {p: i for i, p in enumerate(propios + ["gutenprint-cups"])}
        alt = sorted(e["alt"], key=lambda x: orden.get(x[0], 50))
        nota = ""
        escaner = False
        if marca == "HP":
            c = clave_hp(e["nombres"].get("hplip") or alt[0][1])
            if c in plugin:
                nota = "hp-plugin"
                alt = [a for a in alt if not a[0].startswith("hplip")] or alt
            escaner = c in escaner_hp
        if nota == "hp-plugin" and alt[0][0].startswith("hplip"):
            nivel = "atencion"
        elif alt[0][0] == "gutenprint-cups":
            nivel = "basico"
        else:
            nivel = "total"
        nombre = e["nombres"].get(alt[0][0]) or alt[0][1]
        escaner = escaner or bool(MULTIFUNCION.search(nombre))
        alt_txt = ";".join("%s|%s" % (p, n.replace(";", " ").replace("|", " ")) for p, n in alt[:4])
        lineas.append((marca, nombre, nivel, alt_txt, "si" if escaner else "no", nota))
    lineas.sort(key=lambda x: (x[0].lower(), li.fichas(x[1])))
    print("# Catálogo de Lázaro Impresoras: marca, modelo, nivel, alternativas, escáner, nota")
    for l in lineas:
        print("\t".join(x.replace("\t", " ") for x in l))
    print("modelos en el catálogo: %d" % len(lineas), file=sys.stderr)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
