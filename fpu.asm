; ============================================================
; Archivo      : fpu.asm
; Módulo       : 6 -- Calculos con el Co-procesador Matematico (FPU x87)
; Proyecto     : Batalla Naval -- UMSS, Programacion en Bajo Nivel
; Materia      : Taller de Programacion en Bajo Nivel
; Docente      : Ing. Eudio Rodrigo Villarroel Mayorga
; Arquitectura : Windows x86-64 (ML64.EXE) -- Convencion FastCall
; Descripcion  : Implementa los calculos de estadisticas de fin de partida
;                usando el co-procesador x87 (Requisito #5 del informe).
;                CalcularEficienciaFPU : fallos / impactos  ("A.B")
;                CalcularDominioFPU   : (turnosConHit/totalTurnos)x100 ("A.B%")
;                Instrucciones FPU usadas: FINIT, FILD, FDIVP, FMULP, FISTP.
; Compilar     : ml64 /c fpu.asm
; ============================================================
OPTION CASEMAP:NONE

.code

; -------------------------------------------------------------
; CalcularEficienciaFPU  --  fallos / impactos con una cifra decimal
;
;   Parametros de entrada (FastCall x64):
;     RCX = impactos  (DWORD, > 0 garantizado por el llamador)
;     RDX = fallos    (DWORD, >= 0)
;
;   Retorna:
;     EAX = parte entera  (A)
;     EDX = parte decimal (B, un digito)   --> mostrar como "A.B"
;
;   Formula FPU:
;     ratio  = (float)fallos / (float)impactos
;     scaled = round(ratio x 10)    [FISTP redondea al entero mas proximo]
;     EAX = scaled / 10,  EDX = scaled % 10
;
;   Stack: 8(ret) + 28h(sub) = 48 = 3x16  ok
;   [rsp+20h] = impactos / uso temporal para FILD y FISTP
;   [rsp+24h] = fallos (temporal para FILD)
; -------------------------------------------------------------
CalcularEficienciaFPU PROC
    sub  rsp, 28h   ; PROLOGO: 8(ret)+28h=48=3x16; shadow(20h)+operandos FPU(8h)

    mov  DWORD PTR [rsp+20h], ecx   ; almacena impactos en memoria (FILD requiere operando en mem)
    mov  DWORD PTR [rsp+24h], edx   ; almacena fallos en memoria

    finit                            ; inicializa co-procesador x87 (limpia stack FPU y flags de excepcion)
    fild DWORD PTR [rsp+24h]        ; ST(0) = (float)fallos
    fild DWORD PTR [rsp+20h]        ; ST(0) = (float)impactos  |  ST(1) = (float)fallos

    fdivp                            ; ST(1) = ST(1)/ST(0) = fallos/impactos; pop --> ST(0) = ratio

    mov  DWORD PTR [rsp+20h], 10    ; factor de escala para obtener 1 digito decimal
    fild DWORD PTR [rsp+20h]        ; ST(0) = 10.0  |  ST(1) = ratio
    fmulp                            ; ST(1) = ST(1)*ST(0) = ratio x 10; pop --> ST(0) = ratio x 10

    fistp DWORD PTR [rsp+20h]       ; redondea ST(0) al entero mas proximo y almacena; pop FPU

    mov  eax, DWORD PTR [rsp+20h]   ; EAX = round(ratio x 10), ej. 23 para ratio=2.33
    xor  edx, edx                   ; limpia EDX antes de DIV (extension sin signo EDX:EAX)
    mov  ecx, 10
    div  ecx                        ; DIV: EAX = parte entera (A); EDX = parte decimal (B)

    add  rsp, 28h   ; EPILOGO: restaura RSP
    ret
CalcularEficienciaFPU ENDP

; -------------------------------------------------------------
; CalcularDominioFPU  --  (turnosConHit / totalTurnos) x 100, 1 decimal
;
;   Parametros de entrada (FastCall x64):
;     RCX = turnosConHit  (DWORD, >= 0)
;     RDX = totalTurnos   (DWORD, > 0 garantizado por el llamador)
;
;   Retorna:
;     EAX = parte entera del porcentaje  (A)
;     EDX = parte decimal (un digito)    (B)   --> mostrar como "A.B%"
;
;   Formula FPU:
;     ratio  = (float)turnosConHit / (float)totalTurnos
;     scaled = round(ratio x 1000)   [permil con un decimal, ej. 567 --> "56.7%"]
;     EAX = scaled / 10,  EDX = scaled % 10
;
;   Stack: 8(ret) + 28h(sub) = 48 = 3x16  ok
; -------------------------------------------------------------
CalcularDominioFPU PROC
    sub  rsp, 28h   ; PROLOGO: 8(ret)+28h=48=3x16; shadow(20h)+operandos FPU(8h)

    mov  DWORD PTR [rsp+20h], ecx   ; almacena turnosConHit en memoria
    mov  DWORD PTR [rsp+24h], edx   ; almacena totalTurnos en memoria

    finit                            ; inicializa co-procesador x87
    fild DWORD PTR [rsp+20h]        ; ST(0) = (float)turnosConHit
    fild DWORD PTR [rsp+24h]        ; ST(0) = (float)totalTurnos  |  ST(1) = (float)turnosConHit

    fdivp                            ; ST(1) = turnosConHit/totalTurnos; pop --> ST(0) = ratio

    mov  DWORD PTR [rsp+20h], 1000  ; factor de escala: x1000 = permil (permite mostrar "A.B%")
    fild DWORD PTR [rsp+20h]        ; ST(0) = 1000.0  |  ST(1) = ratio
    fmulp                            ; ST(1) = ratio x 1000; pop --> ST(0) = ratio x 1000

    fistp DWORD PTR [rsp+20h]       ; redondea y almacena; pop FPU

    mov  eax, DWORD PTR [rsp+20h]   ; EAX = round(ratio x 1000), ej. 567 para 56.7%
    xor  edx, edx                   ; limpia EDX antes de DIV (extension sin signo EDX:EAX)
    mov  ecx, 10
    div  ecx                        ; DIV: EAX = 56 (parte entera %); EDX = 7 (decima)

    add  rsp, 28h   ; EPILOGO: restaura RSP
    ret
CalcularDominioFPU ENDP

PUBLIC CalcularEficienciaFPU
PUBLIC CalcularDominioFPU

END
