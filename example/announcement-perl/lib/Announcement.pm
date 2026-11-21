package Announcement;

use strict;
use warnings;

sub text {
    return "Hello, world.";
}

sub print_text {
    my ($count) = @_;
    $count //= 3;

    for (my $index = 0; $index < $count; $index++) {
        print text() . "\n";
    }

    return 1;
}

1;
