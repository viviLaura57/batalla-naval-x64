; ============================================================
; Archivo      : hover.asm
; Módulo       : 4 — Vista previa fantasma (WM_MOUSEMOVE)
; Proyecto     : Batalla Naval — UMSS, Programación en Bajo Nivel
; Materia      : Taller de Programación en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) — Convención FastCall
; Descripción  : Contiene ManejarMovimientoRaton, invocado desde
;                ProcedimientoVentana al recibir WM_MOUSEMOVE.
;                Convierte las coordenadas de píxel del ratón a
;                coordenadas de celda (fila, columna) usando IDIV,
;                actualiza filaVistaPreviaBarco / columnaVistaPreviaBarco
;                y llama a InvalidateRect solo si la celda cambió.
; Compilar     : ml64 /c hover.asm
; ============================================================
OPTION CASEMAP:NONE

; ─── Variables de main.asm ───────────────────────────────────
EXTERN faseActualJuego          : BYTE
EXTERN jugadorEnTurno           : BYTE
EXTERN orientacionBarco         : BYTE
EXTERN indiceBarcoPorColocar    : BYTE
EXTERN filaVistaPreviaBarco     : BYTE
EXTERN columnaVistaPreviaBarco  : BYTE
EXTERN ventanaPrincipal         : QWORD
EXTERN tamanosFlota             : BYTE

EXTERN InvalidateRect : PROC

; ─── Constantes ──────────────────────────────────────────────
FASE_COLOCAR_J1     EQU 0
FASE_COLOCAR_J2     EQU 1
FASE_BATALLA        EQU 2

ORIGEN_X_TABLERO1   EQU 40
ORIGEN_X_TABLERO2   EQU 580
ORIGEN_Y_TABLEROS   EQU 90
PASO_CELDA          EQU 49          ; TAMANIO_CELDA(46) + SEPARACION_CELDA(3)

CURSOR_FUERA_TABLERO EQU 0FFh       ; sentinel: mouse fuera del tablero

.code

; ─────────────────────────────────────────────────────────────
; ManejarMovimientoRaton  –  Handler de WM_MOUSEMOVE
;   Actualiza las variables de vista previa del fantasma para que
;   DibujarTablero pueda mostrar la silueta del barco en la celda
;   bajo el cursor. Solo repinta si la celda cambió (optimización).
;
;   Parámetro de entrada (FastCall x64):
;     RCX = lParam de WM_MOUSEMOVE — x en bits [0..15], y en bits [16..31]
;   Sin retorno útil (void).
;
;   Lógica de la función:
;     1. Ignorar si faseActualJuego > FASE_BATALLA (no hay tablero activo)
;     2. Extraer x/y de lParam con MOVZX y SHR
;     3. Restar origen del tablero según fase y turno activo
;     4. Dividir entre PASO_CELDA (49) con IDIV → obtener columna y fila
;     5. Si la celda no cambió respecto a la previa, salir sin repintar
;     6. Si el cursor salió del tablero, activar sentinel 0xFF
;     7. Llamar InvalidateRect solo cuando hubo cambio real
;
;   Stack: 8(ret) + 28h(sub) = 48 = 3×16  ✓
;   r10d = columna (volátil — válido sin calls internas)
;   r11d = fila    (volátil — válido sin calls internas)
; ─────────────────────────────────────────────────────────────
ManejarMovimientoRaton PROC
    sub  rsp, 28h   ; PRÓLOGO: 8(ret)+28h=48=3×16; shadow space (20h) + relleno (8h)

    ; ── 1. Solo activo en fases 0, 1 y 2 ────────────────────────
    movzx eax, BYTE PTR [faseActualJuego]
    cmp   al, FASE_BATALLA
    jg    MR_RatonFueraTablero  ; fase > 2 → no hay tablero interactivo, tratar como "fuera"

    ; ── 2. Extraer x / y del lParam ──────────────────────────────
    mov   eax,  ecx               ; eax = lParam (32 bits suficiente)
    movzx r10d, ax                ; r10d = x píxel (bits 0-15)
    shr   eax,  16
    movzx r11d, ax                ; r11d = y píxel (bits 16-31)

    ; ── 3. Origen de tablero según fase y turno ──────────────────
    ; Fase 0 → ORIGEN_X_TABLERO1(40)  |  Fase 1 → ORIGEN_X_TABLERO2(580)
    ; Fase 2, J1 ataca → ORIGEN_X_TABLERO2(580)  |  Fase 2, J2 ataca → ORIGEN_X_TABLERO1(40)
    movzx eax, BYTE PTR [faseActualJuego]
    cmp   al, FASE_BATALLA
    je    MR_OrigenEnFaseBatalla
    test  eax, eax
    jz    MR_UsarOrigenTablero1
    sub   r10d, ORIGEN_X_TABLERO2          ; fase 1 (J2 coloca) → x - 580
    jmp   MR_RestarOrigenY
MR_OrigenEnFaseBatalla:
    movzx eax, BYTE PTR [jugadorEnTurno]
    cmp   al, 1
    je    MR_OrigenBatallaX2
    sub   r10d, ORIGEN_X_TABLERO1          ; J2 ataca izquierda → x - 40
    jmp   MR_RestarOrigenY
MR_OrigenBatallaX2:
    sub   r10d, ORIGEN_X_TABLERO2          ; J1 ataca derecha → x - 580
    jmp   MR_RestarOrigenY
MR_UsarOrigenTablero1:
    sub   r10d, ORIGEN_X_TABLERO1          ; fase 0 (J1 coloca) → x - 40
MR_RestarOrigenY:
    sub   r11d, ORIGEN_Y_TABLEROS          ; y - 90

    ; Negativo → fuera del tablero
    test  r10d, r10d
    js    MR_RatonFueraTablero
    test  r11d, r11d
    js    MR_RatonFueraTablero

    ; ── 4. Píxeles → columna ─────────────────────────────────────
    mov   eax, r10d
    cdq                           ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    mov   ecx, PASO_CELDA         ; ECX = divisor = 49 (TAMANIO_CELDA + SEPARACION_CELDA)
    idiv  ecx                     ; IDIV: EAX = columna = px_x/49; EDX = resto; EDX preparado con CDQ
    test  eax, eax
    js    MR_RatonFueraTablero    ; columna < 0 → cursor a la izquierda del tablero, descartar
    cmp   eax, 9
    jg    MR_RatonFueraTablero    ; columna > 9 → cursor a la derecha del tablero, descartar
    mov   r10d, eax               ; r10d = columna válida (0-9)

    ; ── 4b. Píxeles → fila ───────────────────────────────────────
    mov   eax, r11d
    cdq                           ; extiende signo de EAX → EDX:EAX (prerequisito de IDIV)
    idiv  ecx                     ; IDIV: EAX = fila = px_y/49; ECX=49 intacto (no clobbered por IDIV)
    test  eax, eax
    js    MR_RatonFueraTablero    ; fila < 0 → cursor sobre la barra superior, descartar
    cmp   eax, 9
    jg    MR_RatonFueraTablero    ; fila > 9 → cursor bajo el tablero, descartar
    mov   r11d, eax               ; r11d = fila válida (0-9)

    ; ── 5. Repintar solo si la celda cambió ──────────────────────
    movzx ecx, BYTE PTR [filaVistaPreviaBarco]
    cmp   ecx, r11d
    jne   MR_ActualizarVistaPrevia
    movzx ecx, BYTE PTR [columnaVistaPreviaBarco]
    cmp   ecx, r10d
    je    MR_Finalizado            ; misma celda → sin cambio, salir

MR_ActualizarVistaPrevia:
    mov   BYTE PTR [filaVistaPreviaBarco],    r11b
    mov   BYTE PTR [columnaVistaPreviaBarco], r10b
    jmp   MR_RepintarVentana

    ; ── 6. Mouse fuera del tablero ───────────────────────────────
MR_RatonFueraTablero:
    movzx ecx, BYTE PTR [filaVistaPreviaBarco]
    cmp   cl, CURSOR_FUERA_TABLERO
    je    MR_Finalizado            ; sentinel ya activo → nada que hacer

    mov   BYTE PTR [filaVistaPreviaBarco],    CURSOR_FUERA_TABLERO
    mov   BYTE PTR [columnaVistaPreviaBarco], CURSOR_FUERA_TABLERO

    ; ── 7. Forzar repintado ──────────────────────────────────────
MR_RepintarVentana:
    mov   rcx, [ventanaPrincipal]   ; RCX = hWnd (1er arg FastCall para InvalidateRect)
    xor   rdx, rdx                  ; RDX = lpRect = NULL → invalida toda la ventana
    xor   r8d, r8d                  ; R8D = bErase = FALSE (no borrar fondo para reducir parpadeo)
    call  InvalidateRect            ; API User32: programa un WM_PAINT para actualizar el fantasma

MR_Finalizado:
    add  rsp, 28h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    ret
ManejarMovimientoRaton ENDP

PUBLIC ManejarMovimientoRaton

END
