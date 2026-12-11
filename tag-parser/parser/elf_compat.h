#ifndef _ELF_COMPAT_H_
#define _ELF_COMPAT_H_

// Use the system <elf.h> where available (Linux). Elsewhere (e.g., macOS),
// define the subset of the 64-bit ELF format needed by the tag parser.

#if __has_include(<elf.h>)

#include <elf.h>

#else

#include <cstdint>

#define EI_NIDENT 16
#define EI_MAG0 0
#define EI_MAG1 1
#define EI_MAG2 2
#define EI_MAG3 3

#define ELFMAG0 0x7f
#define ELFMAG1 'E'
#define ELFMAG2 'L'
#define ELFMAG3 'F'

#define ELFCLASS64 2
#define EM_RISCV 243

#define SHT_PROGBITS 1
#define SHT_SYMTAB 2

#define SHF_WRITE 0x1
#define SHF_ALLOC 0x2

#define ELF64_ST_BIND(info) ((info) >> 4)
#define ELF64_ST_TYPE(info) ((info) & 0xf)

typedef struct {
	uint8_t e_ident[EI_NIDENT];
	uint16_t e_type;
	uint16_t e_machine;
	uint32_t e_version;
	uint64_t e_entry;
	uint64_t e_phoff;
	uint64_t e_shoff;
	uint32_t e_flags;
	uint16_t e_ehsize;
	uint16_t e_phentsize;
	uint16_t e_phnum;
	uint16_t e_shentsize;
	uint16_t e_shnum;
	uint16_t e_shstrndx;
} Elf64_Ehdr;

typedef struct {
	uint32_t sh_name;
	uint32_t sh_type;
	uint64_t sh_flags;
	uint64_t sh_addr;
	uint64_t sh_offset;
	uint64_t sh_size;
	uint32_t sh_link;
	uint32_t sh_info;
	uint64_t sh_addralign;
	uint64_t sh_entsize;
} Elf64_Shdr;

typedef struct {
	uint32_t p_type;
	uint32_t p_flags;
	uint64_t p_offset;
	uint64_t p_vaddr;
	uint64_t p_paddr;
	uint64_t p_filesz;
	uint64_t p_memsz;
	uint64_t p_align;
} Elf64_Phdr;

typedef struct {
	uint32_t st_name;
	uint8_t st_info;
	uint8_t st_other;
	uint16_t st_shndx;
	uint64_t st_value;
	uint64_t st_size;
} Elf64_Sym;

static_assert(sizeof(Elf64_Ehdr) == 64, "unexpected Elf64_Ehdr size");
static_assert(sizeof(Elf64_Shdr) == 64, "unexpected Elf64_Shdr size");
static_assert(sizeof(Elf64_Phdr) == 56, "unexpected Elf64_Phdr size");
static_assert(sizeof(Elf64_Sym) == 24, "unexpected Elf64_Sym size");

#endif

#endif /* _ELF_COMPAT_H_ */
