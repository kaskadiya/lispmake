#include <stdio.h>

#include "greeting.h"

void greeting_print(void)
{
    int index;

    for (index = 0; index < GREETING_REPETITIONS; index++) {
        printf("Hello, world.\n");
    }
}
