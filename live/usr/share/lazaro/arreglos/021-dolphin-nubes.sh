#!/bin/sh
# Titulo: Con Lázaro Nubes, Dolphin muestra si cada archivo está sincronizado, en la nube o solo en el equipo
# Instalacion: pendiente
#
# Lázaro Nubes pone un ícono de estado sobre cada archivo (diciembre de
# 2026). Los demás exploradores lo dibujan solos; Dolphin (Plasma)
# necesita un complemento compilado: el paquete lazaro-nubes-dolphin del
# repositorio de Lázaro. Sin Lázaro Nubes en marcha no hace nada.
#
# También corre en un sistema recién instalado ("Instalacion: pendiente"):
# la Completa lo pone desde el USB (lazaro-instalar), pero solo pidiéndolo
# con @lazaro recibe las versiones nuevas; la Ligera no lo trae.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"

# Sin Dolphin; si se instala después, se vuelve a mirar.
grep -qx 'P:dolphin' "$R/lib/apk/db/installed" 2>/dev/null || exit 11
grep -qx 'lazaro-nubes-dolphin@lazaro' "$R/etc/apk/world" 2>/dev/null && exit 10
# Todavía no está publicado para esta versión de Alpine: se vuelve a mirar.
ls "$R"/var/lib/lazaro-repositorio/x86_64/lazaro-nubes-dolphin-*.apk >/dev/null 2>&1 || exit 11

apk add lazaro-nubes-dolphin@lazaro || exit 1
exit 0
