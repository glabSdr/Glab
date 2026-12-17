alloc.list_remove:
    mov     rax, [rdi + B_NEXTF]
    mov     rdx, [rdi + B_PREVF]
    test    rdx, rdx
    jz      alloc.is_head
    mov     [rdx + B_NEXTF], rax
    jmp     alloc.fix_next
alloc.is_head:
    mov     [free_head], rax
alloc.fix_next:
    test    rax, rax
    jz      alloc.done
    mov     [rax + B_PREVF], rdx
alloc.done:
    ret
alloc.list_push:
    mov     rax, [free_head]
    mov     [rdi + B_NEXTF], rax
    mov     qword [rdi + B_PREVF], 0
    test    rax, rax
    jz      alloc.set
    mov     [rax + B_PREVF], rdi
alloc.set:
    mov     [free_head], rdi
    ret

alloc.coalesce_insert:
    mov     rsi, [rdi + B_SIZE]
    and     rsi, ~F_MASK
    lea     r8, [rdi + rsi]
    mov     rcx, [r8 + B_SIZE]
    test    rcx, F_INUSE
    jnz     alloc.prev
    xchg    rdi, r8
    call    alloc.list_remove
    xchg    rdi, r8
    and     rcx, ~F_MASK
    add     rsi, rcx
alloc.prev:
    mov     rcx, [rdi + B_PREV]
    test    rcx, rcx
    jz      alloc.write
    mov     r8, rdi
    sub     r8, rcx
    test    qword [r8 + B_SIZE], F_INUSE
    jnz     alloc.write
    mov     rdi, r8
    call    alloc.list_remove
    add     rsi, rcx
alloc.write:
    mov     [rdi + B_SIZE], rsi
    mov     [rdi + rsi + B_PREV], rsi
    jmp     alloc.list_push
alloc.heap_init:
    xor     edi, edi
    mov     eax, SYS_BRK
    syscall
    lea     r8, [rax + 15]
    and     r8, -16
    lea     rdi, [r8 + HDR]
    mov     eax, SYS_BRK
    syscall
    cmp     rax, rdi
    jne     .fail
    mov     qword [r8 + B_PREV], 0
    mov     qword [r8 + B_SIZE], F_INUSE
    mov     [heap_start], r8
    mov     [heap_end], rdi
    mov     eax, 1
    ret
.fail:
    xor     eax, eax
    ret
heap_grow:
    lea     rsi, [rdi + PAGE - 1]
    and     rsi, -PAGE
    cmp     rsi, HEAP_CHUNK
    jae     .size_ok
    mov     esi, HEAP_CHUNK
.size_ok:
    mov     r8, rsi
    mov     rdi, [heap_end]
    add     rdi, rsi
    mov     eax, SYS_BRK
    syscall
    cmp     rax, rdi
    jne     .fail
    mov     rcx, [heap_end]
    mov     [heap_end], rdi
    lea     rdi, [rcx - HDR]
    mov     [rdi + B_SIZE], r8
    mov     [rdi + r8 + B_PREV], r8
    mov     qword [rdi + r8 + B_SIZE], F_INUSE
    call    alloc.coalesce_insert
    mov     eax, 1
    ret
.fail:
    xor     eax, eax
    ret