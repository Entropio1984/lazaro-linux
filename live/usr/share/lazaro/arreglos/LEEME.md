# Arreglos de Lázaro

Aquí van las mejoras que tienen que llegar a los equipos **ya instalados**
y que no son un programa nuevo, sino un cambio en el sistema: activar un
servicio, poner una tarea, corregir un archivo de configuración.

Los programas de Lázaro (Bienvenida, Afinador, Diagnóstico...) no
necesitan arreglo: se actualizan solos con el paquete
`lazaro-herramientas`. Un arreglo hace falta cuando el cambio está en lo
que se hace **una sola vez al instalar**, sobre todo en
`desktop-postinstall.sh`.

## Cómo llegan

1. El archivo se fusiona en `main`. Ahí todavía no llega a nadie.
2. Al sacar la próxima **versión numerada** (Actions → "Sacar una
   versión"), GitHub arma `lazaro-herramientas` con él adentro, lo firma
   y lo publica en el repositorio de Lázaro. Las mejoras llegan a los
   equipos instalados solo con las versiones, todas las de esa versión
   juntas (decisión de Julián, 2026-11-16).
3. En cada equipo, "Actualizar el sistema" instala el paquete y después
   corre `lazaro-arreglos --aplicar`, que ejecuta los arreglos que ese
   equipo todavía no tiene, en orden y una sola vez.
4. Al terminar, la ventana muestra el título de cada arreglo aplicado.

Nadie elige nada. Lo aplicado queda anotado en `/var/lib/lazaro/arreglos`
y el detalle en `/var/log/lazaro-arreglos.log`.

## Cómo escribir uno

Un archivo `NNN-nombre.sh` con el número siguiente al último (nunca se
reutiliza ni se cambia un número ya publicado):

```sh
#!/bin/sh
# Titulo: Lo que se hizo, dicho para quien usa el equipo
#
# Por qué hace falta y qué cambio de la instalación copia.

# ¿Hace falta en este equipo? Si no, 10 (se anota y no se vuelve a
# mirar). Si hoy no aplica pero más adelante podría (falta un programa
# que la persona puede instalar después), 11: se vuelve a mirar.
[ -e /etc/algo ] || exit 10
# El cambio. Si no se puede ahora (sin internet), cualquier otro número:
# se intenta de nuevo en la próxima actualización.
hacer_algo || exit 1
exit 0
```

Reglas:

- **Primero la instalación.** El arreglo se agrega después (o junto con)
  el cambio en `desktop-postinstall.sh` o en la ISO. Un sistema recién
  instalado anota todos los arreglos de su ISO como hechos, sin correrlos.
  La excepción es un arreglo que instala algo del repositorio de Lázaro:
  al instalar, ese repositorio todavía no existe. Con la línea
  `# Instalacion: pendiente` debajo del título, el instalador no lo anota y
  corre también en el sistema nuevo, en el primer arranque con internet
  (por ejemplo `021-dolphin-nubes.sh`).
- **Que pueda correr dos veces** sin romper nada, y que no dependa de
  otro arreglo.
- **Solo reparaciones.** Nada de gustos (fondos, temas, paneles): lo que
  la persona ajustó no se toca.
- **Un arreglo publicado no se edita.** Ya corrió en los equipos: para
  corregirlo se escribe otro.
- **Título traducido.** `python3 traducciones/extraer.py --actualizar` lo
  agrega a los archivos de idiomas; hay que traducirlo ahí.
- **Una prueba** en `pruebas/arreglos.sh`.
- **Con apk directo.** Los arreglos corren con el turno de apk de Lázaro
  ya tomado (`/run/lazaro-apk.lock`): un arreglo no llama a programas de
  Lázaro que esperan ese turno (Controladores, Flathub, NVIDIA...),
  porque se esperarían para siempre.

## Cuando cambia la versión de Alpine

Cambiar `ALPINE_BRANCH` en `config.env` (v3.24 → v3.25) cambia las ISO
nuevas, pero los equipos ya instalados siguen con lo que hizo su
instalación vieja. "Actualizar el sistema" los hace saltar de versión de
Alpine; lo que la instalación nueva hace distinto (un servicio en otro
orden, un archivo de configuración) tiene que llegarles con un arreglo.

En cada cambio de versión:

1. Mirar qué cambió en la instalación (`lazaro-instalar`,
   `desktop-postinstall.sh`, la ISO) para que funcione con la versión
   nueva, y escribir el arreglo de cada cosa.
2. Anotar la versión y sus arreglos en `VERSIONES-ALPINE` (o "-" si no
   cambió nada). `pruebas/arreglos.sh` falla mientras la versión de
   `config.env` no tenga su línea, y también si un orden de arranque
   (`rc_before`) que pone `lazaro-instalar` no lo pone ningún arreglo.
3. Cambiar la versión de respaldo de `lazaro-repositorio` (la prueba lo
   revisa).

Lo demás es automático:

- `lazaro-repositorio` usa la Release de la versión de Alpine que el
  equipo tiene de verdad (`/etc/alpine-release`), no la de su ISO. Si esa
  Release todavía no existe, usa la de la ISO.
- Al sacar una versión de Lázaro, las herramientas (con los arreglos) se
  publican en la Release de la versión nueva y también en las de las
  anteriores, para los equipos que todavía no saltaron.
- Cuando "Actualizar el sistema" salta de versión de Alpine, vuelve a
  traer el repositorio de Lázaro (ya el de la versión nueva) e instala lo
  de ahí antes de aplicar los arreglos.

Lo grande (cambiar de kernel, los ajustes del Afinador) no va aquí: sigue
siendo decisión de la persona, desde su propio botón.
