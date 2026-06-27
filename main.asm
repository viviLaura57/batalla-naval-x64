; ============================================================
; Archivo      : main.asm
; Módulo       : 1 — Punto de entrada, WndProc y datos globales
; Proyecto     : Batalla Naval — UMSS, Programación en Bajo Nivel
; Materia      : Taller de Programación en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) — Convención FastCall
; Descripción  : Contiene WinMain, ProcedimientoVentana (WndProc),
;                InicializarEstadoJuego y TODOS los datos globales
;                del juego (tableros, fases, puntajes, estadísticas).
;                Los demás módulos consumen estos datos vía EXTERN.
; Compilar     : ml64 /c main.asm
; Enlazar      : link /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup
;                /OUT:BatallaNaval.exe main.obj render.obj
;                placement.obj hover.obj battle.obj
;                user32.lib kernel32.lib gdi32.lib
; ============================================================
OPTION CASEMAP:NONE

; ─── Constantes Windows ──────────────────────────────────────
CS_HREDRAW      EQU 0002h
CS_VREDRAW      EQU 0001h
IDC_ARROW       EQU 32512
WS_CAPTION      EQU 00C00000h
WS_SYSMENU      EQU 00080000h
WS_MINIMIZEBOX  EQU 00020000h
ESTILO_VENTANA  EQU WS_CAPTION OR WS_SYSMENU OR WS_MINIMIZEBOX

WM_DESTROY      EQU 0002h
WM_PAINT        EQU 000Fh
WM_LBUTTONDOWN  EQU 0201h
WM_RBUTTONDOWN  EQU 0204h
WM_MOUSEMOVE    EQU 0200h
WM_KEYDOWN      EQU 0100h
VK_E            EQU 45h       ; tecla E — Empezar / volver al Menu
VK_R            EQU 52h       ; tecla R — Rotar barco
VK_Q            EQU 51h       ; tecla Q — Terminar Juego
SW_SHOW         EQU 5
CW_USEDEFAULT   EQU 80000000h

; ─── Constantes del juego ────────────────────────────────────
ANCHO_VENTANA       EQU 1100
ALTO_VENTANA        EQU 700
TAMANIO_CELDA       EQU 46
SEPARACION_CELDA    EQU 3
RADIO_CELDA         EQU 6
ORIGEN_X_TABLERO1   EQU 40
ORIGEN_X_TABLERO2   EQU 580
ORIGEN_Y_TABLEROS   EQU 90

FASE_COLOCAR_J1 EQU 0
FASE_COLOCAR_J2 EQU 1
FASE_BATALLA    EQU 2
FASE_TRANSICION EQU 3
FASE_RESULTADOS EQU 4
FASE_MENU       EQU 5

; ─── Imports ─────────────────────────────────────────────────
EXTERN GetModuleHandleA         : PROC
EXTERN LoadCursorA              : PROC
EXTERN RegisterClassExA         : PROC
EXTERN CreateWindowExA          : PROC
EXTERN ShowWindow               : PROC
EXTERN UpdateWindow             : PROC
EXTERN GetMessageA              : PROC
EXTERN TranslateMessage         : PROC
EXTERN DispatchMessageA         : PROC
EXTERN PostQuitMessage          : PROC
EXTERN DefWindowProcA           : PROC
EXTERN ExitProcess              : PROC
EXTERN InvalidateRect           : PROC
EXTERN ManejarEventoPintura     : PROC
EXTERN ValidarPosicionBarco     : PROC
EXTERN ColocarBarcoEnTablero    : PROC
EXTERN AlternarOrientacionBarco : PROC
EXTERN ManejarMovimientoRaton   : PROC
EXTERN ProcesarDisparoAtaque    : PROC

; ─── .data ───────────────────────────────────────────────────
.data
szNombreClase   db  "BNWndClass", 0
szTitulo        db  "Batalla Naval - UMSS", 0
tamanosFlota    db  5, 4, 3, 3, 3, 2, 2  ; Portaviones,Acorazado,Crucero×2,Submarino,Destructor×2

szColocar       db  "Coloca tus barcos  [Clic D = girar]", 0
szBatalla       db  "Fase de Batalla", 0
szGanador       db  "JUGADOR   GANA", 0
szPrecFmt       db  "Precision: ", 0
szTransicion    db  "PASA EL CONTROL AL SIGUIENTE JUGADOR", 0
szSubtrans      db  "Presiona cualquier tecla para continuar", 0
szConfirmar     db  "CONFIRMAR", 0
szAleatorio     db  "ALEATORIO", 0
szFilas         db  "ABCDEFGHIJ", 0
puntajeJ1       DWORD 0
puntajeJ2       DWORD 0

; ─── .data? ──────────────────────────────────────────────────
.data?
instanciaAplicacion QWORD ?
ventanaPrincipal    QWORD ?

; Estado global (faseActualJuego: 0..5 según constantes FASE_*)
faseActualJuego         BYTE  ?
jugadorEnTurno          BYTE  ?
indiceBarcoPorColocar   BYTE  ?   ; 0=Portaviones 1=Acorazado 2=Crucero1 3=Crucero2 4=Submarino 5=Destructor1 6=Destructor2
orientacionBarco        BYTE  ?   ; 0=Horizontal  1=Vertical
filaVistaPreviaBarco    BYTE  ?
columnaVistaPreviaBarco BYTE  ?

; Tableros: 100 bytes c/u, índice = fila*10 + col
; 0x00=agua  0x01=barco  0x02=impacto  0x03=fallo
; Los 4 tableros son contiguos → 400 bytes borrados con rep stosb
tableroNavesJ1      BYTE  100 dup(?)
tableroDisparosJ1   BYTE  100 dup(?)
tableroNavesJ2      BYTE  100 dup(?)
tableroDisparosJ2   BYTE  100 dup(?)

celdasVivasJ1   BYTE  ?   ; celdas vivas (inicia en 22)
celdasVivasJ2   BYTE  ?
cantidadNavesJ1 BYTE  ?   ; naves enteras vivas (inicia en 7)
cantidadNavesJ2 BYTE  ?

disparosTotalesJ1   DWORD ?
impactosTotalesJ1   DWORD ?
disparosTotalesJ2   DWORD ?
impactosTotalesJ2   DWORD ?

totalTurnosJ1       DWORD ?   ; turnos que J1 comenzó (inicia en 1)
totalTurnosJ2       DWORD ?   ; turnos que J2 comenzó
turnosConHitJ1      DWORD ?   ; turnos en que J1 acertó al menos una vez
turnosConHitJ2      DWORD ?
primerHitTurnoJ1    BYTE  ?   ; flag: ya se contó un hit en el turno actual de J1
primerHitTurnoJ2    BYTE  ?

jugadorGanador  BYTE  ?
bufferPrecision BYTE  32 dup(?)

; WNDCLASSEX (80 bytes en x64 — offsets calculados manualmente)
cv_tamanoEstructura  DWORD ?   ; +00
cv_estiloClase       DWORD ?   ; +04
cv_punteroProc       QWORD ?   ; +08
cv_bytesExtraClase   DWORD ?   ; +16
cv_bytesExtraVentana DWORD ?   ; +20
cv_instanciaApp      QWORD ?   ; +24
cv_iconoPrincipal    QWORD ?   ; +32
cv_cursor            QWORD ?   ; +40
cv_pincelFondo       QWORD ?   ; +48
cv_nombreMenu        QWORD ?   ; +56
cv_nombreClase       QWORD ?   ; +64
cv_iconoPequeno      QWORD ?   ; +72  → total 80 bytes

; MSG (48 bytes en x64)
bufferMensaje   BYTE  48 dup(?)

; ─── Exports para módulos posteriores ────────────────────────
PUBLIC instanciaAplicacion, ventanaPrincipal
PUBLIC faseActualJuego, jugadorEnTurno
PUBLIC indiceBarcoPorColocar, orientacionBarco, filaVistaPreviaBarco, columnaVistaPreviaBarco
PUBLIC tableroNavesJ1, tableroDisparosJ1, tableroNavesJ2, tableroDisparosJ2
PUBLIC celdasVivasJ1, celdasVivasJ2, cantidadNavesJ1, cantidadNavesJ2
PUBLIC disparosTotalesJ1, impactosTotalesJ1, disparosTotalesJ2, impactosTotalesJ2
PUBLIC jugadorGanador, bufferPrecision, puntajeJ1, puntajeJ2
PUBLIC totalTurnosJ1, totalTurnosJ2, turnosConHitJ1, turnosConHitJ2
PUBLIC primerHitTurnoJ1, primerHitTurnoJ2
PUBLIC tamanosFlota, szFilas
PUBLIC szColocar, szBatalla, szGanador, szPrecFmt
PUBLIC szTransicion, szSubtrans, szConfirmar, szAleatorio

; ─── .code ───────────────────────────────────────────────────
.code

; ─────────────────────────────────────────────────────────────
; WinMain
;   Punto de entrada lógico: registra la clase, crea la ventana
;   y corre el bucle de mensajes de Windows.
;   Convención FastCall x64: sin parámetros de entrada.
;   Stack frame: 8(ret) + 68h = 0x70 = 112 = 7×16  ✓
;   [rsp+00..1Fh] shadow space (32 bytes obligatorios FastCall)
;   [rsp+20h..5Fh] 8 slots de 8 bytes = args 5-12 de CreateWindowExA
; ─────────────────────────────────────────────────────────────
WinMain PROC
    sub  rsp, 68h       ; PRÓLOGO: 8(ret)+68h=112=7×16; reserva shadow(20h)+args extra(40h)

    xor  rcx, rcx                   ; RCX = NULL (hModule=NULL → módulo del proceso actual)
    call GetModuleHandleA            ; API Kernel32: obtiene hInstance del EXE en ejecución
    mov  [instanciaAplicacion], rax  ; guarda hInstance global para WNDCLASSEX y CreateWindowExA

    call InicializarEstadoJuego     ; resetea tableros, fase y puntajes antes de crear la ventana

    ; ── Llenar WNDCLASSEX ────────────────────────────────────
    mov  DWORD PTR [cv_tamanoEstructura],  80
    mov  DWORD PTR [cv_estiloClase],       CS_HREDRAW OR CS_VREDRAW
    lea  rax, ProcedimientoVentana
    mov  [cv_punteroProc], rax
    mov  DWORD PTR [cv_bytesExtraClase],   0
    mov  DWORD PTR [cv_bytesExtraVentana], 0
    mov  rax, [instanciaAplicacion]
    mov  [cv_instanciaApp], rax
    mov  QWORD PTR [cv_iconoPrincipal],    0

    xor  rcx, rcx
    mov  edx, IDC_ARROW
    call LoadCursorA
    mov  [cv_cursor], rax

    mov  QWORD PTR [cv_pincelFondo],  0
    mov  QWORD PTR [cv_nombreMenu],   0
    lea  rax, szNombreClase
    mov  [cv_nombreClase], rax
    mov  QWORD PTR [cv_iconoPequeno], 0

    lea  rcx, cv_tamanoEstructura           ; RCX = puntero a la estructura WNDCLASSEX rellena
    call RegisterClassExA                   ; API User32: registra la clase de ventana con el SO
    test ax, ax
    jz   SalidaAplicacion                   ; AX==0: fallo al registrar la clase → abortar

    ; ── CreateWindowExA (12 argumentos) ──────────────────────
    ; Args 1-4 en registros (FastCall); args 5-12 en la pila desde [rsp+20h]
    xor  rcx, rcx                           ; RCX = dwExStyle = 0 (sin estilos extendidos)
    lea  rdx, szNombreClase                 ; RDX = lpClassName = "BNWndClass"
    lea  r8,  szTitulo                      ; R8  = lpWindowName = "Batalla Naval - UMSS"
    mov  r9d, ESTILO_VENTANA                ; R9  = dwStyle (CAPTION|SYSMENU|MINIMIZEBOX)
    mov  DWORD PTR [rsp+20h], CW_USEDEFAULT   ; arg5 x = CW_USEDEFAULT (posición automática)
    mov  DWORD PTR [rsp+28h], CW_USEDEFAULT   ; arg6 y = CW_USEDEFAULT
    mov  DWORD PTR [rsp+30h], ANCHO_VENTANA   ; arg7 nWidth  = 1100 px
    mov  DWORD PTR [rsp+38h], ALTO_VENTANA    ; arg8 nHeight = 700 px
    mov  QWORD PTR [rsp+40h], 0               ; arg9 hWndParent = NULL (ventana raíz)
    mov  QWORD PTR [rsp+48h], 0               ; arg10 hMenu = NULL
    mov  rax, [instanciaAplicacion]
    mov  [rsp+50h], rax                        ; arg11 hInstance del proceso
    mov  QWORD PTR [rsp+58h], 0               ; arg12 lpParam = NULL
    call CreateWindowExA                       ; API User32: crea la ventana principal del juego
    test rax, rax
    jz   SalidaAplicacion                      ; RAX==0: fallo al crear la ventana → abortar
    mov  [ventanaPrincipal], rax               ; guarda hWnd para uso global

    mov  rcx, rax                              ; RCX = hWnd recién creado
    mov  edx, SW_SHOW                          ; RDX = nCmdShow = SW_SHOW (mostrar normal)
    call ShowWindow                            ; API User32: hace visible la ventana

    mov  rcx, [ventanaPrincipal]               ; RCX = hWnd
    call UpdateWindow                          ; API User32: fuerza repintado inicial (WM_PAINT)

    ; ── Bucle de mensajes ────────────────────────────────────
BuclePrincipalMensajes:
    lea  rcx, bufferMensaje                 ; RCX = &MSG (estructura de 48 bytes en .data?)
    xor  rdx, rdx                           ; RDX = hWnd = NULL (filtra mensajes de cualquier ventana)
    xor  r8,  r8                            ; R8  = wMsgFilterMin = 0 (sin filtro mínimo)
    xor  r9,  r9                            ; R9  = wMsgFilterMax = 0 (sin filtro máximo)
    call GetMessageA                        ; API User32: extrae mensaje de la cola (bloqueante)
    test eax, eax
    jle  FinBucleMensajes                   ; EAX<=0: WM_QUIT(0) o error(-1) → salir del bucle

    lea  rcx, bufferMensaje                 ; RCX = &MSG
    call TranslateMessage                   ; API User32: traduce WM_KEYDOWN a WM_CHAR si aplica

    lea  rcx, bufferMensaje                 ; RCX = &MSG
    call DispatchMessageA                   ; API User32: envía el mensaje al WndProc correspondiente
    jmp  BuclePrincipalMensajes             ; salto incondicional: continúa el bucle de mensajes

FinBucleMensajes:
    mov  eax, DWORD PTR [bufferMensaje+16]  ; wParam de WM_QUIT → código de salida del proceso

SalidaAplicacion:
    add  rsp, 68h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    ret
WinMain ENDP

; ─────────────────────────────────────────────────────────────
; ProcedimientoVentana  –  WndProc: despachador de mensajes
;   Función de devolución de llamada registrada en WNDCLASSEX.
;   El SO la invoca por cada mensaje enviado a la ventana.
;
;   Parámetros de entrada (convención FastCall Windows x64):
;     RCX = hWnd   — handle a la ventana que recibe el mensaje
;     RDX = uMsg   — código del mensaje (WM_PAINT, WM_DESTROY…)
;     R8  = wParam — parámetro 1 del mensaje (código de tecla, etc.)
;     R9  = lParam — parámetro 2 del mensaje (coordenadas ratón, etc.)
;
;   RCX/RDX/R8/R9 llegan intactos a PV_MensajePorDefecto porque
;   ninguna rama anterior los modifica antes de bifurcar.
;   Stack: 8(ret) + 28h = 48 = 3×16  ✓
; ─────────────────────────────────────────────────────────────
ProcedimientoVentana PROC
    sub  rsp, 28h           ; PRÓLOGO: 8(ret)+28h=48=3×16; shadow space (20h) + relleno (8h)

    cmp  edx, WM_DESTROY
    je   PV_DestruirVentana     ; WM_DESTROY: el SO destruye la ventana → publicar WM_QUIT

    cmp  edx, WM_PAINT
    je   PV_MensajePintura      ; WM_PAINT: región inválida → invocar módulo de renderizado

    cmp  edx, WM_RBUTTONDOWN
    je   PV_BotonDerechoRaton   ; WM_RBUTTONDOWN: clic derecho → rotar orientación del barco

    cmp  edx, WM_LBUTTONDOWN
    je   PV_BotonIzquierdoRaton ; WM_LBUTTONDOWN: clic izquierdo → colocar barco o disparar

    cmp  edx, WM_MOUSEMOVE
    je   PV_MovimientoRaton     ; WM_MOUSEMOVE: movimiento → actualizar vista previa fantasma

    cmp  edx, WM_KEYDOWN
    je   PV_TeclaPulsada        ; WM_KEYDOWN: tecla presionada → procesar E / R / Q

PV_MensajePorDefecto:
    call DefWindowProcA         ; API User32: procesamiento por defecto de mensajes no manejados
    jmp  PV_RetornoMensaje      ; salto incondicional: evita ejecutar las ramas siguientes

PV_MensajePintura:
    call ManejarEventoPintura   ; delega el pintado completo al módulo render.asm
    xor  eax, eax               ; retorno = 0 (mensaje procesado correctamente)
    jmp  PV_RetornoMensaje

PV_BotonDerechoRaton:
    call AlternarOrientacionBarco ; delega la rotación al módulo placement.asm
    xor  eax, eax
    jmp  PV_RetornoMensaje

PV_MovimientoRaton:
    mov  rcx, r9                ; RCX = lParam (coordenadas x=low16, y=high16 del ratón)
    call ManejarMovimientoRaton ; delega la actualización del fantasma al módulo hover.asm
    xor  eax, eax
    jmp  PV_RetornoMensaje

PV_TeclaPulsada:
    movzx eax, BYTE PTR [faseActualJuego]

    ; ── Tecla E: empezar juego (menu→0) o volver al menu (resultados→5) ──
    cmp   r8d, VK_E
    jne   TP_NoEsTeclaE
    cmp   al, FASE_MENU
    jne   TP_VerificarResultados
    call  InicializarEstadoJuego                 ; resetea todo, queda en FASE_MENU
    mov   BYTE PTR [faseActualJuego], FASE_TRANSICION
    jmp   TP_RepintarVentana
TP_VerificarResultados:
    cmp   al, FASE_RESULTADOS
    jne   TP_VerificarTransicion
    mov   BYTE PTR [faseActualJuego], FASE_MENU
    jmp   TP_RepintarVentana
TP_VerificarTransicion:
    cmp   al, FASE_TRANSICION
    jne   TP_FinProcesarTecla
    mov   BYTE PTR [faseActualJuego], FASE_COLOCAR_J1
    jmp   TP_RepintarVentana

    ; ── Tecla R: rotar barco (solo en colocacion) ────────────────────────
TP_NoEsTeclaE:
    cmp   r8d, VK_R
    jne   TP_NoEsTeclaR
    cmp   al, FASE_COLOCAR_J2
    jg    TP_FinProcesarTecla
    call  AlternarOrientacionBarco
    jmp   TP_FinProcesarTecla

    ; ── Tecla Q: forzar fin de partida (solo en batalla) ─────────────────
TP_NoEsTeclaR:
    cmp   r8d, VK_Q
    jne   TP_FinProcesarTecla
    cmp   al, FASE_BATALLA
    jne   TP_FinProcesarTecla
    ; Determinar ganador por hits acumulados
    mov   eax, DWORD PTR [impactosTotalesJ1]
    mov   ecx, DWORD PTR [impactosTotalesJ2]
    cmp   eax, ecx
    jg    TP_GanoJugador1
    jl    TP_GanoJugador2
    mov   BYTE PTR [jugadorGanador], 0       ; empate
    jmp   TP_FinalizarJuego
TP_GanoJugador1:
    mov   BYTE PTR [jugadorGanador], 1
    jmp   TP_FinalizarJuego
TP_GanoJugador2:
    mov   BYTE PTR [jugadorGanador], 2
TP_FinalizarJuego:
    mov   BYTE PTR [faseActualJuego], FASE_RESULTADOS

TP_RepintarVentana:
    mov   rcx, [ventanaPrincipal]
    xor   rdx, rdx
    xor   r8d, r8d
    call  InvalidateRect

TP_FinProcesarTecla:
    xor  eax, eax
    jmp  PV_RetornoMensaje

PV_BotonIzquierdoRaton:
    movzx eax, BYTE PTR [faseActualJuego]
    cmp   eax, FASE_BATALLA
    je    PV_ClicEnFaseBatalla
    cmp   eax, FASE_COLOCAR_J2
    jg    PV_FinProcesamientoClic   ; fase > 1 y != batalla → ignorar

    ; ── Fase de colocación (faseActualJuego 0 o 1) ───────────────────────
    movzx r10d, r9w             ; r10d = x píxeles (low 16)
    shr   r9d,  16
    movzx r11d, r9w             ; r11d = y píxeles (high 16)

    ; Origen según fase: J1 → ORIGEN_X_TABLERO1 (40), J2 → ORIGEN_X_TABLERO2 (580)
    movzx eax, BYTE PTR [faseActualJuego]
    test  eax, eax
    jz    CI_UsarOrigenTablero1
    sub   r10d, ORIGEN_X_TABLERO2
    jmp   CI_RestarOrigenY
CI_UsarOrigenTablero1:
    sub   r10d, ORIGEN_X_TABLERO1
CI_RestarOrigenY:
    sub   r11d, ORIGEN_Y_TABLEROS

    ; idiv+cdq: convierte píxeles a coordenada de celda, filtrando clics negativos
    mov   eax, r10d
    cdq                             ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    mov   ecx, 49                   ; divisor = PASO_CELDA (TAMANIO_CELDA(46) + SEPARACION(3))
    idiv  ecx                       ; IDIV: eax = columna = px_x/49; EDX fue preparado con CDQ
    test  eax, eax
    js    PV_FinProcesamientoClic   ; columna < 0 → clic a la izquierda del tablero, descartar
    cmp   eax, 9
    jg    PV_FinProcesamientoClic   ; columna > 9 → clic a la derecha del tablero, descartar
    mov   r10d, eax                 ; r10d = columna válida (0-9)

    mov   eax, r11d
    cdq                             ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    idiv  ecx                       ; IDIV: eax = fila = px_y/49; ecx=49 intacto (no clobbered)
    test  eax, eax
    js    PV_FinProcesamientoClic   ; fila < 0 → clic sobre la barra superior, descartar
    cmp   eax, 9
    jg    PV_FinProcesamientoClic   ; fila > 9 → clic bajo el tablero, descartar
    mov   r11d, eax                 ; r11d = fila válida (0-9)

    ; Guardar fila y columna: ValidarPosicionBarco clobea r10 (lo usa como contador de bucle)
    mov   DWORD PTR [rsp+20h], r11d   ; salvar fila en stack
    mov   DWORD PTR [rsp+24h], r10d   ; salvar columna en stack
    mov   rcx, r11
    mov   rdx, r10
    call  ValidarPosicionBarco
    test  eax, eax
    jz    PV_FinProcesamientoClic

    mov   ecx, DWORD PTR [rsp+20h]    ; restaurar fila
    mov   edx, DWORD PTR [rsp+24h]    ; restaurar columna
    call  ColocarBarcoEnTablero
    jmp   PV_FinProcesamientoClic

    ; ── Fase de batalla: clic en tablero de ataque ───────────────────────
PV_ClicEnFaseBatalla:
    movzx r10d, r9w             ; r10d = x píxeles
    shr   r9d,  16
    movzx r11d, r9w             ; r11d = y píxeles

    ; J1 ataca la derecha (ORIGEN_X_TABLERO2=580), J2 ataca la izquierda (ORIGEN_X_TABLERO1=40)
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp   eax, 1
    je    CB_AtacarLadoDerecho
    sub   r10d, ORIGEN_X_TABLERO1
    jmp   CB_RestarOrigenY
CB_AtacarLadoDerecho:
    sub   r10d, ORIGEN_X_TABLERO2
CB_RestarOrigenY:
    sub   r11d, ORIGEN_Y_TABLEROS

    ; idiv+cdq: convierte píxeles a coordenada de celda, descartando clics fuera del tablero
    mov   eax, r10d
    cdq                             ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    mov   ecx, 49                   ; divisor = PASO_CELDA (46+3)
    idiv  ecx                       ; IDIV: eax = columna = px_x/49; EDX fue preparado con CDQ
    test  eax, eax
    js    PV_FinProcesamientoClic   ; columna < 0 → fuera del tablero de ataque, descartar
    cmp   eax, 9
    jg    PV_FinProcesamientoClic   ; columna > 9 → fuera del tablero de ataque, descartar
    mov   r10d, eax                 ; r10d = columna válida (0-9)

    mov   eax, r11d
    cdq                             ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    idiv  ecx                       ; IDIV: eax = fila = px_y/49; ecx=49 intacto
    test  eax, eax
    js    PV_FinProcesamientoClic   ; fila < 0 → fuera del tablero de ataque, descartar
    cmp   eax, 9
    jg    PV_FinProcesamientoClic   ; fila > 9 → fuera del tablero de ataque, descartar
    mov   r11d, eax                 ; r11d = fila válida (0-9)

    mov   rcx, r11                  ; RCX = fila (1er arg FastCall para ProcesarDisparoAtaque)
    mov   rdx, r10                  ; RDX = columna (2do arg FastCall)
    call  ProcesarDisparoAtaque     ; delega la lógica de disparo al módulo battle.asm

PV_FinProcesamientoClic:
    xor  eax, eax
    jmp  PV_RetornoMensaje

PV_DestruirVentana:
    xor  ecx, ecx               ; RCX = nExitCode = 0 (código de salida normal)
    call PostQuitMessage         ; API User32: publica WM_QUIT → GetMessageA retornará 0
    xor  eax, eax               ; retorno = 0 (mensaje procesado)

PV_RetornoMensaje:
    add  rsp, 28h               ; EPÍLOGO: restaura RSP al valor previo al prólogo
    ret
ProcedimientoVentana ENDP

; ─────────────────────────────────────────────────────────────
; InicializarEstadoJuego  –  Resetea todas las variables de juego
;   Sin llamadas internas → no necesita shadow space.
;   Solo requiere preservar RDI (no volátil) porque REP STOSB
;   lo usa implícitamente como puntero destino.
;   Stack: 8(ret) + 1×8(push) = 16 = 1×16  ✓
; ─────────────────────────────────────────────────────────────
InicializarEstadoJuego PROC
    push rdi    ; preserva RDI (registro no volátil — FastCall x64); REP STOSB lo modifica

    mov  BYTE PTR [faseActualJuego],         FASE_MENU
    mov  BYTE PTR [jugadorEnTurno],          1
    mov  BYTE PTR [indiceBarcoPorColocar],   0
    mov  BYTE PTR [orientacionBarco],        0
    mov  BYTE PTR [filaVistaPreviaBarco],    0FFh
    mov  BYTE PTR [columnaVistaPreviaBarco], 0FFh
    mov  BYTE PTR [celdasVivasJ1],           22  ; 5+4+3+3+3+2+2 = 22 celdas de barco
    mov  BYTE PTR [celdasVivasJ2],           22
    mov  BYTE PTR [cantidadNavesJ1],         7   ; 7 naves enteras
    mov  BYTE PTR [cantidadNavesJ2],         7
    mov  DWORD PTR [disparosTotalesJ1],      0
    mov  DWORD PTR [impactosTotalesJ1],      0
    mov  DWORD PTR [disparosTotalesJ2],      0
    mov  DWORD PTR [impactosTotalesJ2],      0
    mov  DWORD PTR [totalTurnosJ1],          1   ; J1 comienza con su primer turno
    mov  DWORD PTR [totalTurnosJ2],          0
    mov  DWORD PTR [turnosConHitJ1],         0
    mov  DWORD PTR [turnosConHitJ2],         0
    mov  BYTE PTR  [primerHitTurnoJ1],       0
    mov  BYTE PTR  [primerHitTurnoJ2],       0
    mov  BYTE PTR [jugadorGanador],          0
    mov  DWORD PTR [puntajeJ1],              0
    mov  DWORD PTR [puntajeJ2],              0

    lea  rdi, tableroNavesJ1        ; RDI = dirección base del primer tablero (destino REP STOSB)
    xor  eax, eax                   ; EAX = 0x00 (valor de relleno: celda vacía de agua)
    mov  ecx, 400                   ; ECX = contador: 4 tableros × 100 bytes = 400 bytes
    rep  stosb                      ; INTERACCIÓN MEMORIA: rellena [RDI..RDI+400) con 0x00, avanza RDI

    pop  rdi    ; restaura RDI (no volátil) al valor guardado en el prólogo
    ret
InicializarEstadoJuego ENDP

; ─────────────────────────────────────────────────────────────
; mainCRTStartup  –  Punto de entrada real del ejecutable
;   El enlazador usa /ENTRY:mainCRTStartup como símbolo de inicio.
;   Llama a WinMain y termina el proceso con su código de salida.
;   Stack: 8(ret) + 28h = 48 = 3×16  ✓
; ─────────────────────────────────────────────────────────────
mainCRTStartup PROC
    sub  rsp, 28h       ; PRÓLOGO: 8(ret)+28h=48=3×16; shadow space (20h) + relleno (8h)
    call WinMain        ; invoca la lógica principal; EAX = código de salida al regresar
    mov  ecx, eax       ; RCX = código de salida (1er arg FastCall para ExitProcess)
    call ExitProcess    ; API Kernel32: termina el proceso con el código recibido de WinMain
mainCRTStartup ENDP

END
