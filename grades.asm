# grades.asm - a Python extension module written in x86-64 assembly
#              (Windows, CPython 3.14, GNU assembler, Intel syntax)
#
# Python usage:
#     from grades import analyse_grades
#     analyse_grades([12, 8, 17])
#     # {'average': 12.33..., 'highest': 17.0, 'lowest': 8.0}
#
# Build (PowerShell):
#     $dll = py -3.14 -c "import sys; print(sys.base_prefix + r'\python314.dll')"
#     gcc -shared -o grades.pyd -x assembler grades.asm -x none $dll
#
# Windows calling rules, in short:
#     arguments go in rcx, rdx, r8, r9 and the result comes back in rax.
#     rbx, rsi, rdi and r12 keep their value across calls.

        .intel_syntax noprefix

# ------------------------------------------------------------ text and numbers
        .section .rdata, "dr"
        .balign 8
max_grade:      .double 20.0

module_name:    .asciz "grades"
function_name:  .asciz "analyse_grades"
dict_format:    .asciz "{s:d,s:d,s:d}"         # 3 pairs of (string, double)
key_average:    .asciz "average"
key_highest:    .asciz "highest"
key_lowest:     .asciz "lowest"

msg_not_list:   .asciz "grades must be a list"
msg_empty:      .asciz "grades list is empty"
msg_not_number: .asciz "every grade must be a number"
msg_range:      .asciz "grades must be between 0 and 20"

# ------------------------------------------- tables that describe the module
        .data
        .balign 8
method_table:                                   # one row per function
        .quad   function_name, analyse_grades
        .quad   8                               # METH_O: exactly 1 argument
        .quad   0
        .quad   0, 0, 0, 0                      # end of the table

module_definition:                              # CPython's PyModuleDef
        .quad   1, 0, 0, 0, 0                   # header
        .quad   module_name
        .quad   0                               # no docstring
        .quad   -1                              # no per-module state
        .quad   method_table
        .quad   0, 0, 0, 0

# ---------------------------------------------------------------------- code
        .text
        .globl  PyInit_grades

# Python calls this once, on "import grades"
PyInit_grades:
        sub     rsp, 40
        lea     rcx, [rip + module_definition]
        mov     edx, 1013                       # Python API version
        call    PyModule_Create2
        add     rsp, 40
        ret

# analyse_grades(self = rcx, grades = rdx)
#
# Our notes on the stack:
#     [rsp+56] sum    [rsp+64] highest    [rsp+72] lowest    [rsp+80] grade
analyse_grades:
        push    rbx                             # rbx = the list
        push    rsi                             # rsi = its length
        push    rdi                             # rdi = index
        push    r12                             # r12 = current item
        sub     rsp, 88
        mov     rbx, rdx

        # Step 1: is the input a list?  If not, TypeError.
        mov     rcx, [rbx + 8]                  # type of the object
        call    PyType_GetFlags
        test    eax, 1 << 25                    # "is a list" flag
        jz      not_a_list

        # Step 2: is the list empty?  If so, ValueError.
        mov     rcx, rbx
        call    PyList_Size
        mov     rsi, rax
        test    rsi, rsi
        jz      empty_list

        # Step 3: starting values
        mov     qword ptr [rsp + 56], 0         # sum = 0.0
        mov     qword ptr [rsp + 64], 0         # highest = 0.0
        mov     rax, [rip + max_grade]
        mov     [rsp + 72], rax                 # lowest = 20.0
        xor     edi, edi                        # index = 0

next_grade:
        mov     rcx, rbx
        mov     rdx, rdi
        call    PyList_GetItem
        mov     r12, rax

        # Step 4: is it a number?  (int or float, but not True/False)
        mov     rax, [rip + __imp_PyBool_Type]
        cmp     [r12 + 8], rax
        je      not_a_number

        mov     rcx, [r12 + 8]
        call    PyType_GetFlags
        test    eax, 1 << 24                    # "is an int" flag
        jnz     convert

        mov     rcx, [r12 + 8]
        mov     rdx, [rip + __imp_PyFloat_Type]
        call    PyType_IsSubtype                # is it a float?
        test    eax, eax
        jz      not_a_number

convert:
        mov     rcx, r12
        call    PyFloat_AsDouble                # result in xmm0
        movsd   [rsp + 80], xmm0

        # Step 5: NaN means "Not a Number"
        ucomisd xmm0, xmm0
        jp      not_a_number

        # Step 6: is it between 0 and 20?
        # (a huge int like 10**400 converts to -1.0, so it is rejected here)
        xorpd   xmm1, xmm1                      # xmm1 = 0.0
        ucomisd xmm0, xmm1
        jb      out_of_range
        ucomisd xmm0, [rip + max_grade]
        ja      out_of_range

        # Step 7: update sum, highest and lowest
        movsd   xmm1, [rsp + 56]
        addsd   xmm1, xmm0
        movsd   [rsp + 56], xmm1

        movsd   xmm1, [rsp + 64]
        maxsd   xmm1, xmm0
        movsd   [rsp + 64], xmm1

        movsd   xmm1, [rsp + 72]
        minsd   xmm1, xmm0
        movsd   [rsp + 72], xmm1

        inc     rdi
        cmp     rdi, rsi
        jl      next_grade

        # Step 8: average = sum / length
        movsd   xmm0, [rsp + 56]
        cvtsi2sd xmm1, rsi
        divsd   xmm0, xmm1

        # Step 9: build the dictionary
        #   Py_BuildValue(format, key, value, key, value, key, value)
        movq    r8, xmm0                        # average
        mov     rax, [rsp + 64]
        mov     [rsp + 32], rax                 # highest
        lea     rax, [rip + key_lowest]
        mov     [rsp + 40], rax
        mov     rax, [rsp + 72]
        mov     [rsp + 48], rax                 # lowest
        lea     rcx, [rip + dict_format]
        lea     rdx, [rip + key_average]
        lea     r9,  [rip + key_highest]
        call    Py_BuildValue
        jmp     finish

# ------------------------------------------------------------------- errors
not_a_list:
        mov     rax, [rip + __imp_PyExc_TypeError]
        lea     rdx, [rip + msg_not_list]
        jmp     raise_error
empty_list:
        mov     rax, [rip + __imp_PyExc_ValueError]
        lea     rdx, [rip + msg_empty]
        jmp     raise_error
not_a_number:
        mov     rax, [rip + __imp_PyExc_ValueError]
        lea     rdx, [rip + msg_not_number]
        jmp     raise_error
out_of_range:
        mov     rax, [rip + __imp_PyExc_ValueError]
        lea     rdx, [rip + msg_range]

raise_error:
        mov     rcx, [rax]                      # the exception class
        call    PyErr_SetString
        xor     eax, eax                        # NULL tells Python "error"

finish:
        add     rsp, 88
        pop     r12
        pop     rdi
        pop     rsi
        pop     rbx
        ret
