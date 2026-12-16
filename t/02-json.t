use strict;
use warnings;
use Test2::V0;

use ExponentialCMS::Client;
require './t/lib.pl';

# The same answers through each JSON backend that is installed.
for my $module (qw(JSON::PP Cpanel::JSON::XS)) {
    (my $file = "$module.pm") =~ s{::}{/}g;
    next unless eval { require $file; 1 };
    subtest $module => sub {
        my $coder = $module->new->utf8->allow_nonref;
        my $version = $coder->decode(fixture('version.json'));
        my ($ok, $why) = ExponentialCMS::Client->check('Version', $version);
        ok $ok, 'booleans of the backend are booleans' or diag $why;
        my $content = $coder->decode(fixture('content.json'));
        ($ok, $why) = ExponentialCMS::Client->check('Content', $content);
        ok $ok, 'a content' or diag $why;
        ok !(ExponentialCMS::Client->check('Version', { %$version, graphql => { %{ $version->{graphql} }, enabled => 1 } }))[0],
            'a number is not a boolean';
    };
}

done_testing;
