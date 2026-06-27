# Batalla Naval — UMSS (x86-64, MASM/ML64)

Implementación funcional del clásico juego **Batalla Naval** para dos jugadores
(modalidad por turnos en la misma máquina, *hot-seat*), escrita íntegramente en
lenguaje ensamblador para la arquitectura **Windows x86-64**, con interfaz gráfica
mediante la API **Win32/GDI**.

Proyecto desarrollado para la materia **Taller de Programación en Bajo Nivel**,
Departamento de Informática y Sistemas, Facultad de Ciencias y Tecnología, UMSS.

---

## Características

- Ventana Win32 de 1100×700 px con bucle de mensajes propio, sin bibliotecas de alto nivel.
- Flujo por fases: menú, reglas, colocación de la flota, transición de relevo, batalla por turnos y resultados.
- Flota de 7 barcos por jugador (22 segmentos): portaviones, acorazado, 2 cruceros, submarino y 2 destructores.
- Colocación con vista previa (silueta fantasma) que sigue al cursor, con rotación horizontal/vertical.
- Detección de impacto, fallo y hundimiento; marcadores en vivo y condición de victoria.
- Estadísticas de fin de partida (eficiencia y dominio de turno) calculadas con el coprocesador matemático **x87 (FPU)**.

---

## Estructura de módulos

El sistema se divide en seis módulos compilados por separado y enlazados con
directivas `EXTERN` / `PUBLIC`:

| Archivo         | Responsabilidad                                            |
|-----------------|------------------------------------------------------------|
| `main.asm`      | Punto de entrada, WndProc y datos globales del juego       |
| `render.asm`    | Renderizado de la interfaz gráfica con GDI                 |
| `placement.asm` | Lógica de posicionamiento de barcos                        |
| `hover.asm`     | Vista previa del barco bajo el cursor (WM_MOUSEMOVE)       |
| `battle.asm`    | Lógica de ataque y verificación de hundimiento             |
| `fpu.asm`       | Cálculo de estadísticas con el coprocesador x87            |

---

## Requisitos

- **Windows de 64 bits.**
- **Visual Studio 2022** (cualquier edición: Community, Professional o Build Tools)
  con el componente **"Desarrollo para el escritorio con C++"** instalado.
  Ese componente incluye el ensamblador `ml64.exe` y el script `vcvars64.bat`,
  imprescindibles para compilar.

---

## Compilación y ejecución

1. Clona o descarga este repositorio.
2. Asegúrate de tener todos los archivos `.asm` y el script `construir_y_abrir.bat`
   en la misma carpeta.
3. Haz **doble clic** en `construir_y_abrir.bat`.

El script realiza tres tareas automáticamente:

1. **Localiza Visual Studio** mediante `vswhere.exe` (que siempre se instala en una
   ruta fija del sistema), por lo que **no necesitas escribir la ruta a mano**:
   detecta la edición instalada sin importar si es Community, Professional o Build Tools.
2. Carga el entorno de 64 bits (`vcvars64.bat`) y ensambla cada módulo con `ml64 /c`.
3. Enlaza los objetos en un único ejecutable y lo inicia:

```bat
link /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup /OUT:BatallaNaval.exe ^
     main.obj render.obj placement.obj hover.obj battle.obj fpu.obj ^
     user32.lib kernel32.lib gdi32.lib
```

---

## Ajuste manual de la ruta (solo si la autodetección falla)

El script `construir_y_abrir.bat` está diseñado para encontrar Visual Studio por sí
solo. Sin embargo, si al ejecutarlo aparece un error indicando que no se encontró
`vcvars64.bat` o las herramientas de C++, hay dos posibles causas y soluciones:

1. **Falta el componente de C++.** Abre el *Visual Studio Installer*, pulsa
   **Modificar** sobre tu instalación y marca la carga de trabajo
   **"Desarrollo para el escritorio con C++"**. Es la causa más común.

2. **Tu instalación está en una ubicación no estándar.** En ese caso puedes editar
   el `.bat` y reemplazar la sección de autodetección por una llamada directa a tu
   propia ruta de `vcvars64.bat`. Para conocer la ruta exacta, ejecuta en una
   terminal (cmd):

   ```bat
   "%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath
   ```

   Eso imprime la carpeta raíz de tu instalación. El archivo `vcvars64.bat` se
   encuentra dentro, en la subruta `\VC\Auxiliary\Build\`. Por ejemplo, una
   instalación Community típica quedaría así:

   ```bat
   call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"
   ```

   > Nota: la ruta varía según la edición. En **Community** termina en `\Community\`,
   > en **Build Tools** en `\BuildTools\`, y en **Professional** en `\Professional\`.
   > Visual Studio 2022 es de 64 bits, por lo que normalmente se instala en
   > `C:\Program Files\` (sin el `(x86)`).

---

## Controles del juego

| Acción              | Control                                  |
|---------------------|------------------------------------------|
| Colocar barco / disparar | Clic izquierdo                      |
| Rotar barco (H ↔ V) | Clic derecho o tecla **R**               |
| Empezar / volver al menú | Tecla **E**                         |
| Terminar la partida en curso | Tecla **Q**                     |

---

## Autores

| Autor                             | Módulo a cargo                          |
|-----------------------------------|-----------------------------------------|
| Bermudez Torrico Viviana Laura    | Posicionamiento de barcos (`placement.asm`) |
| Flores Saavedra Carlos Ulises     | Sistema gráfico / renderizado (`render.asm`) |
| Perez Brañez Israel Emanuel       | Motor de batalla (`battle.asm`)         |
| Solis Rojas Favio Gastón          | Control general / WndProc (`main.asm`)  |
| Tengroth Valeriano Lars Mortimer  | Cálculo con coprocesador FPU (`fpu.asm`) |

---

## Licencia

Proyecto académico desarrollado con fines educativos para la UMSS.
