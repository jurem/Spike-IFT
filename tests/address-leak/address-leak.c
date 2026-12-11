#include <stdio.h>

/*
 * Implicit flow through write addresses (see readme.md).
 * The private value h selects the written array element, so the elements
 * that are not written keep their public tags. A second write, whose address
 * depends on such an element, would leave m[2] public in both runs, but with
 * a different value. Since the address tag flows into the PC, the output is
 * blocked in both runs.
 *
 * All variables are initialized to nonzero values, so that they are placed
 * in the data section: tag-parser cannot tag variables in .bss or .sbss.
 */

#ifdef TWO
volatile int h = 2;
#else
volatile int h = 1;
#endif
volatile int m[4] = { 3, 3, 3, 3 };

int main() {
	m[h - 1] = 1;           /* h=1: m[0] private; h=2: m[1] private  */
	int r = m[1];           /* h=1: r=3 public;   h=2: r=1 private   */
	m[r - 1] = 7;           /* h=1: m[2]=7 public; h=2: m[0] private */
	printf("%d\n", m[2]);   /* untagged: h=1: 7; h=2: 3              */
	return 0;
}
