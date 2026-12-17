#!/usr/bin/env python3
"""Revisa lo ya publicado en una Release antes de volver a firmar su índice.

    python3 repo/verificar-publicado.py CLAVE.pub CARPETA

CARPETA tiene los .apk bajados de la Release y su APKINDEX.tar.gz. Al
publicar, el workflow junta esos paquetes con los nuevos y firma un índice
nuevo con la clave de Lázaro: sin esta revisión, un .apk que alguien
subiera a mano a la Release quedaría firmado en el índice siguiente.

- El índice publicado tiene que estar firmado con CLAVE (la de los
  equipos, repo/lazaro.rsa.pub). Si no, error.
- Cada .apk que nombra el índice tiene que coincidir con él: la suma de su
  parte de control (C: del índice) y, dentro de ella, la de sus archivos
  (datahash). Si no, error: alguien cambió un paquete publicado.
- Un .apk que el índice no nombra se borra de CARPETA (y el workflow lo
  quita de la Release).
- Sin índice y sin paquetes (Release nueva): nada que revisar. Paquetes
  sin índice: error.

Sale con 0 si lo que queda en CARPETA es de confianza.
"""

import base64
import hashlib
import io
import os
import subprocess
import sys
import tarfile
import tempfile
import zlib


class Falla(Exception):
    pass


def miembros(datos):
    """Partes gzip de un archivo: [(bytes comprimidos, bytes sueltos)]."""
    salida = []
    pos = 0
    while pos < len(datos):
        d = zlib.decompressobj(31)
        try:
            suelto = d.decompress(datos[pos:]) + d.flush()
        except zlib.error as e:
            raise Falla(f"gzip dañado: {e}")
        if not d.eof:
            raise Falla("gzip cortado")
        usado = len(datos) - pos - len(d.unused_data)
        salida.append((datos[pos:pos + usado], suelto))
        pos += usado
    return salida


def tar_archivos(suelto):
    """Nombre y contenido de cada archivo de un tar (aunque le falte el
    final, como el de la firma de abuild-sign). Con tarfile, que entiende
    las cabeceras PAX (./PaxHeaders/...) y no se cae con una cabecera
    dañada: eso es una Falla."""
    archivos = {}
    try:
        with tarfile.open(fileobj=io.BytesIO(suelto + b"\0" * 1024), mode="r:") as t:
            for m in t:
                if not m.isfile():
                    continue
                f = t.extractfile(m)
                nombre = m.name[2:] if m.name.startswith("./") else m.name
                archivos[nombre] = f.read() if f else b""
    except (tarfile.TarError, ValueError, EOFError, OSError) as e:
        raise Falla(f"tar dañado: {e}")
    return archivos


def verificar_firma(clave, firmado, partes):
    """La primera parte es la firma (.SIGN.RSA.* con sha1 o .SIGN.RSA256.*
    con sha256) de `firmado`."""
    archivos = tar_archivos(partes[0][1])
    firmas = [n for n in archivos if n.startswith(".SIGN.RSA")]
    if len(firmas) != 1:
        raise Falla("sin firma")
    resumen = "-sha256" if firmas[0].startswith(".SIGN.RSA256.") else "-sha1"
    with tempfile.TemporaryDirectory() as t:
        f = os.path.join(t, "firma")
        d = os.path.join(t, "datos")
        open(f, "wb").write(archivos[firmas[0]])
        open(d, "wb").write(firmado)
        r = subprocess.run(["openssl", "dgst", resumen, "-verify", clave, "-signature", f, d],
                           capture_output=True)
    if r.returncode != 0:
        raise Falla("la firma no es de la clave de Lázaro")


def leer_indice(clave, ruta):
    datos = open(ruta, "rb").read()
    partes = miembros(datos)
    if len(partes) < 2:
        raise Falla("índice sin firma")
    verificar_firma(clave, b"".join(p[0] for p in partes[1:]), partes)
    texto = b"".join(p[1] for p in partes[1:])
    archivos = tar_archivos(texto)
    if "APKINDEX" not in archivos:
        raise Falla("índice sin APKINDEX")
    paquetes = {}
    actual = {}
    for linea in archivos["APKINDEX"].decode("utf-8", "replace").split("\n") + [""]:
        if not linea:
            if "P" in actual and "V" in actual and "C" in actual:
                paquetes[f"{actual['P']}-{actual['V']}.apk"] = actual["C"]
            actual = {}
        elif linea[1:2] == ":":
            actual[linea[0]] = linea[2:]
    return paquetes


def revisar_apk(ruta, suma):
    partes = miembros(open(ruta, "rb").read())
    # .apk: [firma,] control, datos.
    if len(partes) < 2:
        raise Falla("no es un .apk")
    control, datos = partes[-2], partes[-1]
    if not suma.startswith("Q1"):
        raise Falla(f"suma desconocida en el índice: {suma}")
    if "Q1" + base64.b64encode(hashlib.sha1(control[0]).digest()).decode() != suma:
        raise Falla("su parte de control no es la del índice")
    pkginfo = tar_archivos(control[1]).get(".PKGINFO", b"").decode("utf-8", "replace")
    datahash = [l.split("=", 1)[1].strip() for l in pkginfo.split("\n") if l.replace(" ", "").startswith("datahash=")]
    if len(datahash) != 1:
        raise Falla("sin datahash")
    if hashlib.sha256(datos[0]).hexdigest() != datahash[0]:
        raise Falla("sus archivos no son los firmados")


def main():
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    clave, carpeta = sys.argv[1], sys.argv[2]
    apks = sorted(a for a in os.listdir(carpeta) if a.endswith(".apk"))
    indice = os.path.join(carpeta, "APKINDEX.tar.gz")
    if not os.path.exists(indice):
        if apks:
            print(f"ERROR: la Release tiene paquetes pero no índice: {' '.join(apks)}", file=sys.stderr)
            return 1
        print("Sin índice ni paquetes publicados: nada que revisar.")
        return 0
    try:
        paquetes = leer_indice(clave, indice)
    except Falla as e:
        print(f"ERROR: el índice publicado no es de confianza: {e}", file=sys.stderr)
        return 1
    fallos = 0
    for a in apks:
        ruta = os.path.join(carpeta, a)
        if a not in paquetes:
            print(f"AVISO: {a} no está en el índice firmado: se descarta.")
            os.remove(ruta)
            continue
        try:
            revisar_apk(ruta, paquetes[a])
            print(f"  bien: {a}")
        except Falla as e:
            print(f"ERROR: {a}: {e}", file=sys.stderr)
            fallos += 1
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
