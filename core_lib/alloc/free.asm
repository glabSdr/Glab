alloc.free:
    test    rdi, rdi
    jz      .ret
    sub     rdi, HDR
    mov     rsi, [rdi + B_SIZE]
    test    rsi, F_INUSE
    jz      .ret
    test    rsi, F_MMAP
    jnz     .unmap
    jmp     alloc.coalesce_insert
.unmap:
    and     rsi, ~F_MASK
    mov     eax, SYS_MUNMAP
    syscall
.ret:
    ret