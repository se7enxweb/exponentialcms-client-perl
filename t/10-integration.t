# The client against a server through a real transport (http => tiny, lwp or mojo from EXPONENTIAL_HTTP). Runs when
# EXPONENTIAL_BASE_URL is set, in CI against t/integration/mock_server.py:
#   python3 t/integration/mock_server.py 8090 &
#   EXPONENTIAL_BASE_URL=http://127.0.0.1:8090/api/content/v1 prove -l t/10-integration.t
use strict;
use warnings;
use Test2::V0;

use ExponentialCMS::Client;

my $base = $ENV{EXPONENTIAL_BASE_URL} or skip_all 'EXPONENTIAL_BASE_URL is not set';
my $http = $ENV{EXPONENTIAL_HTTP} || 'tiny';
diag "transport $http";

my $client = ExponentialCMS::Client->new(base_url => $base, language => 'eng-GB', token => 'expk_test', http => $http);

my $response = $client->get_content_response(57);
is $response->value->{name}, 'About us', 'get_content(57) reads the content';
is $response->etag, '"c57-1"', 'the ETag is read';
is $response->schema_matches, 1, 'the schema hash matches';
is $response->header('X-Seen-Query'), 'lang=eng-GB', 'the language is sent';
is $response->header('X-Seen-Authorization'), 'Bearer expk_test', 'the token is sent';
is [$response->cache_tags], [qw(c57 l59)], 'the cache tags';

ok $client->get_content_response(57, { if_none_match => '"c57-1"' })->not_modified, 'If-None-Match gives 304';

my $err = dies { $client->get_content(999) };
is $err->kind, 'api', '404 has problem details';
ok $err->is_not_found, 'is_not_found';
is $err->code, 'not_found', 'the code';

is $client->resolve('/about-us')->{id}, 57, 'resolve sends the alias as urlAlias and path';

my $moved = $client->editorial_location_move(59, { newParentNodeId => 2 });
is $moved->{status}, 'DONE', 'a POST sends its JSON body';
is $moved->{nodeId}, 59, 'and reads the answer';

$err = dies { $client->editorial_location_move(59, { newParentNodeId => 3 }) };
is $err->kind, 'api', 'a problem answer to a POST';
is $err->status, 400, 'its status';
is $err->code, 'bad_request', 'its code';

my $page = $client->list_children(2, { limit => 2 });
is $page->{total}, 42, 'list_children reads a page';
is scalar @{ $page->{items} }, 2, 'two items';

my $dead = ExponentialCMS::Client->new(base_url => 'http://127.0.0.1:9/api/content/v1', timeout => 5, http => $http);
$err = dies { $dead->get_version };
is $err->kind, 'transport', 'no server is a transport error';

done_testing;
