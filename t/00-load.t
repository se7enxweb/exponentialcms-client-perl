use strict;
use warnings;
use Test2::V0;

use ExponentialCMS::Client;
use ExponentialCMS::Client::JSON;

my $source = do {
    open my $fh, '<', 'schema/SOURCE.json' or die "schema/SOURCE.json: $!";
    local $/;
    ExponentialCMS::Client::JSON::decode(<$fh>);
};

is $ExponentialCMS::Client::SCHEMA_HASH, $source->{schemaHash}, 'the schema hash is the one of schema/SOURCE.json';
is $ExponentialCMS::Client::Generated::VERSION, $ExponentialCMS::Client::VERSION, 'the generated module has the version';
for my $module (qw(Error Response JSON HTTP::Tiny HTTP::LWP HTTP::Mojo HTTP::Code)) {
    my $name = "ExponentialCMS::Client::$module";
    (my $file = "$name.pm") =~ s{::}{/}g;
    require $file;
    no strict 'refs';
    is ${"${name}::VERSION"}, $ExponentialCMS::Client::VERSION, "$name has the version";
}
like $ExponentialCMS::Client::USER_AGENT, qr{^exponentialcms-client-perl/\d}, 'the User-Agent names the client';
for my $op (@{ ExponentialCMS::Client->operations }) {
    ok(ExponentialCMS::Client->can($op->{method}), "the method $op->{method}");
    ok(ExponentialCMS::Client->can("$op->{method}_response"), "the method $op->{method}_response");
}
diag 'json ' . ExponentialCMS::Client::JSON::backend() . ", perl $]";

done_testing;
