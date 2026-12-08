# MentiQ — entrenamiento mental en 3D

App para Android hecha con **Godot 4.7** (GDScript, renderizador Compatibility),
pensada para adultos. Tiene cuatro minijuegos independientes con la misma
identidad visual 3D:

| Juego | Niveles | Qué incluye |
|---|---|---|
| **Sopa de letras** | Fácil 8×8, Medio 10×10, Difícil 12×12, Experto 15×15 y Números | Mismas reglas, temas y pistas que la [versión web](https://donramonentanga.github.io/sopadeletras/). Se arrastra sobre las letras, o se toca la primera y la última |
| **Sudoku 3D** | Fácil, Medio, Difícil, Experto | Tableros nuevos con solución única, errores en rojo, notas, deshacer, pistas y límite de errores en Difícil y Experto |
| **Nonogramas 3D** | 5×5, 8×8, 10×10, 15×15 | 23 imágenes ocultas que se revelan al resolver el tablero. Se puede rellenar, marcar con ×, comprobar y pedir pistas |
| **Memoria 3D** | 12, 16, 20 y 30 cartas | Cartas que giran y muestran figuras 3D, con contador de movimientos y tiempo |

Además, la app tiene:
- **Puntuación** según el nivel, el tiempo, el porcentaje de aciertos y las pistas usadas.
- **Niveles que se desbloquean**: hay que ganar un nivel para abrir el siguiente.
- **Reto del día**: cada día toca un juego distinto. Da 1,5 veces los puntos y lleva una racha de días seguidos.
- **Estadísticas** de cada juego (partidas, victorias, aciertos, tiempo y récords por nivel) y un historial de las últimas 100 partidas.
- **Guardado local** en `user://mentiq_save.json`, sin internet.

Ing. Mauricio Araya · mauricioarro@gmail.com

## Abrir y probar en la computadora

1. Descargar Godot 4.7 (versión estándar) desde godotengine.org.
2. En el gestor de proyectos: **Importar** → elegir `project.godot`.
3. Presionar **F5**. El mouse funciona como dedo. En el Sudoku también sirven las teclas 1 a 9, las flechas y Borrar.

## Estructura

```
scenes/main_menu.tscn        menú principal (escena inicial)
scenes/stats.tscn            estadísticas e historial
scenes/games/*.tscn          una escena por minijuego
scripts/core/app.gd          autoload App: catálogo de juegos, navegación, reto del día, sonidos
scripts/core/stats.gd        autoload Stats: guardado, puntos, récords, desbloqueos, racha
scripts/core/board_game_3d.gd  clase base de los juegos: cámara, toques, tiempo, resumen final
scripts/core/look.gd         estilo 3D compartido: colores, materiales, luces, fichas, textos 3D
scripts/core/ui.gd           estilo de botones, textos y paneles
scripts/logic/*.gd           reglas de cada juego, sin gráficos (se prueban aparte)
scripts/games/*.gd           tablero 3D y controles de cada juego
scripts/menu/*.gd            menú, miniaturas 3D y estadísticas
assets/fonts/                fuente Outfit (licencia OFL)
```

### Cómo agregar otro minijuego

1. Agregar sus reglas en `scripts/logic/` y su escena en `scenes/games/`.
2. Crear su script heredando de `BoardGame3D` y escribir `_setup()`, `_bounds()` y `_on_press()`.
3. Agregarlo a `App.GAMES` y `App.ORDER`, poner su tiempo de referencia en `Stats.PAR_TIME` y su miniatura en `scripts/menu/emblem.gd`.

## Pruebas automáticas

```
MENTIQ_TEST=1 godot --headless -s res://tests/test_logic.gd    # reglas, generadores, puntos y guardado
MENTIQ_TEST=1 godot -s res://tests/test_scenes.gd              # juega los 4 juegos con toques simulados
```

`MENTIQ_TEST=1` hace que las pruebas usen otro archivo y no toquen su progreso.
Las pruebas comprueban, entre otras cosas, que cada Sudoku tenga una sola
solución y que cada nonograma se pueda resolver solo con lógica.

## Publicar en Google Play

1. En Godot, ir a **Editor → Administrar plantillas de exportación** y descargarlas.
   Después, ir a **Proyecto → Instalar plantilla de compilación de Android**.
2. Crear la llave de firma una sola vez y guardarla fuera del repositorio:
   `keytool -genkey -v -keystore mentiq.keystore -alias mentiq -keyalg RSA -keysize 2048 -validity 10000`
3. En **Proyecto → Exportar → Android (Google Play)**, poner la ruta de la llave, el usuario y la contraseña.
   Se guardan en `export_credentials.cfg`, que no se sube a GitHub.
4. Exportar el archivo `build/mentiq.aab` y subirlo en Google Play Console.
   Antes de cada nueva versión, subir `version/code` en 1.

El paquete es `com.mauricioaraya.mentiq`. La app no pide permisos de internet.
