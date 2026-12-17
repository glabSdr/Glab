alloc.malloc:
    push    rbx
    push    r12
    test    rdi, rdi
    jz      .null
    mov     rax, MAX_REQ
    cmp     rdi, rax
    ja      .null

    lea     rbx, [rdi + HDR + 15]
    and     rbx, -16
    cmp     rbx, MIN_BLOCK
    jae     .sized
    mov     ebx, MIN_BLOCK
.sized:
    cmp     rbx, MMAP_THRESHOLD
    jae     .big

    cmp     qword [heap_start], 0
    jne     .search
    call    alloc.heap_init
    test    rax, rax
    jz      .big

.search:
    mov     rdi, [free_head]
.loop:
    test    rdi, rdi
    jz      .grow
    mov     rax, [rdi + B_SIZE]
    cmp     rax, rbx
    jae     .found
    mov     rdi, [rdi + B_NEXTF]
    jmp     .loop

.grow:
    mov     rdi, rbx
    call    heap_grow
    test    rax, rax
    jz      .big
    jmp     .search

.found:
    mov     r12, rax
    call    alloc.list_remove
    mov     rax, r12
    sub     rax, rbx
    cmp     rax, MIN_BLOCK
    jb      .whole

    lea     rsi, [rdi + rbx]
    mov     [rsi + B_PREV], rbx
    mov     [rsi + B_SIZE], rax
    mov     [rsi + rax + B_PREV], rax
    lea     rcx, [rbx + F_INUSE]
    mov     [rdi + B_SIZE], rcx
    push    rdi
    mov     rdi, rsi
    call    alloc.list_push
    pop     rdi
    jmp     .ret

.whole:
    or      qword [rdi + B_SIZE], F_INUSE
.ret:
    lea     rax, [rdi + HDR]
    pop     r12
    pop     rbx
    ret

.big:
    lea     rsi, [rbx + PAGE - 1]
    and     rsi, -PAGE
    mov     r12, rsi
    xor     edi, edi
    mov     edx, PROT_RW
    mov     r10d, MAP_PRIV_ANON
    mov     r8, -1
    xor     r9d, r9d
    mov     eax, SYS_MMAP
    syscall
    cmp     rax, -4095
    jae     .null
    mov     qword [rax + B_PREV], 0
    lea     rcx, [r12 + F_INUSE + F_MMAP]
    mov     [rax + B_SIZE], rcx
    add     rax, HDR
    pop     r12
    pop     rbx
    ret

.null:
    xor     eax, eax
    pop     r12
    pop     rbx
    ret