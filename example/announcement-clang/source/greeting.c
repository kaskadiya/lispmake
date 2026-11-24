#include <stdio.h>

#include "greeting.h"
#include "message.h"

/* The message library states this definition as a public requirement, and the
   build description of this library does not repeat it. If it were not carried
   through the dependency, this file would not compile. */
#ifndef ANNOUNCEMENT_GREETING
#error "The public definition of the message library did not reach this consumer."
#endif

void greeting_print(void)
{
    int index;

    for (index = 0; index < GREETING_REPETITIONS; index++) {
        printf("%s\n", message_text());
    }
}
