; def.asm
default rel
bits 64

%define SYS_MMAP        9
%define SYS_MUNMAP      11
%define SYS_BRK         12

%define PROT_RW         3
%define MAP_PRIV_ANON   0x22

%define HDR             16
%define MIN_BLOCK       32
%define F_INUSE         1
%define F_MMAP          2
%define F_MASK          15
%define MMAP_THRESHOLD  131072
%define HEAP_CHUNK      65536
%define PAGE            4096
%define MAX_REQ         0x7fffffffffff0000

%define B_PREV          0
%define B_SIZE          8
%define B_NEXTF         16
%define B_PREVF         24
