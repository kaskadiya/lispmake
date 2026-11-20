#include <stdio.h>

#include "greeting.h"
#include "message.h"

void greeting_print(void)
{
    int index;

    for (index = 0; index < GREETING_REPETITIONS; index++) {
        printf("%s\n", message_text());
    }
}
