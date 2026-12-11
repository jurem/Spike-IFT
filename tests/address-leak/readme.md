# ADDRESS LEAK Test Case

An implicit flow through write addresses.

The private variable `h` selects which element of the public array `m` is
written. The written element becomes private, but the element that is *not*
written keeps its public tag. A later write whose address (`r - 1`) depends
on `m[1]` would therefore leave `m[2]` public in both runs, but with a
different value:

| `h` | `m[1]` after `m[h-1] = 1` | `r = m[1]` | written by `m[r-1] = 7` | `m[2]` |
|---|---|---|---|---|
| 1 | 3, public | 3, public | `m[2]`, public | 7 |
| 2 | 1, private | 1, private | `m[0]`, private | 3 |

If only the written location were tagged, both values would be public and
the perimeter guard would print them, so the observer would learn `h`.

To prevent this, a store is treated like a branch: the address selects which
location is written, so the tag of the address register flows into the PC.
After `m[h-1] = 1`, the PC is private, and so is every later output, which
the perimeter guard blocks for both values of `h`. Without tags, the program
prints 7 for `h = 1` and 3 for `h = 2`.

Build with `-DTWO` for `h = 2`. All variables are initialized to nonzero
values: zero-initialized variables are placed in `.bss` or `.sbss`, which
have no contents in the ELF file, and `tag-parser` cannot tag them (it
stops with "Couldn't tag symbol").
