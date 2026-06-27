; ============================================================
; Archivo      : render.asm
; Módulo       : 2 — Renderizado GDI (interfaz gráfica Win32)
; Proyecto     : Batalla Naval — UMSS, Programación en Bajo Nivel
; Materia      : Taller de Programación en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) — Convención FastCall
; Descripción  : Contiene ManejarEventoPintura (handler de WM_PAINT),
;                DibujarEscenaCompleta (despachador por fase),
;                DibujarTablero (grilla 10×10 con GDI),
;                DibujarEstrellaImpacto, DibujarPanelMarcador,
;                DibujarBarraInstrucciones y DibujarPantallaResultados.
;                Todos los datos globales viven en main.asm (EXTERN).
; Compilar     : ml64 /c render.asm
; ============================================================
OPTION CASEMAP:NONE

; ─── Colores (COLORREF = 00BBGGRR h) ─────────────────────────
COLOR_SALMON            EQU 00788CDCh   ; RGB(220,140,120) fondo principal
COLOR_BARRA_SUPERIOR    EQU 005F412Dh   ; RGB( 45, 65, 95) barra superior
COLOR_CELDA_PROPIA      EQU 00506496h   ; RGB(150,100, 80) celdas tablero propio
COLOR_FONDO_ENEMIGO     EQU 00825A37h   ; RGB( 55, 90,130) fondo tablero enemigo
COLOR_CELDA_ENEMIGA     EQU 009B6E41h   ; RGB( 65,110,155) celdas tablero enemigo
COLOR_BARCO_J1          EQU 003C4BDCh   ; RGB(220, 75, 60) barcos Jugador 1 rojo/coral
COLOR_BARCO_J2          EQU 00C88C3Ch   ; RGB( 60,140,200) barcos Jugador 2 azul
COLOR_IMPACTO           EQU 00FFFFFFh   ; RGB(255,255,255) estrella blanca
COLOR_FALLO             EQU 00BEBEBEh   ; RGB(190,190,190) circulo gris
COLOR_BOTON_CONFIRMAR   EQU 006EBE4Bh   ; RGB( 75,190,110) boton CONFIRMAR
COLOR_BOTON_ALEATORIO   EQU 00C8783Ch   ; RGB( 60,120,200) boton ALEATORIO
COLOR_TEXTO             EQU 00FFFFFFh   ; texto blanco
COLOR_FANTASMA_J1       EQU 00A0A5F0h   ; RGB(240,165,160) fantasma coral claro J1
COLOR_FANTASMA_J2       EQU 00F0C39Bh   ; RGB(155,195,240) fantasma azul claro J2
COLOR_FONDO_VENTANA     EQU 00232D36h   ; RGB( 54, 45, 35) gris azulado oscuro neutro
COLOR_FONDO_ATAQUE      EQU 00484848h   ; RGB( 72, 72, 72) gris oscuro — fondo tablero de ataque
COLOR_CELDA_ATAQUE      EQU 00A0A0A0h   ; RGB(160,160,160) gris plateado — celdas tablero de ataque

; ─── Constantes GDI ──────────────────────────────────────────
LAPIZ_NULO          EQU 8
BROCHA_NULA         EQU 5
FONDO_TRANSPARENTE  EQU 1
DT_CENTER           EQU 00000001h
DT_VCENTER          EQU 00000004h
DT_SINGLELINE       EQU 00000020h

; ─── Layout del tablero ──────────────────────────────────────
TAMANIO_CELDA       EQU 46
SEPARACION_CELDA    EQU 3
PASO_CELDA          EQU 49        ; TAMANIO_CELDA + SEPARACION_CELDA
RADIO_CELDA         EQU 6
ORIGEN_Y_TABLEROS   EQU 90
ORIGEN_X_TABLERO1   EQU 40
ORIGEN_X_TABLERO2   EQU 580

; ─── Imports GDI / User32 ────────────────────────────────────
EXTERN BeginPaint       : PROC
EXTERN EndPaint         : PROC
EXTERN FillRect         : PROC
EXTERN CreateSolidBrush : PROC
EXTERN DeleteObject     : PROC
EXTERN SelectObject     : PROC
EXTERN GetStockObject   : PROC
EXTERN RoundRect        : PROC
EXTERN Ellipse          : PROC
EXTERN Polygon          : PROC
EXTERN SetBkMode        : PROC
EXTERN SetTextColor     : PROC
EXTERN TextOutA         : PROC
EXTERN GetClientRect    : PROC
EXTERN InvalidateRect   : PROC
EXTERN DrawTextA        : PROC
EXTERN CreateFontA      : PROC

; ─── Variables de main.asm ───────────────────────────────────
EXTERN ventanaPrincipal         : QWORD
EXTERN instanciaAplicacion      : QWORD
EXTERN faseActualJuego          : BYTE
EXTERN jugadorEnTurno           : BYTE
EXTERN indiceBarcoPorColocar    : BYTE
EXTERN orientacionBarco         : BYTE
EXTERN filaVistaPreviaBarco     : BYTE
EXTERN columnaVistaPreviaBarco  : BYTE
EXTERN tableroNavesJ1           : BYTE
EXTERN tableroDisparosJ1        : BYTE
EXTERN tableroNavesJ2           : BYTE
EXTERN tableroDisparosJ2        : BYTE
EXTERN celdasVivasJ1            : BYTE
EXTERN celdasVivasJ2            : BYTE
EXTERN jugadorGanador           : BYTE
EXTERN tamanosFlota             : BYTE
EXTERN szFilas                  : BYTE
EXTERN szColocar                : BYTE
EXTERN szBatalla                : BYTE
EXTERN szGanador                : BYTE
EXTERN szTransicion             : BYTE
EXTERN szSubtrans               : BYTE
EXTERN szConfirmar              : BYTE
EXTERN wsprintfA                : PROC
EXTERN CalcularEficienciaFPU    : PROC
EXTERN CalcularDominioFPU       : PROC
EXTERN puntajeJ1                : DWORD
EXTERN puntajeJ2                : DWORD
EXTERN cantidadNavesJ1          : BYTE
EXTERN cantidadNavesJ2          : BYTE
EXTERN disparosTotalesJ1        : DWORD
EXTERN impactosTotalesJ1        : DWORD
EXTERN disparosTotalesJ2        : DWORD
EXTERN impactosTotalesJ2        : DWORD
EXTERN totalTurnosJ1            : DWORD
EXTERN totalTurnosJ2            : DWORD
EXTERN turnosConHitJ1           : DWORD
EXTERN turnosConHitJ2           : DWORD

; ─── .data (render) ──────────────────────────────────────────
.data
szNumerosColumnas   db  "0123456789", 0
szTextoTableroPropio db  "TU TABLERO", 0
szTextoTableroAtaque db  "ATAQUE", 0
szNombreFuente      db  "Arial", 0
szFormatoMarcadorJ1 db  "J1 | Pts:%d  Barcos:%d", 0
szFormatoMarcadorJ2 db  "J2 | Pts:%d  Barcos:%d", 0

; ─── Textos de la barra de instrucciones ─────────────────────
szBarraJ1_0  db  "Jugador 1: Coloca el PORTAVIONES (5 celdas)   --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_1  db  "Jugador 1: Coloca el ACORAZADO (4 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_2  db  "Jugador 1: Coloca el CRUCERO 1 (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_3  db  "Jugador 1: Coloca el CRUCERO 2 (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_4  db  "Jugador 1: Coloca el SUBMARINO (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_5  db  "Jugador 1: Coloca el DESTRUCTOR 1 (2 celdas)  --  [R] rotar  |  [Clic] colocar", 0
szBarraJ1_6  db  "Jugador 1: Coloca el DESTRUCTOR 2 (2 celdas)  --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_0  db  "Jugador 2: Coloca el PORTAVIONES (5 celdas)   --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_1  db  "Jugador 2: Coloca el ACORAZADO (4 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_2  db  "Jugador 2: Coloca el CRUCERO 1 (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_3  db  "Jugador 2: Coloca el CRUCERO 2 (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_4  db  "Jugador 2: Coloca el SUBMARINO (3 celdas)     --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_5  db  "Jugador 2: Coloca el DESTRUCTOR 1 (2 celdas)  --  [R] rotar  |  [Clic] colocar", 0
szBarraJ2_6  db  "Jugador 2: Coloca el DESTRUCTOR 2 (2 celdas)  --  [R] rotar  |  [Clic] colocar", 0
szBarraBatalla1  db  "Turno: Jugador 1  --  Haz clic en el tablero enemigo (derecha) para atacar  |  [Q] terminar", 0
szBarraBatalla2  db  "Turno: Jugador 2  --  Haz clic en el tablero enemigo (izquierda) para atacar  |  [Q] terminar", 0
szBarraMenu      db  "Bienvenido a BATALLA NAVAL UMSS  --  Presiona [E] para Empezar a Jugar", 0
szBarraVictoriaJ1 db  "VICTORIA: JUGADOR 1  --  Presiona [E] para volver al Menu Principal", 0
szBarraVictoriaJ2 db  "VICTORIA: JUGADOR 2  --  Presiona [E] para volver al Menu Principal", 0
szBarraEmpate    db  "EMPATE  --  Presiona [E] para volver al Menu Principal", 0

; ─── Strings de pantallas de Menu y Resultados ───────────────
szTituloMenu        db  "BATALLA NAVAL - UMSS", 0
szSubtituloMenu     db  "Presiona [E] para Empezar a Jugar", 0
szResultadoJ1       db  "JUGADOR 1 GANA !!!", 0
szResultadoJ2       db  "JUGADOR 2 GANA !!!", 0
szResultadoEmpate   db  "EMPATE - Ambos jugadores igualaron puntuacion", 0
szVolver            db  "Presiona [E] para volver al Menu Principal", 0

; ─── Pantalla de Reglas ──────────────────────────────────────
szReglaTitulo  db  "-- REGLAS DEL JUEGO --", 0
szRegla1       db  "1.  Cada jugador posiciona 7 barcos en su tablero antes de iniciar.", 0
szRegla2       db  "2.  Los jugadores se turnan disparando celdas del tablero rival.", 0
szRegla3       db  "3.  Impacto ( * ) : el disparo alcanzo un barco del rival.", 0
szRegla4       db  "4.  Fallo  ( o ) : el disparo cayo en agua.", 0
szRegla5       db  "5.  Gana el jugador que hunda los 22 segmentos de la flota enemiga.", 0
szRegla6a      db  "6.  Flota: Portaviones(5)  |  Acorazado(4)  |  2x Crucero(3)", 0
szRegla6b      db  "              Submarino(3)  |  2x Destructor(2)  --  22 celdas total", 0
szReglasFin    db  "Presiona [E] para iniciar el posicionamiento de barcos", 0
szBarraReglas  db  "Reglas del Juego  --  Presiona [E] para comenzar el posicionamiento", 0
; ─── Mensajes de turno durante colocacion ────────────────────
szMensajeTurnoJ1  db  "! JUGADOR ROJO !", 0
szMensajeTurnoJ2  db  "! JUGADOR AZUL !", 0

; Pantalla de resultados finales
szGanaJ1Res     db  "! GANA EL JUGADOR ROJO !", 0
szGanaJ2Res     db  "! GANA EL JUGADOR AZUL !", 0
szEmpateRes     db  "--  EMPATE  --", 0
szCabJ1         db  "---  JUGADOR 1  ---", 0
szCabJ2         db  "---  JUGADOR 2  ---", 0
szFmtResPts     db  "Puntos: %d", 0
szFmtBarcosH    db  "Barcos hundidos: %d / 7", 0
szFmtResDisp    db  "Disparos totales: %d", 0
szFmtResImpac   db  "Impactos: %d", 0
szFmtResEfic    db  "Eficiencia: %d.%d fallos por impacto", 0
szFmtResEfic0   db  "Eficiencia: (sin datos)", 0
szFmtResDom     db  "Dominio de turno: %d.%d %%", 0
szFmtResDom0    db  "Dominio de turno: (sin datos)", 0
szMensajeColocar  db  "Coloca tu flota en el tablero", 0
szNoMiresJ1       db  "JUGADOR AZUL : NO MIRES !", 0
szNoMiresJ2       db  "JUGADOR ROJO : NO MIRES !", 0
szRegla7          db  "7.  El jugador que espera su turno NO debe mirar el tablero rival.", 0
szRegla8          db  "8.  Al atacar, el tablero objetivo se resalta en GRIS -- ese es el lado al que disparas.", 0

pTextosBarra_J1  dq  OFFSET szBarraJ1_0
                 dq  OFFSET szBarraJ1_1
                 dq  OFFSET szBarraJ1_2
                 dq  OFFSET szBarraJ1_3
                 dq  OFFSET szBarraJ1_4
                 dq  OFFSET szBarraJ1_5
                 dq  OFFSET szBarraJ1_6
pTextosBarra_J2  dq  OFFSET szBarraJ2_0
                 dq  OFFSET szBarraJ2_1
                 dq  OFFSET szBarraJ2_2
                 dq  OFFSET szBarraJ2_3
                 dq  OFFSET szBarraJ2_4
                 dq  OFFSET szBarraJ2_5
                 dq  OFFSET szBarraJ2_6

; ─── .data? ──────────────────────────────────────────────────
.data?
fuenteInterfaz   QWORD ?
bufferMarcadorJ1 BYTE  64 dup(?)
bufferMarcadorJ2 BYTE  64 dup(?)
bufRes1J1        BYTE  48 dup(?)   ; Puntos
bufRes2J1        BYTE  48 dup(?)   ; Barcos hundidos
bufRes3J1        BYTE  48 dup(?)   ; Disparos
bufRes4J1        BYTE  48 dup(?)   ; Impactos
bufRes5J1        BYTE  64 dup(?)   ; Eficiencia
bufRes6J1        BYTE  64 dup(?)   ; Dominio de turno
bufRes1J2        BYTE  48 dup(?)
bufRes2J2        BYTE  48 dup(?)
bufRes3J2        BYTE  48 dup(?)
bufRes4J2        BYTE  48 dup(?)
bufRes5J2        BYTE  64 dup(?)
bufRes6J2        BYTE  64 dup(?)

; ─── .code ───────────────────────────────────────────────────
.code

; ─────────────────────────────────────────────────────────────
; ManejarEventoPintura  –  Handler de WM_PAINT (interfaz gráfica)
;   Llamado por ProcedimientoVentana cuando Windows invalida la
;   región de la ventana. Obtiene el HDC con BeginPaint, delega
;   el dibujo y libera el HDC con EndPaint.
;
;   Parámetro de entrada (FastCall x64):
;     RCX = hWnd — handle a la ventana que debe repintarse
;
;   Stack: 8(ret) + 5×8(push) + 80h(sub) = 176 = 11×16  ✓
;   PAINTSTRUCT (64 bytes) en [rsp+30h]
; ─────────────────────────────────────────────────────────────
ManejarEventoPintura PROC
    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil) — almacenará el hWnd
    push r12    ; preserva R12 (no volátil)
    push r13    ; preserva R13 (no volátil)
    push r14    ; preserva R14 (no volátil)
    sub  rsp, 80h   ; PRÓLOGO: 5×8(push)+8(ret)+80h=176=11×16; PAINTSTRUCT en [rsp+30h]

    mov  rsi, rcx                   ; RCX = hWnd (FastCall 1er arg); guardado en RSI (no volátil)

    mov  rcx, rsi                   ; RCX = hWnd (1er arg para BeginPaint)
    lea  rdx, [rsp+30h]             ; RDX = &PAINTSTRUCT (estructura de 64 bytes en stack local)
    call BeginPaint                 ; API GDI: obtiene HDC de pintura y valida la región inválida
    mov  rbx, rax                   ; guarda HDC (handle al contexto de dispositivo) en RBX

    mov  rcx, rbx                   ; RCX = hdc (1er arg para DibujarEscenaCompleta)
    mov  rdx, rsi                   ; RDX = hWnd (2do arg)
    call DibujarEscenaCompleta      ; dibuja la escena completa del juego según la fase activa

    mov  rcx, rsi                   ; RCX = hWnd (1er arg para EndPaint)
    lea  rdx, [rsp+30h]             ; RDX = &PAINTSTRUCT (misma estructura usada en BeginPaint)
    call EndPaint                   ; API GDI: libera el HDC y marca la región como válida

    xor  eax, eax                   ; retorno = 0 (WM_PAINT procesado correctamente)
    add  rsp, 80h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  r14        ; restaura R14
    pop  r13        ; restaura R13
    pop  r12        ; restaura R12
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
ManejarEventoPintura ENDP

; ─────────────────────────────────────────────────────────────
; DibujarEscenaCompleta  –  Despachador de renderizado por fase
;   Lee faseActualJuego y salta a la subrutina de dibujo correcta.
;   También dibuja siempre: fondo de ventana, fuente Arial Bold 26px,
;   panel de marcador (fases 0-2) y barra de instrucciones (todas).
;
;   Parámetros de entrada (FastCall x64):
;     RCX = hdc  — handle al contexto de dispositivo de pintura
;     RDX = hWnd — handle a la ventana (para GetClientRect)
;
;   Stack: 8(ret) + 3×8(push) + 80h(sub) = 160 = 10×16  ✓
;   [rsp+20h..2Fh] args 5-6 para DibujarTablero (barcos_vis, color_celda, color_barco)
;   [rsp+30h..3Fh] RECT reutilizable para FillRect/DrawTextA
; ─────────────────────────────────────────────────────────────
DibujarEscenaCompleta PROC
    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil) — almacenará el hWnd
    push r12    ; preserva R12 (no volátil) — almacenará handles de brocha temporales
    sub  rsp, 80h   ; PRÓLOGO: 3×8(push)+8(ret)+80h=160=10×16; locals en [rsp+20h..7Fh]

    mov  rbx, rcx               ; RCX = hdc (FastCall 1er arg); guardado en RBX (no volátil)
    mov  rsi, rdx               ; RDX = hWnd (FastCall 2do arg); guardado en RSI (no volátil)

    ; ── Fondo oscuro de ventana ──────────────────────────────
    mov  rcx, rsi                   ; RCX = hWnd
    lea  rdx, [rsp+30h]             ; RDX = &RECT destino (se rellena con dimensiones del área cliente)
    call GetClientRect              ; API User32: obtiene las dimensiones del área cliente de la ventana

    mov  ecx, COLOR_FONDO_VENTANA   ; RCX = COLORREF (0x00232D36 = gris azulado oscuro)
    call CreateSolidBrush           ; API GDI: crea brocha de fondo (devuelve HBRUSH en RAX)
    mov  r12, rax                   ; guarda HBRUSH en R12 (sobrevive calls siguientes)

    mov  rcx, rbx                   ; RCX = hdc
    lea  rdx, [rsp+30h]             ; RDX = &RECT con dimensiones del área cliente
    mov  r8,  r12                   ; R8  = HBRUSH de fondo
    call FillRect                   ; API GDI: rellena toda el área cliente con el color de fondo

    mov  rcx, r12
    call DeleteObject               ; API GDI: libera la brocha temporal (evita fuga de recursos GDI)

    ; ── Crear fuente Arial Bold 26px para toda la escena ─────
    mov  DWORD PTR [rsp+20h], 700    ; fnWeight = FW_BOLD
    mov  DWORD PTR [rsp+28h], 0      ; fdwItalic
    mov  DWORD PTR [rsp+30h], 0      ; fdwUnderline
    mov  DWORD PTR [rsp+38h], 0      ; fdwStrikeOut
    mov  DWORD PTR [rsp+40h], 0      ; fdwCharSet = ANSI_CHARSET
    mov  DWORD PTR [rsp+48h], 0      ; fdwOutputPrec
    mov  DWORD PTR [rsp+50h], 0      ; fdwClipPrec
    mov  DWORD PTR [rsp+58h], 0      ; fdwQuality
    mov  DWORD PTR [rsp+60h], 0      ; fdwPitchAndFamily
    lea  rax, szNombreFuente
    mov  [rsp+68h], rax              ; lpszFace = "Arial"
    mov  ecx, 26                     ; nHeight = 26 píxeles
    xor  edx, edx                    ; nWidth  = 0 (auto)
    xor  r8d, r8d                    ; nEscapement = 0
    xor  r9d, r9d                    ; nOrientation = 0
    call CreateFontA
    mov  [fuenteInterfaz], rax       ; guardar handle para DibujarBarraInstrucciones

    ; ── Despacho según faseActualJuego (máquina de estados) ──
    movzx eax, BYTE PTR [faseActualJuego]
    cmp  eax, 0
    je   EJ_ColocarJugador1     ; fase 0: Jugador 1 colocando barcos
    cmp  eax, 1
    je   EJ_ColocarJugador2     ; fase 1: Jugador 2 colocando barcos
    cmp  eax, 2
    je   EJ_FaseBatalla         ; fase 2: turno de batalla (disparos activos)
    cmp  eax, 3
    je   EJ_FaseReglas          ; fase 3: pantalla de reglas / transición
    cmp  eax, 4
    je   EJ_FaseResultados      ; fase 4: pantalla de estadísticas finales
    cmp  eax, 5
    je   EJ_FaseMenu            ; fase 5: menú principal de bienvenida
    jmp  EJ_InterfazInferior    ; fase desconocida: dibuja solo barra/marcador

    ; ── Fase 0: Colocación Jugador 1 ─────────────────────────
EJ_ColocarJugador1:
    movzx eax, BYTE PTR [faseActualJuego]
    cmp  eax, 0
    jne  EJ_InterfazInferior        ; guardia: COLOR_SALMON solo en fase 0
    mov  DWORD PTR [rsp+30h], 35
    mov  DWORD PTR [rsp+34h], 85
    mov  DWORD PTR [rsp+38h], 535
    mov  DWORD PTR [rsp+3Ch], 585
    mov  ecx, COLOR_SALMON
    call CreateSolidBrush
    mov  r12, rax
    mov  rcx, rbx
    lea  rdx, [rsp+30h]
    mov  r8,  r12
    call FillRect
    mov  rcx, r12
    call DeleteObject

    mov  DWORD PTR [rsp+20h], 1
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_PROPIA
    mov  DWORD PTR [rsp+30h], COLOR_BARCO_J1
    mov  rcx, rbx
    lea  rdx, tableroNavesJ1
    mov  r8d, ORIGEN_X_TABLERO1
    mov  r9d, ORIGEN_Y_TABLEROS
    call DibujarTablero

    ; Mensaje de turno J1 en el lado derecho (vacío durante fase 0)
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J1
    call SetTextColor
    mov  DWORD PTR [rsp+20h], 25h    ; DT_CENTER|DT_VCENTER|DT_SINGLELINE
    mov  DWORD PTR [rsp+28h], 550    ; left
    mov  DWORD PTR [rsp+2Ch], 220    ; top
    mov  DWORD PTR [rsp+30h], 1090   ; right
    mov  DWORD PTR [rsp+34h], 285    ; bottom
    mov  rcx, rbx
    lea  rdx, szMensajeTurnoJ1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    mov  DWORD PTR [rsp+2Ch], 295
    mov  DWORD PTR [rsp+34h], 348
    mov  rcx, rbx
    lea  rdx, szMensajeColocar
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J2
    call SetTextColor
    mov  DWORD PTR [rsp+2Ch], 385
    mov  DWORD PTR [rsp+34h], 450
    mov  rcx, rbx
    lea  rdx, szNoMiresJ1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    jmp  EJ_InterfazInferior

    ; ── Fase 1: Colocación Jugador 2 (tablero derecho, azul marino) ─
EJ_ColocarJugador2:
    mov  DWORD PTR [rsp+30h], 575
    mov  DWORD PTR [rsp+34h], 85
    mov  DWORD PTR [rsp+38h], 1075
    mov  DWORD PTR [rsp+3Ch], 585
    mov  ecx, COLOR_FONDO_ENEMIGO
    call CreateSolidBrush
    mov  r12, rax
    mov  rcx, rbx
    lea  rdx, [rsp+30h]
    mov  r8,  r12
    call FillRect
    mov  rcx, r12
    call DeleteObject

    mov  DWORD PTR [rsp+20h], 1
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_ENEMIGA
    mov  DWORD PTR [rsp+30h], COLOR_BARCO_J2
    mov  rcx, rbx
    lea  rdx, tableroNavesJ2
    mov  r8d, ORIGEN_X_TABLERO2
    mov  r9d, ORIGEN_Y_TABLEROS
    call DibujarTablero

    ; Mensaje de turno J2 en el lado izquierdo (vacío durante fase 1)
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J2
    call SetTextColor
    mov  DWORD PTR [rsp+20h], 25h    ; DT_CENTER|DT_VCENTER|DT_SINGLELINE
    mov  DWORD PTR [rsp+28h], 10     ; left
    mov  DWORD PTR [rsp+2Ch], 220    ; top
    mov  DWORD PTR [rsp+30h], 530    ; right
    mov  DWORD PTR [rsp+34h], 285    ; bottom
    mov  rcx, rbx
    lea  rdx, szMensajeTurnoJ2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    mov  DWORD PTR [rsp+2Ch], 295
    mov  DWORD PTR [rsp+34h], 348
    mov  rcx, rbx
    lea  rdx, szMensajeColocar
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J1
    call SetTextColor
    mov  DWORD PTR [rsp+2Ch], 385
    mov  DWORD PTR [rsp+34h], 450
    mov  rcx, rbx
    lea  rdx, szNoMiresJ2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    jmp  EJ_InterfazInferior

    ; ── Fase 2: Batalla ──────────────────────────────────────
EJ_FaseBatalla:
    ; J1 ataca derecha → der=ataque(gris), izq=propio(oscuro)
    ; J2 ataca izquierda → izq=ataque(gris), der=propio(oscuro)
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp  eax, 1
    je   EJ_FondoJugador1
    mov  DWORD PTR [rsp+20h], COLOR_FONDO_ATAQUE    ; J2: izq=ataque
    mov  DWORD PTR [rsp+24h], COLOR_FONDO_VENTANA   ; J2: der=propio
    jmp  EJ_RellenarFondo
EJ_FondoJugador1:
    mov  DWORD PTR [rsp+20h], COLOR_FONDO_VENTANA   ; J1: izq=propio
    mov  DWORD PTR [rsp+24h], COLOR_FONDO_ATAQUE    ; J1: der=ataque
EJ_RellenarFondo:
    mov  DWORD PTR [rsp+30h], 35
    mov  DWORD PTR [rsp+34h], 85
    mov  DWORD PTR [rsp+38h], 535
    mov  DWORD PTR [rsp+3Ch], 585
    mov  ecx, DWORD PTR [rsp+20h]
    call CreateSolidBrush
    mov  r12, rax
    mov  rcx, rbx
    lea  rdx, [rsp+30h]
    mov  r8,  r12
    call FillRect
    mov  rcx, r12
    call DeleteObject

    mov  DWORD PTR [rsp+30h], 575
    mov  DWORD PTR [rsp+34h], 85
    mov  DWORD PTR [rsp+38h], 1075
    mov  DWORD PTR [rsp+3Ch], 585
    mov  ecx, DWORD PTR [rsp+24h]
    call CreateSolidBrush
    mov  r12, rax
    mov  rcx, rbx
    lea  rdx, [rsp+30h]
    mov  r8,  r12
    call FillRect
    mov  rcx, r12
    call DeleteObject

    ; Tablero izquierdo: J2 ataca → gris plateado; J1 ataca → color propio oscuro
    mov  DWORD PTR [rsp+20h], 0
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp  eax, 1
    je   EJ_IzqColorPropio
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_ATAQUE    ; J2: izq=tablero de ataque
    jmp  EJ_DibujarIzq
EJ_IzqColorPropio:
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_PROPIA    ; J1: izq=tablero propio
EJ_DibujarIzq:
    mov  DWORD PTR [rsp+30h], COLOR_BARCO_J1
    mov  rcx, rbx
    lea  rdx, tableroDisparosJ2
    mov  r8d, ORIGEN_X_TABLERO1
    mov  r9d, ORIGEN_Y_TABLEROS
    call DibujarTablero

    ; Tablero derecho: J1 ataca → gris plateado; J2 ataca → color propio
    mov  DWORD PTR [rsp+20h], 0
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp  eax, 1
    je   EJ_DerColorAtaque
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_ENEMIGA   ; J2: der=tablero propio
    jmp  EJ_DibujarDer
EJ_DerColorAtaque:
    mov  DWORD PTR [rsp+28h], COLOR_CELDA_ATAQUE    ; J1: der=tablero de ataque
EJ_DibujarDer:
    mov  DWORD PTR [rsp+30h], COLOR_BARCO_J2
    mov  rcx, rbx
    lea  rdx, tableroDisparosJ1
    mov  r8d, ORIGEN_X_TABLERO2
    mov  r9d, ORIGEN_Y_TABLEROS
    call DibujarTablero
    jmp  EJ_InterfazInferior

    ; ── Fase 4: Resultados ───────────────────────────────────
EJ_FaseResultados:
    mov  rcx, rbx
    call DibujarPantallaResultados
    jmp  EJ_InterfazInferior

    ; ── Fase 5: Menú Principal ───────────────────────────────
EJ_FaseMenu:
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    mov  DWORD PTR [rsp+20h], 25h   ; DT_CENTER|DT_VCENTER|DT_SINGLELINE
    mov  DWORD PTR [rsp+30h], 0
    mov  DWORD PTR [rsp+34h], 220
    mov  DWORD PTR [rsp+38h], 1100
    mov  DWORD PTR [rsp+3Ch], 320
    mov  rcx, rbx
    lea  rdx, szTituloMenu
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+30h]
    call DrawTextA
    mov  DWORD PTR [rsp+34h], 350
    mov  DWORD PTR [rsp+3Ch], 430
    mov  rcx, rbx
    lea  rdx, szSubtituloMenu
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+30h]
    call DrawTextA
    jmp  EJ_InterfazInferior

    ; ── Fase 3: Pantalla de Reglas ───────────────────────────
EJ_FaseReglas:
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    mov  DWORD PTR [rsp+20h], 25h    ; DT_CENTER|DT_VCENTER|DT_SINGLELINE
    mov  DWORD PTR [rsp+28h], 0      ; left  (compartido por todos los items)
    mov  DWORD PTR [rsp+30h], 1100   ; right (compartido)

    mov  DWORD PTR [rsp+2Ch], 90
    mov  DWORD PTR [rsp+34h], 150
    mov  rcx, rbx
    lea  rdx, szReglaTitulo
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 165
    mov  DWORD PTR [rsp+34h], 203
    mov  rcx, rbx
    lea  rdx, szRegla1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 205
    mov  DWORD PTR [rsp+34h], 243
    mov  rcx, rbx
    lea  rdx, szRegla2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 245
    mov  DWORD PTR [rsp+34h], 283
    mov  rcx, rbx
    lea  rdx, szRegla3
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 285
    mov  DWORD PTR [rsp+34h], 323
    mov  rcx, rbx
    lea  rdx, szRegla4
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 325
    mov  DWORD PTR [rsp+34h], 363
    mov  rcx, rbx
    lea  rdx, szRegla5
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 365
    mov  DWORD PTR [rsp+34h], 403
    mov  rcx, rbx
    lea  rdx, szRegla6a
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 405
    mov  DWORD PTR [rsp+34h], 443
    mov  rcx, rbx
    lea  rdx, szRegla6b
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 445
    mov  DWORD PTR [rsp+34h], 483
    mov  rcx, rbx
    lea  rdx, szRegla7
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 485
    mov  DWORD PTR [rsp+34h], 523
    mov  rcx, rbx
    lea  rdx, szRegla8
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 530
    mov  DWORD PTR [rsp+34h], 578
    mov  rcx, rbx
    lea  rdx, szReglasFin
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA
    jmp  EJ_InterfazInferior

EJ_InterfazInferior:
    movzx eax, BYTE PTR [faseActualJuego]
    cmp  eax, 2
    jg   EJ_SoloBarraEstado
    mov  rcx, rbx
    call DibujarPanelMarcador
EJ_SoloBarraEstado:
    mov  rcx, rbx
    call DibujarBarraInstrucciones

EJ_Finalizado:
    mov  rcx, [fuenteInterfaz]
    call DeleteObject           ; API GDI: libera la fuente Arial creada en el prólogo de esta función

    add  rsp, 80h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  r12        ; restaura R12
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
DibujarEscenaCompleta ENDP

; ─────────────────────────────────────────────────────────────
; DibujarEstrellaImpacto  –  Estrella de 4 puntas centrada en (cx, cy)
;   RCX = hdc   EDX = centro_x   R8D = centro_y
;   Stack: 8(ret) + 1×8(push) + 60h(sub) = 112 = 7×16  ✓
;   POINT[8] en [rsp+20h..5Fh]  (outer=16px, inner=6px)
; ─────────────────────────────────────────────────────────────
DibujarEstrellaImpacto PROC
    push rbx
    sub  rsp, 60h

    mov  rbx, rcx               ; rbx = hdc (sobrevive la call a Polygon)

    ; Punto 0: (cx,    cy-16)  — cima
    mov  DWORD PTR [rsp+20h], edx
    lea  eax, [r8-16]
    mov  DWORD PTR [rsp+24h], eax
    ; Punto 1: (cx+6,  cy-6)   — esquina NE interna
    lea  eax, [rdx+6]
    mov  DWORD PTR [rsp+28h], eax
    lea  eax, [r8-6]
    mov  DWORD PTR [rsp+2Ch], eax
    ; Punto 2: (cx+16, cy)     — derecha
    lea  eax, [rdx+16]
    mov  DWORD PTR [rsp+30h], eax
    mov  DWORD PTR [rsp+34h], r8d
    ; Punto 3: (cx+6,  cy+6)   — esquina SE interna
    lea  eax, [rdx+6]
    mov  DWORD PTR [rsp+38h], eax
    lea  eax, [r8+6]
    mov  DWORD PTR [rsp+3Ch], eax
    ; Punto 4: (cx,    cy+16)  — base
    mov  DWORD PTR [rsp+40h], edx
    lea  eax, [r8+16]
    mov  DWORD PTR [rsp+44h], eax
    ; Punto 5: (cx-6,  cy+6)   — esquina SW interna
    lea  eax, [rdx-6]
    mov  DWORD PTR [rsp+48h], eax
    lea  eax, [r8+6]
    mov  DWORD PTR [rsp+4Ch], eax
    ; Punto 6: (cx-16, cy)     — izquierda
    lea  eax, [rdx-16]
    mov  DWORD PTR [rsp+50h], eax
    mov  DWORD PTR [rsp+54h], r8d
    ; Punto 7: (cx-6,  cy-6)   — esquina NW interna
    lea  eax, [rdx-6]
    mov  DWORD PTR [rsp+58h], eax
    lea  eax, [r8-6]
    mov  DWORD PTR [rsp+5Ch], eax

    ; Polygon(hdc, &pts, 8)
    mov  rcx, rbx
    lea  rdx, [rsp+20h]
    mov  r8d, 8
    call Polygon

    add  rsp, 60h
    pop  rbx
    ret
DibujarEstrellaImpacto ENDP

; ─────────────────────────────────────────────────────────────
; DibujarTablero  –  Dibuja un tablero 10×10
;   RCX       = hdc
;   RDX       = puntero_tablero (100 bytes, idx = fila*10+col)
;   R8D       = origen_x
;   R9D       = origen_y
;   [rsp+28h] = barcos_visibles  (1=mostrar, 0=camuflar)   ← caller [rsp+20h]
;   [rsp+30h] = color_celda      (COLORREF celdas vacías)  ← caller [rsp+28h]
;   [rsp+38h] = color_barco      (COLORREF barcos)         ← caller [rsp+30h]
;
;   Stack: 8(ret) + 7×8(push) + 70h(sub) = 176 = 11×16  ✓
;   Frame:
;     [rsp+00..1Fh] shadow
;     [rsp+20h]     arg5 bottom (RoundRect/Ellipse)
;     [rsp+28h]     arg6 corner w
;     [rsp+30h]     arg7 corner h
;     [rsp+40h]     color_celda guardado
;     [rsp+44h]     color_barco guardado
;     [rsp+48h]     pincelAgua
;     [rsp+50h]     pincelBarco
;     [rsp+58h]     pincelImpacto
;     [rsp+60h]     pincelFallo
;     [rsp+68h]     pincelFantasma
; ─────────────────────────────────────────────────────────────
DibujarTablero PROC
    ; Los args 5-7 ([rsp+28h], [rsp+30h], [rsp+38h]) deben leerse ANTES de los push
    ; porque el prólogo desplaza RSP y sus offsets cambiarían.
    mov  r10d, DWORD PTR [rsp+28h]  ; barcos_visibles (arg5 del caller) — capturar ANTES del prólogo
    mov  r11d, DWORD PTR [rsp+30h]  ; color_celda     (arg6 del caller) — capturar ANTES del prólogo
    mov  eax,  DWORD PTR [rsp+38h]  ; color_barco     (arg7 del caller) — capturar ANTES del prólogo

    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil) — almacenará puntero al tablero
    push rdi    ; preserva RDI (no volátil) — almacenará origen_x
    push rbp    ; preserva RBP (no volátil) — almacenará origen_y
    push r12    ; preserva R12 (no volátil) — contador de fila
    push r13    ; preserva R13 (no volátil) — contador de columna
    push r14    ; preserva R14 (no volátil) — flag barcos_visibles
    sub  rsp, 70h   ; PRÓLOGO: 7×8(push)+8(ret)+70h=176=11×16; locals en [rsp+20h..6Fh]

    mov  rbx, rcx                   ; RCX = hdc (FastCall 1er arg); guardado en RBX
    mov  rsi, rdx                   ; RDX = puntero_tablero (FastCall 2do arg); guardado en RSI
    mov  edi, r8d                   ; R8D = origen_x (FastCall 3er arg); guardado en EDI
    mov  ebp, r9d                   ; R9D = origen_y (FastCall 4to arg); guardado en EBP
    mov  r14d, r10d                 ; r14d = barcos_visibles (1=mostrar, 0=ocultar)
    mov  DWORD PTR [rsp+40h], r11d  ; guarda color_celda en frame local (sobrevive calls)
    mov  DWORD PTR [rsp+44h], eax   ; guarda color_barco en frame local (sobrevive calls)

    ; ── Pre-crear las 5 brochas ──────────────────────────────
    mov  ecx, r11d
    call CreateSolidBrush
    mov  [rsp+48h], rax             ; pincelAgua (= color_celda)

    mov  ecx, DWORD PTR [rsp+44h]   ; color_barco (parámetro explícito)
    call CreateSolidBrush
    mov  [rsp+50h], rax             ; pincelBarco

    mov  ecx, COLOR_IMPACTO
    call CreateSolidBrush
    mov  [rsp+58h], rax             ; pincelImpacto

    mov  ecx, COLOR_FALLO
    call CreateSolidBrush
    mov  [rsp+60h], rax             ; pincelFallo

    movzx ecx, BYTE PTR [faseActualJuego]
    cmp  cl, 1
    je   DT_ColorFantasmaJ2
    mov  ecx, COLOR_FANTASMA_J1
    jmp  DT_CrearBrochaFantasma
DT_ColorFantasmaJ2:
    mov  ecx, COLOR_FANTASMA_J2
DT_CrearBrochaFantasma:
    call CreateSolidBrush
    mov  [rsp+68h], rax             ; pincelFantasma

    ; Activar LAPIZ_NULO — elimina bordes negros de RoundRect
    mov  ecx, LAPIZ_NULO
    call GetStockObject
    mov  rcx, rbx
    mov  rdx, rax
    call SelectObject

    ; ── Bucle 10×10 ──────────────────────────────────────────
    xor  r12d, r12d                 ; r12 = fila (0-9)
DT_BuclePorFila:
    xor  r13d, r13d                 ; r13 = columna (0-9)
DT_BuclePorColumna:
    ; Leer estado de la celda
    imul eax, r12d, 10
    add  eax, r13d
    movzx eax, BYTE PTR [rsi + rax] ; eax = estado

    ; Seleccionar brocha de fondo de celda
    ; 0x01 visible → pincelBarco;  todo lo demás → pincelAgua
    cmp  eax, 1
    jne  DT_SeleccionarAgua
    test r14d, r14d
    jz   DT_SeleccionarAgua
    mov  rdx, [rsp+50h]
    jmp  DT_AplicarBrocha
DT_SeleccionarAgua:
    ; Ghost preview: celda vacía + fase de colocación + dentro del footprint
    test eax, eax                       ; celda == 0x00 (agua)?
    jnz  DT_AguaFinal                   ; ocupada → brocha normal
    movzx ecx, BYTE PTR [faseActualJuego]
    cmp  ecx, 1
    jg   DT_AguaFinal                   ; fase > 1 → sin fantasma
    movzx ecx, BYTE PTR [filaVistaPreviaBarco]
    cmp  cl, 0FFh                       ; sentinel CURSOR_FUERA_TABLERO? (comparacion 8 bits)
    je   DT_AguaFinal
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    lea  r10, tamanosFlota
    movzx edx, BYTE PTR [r10 + rax]    ; edx = tamanio (1, 2 o 3)
    movzx ecx, BYTE PTR [orientacionBarco]
    test cl, cl
    jnz  DT_VerificarFantasmaV
DT_VerificarFantasmaH:
    movzx ecx, BYTE PTR [filaVistaPreviaBarco]
    cmp  r12d, ecx                      ; fila actual == filaVistaPreviaBarco?
    jne  DT_AguaFinal
    movzx ecx, BYTE PTR [columnaVistaPreviaBarco]
    cmp  r13d, ecx                      ; col >= columnaVistaPreviaBarco?
    jl   DT_AguaFinal
    add  ecx, edx                       ; ecx = columnaVistaPreviaBarco + tamanio
    cmp  r13d, ecx                      ; col < columnaVistaPreviaBarco+tamanio?
    jge  DT_AguaFinal
    jmp  DT_SeleccionarFantasma
DT_VerificarFantasmaV:
    movzx ecx, BYTE PTR [columnaVistaPreviaBarco]
    cmp  r13d, ecx                      ; columna actual == columnaVistaPreviaBarco?
    jne  DT_AguaFinal
    movzx ecx, BYTE PTR [filaVistaPreviaBarco]
    cmp  r12d, ecx                      ; fila >= filaVistaPreviaBarco?
    jl   DT_AguaFinal
    add  ecx, edx                       ; ecx = filaVistaPreviaBarco + tamanio
    cmp  r12d, ecx                      ; fila < filaVistaPreviaBarco+tamanio?
    jge  DT_AguaFinal
DT_SeleccionarFantasma:
    mov  rdx, [rsp+68h]                ; pincelFantasma
    jmp  DT_AplicarBrocha
DT_AguaFinal:
    mov  rdx, [rsp+48h]                ; pincelAgua
DT_AplicarBrocha:
    mov  rcx, rbx
    call SelectObject               ; r10/r11 quedan clobbered tras esta call

    ; Recomputar coords de píxel (r12/r13/rdi/rbp sobreviven calls)
    imul r10d, r13d, 49             ; 49 = TAMANIO_CELDA(46) + SEPARACION_CELDA(3)
    add  r10d, edi                  ; r10 = pixel_x (left)
    imul r11d, r12d, 49
    add  r11d, ebp                  ; r11 = pixel_y (top)

    ; RoundRect(hdc, left, top, right, bottom, 6, 6)
    mov  rcx, rbx
    mov  edx, r10d
    mov  r8d, r11d
    lea  r9d, [r10+46]
    lea  eax, [r11+46]
    mov  DWORD PTR [rsp+20h], eax
    mov  DWORD PTR [rsp+28h], RADIO_CELDA
    mov  DWORD PTR [rsp+30h], RADIO_CELDA
    call RoundRect

    ; Releer estado para overlay decorativo
    imul eax, r12d, 10
    add  eax, r13d
    movzx eax, BYTE PTR [rsi + rax]

    cmp  eax, 2
    je   DT_DibujarImpacto
    cmp  eax, 3
    je   DT_DibujarFallo
    jmp  DT_SiguienteColumna

    ; ── Impacto: estrella blanca ──────────────────────────────
DT_DibujarImpacto:
    mov  rcx, rbx
    mov  rdx, [rsp+58h]            ; pincelImpacto (blanco) → Polygon lo usa
    call SelectObject
    imul r10d, r13d, 49
    add  r10d, edi
    imul r11d, r12d, 49
    add  r11d, ebp
    mov  rcx, rbx
    lea  edx, [r10+23]             ; centro_x = left + 23
    lea  r8d,  [r11+23]            ; centro_y = top  + 23
    call DibujarEstrellaImpacto
    jmp  DT_SiguienteColumna

    ; ── Fallo: elipse gris ────────────────────────────────────
DT_DibujarFallo:
    mov  rcx, rbx
    mov  rdx, [rsp+60h]            ; pincelFallo (gris)
    call SelectObject
    imul r10d, r13d, 49
    add  r10d, edi
    imul r11d, r12d, 49
    add  r11d, ebp
    mov  rcx, rbx
    lea  edx, [r10+8]
    lea  r8d,  [r11+8]
    lea  r9d,  [r10+38]            ; right  = left + 38
    lea  eax,  [r11+38]            ; bottom = top  + 38
    mov  DWORD PTR [rsp+20h], eax
    call Ellipse

DT_SiguienteColumna:
    inc  r13d
    cmp  r13d, 10
    jl   DT_BuclePorColumna
    inc  r12d
    cmp  r12d, 10
    jl   DT_BuclePorFila

    ; ── Liberar las 5 brochas creadas en el prólogo ──────────
    mov  rcx, [rsp+48h]
    call DeleteObject           ; API GDI: libera pincelAgua
    mov  rcx, [rsp+50h]
    call DeleteObject           ; API GDI: libera pincelBarco
    mov  rcx, [rsp+58h]
    call DeleteObject           ; API GDI: libera pincelImpacto
    mov  rcx, [rsp+60h]
    call DeleteObject           ; API GDI: libera pincelFallo
    mov  rcx, [rsp+68h]
    call DeleteObject           ; API GDI: libera pincelFantasma

    add  rsp, 70h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  r14        ; restaura R14
    pop  r13        ; restaura R13
    pop  r12        ; restaura R12
    pop  rbp        ; restaura RBP
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
DibujarTablero ENDP

; ─────────────────────────────────────────────────────────────
; DibujarPanelMarcador  –  Marcador J1/J2 en la franja superior (y=5..80)
;   Parámetro de entrada (FastCall x64):
;     RCX = hdc — handle al contexto de dispositivo de pintura
;   Stack: 8(ret) + 3×8(push) + 50h(sub) = 112 = 7×16  ✓
; ─────────────────────────────────────────────────────────────
DibujarPanelMarcador PROC
    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil)
    push rdi    ; preserva RDI (no volátil)
    sub  rsp, 50h   ; PRÓLOGO: 3×8(push)+8(ret)+50h=112=7×16; shadow en [rsp+00..1Fh]

    mov  rbx, rcx               ; RCX = hdc (FastCall 1er arg); guardado en RBX (no volátil)

    ; ── Formatear cadenas J1 / J2 ───────────────────────────
    lea   rcx, bufferMarcadorJ1
    lea   rdx, szFormatoMarcadorJ1
    mov   r8d, DWORD PTR [puntajeJ1]
    movzx r9d, BYTE PTR [cantidadNavesJ1]
    call  wsprintfA

    lea   rcx, bufferMarcadorJ2
    lea   rdx, szFormatoMarcadorJ2
    mov   r8d, DWORD PTR [puntajeJ2]
    movzx r9d, BYTE PTR [cantidadNavesJ2]
    call  wsprintfA

    ; ── Propiedades de texto ─────────────────────────────────
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    ; ── Marcador J1 (lado izquierdo, x=10..530) ─────────────
    mov  DWORD PTR [rsp+20h], 25h       ; DT_CENTER|DT_VCENTER|DT_SINGLELINE
    mov  DWORD PTR [rsp+28h], 10        ; RECT.left
    mov  DWORD PTR [rsp+2Ch], 5         ; RECT.top
    mov  DWORD PTR [rsp+30h], 530       ; RECT.right
    mov  DWORD PTR [rsp+34h], 80        ; RECT.bottom
    mov  rcx, rbx
    lea  rdx, bufferMarcadorJ1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    ; ── Marcador J2 (lado derecho, x=570..1090) ──────────────
    mov  DWORD PTR [rsp+28h], 570       ; RECT.left
    mov  DWORD PTR [rsp+30h], 1090      ; RECT.right
    mov  rcx, rbx
    lea  rdx, bufferMarcadorJ2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    add  rsp, 50h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
DibujarPanelMarcador ENDP

; ─────────────────────────────────────────────────────────────
; DibujarBarraInstrucciones  –  Barra de instrucciones (zona inferior)
;   Selecciona el texto instruccional según la fase y el turno,
;   y lo dibuja centrado en el panel inferior (y=592..700).
;   Parámetro de entrada (FastCall x64):
;     RCX = hdc — handle al contexto de dispositivo de pintura
;   Stack: 8(ret) + 3×8(push) + 50h(sub) = 112 = 7×16  ✓
; ─────────────────────────────────────────────────────────────
DibujarBarraInstrucciones PROC
    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil) — almacenará HBRUSH temporal
    push rdi    ; preserva RDI (no volátil) — almacenará puntero al texto
    sub  rsp, 50h   ; PRÓLOGO: 3×8(push)+8(ret)+50h=112=7×16; shadow en [rsp+00..1Fh]

    mov  rbx, rcx               ; RCX = hdc (FastCall 1er arg); guardado en RBX (no volátil)

    ; Fondo de la barra de instrucciones
    mov  DWORD PTR [rsp+28h], 0
    mov  DWORD PTR [rsp+2Ch], 592
    mov  DWORD PTR [rsp+30h], 1100
    mov  DWORD PTR [rsp+34h], 700

    mov  ecx, COLOR_FONDO_VENTANA
    call CreateSolidBrush
    mov  rsi, rax

    mov  rcx, rbx
    lea  rdx, [rsp+28h]
    mov  r8,  rsi
    call FillRect

    mov  rcx, rsi
    call DeleteObject

    ; Propiedades del texto: fondo transparente, color blanco
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode

    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor

    ; RECT donde se dibuja el texto
    mov  DWORD PTR [rsp+28h], 10
    mov  DWORD PTR [rsp+2Ch], 600
    mov  DWORD PTR [rsp+30h], 1090
    mov  DWORD PTR [rsp+34h], 655

    ; Seleccionar string según fase
    movzx eax, BYTE PTR [faseActualJuego]
    cmp  al, 0
    je   BI_ColocarJugador1
    cmp  al, 1
    je   BI_ColocarJugador2
    cmp  al, 2
    je   BI_FaseBatalla
    cmp  al, 3
    je   BI_FaseReglas
    cmp  al, 4
    je   BI_FaseResultados
    cmp  al, 5
    je   BI_FaseMenu
    jmp  BI_Finalizado

BI_FaseReglas:
    lea  rdi, szBarraReglas
    jmp  BI_DibujarTexto

BI_ColocarJugador1:
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    lea  rdi, pTextosBarra_J1
    mov  rdi, QWORD PTR [rdi + rax*8]
    jmp  BI_DibujarTexto

BI_ColocarJugador2:
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    lea  rdi, pTextosBarra_J2
    mov  rdi, QWORD PTR [rdi + rax*8]
    jmp  BI_DibujarTexto

BI_FaseBatalla:
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp  al, 1
    je   BI_TurnoJugador1
    lea  rdi, szBarraBatalla2
    jmp  BI_DibujarTexto
BI_TurnoJugador1:
    lea  rdi, szBarraBatalla1
    jmp  BI_DibujarTexto

BI_FaseResultados:
    movzx eax, BYTE PTR [jugadorGanador]
    cmp  al, 1
    je   BI_VictoriaJugador1
    cmp  al, 2
    je   BI_VictoriaJugador2
    lea  rdi, szBarraEmpate
    jmp  BI_DibujarTexto
BI_VictoriaJugador1:
    lea  rdi, szBarraVictoriaJ1
    jmp  BI_DibujarTexto
BI_VictoriaJugador2:
    lea  rdi, szBarraVictoriaJ2
    jmp  BI_DibujarTexto

BI_FaseMenu:
    lea  rdi, szBarraMenu

BI_DibujarTexto:
    ; Aplicar fuente Arial Bold 26px creada en DibujarEscenaCompleta
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    ; DT_CENTER(1) | DT_VCENTER(4) | DT_SINGLELINE(20h) = 25h
    mov  DWORD PTR [rsp+20h], 25h
    mov  rcx, rbx
    mov  rdx, rdi
    mov  r8d, 0FFFFFFFFh           ; -1 = null-terminated
    lea  r9,  [rsp+28h]
    call DrawTextA

BI_Finalizado:
    add  rsp, 50h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
DibujarBarraInstrucciones ENDP

; ─────────────────────────────────────────────────────────────
; DibujarPantallaResultados  –  Pantalla final con estadísticas
;   Calcula y dibuja: ganador, puntos, barcos hundidos,
;   eficiencia de munición (fallos/impacto) y dominio de turno
;   para ambos jugadores, usando DIV de enteros con el FPU apagado.
;
;   Parámetro de entrada (FastCall x64):
;     RCX = hdc — handle al contexto de dispositivo de pintura
;
;   Stack: 8(ret) + 5×8(push) + 50h(sub) = 128 = 8×16  ✓
;   [rsp+00..1Fh] shadow / [rsp+20h] flags DrawTextA
;   [rsp+28h..37h] RECT reutilizable para DrawTextA
; ─────────────────────────────────────────────────────────────
DibujarPantallaResultados PROC
    push rbx    ; preserva RBX (no volátil) — almacenará el HDC
    push rsi    ; preserva RSI (no volátil)
    push rdi    ; preserva RDI (no volátil)
    push r12    ; preserva R12 (no volátil) — parte entera de divisiones
    push r13    ; preserva R13 (no volátil) — parte decimal de divisiones
    sub  rsp, 50h   ; PRÓLOGO: 5×8(push)+8(ret)+50h=128=8×16; shadow en [rsp+00..1Fh]

    mov  rbx, rcx   ; RCX = hdc (FastCall 1er arg); guardado en RBX (no volátil)

    ; ── Modo texto y fuente ──────────────────────────────────
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    ; ── Titulo ganador (y=95..165) ───────────────────────────
    movzx eax, BYTE PTR [jugadorGanador]
    cmp  al, 1
    je   DP_TituloJ1
    cmp  al, 2
    je   DP_TituloJ2
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor
    lea  rdi, szEmpateRes
    jmp  DP_DibujarTitulo
DP_TituloJ1:
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J1
    call SetTextColor
    lea  rdi, szGanaJ1Res
    jmp  DP_DibujarTitulo
DP_TituloJ2:
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J2
    call SetTextColor
    lea  rdi, szGanaJ2Res
DP_DibujarTitulo:
    mov  DWORD PTR [rsp+20h], 25h
    mov  DWORD PTR [rsp+28h], 0
    mov  DWORD PTR [rsp+2Ch], 95
    mov  DWORD PTR [rsp+30h], 1100
    mov  DWORD PTR [rsp+34h], 165
    mov  rcx, rbx
    mov  rdx, rdi
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    ; ════════════════════════════════════════════════════════════
    ; Preparar buffers de estadísticas — J1
    ; ════════════════════════════════════════════════════════════

    ; buf1: Puntos
    lea  rcx, bufRes1J1
    lea  rdx, szFmtResPts
    mov  r8d, DWORD PTR [puntajeJ1]
    call wsprintfA

    ; buf2: Barcos hundidos = 7 - cantidadNavesJ1
    movzx eax, BYTE PTR [cantidadNavesJ1]
    mov   r12d, 7
    sub   r12d, eax             ; r12d = hundidos (ecx no se usa para no clobberear rcx)
    lea   rcx, bufRes2J1
    lea   rdx, szFmtBarcosH
    mov   r8d, r12d
    call  wsprintfA

    ; buf3: Disparos totales
    lea  rcx, bufRes3J1
    lea  rdx, szFmtResDisp
    mov  r8d, DWORD PTR [disparosTotalesJ1]
    call wsprintfA

    ; buf4: Impactos
    lea  rcx, bufRes4J1
    lea  rdx, szFmtResImpac
    mov  r8d, DWORD PTR [impactosTotalesJ1]
    call wsprintfA

    ; buf5: Eficiencia — "sin datos" si impactos=0
    mov  eax, DWORD PTR [impactosTotalesJ1]
    test eax, eax
    jz   DP_J1Efic0             ; impactos==0 → división imposible, usar texto "sin datos"
    mov  ecx, eax               ; ECX = impactos → RCX (1er arg FastCall para FPU)
    mov  eax, DWORD PTR [disparosTotalesJ1]
    sub  eax, ecx               ; EAX = fallos = disparos - impactos
    mov  edx, eax               ; EDX = fallos → RDX (2do arg FastCall para FPU)
    call CalcularEficienciaFPU  ; FPU x87: FINIT/FILD/FDIVP/FMULP/FISTP; EAX=entero, EDX=decimal
    mov  r12d, eax              ; r12d = A (parte entera de la eficiencia)
    mov  r13d, edx              ; r13d = B (parte decimal)
    lea  rcx, bufRes5J1         ; RCX = buffer destino (1er arg wsprintfA)
    lea  rdx, szFmtResEfic      ; RDX = formato "Eficiencia: %d.%d ..."
    mov  r8d, r12d              ; R8D = A (3er arg)
    mov  r9d, r13d              ; R9D = B (4to arg)
    call wsprintfA              ; API CRT: formatea la cadena de eficiencia en bufRes5J1
    jmp  DP_J1Dom
DP_J1Efic0:
    lea  rcx, bufRes5J1
    lea  rdx, szFmtResEfic0
    call wsprintfA              ; API CRT: escribe "(sin datos)" en bufRes5J1

    ; buf6: Dominio de turno — "sin datos" si no hubo disparos
DP_J1Dom:
    mov  eax, DWORD PTR [disparosTotalesJ1]
    test eax, eax
    jz   DP_J1Dom0              ; sin disparos → división imposible, usar texto "sin datos"
    mov  ecx, DWORD PTR [turnosConHitJ1]   ; ECX = turnosConHit → RCX (1er arg FastCall)
    mov  edx, DWORD PTR [totalTurnosJ1]    ; EDX = totalTurnos → RDX (2do arg FastCall)
    call CalcularDominioFPU                 ; FPU x87: FINIT/FILD/FDIVP/FMULP/FISTP; EAX=%, EDX=decimal
    mov  r12d, eax
    mov  r13d, edx
    lea  rcx, bufRes6J1
    lea  rdx, szFmtResDom
    mov  r8d, r12d
    mov  r9d, r13d
    call wsprintfA              ; API CRT: formatea "Dominio: A.B %" en bufRes6J1
    jmp  DP_PrepJ2
DP_J1Dom0:
    lea  rcx, bufRes6J1
    lea  rdx, szFmtResDom0
    call wsprintfA              ; API CRT: escribe "(sin datos)" en bufRes6J1

DP_PrepJ2:
    ; buf1: Puntos J2
    lea  rcx, bufRes1J2
    lea  rdx, szFmtResPts
    mov  r8d, DWORD PTR [puntajeJ2]
    call wsprintfA

    ; buf2: Barcos hundidos J2
    movzx eax, BYTE PTR [cantidadNavesJ2]
    mov   r12d, 7
    sub   r12d, eax
    lea   rcx, bufRes2J2
    lea   rdx, szFmtBarcosH
    mov   r8d, r12d
    call  wsprintfA

    ; buf3: Disparos J2
    lea  rcx, bufRes3J2
    lea  rdx, szFmtResDisp
    mov  r8d, DWORD PTR [disparosTotalesJ2]
    call wsprintfA

    ; buf4: Impactos J2
    lea  rcx, bufRes4J2
    lea  rdx, szFmtResImpac
    mov  r8d, DWORD PTR [impactosTotalesJ2]
    call wsprintfA

    ; buf5: Eficiencia J2 — idéntica lógica a J1
    mov  eax, DWORD PTR [impactosTotalesJ2]
    test eax, eax
    jz   DP_J2Efic0             ; impactos==0 → división imposible, usar texto "sin datos"
    mov  ecx, eax               ; ECX = impactos J2 → RCX (1er arg FastCall para FPU)
    mov  eax, DWORD PTR [disparosTotalesJ2]
    sub  eax, ecx               ; EAX = fallos J2 = disparos - impactos
    mov  edx, eax               ; EDX = fallos J2 → RDX (2do arg FastCall para FPU)
    call CalcularEficienciaFPU  ; FPU x87: FINIT/FILD/FDIVP/FMULP/FISTP; EAX=entero, EDX=decimal
    mov  r12d, eax
    mov  r13d, edx
    lea  rcx, bufRes5J2
    lea  rdx, szFmtResEfic
    mov  r8d, r12d
    mov  r9d, r13d
    call wsprintfA              ; API CRT: formatea eficiencia de J2 en bufRes5J2
    jmp  DP_J2Dom
DP_J2Efic0:
    lea  rcx, bufRes5J2
    lea  rdx, szFmtResEfic0
    call wsprintfA              ; API CRT: escribe "(sin datos)" en bufRes5J2

    ; buf6: Dominio de turno J2 — misma condición que J1
DP_J2Dom:
    mov  eax, DWORD PTR [disparosTotalesJ2]
    test eax, eax
    jz   DP_J2Dom0              ; sin disparos → división imposible
    mov  ecx, DWORD PTR [turnosConHitJ2]   ; ECX = turnosConHit J2 → RCX (1er arg FastCall)
    mov  edx, DWORD PTR [totalTurnosJ2]    ; EDX = totalTurnos J2 → RDX (2do arg FastCall)
    call CalcularDominioFPU                 ; FPU x87: FINIT/FILD/FDIVP/FMULP/FISTP; EAX=%, EDX=decimal
    mov  r12d, eax
    mov  r13d, edx
    lea  rcx, bufRes6J2
    lea  rdx, szFmtResDom
    mov  r8d, r12d
    mov  r9d, r13d
    call wsprintfA              ; API CRT: formatea dominio de J2 en bufRes6J2
    jmp  DP_DibujarStats
DP_J2Dom0:
    lea  rcx, bufRes6J2
    lea  rdx, szFmtResDom0
    call wsprintfA              ; API CRT: escribe "(sin datos)" en bufRes6J2

    ; ── Dibujar encabezados y las 6 lineas por panel ─────────
    ;   Panel izq (J1): x=30..535   Panel der (J2): x=565..1070
    ;   Encabezado y=178..215, luego 6 lineas cada 40px desde y=222
DP_DibujarStats:
    mov  rcx, rbx
    mov  edx, FONDO_TRANSPARENTE
    call SetBkMode
    mov  rcx, rbx
    mov  rdx, [fuenteInterfaz]
    call SelectObject

    ; Encabezado J1 (rojo, y=178..215)
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J1
    call SetTextColor
    mov  DWORD PTR [rsp+20h], 25h
    mov  DWORD PTR [rsp+28h], 30
    mov  DWORD PTR [rsp+2Ch], 178
    mov  DWORD PTR [rsp+30h], 535
    mov  DWORD PTR [rsp+34h], 215
    mov  rcx, rbx
    lea  rdx, szCabJ1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    ; Encabezado J2 (azul, misma Y)
    mov  rcx, rbx
    mov  edx, COLOR_BARCO_J2
    call SetTextColor
    mov  DWORD PTR [rsp+28h], 565
    mov  DWORD PTR [rsp+30h], 1070
    mov  rcx, rbx
    lea  rdx, szCabJ2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    ; Stats blancas
    mov  rcx, rbx
    mov  edx, COLOR_TEXTO
    call SetTextColor

    ; Panel J1 (x=30..535)
    mov  DWORD PTR [rsp+28h], 30
    mov  DWORD PTR [rsp+30h], 535

    mov  DWORD PTR [rsp+2Ch], 222
    mov  DWORD PTR [rsp+34h], 260
    mov  rcx, rbx
    lea  rdx, bufRes1J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 264
    mov  DWORD PTR [rsp+34h], 302
    mov  rcx, rbx
    lea  rdx, bufRes2J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 306
    mov  DWORD PTR [rsp+34h], 344
    mov  rcx, rbx
    lea  rdx, bufRes3J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 348
    mov  DWORD PTR [rsp+34h], 386
    mov  rcx, rbx
    lea  rdx, bufRes4J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 390
    mov  DWORD PTR [rsp+34h], 428
    mov  rcx, rbx
    lea  rdx, bufRes5J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 432
    mov  DWORD PTR [rsp+34h], 470
    mov  rcx, rbx
    lea  rdx, bufRes6J1
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    ; Panel J2 (x=565..1070, mismas Y)
    mov  DWORD PTR [rsp+28h], 565
    mov  DWORD PTR [rsp+30h], 1070

    mov  DWORD PTR [rsp+2Ch], 222
    mov  DWORD PTR [rsp+34h], 260
    mov  rcx, rbx
    lea  rdx, bufRes1J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 264
    mov  DWORD PTR [rsp+34h], 302
    mov  rcx, rbx
    lea  rdx, bufRes2J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 306
    mov  DWORD PTR [rsp+34h], 344
    mov  rcx, rbx
    lea  rdx, bufRes3J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 348
    mov  DWORD PTR [rsp+34h], 386
    mov  rcx, rbx
    lea  rdx, bufRes4J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 390
    mov  DWORD PTR [rsp+34h], 428
    mov  rcx, rbx
    lea  rdx, bufRes5J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    mov  DWORD PTR [rsp+2Ch], 432
    mov  DWORD PTR [rsp+34h], 470
    mov  rcx, rbx
    lea  rdx, bufRes6J2
    mov  r8d, 0FFFFFFFFh
    lea  r9,  [rsp+28h]
    call DrawTextA

    add  rsp, 50h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  r13        ; restaura R13
    pop  r12        ; restaura R12
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
DibujarPantallaResultados ENDP

PUBLIC ManejarEventoPintura
PUBLIC DibujarEscenaCompleta
PUBLIC DibujarTablero
PUBLIC DibujarEstrellaImpacto
PUBLIC DibujarPanelMarcador

END
