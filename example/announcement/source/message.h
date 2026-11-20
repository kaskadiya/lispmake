#ifndef MESSAGE_H
#define MESSAGE_H

/* Owned by the message library. A change to this header rebuilds the message
   library and every consumer of it, and nothing else. */

const char *message_text(void);

#endif
