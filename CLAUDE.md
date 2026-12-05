# Lázaro Linux: reglas para quien trabaje en este repositorio

- **Cambio de versión de Alpine** (`ALPINE_BRANCH` en `config.env`): no
  basta con la ISO. Todo lo que la instalación nueva hace distinto tiene
  que llegar también a los equipos ya instalados, con un arreglo en
  `live/usr/share/lazaro/arreglos/`, anotado en `VERSIONES-ALPINE`. Los
  pasos están en `live/usr/share/lazaro/arreglos/LEEME.md`, "Cuando
  cambia la versión de Alpine"; `pruebas/arreglos.sh` falla si falta.
- **Cambio en la instalación** (`lazaro-instalar`, la ISO): si los
  equipos ya instalados también lo necesitan, va con su arreglo en el
  mismo PR.
