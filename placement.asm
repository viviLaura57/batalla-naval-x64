; ============================================================
; Archivo      : placement.asm
; Módulo       : 3 — Lógica de posicionamiento de barcos
; Proyecto     : Batalla Naval — UMSS, Programación en Bajo Nivel
; Materia      : Taller de Programación en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) — Convención FastCall
; Descripción  : Contiene ValidarPosicionBarco (verifica que el barco
;                quepa y no colisione), ColocarBarcoEnTablero (escribe
;                0x01 en las celdas del tablero activo y avanza la fase)
;                y AlternarOrientacionBarco (toggle H/V con repintado).
;                Todos los datos globales se acceden vía EXTERN a main.asm.
; Compilar     : ml64 /c placement.asm
; ============================================================
OPTION CASEMAP:NONE

; ─── Variables de main.asm ───────────────────────────────────
EXTERN faseActualJuego          : BYTE
EXTERN jugadorEnTurno           : BYTE
EXTERN indiceBarcoPorColocar    : BYTE
EXTERN orientacionBarco         : BYTE
EXTERN tableroNavesJ1           : BYTE
EXTERN tableroNavesJ2           : BYTE
EXTERN celdasVivasJ1            : BYTE
EXTERN celdasVivasJ2            : BYTE
EXTERN tamanosFlota             : BYTE
EXTERN ventanaPrincipal         : QWORD
EXTERN puntajeJ1                : DWORD
EXTERN puntajeJ2                : DWORD
EXTERN cantidadNavesJ1          : BYTE
EXTERN cantidadNavesJ2          : BYTE

EXTERN InvalidateRect : PROC

; ─── Constantes locales ──────────────────────────────────────
FASE_COLOCAR_J1 EQU 0
FASE_COLOCAR_J2 EQU 1
FASE_BATALLA    EQU 2

.code

; ─────────────────────────────────────────────────────────────
; ValidarPosicionBarco  –  ¿Cabe el barco sin salirse ni colisionar?
;   Verifica límites del tablero y ausencia de colisión celda a celda.
;
;   Parámetros de entrada (FastCall x64):
;     RCX = fila   (0-9) — fila de la celda de anclaje del barco
;     RDX = columna (0-9) — columna de la celda de anclaje
;   Retorna: EAX = 1 posición válida | EAX = 0 inválida
;   Stack: 8(ret) + 3×8(push) + 20h(sub) = 64 = 4×16  ✓
; ─────────────────────────────────────────────────────────────
ValidarPosicionBarco PROC
    push rbx    ; preserva RBX (no volátil) — almacenará la fila
    push rsi    ; preserva RSI (no volátil) — almacenará la columna
    push rdi    ; preserva RDI (no volátil) — almacenará el tamaño del barco
    sub  rsp, 20h   ; PRÓLOGO: 3×8(push)+8(ret)+20h=64=4×16; shadow en [rsp+00..1Fh]

    mov  ebx, ecx               ; RCX = fila (FastCall 1er arg); guardado en EBX (no volátil)
    mov  esi, edx               ; RDX = columna (FastCall 2do arg); guardado en ESI (no volátil)

    ; Validación de rango: fila y columna deben estar en [0, 9]
    ; JA (Jump if Above, sin signo): rechaza tanto valores >9 como negativos wraparound (wrap a 2^32)
    cmp  ebx, 9
    ja   VP_PosicionInvalida    ; JA: fila > 9 (unsigned) o negativa (wrap) → inválida
    cmp  esi, 9
    ja   VP_PosicionInvalida    ; JA: columna > 9 (unsigned) o negativa (wrap) → inválida

    ; Tamaño del barco según indiceBarcoPorColocar
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    lea   r9,  tamanosFlota
    movzx edi, BYTE PTR [r9 + rax]  ; rdi = tamanio

    ; Puntero al tablero activo
    movzx eax, BYTE PTR [faseActualJuego]
    cmp   eax, FASE_COLOCAR_J2
    je    VP_UsarTableroJ2
    lea   r8,  tableroNavesJ1
    jmp   VP_VerificarLimites
VP_UsarTableroJ2:
    lea   r8,  tableroNavesJ2

VP_VerificarLimites:
    ; Validar que el barco quepa dentro del tablero
    movzx eax, BYTE PTR [orientacionBarco]
    test  al, al
    jnz   VP_OrientacionVertical

VP_OrientacionHorizontal:
    mov   eax, esi
    add   eax, edi              ; columna + tamanio
    cmp   eax, 10
    jg    VP_PosicionInvalida
    jmp   VP_VerificarColision

VP_OrientacionVertical:
    mov   eax, ebx
    add   eax, edi              ; fila + tamanio
    cmp   eax, 10
    jg    VP_PosicionInvalida

VP_VerificarColision:
    ; Recorrer las celdas que ocuparía el barco y verificar que estén libres
    xor   r10d, r10d

VP_BucleVerificacion:
    cmp   r10d, edi
    jge   VP_PosicionValida

    movzx eax, BYTE PTR [orientacionBarco]
    test  al, al
    jnz   VP_IndiceVertical

    ; Índice horizontal: fila*10 + columna + i
    imul  eax, ebx, 10
    add   eax, esi
    add   eax, r10d
    jmp   VP_LeerCelda

VP_IndiceVertical:
    ; Índice vertical: (fila+i)*10 + columna
    mov   eax, ebx
    add   eax, r10d
    imul  eax, eax, 10
    add   eax, esi

VP_LeerCelda:
    movzx ecx, BYTE PTR [r8 + rax]
    cmp   ecx, 01h              ; 0x01 = celda ya ocupada
    je    VP_PosicionInvalida

    inc   r10d
    jmp   VP_BucleVerificacion

VP_PosicionValida:
    mov  eax, 1
    jmp  VP_Salir

VP_PosicionInvalida:
    xor  eax, eax

VP_Salir:
    add  rsp, 20h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
ValidarPosicionBarco ENDP

; ─────────────────────────────────────────────────────────────
; ColocarBarcoEnTablero  –  Escribe 0x01 en las celdas del barco
;   Avanza indiceBarcoPorColocar y cambia de fase cuando corresponde.
;
;   Parámetros de entrada (FastCall x64):
;     RCX = fila   (0-9) — fila de la celda de anclaje (ya validada)
;     RDX = columna (0-9) — columna de la celda de anclaje
;   Stack: 8(ret) + 2×8(push) + 28h(sub) = 64 = 4×16  ✓
; ─────────────────────────────────────────────────────────────
ColocarBarcoEnTablero PROC
    push rbx    ; preserva RBX (no volátil) — almacenará la fila
    push rsi    ; preserva RSI (no volátil) — almacenará la columna
    sub  rsp, 28h   ; PRÓLOGO: 2×8(push)+8(ret)+28h=64=4×16; shadow en [rsp+00..1Fh]

    mov  ebx, ecx               ; RCX = fila (FastCall 1er arg); guardado en EBX (no volátil)
    mov  esi, edx               ; RDX = columna (FastCall 2do arg); guardado en ESI (no volátil)

    ; Tamaño y tablero activo
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    lea   r9,  tamanosFlota
    movzx r8d, BYTE PTR [r9 + rax]  ; r8d = tamanio

    movzx eax, BYTE PTR [faseActualJuego]
    cmp   eax, FASE_COLOCAR_J2
    je    CB_UsarTableroJ2
    lea   r9,  tableroNavesJ1
    jmp   CB_EscribirEnTablero
CB_UsarTableroJ2:
    lea   r9,  tableroNavesJ2

CB_EscribirEnTablero:
    ; Escribir 0x01 en cada celda del barco
    xor   r10d, r10d

CB_BucleEscritura:
    cmp   r10d, r8d
    jge   CB_AvanzarSiguienteBarco

    movzx eax, BYTE PTR [orientacionBarco]
    test  al, al
    jnz   CB_EscrituraVertical

    imul  eax, ebx, 10
    add   eax, esi
    add   eax, r10d
    jmp   CB_EscribirCelda

CB_EscrituraVertical:
    mov   eax, ebx
    add   eax, r10d
    imul  eax, eax, 10
    add   eax, esi

CB_EscribirCelda:
    mov   BYTE PTR [r9 + rax], 01h

    inc   r10d
    jmp   CB_BucleEscritura

CB_AvanzarSiguienteBarco:
    ; Avanzar al siguiente barco
    movzx eax, BYTE PTR [indiceBarcoPorColocar]
    inc   al
    mov   BYTE PTR [indiceBarcoPorColocar], al

    cmp   al, 7                 ; los 7 barcos colocados → cambiar fase
    jl    CB_Finalizado

    movzx eax, BYTE PTR [faseActualJuego]
    cmp   eax, FASE_COLOCAR_J1
    jne   CB_IniciarFaseBatalla

    ; J1 terminó → fase 1 (colocación J2)
    mov   BYTE PTR [faseActualJuego],        FASE_COLOCAR_J2
    mov   BYTE PTR [indiceBarcoPorColocar],  0
    jmp   CB_Finalizado

CB_IniciarFaseBatalla:
    mov   BYTE PTR [faseActualJuego],    FASE_BATALLA
    mov   BYTE PTR [jugadorEnTurno],     1
    mov   DWORD PTR [puntajeJ1],         0
    mov   DWORD PTR [puntajeJ2],         0
    mov   BYTE PTR [cantidadNavesJ1],    7
    mov   BYTE PTR [cantidadNavesJ2],    7

CB_Finalizado:
    ; Pedir repintado para reflejar el barco recién colocado
    xor   rcx, rcx
    mov   rcx, [ventanaPrincipal]   ; RCX = hWnd (1er arg para InvalidateRect)
    xor   rdx, rdx                  ; RDX = lpRect = NULL → invalida toda la ventana
    xor   r8d, r8d                  ; R8D = bErase = FALSE
    call  InvalidateRect            ; API User32: programa un WM_PAINT para repintar la ventana

    add   rsp, 28h  ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop   rsi       ; restaura RSI
    pop   rbx       ; restaura RBX
    ret
ColocarBarcoEnTablero ENDP

; ─────────────────────────────────────────────────────────────
; AlternarOrientacionBarco  –  Toggle horizontal ↔ vertical
;   Invocada desde WM_RBUTTONDOWN y tecla R durante la colocación.
;   Sin argumentos formales. Sin calls → no necesita preservar
;   registros no volátiles, pero sí shadow space para InvalidateRect.
; ─────────────────────────────────────────────────────────────
AlternarOrientacionBarco PROC
    movzx eax, BYTE PTR [orientacionBarco]
    xor   al,  1                    ; XOR bit0: 0→1 (horizontal→vertical) o 1→0 (vertical→horizontal)
    mov   BYTE PTR [orientacionBarco], al

    xor   rcx, rcx
    mov   rcx, [ventanaPrincipal]   ; RCX = hWnd (1er arg)
    xor   rdx, rdx                  ; RDX = lpRect = NULL
    xor   r8d, r8d                  ; R8D = bErase = FALSE
    sub   rsp, 28h                  ; PRÓLOGO: shadow space (20h) + relleno (8h) para InvalidateRect
    call  InvalidateRect            ; API User32: repinta para mostrar nuevo fantasma con orientación rotada
    add   rsp, 28h                  ; EPÍLOGO: restaura RSP
    ret
AlternarOrientacionBarco ENDP

PUBLIC ValidarPosicionBarco
PUBLIC ColocarBarcoEnTablero
PUBLIC AlternarOrientacionBarco

END
