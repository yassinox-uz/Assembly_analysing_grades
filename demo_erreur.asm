# demo_erreur.asm - call analyse_grades with -1 and report the error

        .intel_syntax noprefix

        .section .rdata, "dr"
grades:         .double -1
msg_error:      .asciz "ValueError: grades must be between 0 and 20 (status=%d)\n"
msg_ok:         .asciz "no error\n"

        .bss
        .balign 8
out:            .space 24

        .text
        .globl  main

main:
        sub     rsp, 40                 # shadow space + 16-byte alignment

        lea     rcx, [rip + grades]
        mov     rdx, 1                  # one grade
        lea     r8, [rip + out]
        call    analyse_grades

        test    eax, eax
        jz      no_error

        mov     edx, eax                # printf(msg_error, status)
        lea     rcx, [rip + msg_error]
        call    printf
        mov     eax, 1                  # exit code 1 = error
        jmp     done

no_error:
        lea     rcx, [rip + msg_ok]
        call    printf
        xor     eax, eax

done:
        add     rsp, 40
        ret
