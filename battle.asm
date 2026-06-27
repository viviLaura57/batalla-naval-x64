; ============================================================
; Archivo      : battle.asm
; Módulo       : 5 — Lógica de ataque y verificación de hundimiento
; Proyecto     : Batalla Naval — UMSS, Programación en Bajo Nivel
; Materia      : Taller de Programación en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) — Convención FastCall
; Descripción  : Contiene ProcesarDisparoAtaque (registra impacto o
;                fallo en los tableros, gestiona puntajes, turno y
;                condición de victoria) y VerificarBarcoHundido
;                (expande horizontal/verticalmente en el tablero de
;                barcos para comprobar si todas las celdas del barco
;                recibieron un impacto 0x02 en el tablero de disparos).
;                Todos los datos globales se acceden vía EXTERN a main.asm.
; Compilar     : ml64 /c battle.asm
; ============================================================
OPTION CASEMAP:NONE

; ─── Variables de main.asm ───────────────────────────────────
EXTERN faseActualJuego      : BYTE
EXTERN jugadorEnTurno       : BYTE
EXTERN tableroNavesJ1       : BYTE
EXTERN tableroDisparosJ1    : BYTE
EXTERN tableroNavesJ2       : BYTE
EXTERN tableroDisparosJ2    : BYTE
EXTERN celdasVivasJ1        : BYTE
EXTERN celdasVivasJ2        : BYTE
EXTERN disparosTotalesJ1    : DWORD
EXTERN impactosTotalesJ1    : DWORD
EXTERN disparosTotalesJ2    : DWORD
EXTERN impactosTotalesJ2    : DWORD
EXTERN totalTurnosJ1        : DWORD
EXTERN totalTurnosJ2        : DWORD
EXTERN turnosConHitJ1       : DWORD
EXTERN turnosConHitJ2       : DWORD
EXTERN primerHitTurnoJ1     : BYTE
EXTERN primerHitTurnoJ2     : BYTE
EXTERN jugadorGanador       : BYTE
EXTERN ventanaPrincipal     : QWORD
EXTERN puntajeJ1            : DWORD
EXTERN puntajeJ2            : DWORD
EXTERN cantidadNavesJ1      : BYTE
EXTERN cantidadNavesJ2      : BYTE

EXTERN InvalidateRect : PROC

; ─── Constantes ──────────────────────────────────────────────
FASE_RESULTADOS EQU 4

.code

; ─────────────────────────────────────────────────────────────
; VerificarBarcoHundido  –  ¿El barco en (fila,col) quedó completamente hundido?
;   Expande horizontalmente desde la celda dada en el tablero de barcos
;   para encontrar el rango completo del barco; si el rango es de 1 celda,
;   intenta expansión vertical. Luego verifica que todas las celdas del
;   rango tengan 0x02 (impacto) en el tablero de disparos.
;
;   Parámetros de entrada (FastCall x64):
;     RCX = tablero_barcos   — puntero a tableroNavesJ1 o tableroNavesJ2
;     RDX = tablero_disparos — puntero a tableroDisparosJ1 o tableroDisparosJ2
;     R8D = fila    (0-9)    — fila de la celda impactada
;     R9D = columna (0-9)    — columna de la celda impactada
;   Retorna: EAX = 1 barco hundido | EAX = 0 barco no hundido aún
;
;   Stack: 8(ret) + 4×8(push) + 28h(sub) = 80 = 5×16  ✓
; ─────────────────────────────────────────────────────────────
VerificarBarcoHundido PROC
    push rbx    ; preserva RBX (no volátil) — almacenará puntero tablero_barcos
    push rdi    ; preserva RDI (no volátil) — almacenará la fila
    push r12    ; preserva R12 (no volátil) — almacenará la columna original
    push r13    ; preserva R13 (no volátil) — almacenará extremo izquierdo/superior del barco
    sub  rsp, 28h   ; PRÓLOGO: 4×8(push)+8(ret)+28h=80=5×16; shadow en [rsp+00..1Fh]

    mov  rbx, rcx               ; RCX = tablero_barcos (FastCall 1er arg); guardado en RBX
    mov  r10, rdx               ; RDX = tablero_disparos (FastCall 2do arg); r10 (volátil — sin calls)
    mov  edi, r8d               ; R8D = fila (FastCall 3er arg); guardado en EDI (no volátil)
    mov  r12d, r9d              ; R9D = columna (FastCall 4to arg); guardado en R12D (no volátil)

    ; ── Expansión horizontal en tablero_barcos ───────────────────
    mov  r13d, r12d             ; r13d = columna_izq  (comienza en columna)
    mov  edx,  r12d             ; edx  = columna_der  (comienza en columna)

VH_EscanearIzquierda:
    test r13d, r13d
    jz   VH_EscanearDerecha
    mov  eax, r13d
    dec  eax                    ; eax = izq-1
    imul ecx, edi, 10
    add  ecx, eax               ; idx = fila*10 + (izq-1)
    movzx ecx, BYTE PTR [rbx + rcx]
    test ecx, ecx               ; 0x00 = agua → parar
    jz   VH_EscanearDerecha
    dec  r13d
    jmp  VH_EscanearIzquierda

VH_EscanearDerecha:
    cmp  edx, 9
    je   VH_HorizontalCompleto
    mov  eax, edx
    inc  eax                    ; eax = der+1
    imul ecx, edi, 10
    add  ecx, eax
    movzx ecx, BYTE PTR [rbx + rcx]
    test ecx, ecx
    jz   VH_HorizontalCompleto
    inc  edx
    jmp  VH_EscanearDerecha

VH_HorizontalCompleto:
    cmp  r13d, edx
    je   VH_IntentarVertical    ; rango de 1 celda → probar vertical

    ; Rango horizontal > 1: verificar que todas sean 0x02 en tablero_disparos
    mov  eax, r13d              ; i = izq
VH_VerificarHorizontal:
    cmp  eax, edx
    jg   VH_BarcoPlenamenteHundido
    imul ecx, edi, 10
    add  ecx, eax
    movzx ecx, BYTE PTR [r10 + rcx]
    cmp  ecx, 2
    jne  VH_BarcoNoHundido
    inc  eax
    jmp  VH_VerificarHorizontal

VH_IntentarVertical:
    ; Expansión vertical en tablero_barcos
    mov  r13d, edi              ; r13d = fila_arriba  (comienza en fila)
    mov  edx,  edi              ; edx  = fila_abajo   (comienza en fila)

VH_EscanearArriba:
    test r13d, r13d
    jz   VH_EscanearAbajo
    mov  eax, r13d
    dec  eax                    ; eax = arriba-1
    imul ecx, eax, 10
    add  ecx, r12d              ; idx = (arriba-1)*10 + columna
    movzx ecx, BYTE PTR [rbx + rcx]
    test ecx, ecx
    jz   VH_EscanearAbajo
    dec  r13d
    jmp  VH_EscanearArriba

VH_EscanearAbajo:
    cmp  edx, 9
    je   VH_VerticalCompleto
    mov  eax, edx
    inc  eax
    imul ecx, eax, 10
    add  ecx, r12d
    movzx ecx, BYTE PTR [rbx + rcx]
    test ecx, ecx
    jz   VH_VerticalCompleto
    inc  edx
    jmp  VH_EscanearAbajo

VH_VerticalCompleto:
    ; Verificar que todas sean 0x02 en tablero_disparos
    mov  eax, r13d              ; i = arriba
VH_VerificarVertical:
    cmp  eax, edx
    jg   VH_BarcoPlenamenteHundido
    imul ecx, eax, 10
    add  ecx, r12d
    movzx ecx, BYTE PTR [r10 + rcx]
    cmp  ecx, 2
    jne  VH_BarcoNoHundido
    inc  eax
    jmp  VH_VerificarVertical

VH_BarcoPlenamenteHundido:
    mov  eax, 1
    jmp  VH_Salir

VH_BarcoNoHundido:
    xor  eax, eax

VH_Salir:
    add  rsp, 28h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  r13        ; restaura R13
    pop  r12        ; restaura R12
    pop  rdi        ; restaura RDI
    pop  rbx        ; restaura RBX
    ret
VerificarBarcoHundido ENDP

; ─────────────────────────────────────────────────────────────
; ProcesarDisparoAtaque  –  Procesa un disparo en la fase de batalla
;   Registra impacto (0x02) o fallo (0x03) en el tablero de disparos
;   del jugador activo, gestiona puntajes y condición de victoria.
;
;   Parámetros de entrada (FastCall x64):
;     RCX = fila   (0-9) — fila de la celda atacada
;     RDX = columna (0-9) — columna de la celda atacada
;
;   Flujo principal:
;     1. Calcular índice lineal = fila×10 + columna
;     2. Ignorar si la celda ya fue atacada (tableroDisparos[idx] != 0)
;     3. Consultar el tablero de barcos del enemigo en la misma posición
;     4. Registrar 0x02 (impacto) o 0x03 (fallo) en tableroDisparos
;     5. Impacto: decrementar celdasVivas del enemigo, acumular puntaje
;     6. Llamar VerificarBarcoHundido → decrementar cantidadNaves si hundió
;     7. Verificar victoria: celdasVivas == 0 → pasar a FASE_RESULTADOS
;     8. Fallo: alternar jugadorEnTurno
;     9. InvalidateRect para repintar el estado actualizado
;
;   Stack: 8(ret) + 3×8(push) + 30h(sub) = 80 = 5×16  ✓
; ─────────────────────────────────────────────────────────────
ProcesarDisparoAtaque PROC
    push rbx    ; preserva RBX (no volátil) — almacenará fila×10
    push rsi    ; preserva RSI (no volátil) — almacenará fila original
    push rdi    ; preserva RDI (no volátil) — almacenará índice lineal fila×10+col
    sub  rsp, 30h   ; PRÓLOGO: 3×8(push)+8(ret)+30h=80=5×16; shadow en [rsp+00..1Fh]

    ; REGLA DE ORO: índice 64-bit limpio — CL/DL pueden tener basura en bits altos
    movzx rbx, cl               ; RCX = fila (FastCall 1er arg); zero-extend a 64 bits en RBX
    mov   rsi, rbx              ; RSI = fila guardada (RBX se clobbea con IMUL)
    movzx rdi, dl               ; RDX = columna (FastCall 2do arg); zero-extend a 64 bits en RDI
    imul  rbx, rbx, 10          ; RBX = fila × 10 (desplazamiento de fila en tablero 10×10)
    add   rdi, rbx              ; RDI = fila×10+columna = índice lineal (0-99) en los tableros

    movzx ecx, BYTE PTR [jugadorEnTurno]
    cmp  ecx, 1
    je   PA_AtaqueJugador1

    ; ── Jugador 2 ataca el tablero de J1 ──────────────────────
PA_AtaqueJugador2:
    lea  r10, tableroDisparosJ2
    movzx eax, BYTE PTR [r10 + rdi]
    test eax, eax
    jnz  PA_Finalizado              ; celda ya atacada

    lea  r11, tableroNavesJ1
    movzx eax, BYTE PTR [r11 + rdi]
    cmp  eax, 01h
    jne  PA_FalloJugador2

    ; Impacto en J1
    mov  BYTE PTR [r10 + rdi], 02h
    dec  BYTE PTR [celdasVivasJ1]
    inc  DWORD PTR [impactosTotalesJ2]
    inc  DWORD PTR [disparosTotalesJ2]
    inc  DWORD PTR [puntajeJ2]
    movzx eax, BYTE PTR [primerHitTurnoJ2]
    test  eax, eax
    jnz   PA_YaContoHitTurnoJ2
    mov   BYTE PTR [primerHitTurnoJ2], 1
    inc   DWORD PTR [turnosConHitJ2]
PA_YaContoHitTurnoJ2:
    ; ¿Hundió la nave completa? → llamar VerificarBarcoHundido (FastCall: RCX, RDX, R8D, R9D)
    mov   r8d, esi              ; R8D = fila original (guardada en RSI desde el prólogo)
    mov   r9d, edi
    sub   r9d, ebx              ; R9D = columna = índice_lineal(RDI) - fila×10(RBX)
    mov   rcx, r11              ; RCX = tableroNavesJ1 (1er arg: tablero de barcos del atacado)
    mov   rdx, r10              ; RDX = tableroDisparosJ2 (2do arg: tablero de disparos del atacante)
    call  VerificarBarcoHundido ; comprueba si todas las celdas del barco tienen 0x02
    test  eax, eax
    jz    PA_SinHundimientoJ2   ; EAX==0 → barco no hundido aún, continuar
    dec   BYTE PTR [cantidadNavesJ1]   ; hundió: decrementa contador de naves vivas de J1
PA_SinHundimientoJ2:
    movzx eax, BYTE PTR [celdasVivasJ1]
    test eax, eax
    jz   PA_VictoriaJugador2
    jmp  PA_RepintarVentana             ; impacto: J2 conserva el turno

PA_FalloJugador2:
    mov  BYTE PTR [r10 + rdi], 03h
    inc  DWORD PTR [disparosTotalesJ2]
    inc  DWORD PTR [totalTurnosJ1]
    mov  BYTE PTR [primerHitTurnoJ1], 0
    mov  BYTE PTR [jugadorEnTurno], 1
    jmp  PA_RepintarVentana

    ; ── Jugador 1 ataca el tablero de J2 ──────────────────────
PA_AtaqueJugador1:
    lea  r10, tableroDisparosJ1
    movzx eax, BYTE PTR [r10 + rdi]
    test eax, eax
    jnz  PA_Finalizado              ; celda ya atacada

    lea  r11, tableroNavesJ2
    movzx eax, BYTE PTR [r11 + rdi]
    cmp  eax, 01h
    jne  PA_FalloJugador1

    ; Impacto en J2
    mov  BYTE PTR [r10 + rdi], 02h
    dec  BYTE PTR [celdasVivasJ2]
    inc  DWORD PTR [impactosTotalesJ1]
    inc  DWORD PTR [disparosTotalesJ1]
    inc  DWORD PTR [puntajeJ1]
    movzx eax, BYTE PTR [primerHitTurnoJ1]
    test  eax, eax
    jnz   PA_YaContoHitTurnoJ1
    mov   BYTE PTR [primerHitTurnoJ1], 1
    inc   DWORD PTR [turnosConHitJ1]
PA_YaContoHitTurnoJ1:
    ; ¿Hundió la nave completa? → llamar VerificarBarcoHundido (FastCall: RCX, RDX, R8D, R9D)
    mov   r8d, esi              ; R8D = fila original (guardada en RSI desde el prólogo)
    mov   r9d, edi
    sub   r9d, ebx              ; R9D = columna = índice_lineal(RDI) - fila×10(RBX)
    mov   rcx, r11              ; RCX = tableroNavesJ2 (1er arg: tablero de barcos del atacado)
    mov   rdx, r10              ; RDX = tableroDisparosJ1 (2do arg: tablero de disparos del atacante)
    call  VerificarBarcoHundido ; comprueba si todas las celdas del barco tienen 0x02
    test  eax, eax
    jz    PA_SinHundimientoJ1   ; EAX==0 → barco no hundido aún, continuar
    dec   BYTE PTR [cantidadNavesJ2]   ; hundió: decrementa contador de naves vivas de J2
PA_SinHundimientoJ1:
    movzx eax, BYTE PTR [celdasVivasJ2]
    test eax, eax
    jz   PA_VictoriaJugador1
    jmp  PA_RepintarVentana             ; impacto: J1 conserva el turno

PA_FalloJugador1:
    mov  BYTE PTR [r10 + rdi], 03h
    inc  DWORD PTR [disparosTotalesJ1]
    inc  DWORD PTR [totalTurnosJ2]
    mov  BYTE PTR [primerHitTurnoJ2], 0
    mov  BYTE PTR [jugadorEnTurno], 2
    jmp  PA_RepintarVentana

PA_VictoriaJugador1:
    mov  BYTE PTR [faseActualJuego], FASE_RESULTADOS
    mov  BYTE PTR [jugadorGanador], 1
    jmp  PA_RepintarVentana

PA_VictoriaJugador2:
    mov  BYTE PTR [faseActualJuego], FASE_RESULTADOS
    mov  BYTE PTR [jugadorGanador], 2

PA_RepintarVentana:
    mov  rcx, [ventanaPrincipal]    ; RCX = hWnd (1er arg FastCall para InvalidateRect)
    xor  rdx, rdx                   ; RDX = lpRect = NULL → invalida toda la ventana
    xor  r8d, r8d                   ; R8D = bErase = FALSE
    call InvalidateRect             ; API User32: programa WM_PAINT para reflejar el disparo

PA_Finalizado:
    add  rsp, 30h   ; EPÍLOGO: restaura RSP al valor previo al prólogo
    pop  rdi        ; restaura RDI
    pop  rsi        ; restaura RSI
    pop  rbx        ; restaura RBX
    ret
ProcesarDisparoAtaque ENDP

PUBLIC ProcesarDisparoAtaque
PUBLIC VerificarBarcoHundido

END
