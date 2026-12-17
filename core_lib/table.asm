;; table.asm
table.row_start:
    lea r11, [rel _ts]
    mov rax, [r11 + rdi*8]
    add rax, rsi
    lea r11, [rel _tr_s]
    mov rax, [r11 + rax*8]
    ret

table.addr_by_index:
    call table.row_start
    add rax, rdx
    ret

table.phys_addr:
    call table.addr_by_index
    lea r11, [rel _t]
    lea rax, [r11 + rax*8]
    ret

table.get:
    call table.phys_addr
    mov rax, [rax]
    ret

table.set:
    call table.phys_addr
    mov [rax], rcx
    ret

table.row_inc:
    call table.phys_addr
    inc qword [rax]
    ret

table.row_dec:
    call table.phys_addr
    dec qword [rax]
    ret

table.row_add:
    call table.phys_addr
    add [rax], rcx
    ret

table.row_sub:
    call table.phys_addr
    sub [rax], rcx
    ret