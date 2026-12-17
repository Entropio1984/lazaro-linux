#!/bin/sh
# Prueba de repo/verificar-publicado.py: lo ya publicado en una Release
# solo vuelve a firmarse si es de confianza. Arma, como abuild y
# abuild-sign, un índice y un paquete firmados con una clave de prueba, y
# los cambia de varias formas.
#
# Uso: sh pruebas/repositorio-publicado.sh   (necesita python3 y openssl)

set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
exec python3 - "$DIR" "$TMP" <<'PY'
import base64, gzip, hashlib, io, os, shutil, subprocess, sys, tarfile

DIR, TMP = sys.argv[1], sys.argv[2]
VER = os.path.join(DIR, "repo", "verificar-publicado.py")
n = fallos = 0

def ok(c, m):
    global n, fallos
    n += 1
    if c:
        print(f"ok   {n} {m}")
    else:
        fallos += 1
        print(f"FALLO {n} {m}", file=sys.stderr)

def clave(nombre):
    k = os.path.join(TMP, nombre)
    subprocess.run(["openssl", "genrsa", "-out", k, "2048"], check=True, capture_output=True)
    subprocess.run(["openssl", "rsa", "-in", k, "-pubout", "-out", k + ".pub"], check=True, capture_output=True)
    return k

def tar(archivos, cortar=False, pax=False):
    b = io.BytesIO()
    formato = tarfile.PAX_FORMAT if pax else tarfile.USTAR_FORMAT
    with tarfile.open(fileobj=b, mode="w", format=formato) as t:
        for nombre, datos in archivos.items():
            i = tarfile.TarInfo(nombre)
            i.size = len(datos)
            if pax:  # como GNU tar: una cabecera extendida antes del archivo
                i.pax_headers = {"mtime": "1765000000.5"}
            t.addfile(i, io.BytesIO(datos))
    datos = b.getvalue()
    if cortar:  # abuild-tar --cut: sin los bloques del final
        datos = datos.rstrip(b"\0")
        datos += b"\0" * (-len(datos) % 512)
    return datos

def gz(datos):
    return gzip.compress(datos, mtime=0)

def firma(k, datos, sha256=False, pax=False):
    f = os.path.join(TMP, "a-firmar")
    open(f, "wb").write(datos)
    s = subprocess.run(["openssl", "dgst", "-sha256" if sha256 else "-sha1", "-sign", k, f],
                       check=True, capture_output=True).stdout
    nombre = (".SIGN.RSA256." if sha256 else ".SIGN.RSA.") + "lazaro.rsa.pub"
    return gz(tar({nombre: s}, cortar=True, pax=pax))

def paquete(k, nombre, ver, contenido):
    datos = gz(tar({"usr/bin/" + nombre: contenido}))
    pkginfo = f"pkgname = {nombre}\npkgver = {ver}\ndatahash = {hashlib.sha256(datos).hexdigest()}\n"
    control = gz(tar({".PKGINFO": pkginfo.encode()}, cortar=True))
    suma = "Q1" + base64.b64encode(hashlib.sha1(control).digest()).decode()
    return firma(k, control) + control + datos, control, datos, suma

def cuerpo_indice(entradas):
    texto = "".join(f"C:{c}\nP:{p}\nV:{v}\nA:x86_64\n\n" for p, v, c in entradas)
    return gz(tar({"DESCRIPTION": b"prueba", "APKINDEX": texto.encode()}))

def indice(k, entradas, sha256=False):
    cuerpo = cuerpo_indice(entradas)
    return firma(k, cuerpo, sha256) + cuerpo

def correr(carpeta, k):
    r = subprocess.run([sys.executable, VER, k + ".pub", carpeta], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr

K = clave("lazaro.rsa")
OTRA = clave("otra.rsa")
apk, control, datos, suma = paquete(K, "lazaro-herramientas", "0.3-r1", b"bien")

def armar(nombre, archivos):
    c = os.path.join(TMP, nombre)
    os.makedirs(c)
    for a, b in archivos.items():
        open(os.path.join(c, a), "wb").write(b)
    return c

idx = indice(K, [("lazaro-herramientas", "0.3-r1", suma)])
rc, s = correr(armar("bien", {"APKINDEX.tar.gz": idx, "lazaro-herramientas-0.3-r1.apk": apk}), K)
ok(rc == 0 and "bien: lazaro-herramientas-0.3-r1.apk" in s, "índice y paquete firmados: de confianza")

idx256 = indice(K, [("lazaro-herramientas", "0.3-r1", suma)], sha256=True)
rc, s = correr(armar("sha256", {"APKINDEX.tar.gz": idx256, "lazaro-herramientas-0.3-r1.apk": apk}), K)
ok(rc == 0, "también con la firma sha256 (.SIGN.RSA256)")

rc, s = correr(armar("nueva", {}), K)
ok(rc == 0, "Release nueva (sin nada): nada que revisar")

rc, s = correr(armar("sin-indice", {"lazaro-herramientas-0.3-r1.apk": apk}), K)
ok(rc == 1, "paquetes sin índice: error")

rc, s = correr(armar("otra-clave", {"APKINDEX.tar.gz": indice(OTRA, [("lazaro-herramientas", "0.3-r1", suma)]),
                                    "lazaro-herramientas-0.3-r1.apk": apk}), K)
ok(rc == 1 and "no es de la clave" in s, "índice firmado con otra clave: error")

# La firma del índice bueno, pegada a otro índice.
bueno = cuerpo_indice([("lazaro-herramientas", "0.3-r1", suma)])
cambiado = firma(K, bueno) + cuerpo_indice([("lazaro-herramientas", "0.3-r1", suma), ("intruso", "1-r0", suma)])
rc, s = correr(armar("indice-cambiado", {"APKINDEX.tar.gz": cambiado}), K)
ok(rc == 1, "índice cambiado después de firmarlo: error")

c = armar("intruso", {"APKINDEX.tar.gz": idx, "lazaro-herramientas-0.3-r1.apk": apk,
                      "lazaro-herramientas-9.9-r9.apk": paquete(OTRA, "lazaro-herramientas", "9.9-r9", b"malo")[0]})
rc, s = correr(c, K)
ok(rc == 0 and not os.path.exists(os.path.join(c, "lazaro-herramientas-9.9-r9.apk"))
   and os.path.exists(os.path.join(c, "lazaro-herramientas-0.3-r1.apk")),
   "un .apk que el índice no nombra se descarta")

malos_datos = gz(tar({"usr/bin/lazaro-herramientas": b"malo"}))
rc, s = correr(armar("datos", {"APKINDEX.tar.gz": idx,
                               "lazaro-herramientas-0.3-r1.apk": firma(K, control) + control + malos_datos}), K)
ok(rc == 1 and "sus archivos" in s, "paquete con otros archivos (mismo control): error")

otro = paquete(K, "lazaro-herramientas", "0.3-r1", b"otro")[0]
rc, s = correr(armar("control", {"APKINDEX.tar.gz": idx, "lazaro-herramientas-0.3-r1.apk": otro}), K)
ok(rc == 1 and "control" in s, "paquete cambiado entero, aunque firmado: error")

# Firma con cabeceras PAX (./PaxHeaders/...), como la de GNU tar.
idx_pax = firma(K, bueno, pax=True) + bueno
rc, s = correr(armar("pax", {"APKINDEX.tar.gz": idx_pax, "lazaro-herramientas-0.3-r1.apk": apk}), K)
ok(rc == 0, "firma con cabeceras PAX: se lee igual")

# Cabecera de tar dañada (tamaño que no es un número): error, no un cuelgue.
roto = bytearray(tar({"APKINDEX": b"x"}))
roto[124:136] = b"zzzzzzzzzzz\0"
roto_idx = firma(K, gz(bytes(roto))) + gz(bytes(roto))
rc, s = correr(armar("tar-roto", {"APKINDEX.tar.gz": roto_idx}), K)
ok(rc == 1 and "Traceback" not in s, "tar dañado: error claro, sin cuelgue")

if fallos:
    print(f"\n{fallos} de {n} pruebas fallaron.", file=sys.stderr)
    sys.exit(1)
print(f"\nLas {n} pruebas pasaron.")
PY
