;; table.asm
table.row_start:
    lea rcx, [rel _ts]
    mov rax, [rcx + rdi * 8]
    lea rcx, [rel _tr_s]
    add rax, rsi
    mov rax, [rcx + rax]
    ret

table.addr_by_index:
    call table.row_start
    add rax, rdx
    ret

table.get:
    call table.addr_by_index
    mov rax, [rax]
    ret

table.set:
    call table.addr_by_index
    mov [rax], rcx
    ret

table.row_inc:
    call table.addr_by_index
    inc qword [rax]
    ret

table.row_dec:
    call table.addr_by_index
    dec qword [rax]
    ret

table.row_add:
    call table.addr_by_index
    add [rax], rcx
    ret

table.row_sub:
    call table.addr_by_index
    sub [rax], rcx
    ret