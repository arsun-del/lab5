;make a program that sums 5 numbers from a list
; like a normal for loop
; for (int i = 0; i < 5; i++)
; sum += m[i]
;label  opcode  registers  ; comment

        .ORG $0000
        BRA start

        .ORG $5000
LENGTH  .EQU $0610
;        .EQU $0600 ; more significant digits
SUM     .EQU $0602 ; less significant digits

        .ORG $5A00
ARRAY   .DW $1 ; more significant digits
        .DW $1 ; less significant digits
        .DW $2
        .DW $3
        .DW $5
        .DW $8
        .DW $d
        .DW $15
        .DW $dead
        .DW $beef
        .DW $1234
        .DW $5678

        .ORG $0100         
start   LI r1, $0          ; r1,r2 = sum
        LI r2, $0 
        LI r3, $0          ; r3 = addr
        LI r5, $0          ; r5,r6 mem[ARRAY+addr] curr element
        LI r6, $0 

        LW r4, r0, LENGTH  
        SLLI r4, r4, $2    ; r4 = 4*length

        ; Semantics: rd+1,rd ← rs1+1,rs1 + rs2+1,rs2
        ; to call ADD32, use .DW (binary) 0110_010,rd,rs1,rs2
; start summing the stuffs
        
loop    SLT r0, r4, r3     ; if(r4 < r3) r0 ← 16’b1 set flags N or Z
        BRNZ udone

        LW r5, r3, ARRAY
        ADDI r3, r3, $2    ; addr+=2s
        LW r6, r3, ARRAY
        ADDI r3, r3, $2    ; addr+=2
        .DW $644D          ; ADD32 r1, r1, r5  0110_010_001_001_101
        BRA loop

udone   SW r0, r1, SUM
        LI r3, $2
        SW r3, r2, SUM

        LI r7, $F0F0       ; just a signature to tell me I am running the 
                           ; correct program.
done    BRA start          ; 0022
