<img src="docs/icono-app.png" width="128" alt="Icono de Despierto">

# Despierto 🦉

App de barra de menús para macOS que evita que la pantalla se apague.

![Iconos de la barra de menús](docs/opciones-buho.png)

- **Búho de contorno, ojos cerrados:** inactivo; la pantalla puede apagarse.
- **Búho relleno, ojos abiertos:** activo; la pantalla se mantiene encendida.

## Uso

- **Clic izquierdo** en el búho: activar o desactivar.
- **Clic derecho** (o ⌥/⌃ + clic): menú con
  - mantener despierto 15 min, 30 min, 1 h, 2 h, 5 h o indefinidamente;
  - **Tiempo al hacer clic**: la duración que usa el clic izquierdo;
  - **Abrir al iniciar sesión**;
  - salir.

Con un tiempo elegido, la cuenta atrás aparece junto al búho y la app se desactiva sola al terminar.

## Instalar

1. Descarga `Despierto.zip` de la última [release](../../releases/latest) y descomprímelo.
2. Arrastra `Despierto.app` a **Aplicaciones**.
3. La app no está firmada con un certificado de Apple, así que la primera vez macOS la bloquea:
   ábrela, cierra el aviso y ve a **Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente**.
   O desde Terminal:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Despierto.app
   ```

Requiere macOS 13 o posterior.

## Compilar

Solo necesita las herramientas de línea de comandos de Xcode:

```bash
./build.sh
```

Crea `Despierto.app` en esta carpeta.

## Cómo funciona

Usa una aserción de energía de macOS (`kIOPMAssertionTypePreventUserIdleDisplaySleep`) mientras está activa. Puedes verla con `pmset -g assertions`.
