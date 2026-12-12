#!/usr/bin/env python3
"""Vuelve a firmar el repositorio de una ISO de Lázaro (lo que queda en el
USB) con la llave oficial, para que un equipo ya instalado lo acepte y
pueda instalar programas desde el USB sin internet.

    repo/firmar-usb.py salida/lazaro-linux-*.iso

build.sh firma el índice (apks/<arquitectura>/APKINDEX.tar.gz) con la
llave de la caché. Este programa corre aparte, después de compilar, sin
nada más corriendo: así la llave privada oficial nunca entra a la
compilación (ni a los programas que baja, ni a los paquetes que instala).

- Con LAZARO_APK_KEY (el secreto de GitHub, solo en main y versiones)
  firma con la oficial; su mitad pública tiene que ser repo/lazaro.rsa.pub.
- Sin ella, con LAZARO_FIRMA_USB=oficial, se niega (una ISO para publicar
  no puede salir sin la firma oficial).
- Sin ella, firma con la llave de prueba de un solo uso que build.sh dejó
  junto a la ISO (llave-usb-prueba.rsa), en la que solo confía esa ISO.

Quita las firmas viejas del índice, pone la nueva (como abuild-sign:
.SIGN.RSA256.<llave>.pub, SHA-256), reemplaza el archivo dentro de la ISO con
xorriso conservando el arranque (BIOS y UEFI), rehace el .sha256 y borra
la llave privada de prueba.
"""

import gzip
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zlib

DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OFICIAL_PUB = os.path.join(DIR, "repo", "lazaro.rsa.pub")
ARQUITECTURAS = ("x86_64", "x86")


def die(msg):
    sys.exit("firmar-usb: ERROR: %s" % msg)


def correr(*orden, **kw):
    return subprocess.run(orden, check=True, **kw)


def miembros_gzip(datos):
    """Parte un .tar.gz concatenado (así es un APKINDEX firmado) en sus
    trozos gzip: [(bytes comprimidos, bytes descomprimidos), ...]."""
    trozos = []
    while datos:
        d = zlib.decompressobj(16 + zlib.MAX_WBITS)
        plano = d.decompress(datos) + d.flush()
        if not d.eof:
            raise ValueError("gzip cortado")
        usado = len(datos) - len(d.unused_data)
        trozos.append((datos[:usado], plano))
        datos = d.unused_data
    return trozos


def es_firma(plano):
    """Si un trozo descomprimido es un tar con solo firmas (.SIGN.*). El
    tar de abuild-sign viene sin cierre y, con el tar de Alpine, con
    cabeceras PAX (./PaxHeaders/...): se lee con tarfile."""
    try:
        with tarfile.open(fileobj=io.BytesIO(plano + b"\0" * 1024), mode="r:") as t:
            nombres = t.getnames()
    except tarfile.TarError:
        return False
    return bool(nombres) and all(n.startswith(".SIGN.") for n in nombres)


def sin_firmas(indice):
    trozos = miembros_gzip(indice)
    while trozos and es_firma(trozos[0][1]):
        trozos.pop(0)
    if not trozos:
        die("el índice no tiene contenido")
    resto = b"".join(c for c, _ in trozos)
    # Lo que queda tiene que ser un tar con APKINDEX.
    with tarfile.open(fileobj=io.BytesIO(resto), mode="r:gz") as t:
        if "APKINDEX" not in t.getnames():
            die("el índice no tiene APKINDEX")
    return resto


def bloque_firma(nombre, firma):
    """El trozo gzip de la firma: un tar sin el cierre (abuild-tar --cut)."""
    ti = tarfile.TarInfo(".SIGN.RSA256." + nombre)
    ti.size = len(firma)
    ti.mode = 0o644
    ti.uid = ti.gid = 0
    ti.uname = ti.gname = ""
    ti.mtime = 0
    tar = ti.tobuf(format=tarfile.GNU_FORMAT) + firma
    tar += b"\0" * (-len(tar) % 512)
    return gzip.compress(tar, compresslevel=9, mtime=0)


def firmar_indice(indice, llave, pub, nombre, tmp):
    resto = sin_firmas(indice)
    ruta = os.path.join(tmp, "indice.tar.gz")
    with open(ruta, "wb") as f:
        f.write(resto)
    firma = os.path.join(tmp, "firma")
    correr("openssl", "dgst", "-sha256", "-sign", llave, "-out", firma, ruta)
    correr("openssl", "dgst", "-sha256", "-verify", pub, "-signature", firma, ruta,
           stdout=subprocess.DEVNULL)
    with open(firma, "rb") as f:
        nuevo = bloque_firma(nombre, f.read()) + resto
    # Una sola firma, la nueva, y después el índice.
    trozos = miembros_gzip(nuevo)
    if sum(es_firma(p) for _, p in trozos) != 1 or not es_firma(trozos[0][1]):
        die("el índice firmado no quedó con una sola firma")
    return nuevo


def volumen(iso):
    r = subprocess.run(["xorriso", "-indev", iso, "-pvd_info"],
                       capture_output=True, text=True, check=True)
    for linea in r.stdout.splitlines():
        if linea.startswith("Volume Id"):
            return linea.split(":", 1)[1].strip()
    return ""


def extraer(iso, ruta_iso, destino):
    r = subprocess.run(["xorriso", "-osirrox", "on", "-indev", iso,
                        "-extract", ruta_iso, destino],
                       capture_output=True)
    return r.returncode == 0 and os.path.isfile(destino)


def firmar_iso(iso, llave, pub, nombre):
    with tempfile.TemporaryDirectory() as tmp:
        original = os.path.join(tmp, "APKINDEX.tar.gz")
        for arq in ARQUITECTURAS:
            dentro = "/apks/%s/APKINDEX.tar.gz" % arq
            if extraer(iso, dentro, original):
                break
        else:
            die("%s no tiene apks/<arquitectura>/APKINDEX.tar.gz" % iso)
        with open(original, "rb") as f:
            nuevo = firmar_indice(f.read(), llave, pub, nombre, tmp)
        ruta_nuevo = os.path.join(tmp, "nuevo.tar.gz")
        with open(ruta_nuevo, "wb") as f:
            f.write(nuevo)

        vol = volumen(iso)
        # Una carpeta propia junto a la ISO (mismo disco, para os.replace):
        # dos firmas a la vez no se pisan la copia.
        carpeta = tempfile.mkdtemp(prefix=os.path.basename(iso) + ".firmando.",
                                   dir=os.path.dirname(os.path.abspath(iso)))
        salida = os.path.join(carpeta, os.path.basename(iso))
        try:
            # "replay" vuelve a poner el arranque tal como estaba (El Torito,
            # el MBR híbrido y la partición EFI).
            r = subprocess.run(["xorriso", "-indev", iso, "-outdev", salida,
                                "-boot_image", "any", "replay",
                                "-map", ruta_nuevo, dentro],
                               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
            if r.returncode != 0:
                error = r.stderr.decode("utf-8", "replace").splitlines()[-15:]
                print("\n".join(error), file=sys.stderr)
                die("xorriso no pudo escribir la ISO firmada (¿falta espacio en disco?)")
            if volumen(salida) != vol:
                die("la ISO firmada cambió de nombre de volumen")
            revisado = os.path.join(tmp, "revisado.tar.gz")
            if not extraer(salida, dentro, revisado) or open(revisado, "rb").read() != nuevo:
                die("el índice dentro de la ISO firmada no es el esperado")
            os.replace(salida, iso)
        finally:
            # Pase lo que pase, sin dejar la copia a medias (en la Completa,
            # varios GB).
            shutil.rmtree(carpeta, ignore_errors=True)

    h = hashlib.sha256()
    with open(iso, "rb") as f:
        for bloque in iter(lambda: f.read(1 << 20), b""):
            h.update(bloque)
    with open(iso + ".sha256", "w") as f:
        f.write("%s  %s\n" % (h.hexdigest(), os.path.basename(iso)))
    print("firmar-usb: %s firmado con %s (%s)" % (os.path.basename(iso), nombre, dentro))


def main(isos):
    if not isos:
        die("uso: firmar-usb.py ISO...")
    clave = os.environ.pop("LAZARO_APK_KEY", "")
    with tempfile.TemporaryDirectory() as tmp:
        os.chmod(tmp, 0o700)
        prueba = []
        if clave:
            llave = os.path.join(tmp, "lazaro.rsa")
            fd = os.open(llave, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
            with os.fdopen(fd, "w") as f:
                f.write(clave.strip() + "\n")
            pub = os.path.join(tmp, "lazaro.rsa.pub")
            if subprocess.run(["openssl", "rsa", "-in", llave, "-pubout", "-out", pub],
                              capture_output=True).returncode != 0:
                die("LAZARO_APK_KEY no es una clave RSA válida")
            if open(pub, "rb").read() != open(OFICIAL_PUB, "rb").read():
                die("LAZARO_APK_KEY no corresponde a repo/lazaro.rsa.pub: los equipos rechazarían el USB")
            nombre = "lazaro.rsa.pub"
        elif os.environ.get("LAZARO_FIRMA_USB") == "oficial":
            die("falta LAZARO_APK_KEY: una ISO para publicar tiene que llevar el USB firmado con la llave oficial")
        else:
            carpeta = os.path.dirname(os.path.abspath(isos[0]))
            llave = os.path.join(carpeta, "llave-usb-prueba.rsa")
            pub = llave + ".pub"
            if not (os.path.isfile(llave) and os.path.isfile(pub)):
                die("no está %s (la deja build.sh fuera de main y las versiones)" % llave)
            nombre = "lazaro-usb-prueba.rsa.pub"
            prueba = [llave]
            print("firmar-usb: AVISO: sin LAZARO_APK_KEY; se firma con la llave de prueba de esta ISO")
        for iso in isos:
            firmar_iso(iso, llave, pub, nombre)
        for p in prueba:
            os.unlink(p)


if __name__ == "__main__":
    main(sys.argv[1:])
