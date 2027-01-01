# grades.asm - x86-64, Windows, GNU assembler (Intel syntax)
#
# int analyse_grades(const double *grades, size_t count, double out[3]);
#
#   In:   rcx = address of the first grade
#         rdx = number of grades
#         r8  = address of 3 doubles for the results
#   Out:  eax = 0 OK, 1 empty list, 2 grade outside 0..20
#         out[0] = average, out[1] = highest, out[2] = lowest
#         (out is written only when eax = 0)
#
# Only volatile registers are used (rax, rcx, rdx, r8, xmm0-xmm5),
# so nothing has to be saved on the stack.

        .intel_syntax noprefix

        .section .rdata, "dr"
        .balign 8
max_grade:
        .double 20.0

        .text
        .globl  analyse_grades

analyse_grades:
        # 1. Reject an empty list
        test    rdx, rdx
        jz      empty_list

        # 2. Initialise
        xorpd   xmm0, xmm0              # xmm0 = 0.0   (lower limit)
        movsd   xmm1, [rip + max_grade] # xmm1 = 20.0  (upper limit)
        xorpd   xmm2, xmm2              # xmm2 = sum
        movsd   xmm3, [rcx]             # xmm3 = highest so far
        movsd   xmm4, [rcx]             # xmm4 = lowest so far
        xor     eax, eax                # rax  = index

next_grade:
        movsd   xmm5, [rcx + rax*8]     # xmm5 = grades[index]

        # 3. Validate (NaN sets the carry flag, so "jb" rejects it too)
        ucomisd xmm5, xmm0
        jb      out_of_range            # grade < 0
        ucomisd xmm5, xmm1
        ja      out_of_range            # grade > 20

        # 4. Update sum, highest, lowest
        addsd   xmm2, xmm5
        maxsd   xmm3, xmm5
        minsd   xmm4, xmm5

        inc     rax
        cmp     rax, rdx
        jb      next_grade

        # 5. Average = sum / count, then store the results
        cvtsi2sd xmm0, rdx
        divsd   xmm2, xmm0
        movsd   [r8],      xmm2
        movsd   [r8 + 8],  xmm3
        movsd   [r8 + 16], xmm4
        xor     eax, eax
        ret

empty_list:
        mov     eax, 1
        ret

out_of_range:
        mov     eax, 2
        ret
