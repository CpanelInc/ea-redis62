#!/usr/bin/env perl

# cpanel - t/ea-podman-local-dir-upgrade.t           Copyright 2026 cPanel, Inc.
#                                                           All rights Reserved.
# copyright@cpanel.net                                         http://cpanel.net
# This code is subject to the cPanel license. Unauthorized copying is prohibited

use strict;
use warnings;

use Test::More;
use File::Temp ();
use FindBin;

# Core modules only: the OBS build runs this with the system perl.
require "$FindBin::Bin/../SOURCES/ea-podman-local-dir-upgrade";

my $tmp = File::Temp->newdir;
my $dir = "$tmp/ea-redis62.u.01";
mkdir $dir or die $!;

# Containers from before this release have no data/.
is( scripts::ea_podman_local_dir_upgrade::main($dir), 0, "main() succeeds when data/ is missing" );
ok( -d "$dir/data", "... and creates data/" );
is( sprintf( "%04o", ( stat "$dir/data" )[2] & 07777 ), "0750", "... as 0750" );

# A rerun, or a container that already has it, must not touch it.
open( my $fh, ">", "$dir/data/dump.rdb" ) or die $!;
print {$fh} "keep";
close $fh;
is( scripts::ea_podman_local_dir_upgrade::main($dir), 0, "main() succeeds when data/ exists" );
ok( -s "$dir/data/dump.rdb", "... and leaves its contents alone" );

# The caller's umask must survive.
my $old = umask(0022);
mkdir "$tmp/ea-redis62.u.02" or die $!;
scripts::ea_podman_local_dir_upgrade::main("$tmp/ea-redis62.u.02");
is( umask($old), 0022, "umask is restored" );

# ea-podman only warns on failure, so the exit code is the only signal.
{
    my $warned = '';
    local $SIG{__WARN__} = sub { $warned .= shift };
    is( scripts::ea_podman_local_dir_upgrade::main("$tmp/does-not-exist"), 1, "main() fails when data/ can't be created" );
    like( $warned, qr/Could not create/, "... and says why" );

    $warned = '';
    is( scripts::ea_podman_local_dir_upgrade::main(), 1, "main() fails without a container_dir" );
    like( $warned, qr/Usage:/, "... with a usage message" );
}

done_testing;
