use strict;
use warnings;
use Test2::V0;

use ExponentialCMS::Client;
require './t/lib.pl';

my $base = 'https://www.example.com/api/content/v1';

subtest 'the version, the schema hash and the headers' => sub {
    my ($http, $requests) = fake(json_answer(200, fixture('version.json'),
        'x-exponential-schema' => $ExponentialCMS::Client::SCHEMA_HASH, etag => '"v1"',
        'x-exponential-cache-tags' => 'c57, l59', 'x-request-id' => 'req-1', 'x-ratelimit-remaining' => '99'));
    my $client = ExponentialCMS::Client->new(base_url => "$base/", http => $http);
    my $response = $client->get_version_response;
    is $requests->[0]{url}, "$base/version", 'the URL';
    is $requests->[0]{method}, 'GET', 'GET';
    is $requests->[0]{headers}{Accept}, 'application/json, application/problem+json', 'Accept';
    like $requests->[0]{headers}{'User-Agent'}, qr{^exponentialcms-client-perl/}, 'User-Agent';
    ok !exists $requests->[0]{headers}{Authorization}, 'no Authorization without a token';
    is $response->status, 200, 'the status';
    is $response->value->{kernel}, '6.0.15stable', 'the value';
    is $response->value->{apiVersions}, [1], 'a list';
    ok $response->value->{graphql}{enabled}, 'a boolean';
    is $response->etag, '"v1"', 'the ETag';
    is $response->schema_matches, 1, 'the schema hash matches';
    is [$response->cache_tags], [qw(c57 l59)], 'the cache tags';
    is $response->request_id, 'req-1', 'the request id';
    is $response->rate_limit_remaining, 99, 'the rate limit';
    is $response->header('X-Request-Id'), 'req-1', 'a header in any case';
    my ($ok, $why) = ExponentialCMS::Client->check('Version', $response->value);
    ok $ok, 'the version follows the schema' or diag $why;
};

subtest 'a content with its translation, image aliases and token' => sub {
    my ($http, $requests) = fake(json_answer(200, fixture('content.json')));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http, token => 'expk_test',
        language => 'eng-GB', image_aliases => [qw(small large)]);
    my $content = $client->get_content(57, { lang => 'ger-DE' });
    is $requests->[0]{url}, "$base/content/57?lang=ger-DE&imageAliases=small%2Clarge", 'the query';
    is $requests->[0]{headers}{Authorization}, 'Bearer expk_test', 'the token';
    is $content->{name}, 'About us', 'the name';
    is $content->{location}{urlAlias}, 'About-us', 'the location';
    is(ExponentialCMS::Client->field($content, 'intro')->{text}, 'Who we are.', 'a field');
    is(ExponentialCMS::Client->field($content, 'image'), undef, 'a null field');
    is(ExponentialCMS::Client->field($content, 'nothing'), undef, 'a missing field');
    my ($ok, $why) = ExponentialCMS::Client->check('Content', $content);
    ok $ok, 'a content with properties newer than the client follows the schema' or diag $why;
};

subtest 'the default language and path encoding' => sub {
    my ($http, $requests) = fake(json_answer(200, fixture('content.json')), json_answer(200, fixture('content.json')));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http, language => 'eng-GB');
    $client->get_content_by_remote_id('a b/ü');
    is $requests->[0]{url}, "$base/content/remote/a%20b%2F%C3%BC?lang=eng-GB", 'encoded segment, default language';
    $client->call('resolvePath', { url_alias => '/About-us' });
    is $requests->[1]{url}, "$base/resolve?urlAlias=%2FAbout-us&lang=eng-GB", 'call by operationId';
};

subtest 'resolve sends the alias as urlAlias and as path' => sub {
    my ($http, $requests) = fake(json_answer(200, fixture('content.json')));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my $content = $client->resolve('/About us');
    is $requests->[0]{url}, "$base/resolve?urlAlias=%2FAbout%20us&path=%2FAbout%20us", 'both names';
    is $content->{name}, 'About us', 'the content';
};

subtest 'list parameters are sent comma separated' => sub {
    my ($http, $requests) = fake(json_answer(200, '{}'), json_answer(200, '{}'));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    $client->access_check([qw(content/read content/edit)]);
    is $requests->[0]{url}, "$base/access/check?functions=content%2Fread,content%2Fedit", 'functions';
    $client->access_capabilities([2, 59]);
    is $requests->[1]{url}, "$base/access/capabilities?nodeIds=2,59", 'nodeIds';
    my $err = dies { $client->access_capabilities([2, 'three']) };
    is $err->kind, 'invalid', 'a value of a list is checked';
    is scalar @$requests, 2, 'and not sent';
};

subtest 'a request body is sent as JSON' => sub {
    my ($http, $requests) = fake(json_answer(200, '{"status":"DONE","contentId":57,"nodeId":59,"version":null}'));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my $result = $client->editorial_location_move(59, { newParentNodeId => 2 });
    is $requests->[0]{method}, 'POST', 'POST';
    is $requests->[0]{url}, "$base/editorial/locations/59/move", 'the URL';
    is $requests->[0]{headers}{'Content-Type'}, 'application/json', 'the content type';
    is(ExponentialCMS::Client::JSON::decode($requests->[0]{body}), { newParentNodeId => 2 }, 'the body');
    is $result->{status}, 'DONE', 'the result';
    my ($ok, $why) = ExponentialCMS::Client->check('EditorialContentResult', $result);
    ok $ok, 'the result follows the schema' or diag $why;
    my $err = dies { $client->editorial_location_move(59) };
    is $err->kind, 'invalid', 'a required body';
    like $err->message, qr/body is required/, 'says so';
    is scalar @$requests, 1, 'and nothing is sent without it';
};

subtest 'an optional body, and a problem answer to it' => sub {
    require JSON::PP;
    my ($http, $requests) = fake({ status => 403, headers => { 'content-type' => 'application/problem+json' },
        body => '{"type":"about:blank","title":"Forbidden","status":403,"code":"forbidden","detail":"Not allowed."}' });
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my $err = dies { $client->editorial_location_remove(59, { body => { moveToTrash => JSON::PP::false() } }) };
    is $requests->[0]{method}, 'DELETE', 'DELETE';
    is(ExponentialCMS::Client::JSON::decode($requests->[0]{body}), { moveToTrash => F() }, 'the body');
    is $err->kind, 'api', 'a problem';
    is $err->status, 403, 'its status';
    is $err->code, 'forbidden', 'its code';
};

subtest 'children with every option, search, classes' => sub {
    my ($http, $requests) = fake(map { json_answer(200, $_) } fixture('page.json'), fixture('page.json'),
        '{"items":[]}');
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my $page = $client->list_children(2, { limit => 2, cursor => 'abc', sort => 'PUBLISHED', order => 'DESC',
        class => 'article,folder', depth => 2 });
    is $requests->[0]{url},
        "$base/locations/2/children?limit=2&cursor=abc&sort=PUBLISHED&order=DESC&class=article%2Cfolder&depth=2",
        'the query in contract order';
    is $page->{total}, 42, 'the total';
    is $page->{nextCursor}, 'ZXhwOjk=', 'the cursor';
    my ($ok, $why) = ExponentialCMS::Client->check('ContentPage', $page);
    ok $ok, 'the page follows the schema' or diag $why;
    $client->search('team', { class => 'article', parentLocationId => 2 });
    is $requests->[1]{url}, "$base/search?q=team&class=article&parentLocationId=2", 'search, a name of the contract';
    ok !ExponentialCMS::Client->check('ContentPage', { items => 'no' }), 'check finds what does not follow';
};

subtest 'each_child follows the cursors' => sub {
    my $last = fixture('page.json');
    $last =~ s/"nextCursor":"ZXhwOjk="/"nextCursor":null/ or die 'fixture';
    my ($http, $requests) = fake(json_answer(200, fixture('page.json')), json_answer(200, $last));
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my @ids;
    my $count = $client->each_child(2, { limit => 2, offset => 5 }, sub { push @ids, $_[0]{id} });
    is $count, 4, 'every child';
    is \@ids, [57, 58, 57, 58], 'in order';
    is $requests->[0]{url}, "$base/locations/2/children?limit=2", 'the first page without offset';
    is $requests->[1]{url}, "$base/locations/2/children?limit=2&cursor=ZXhwOjk%3D", 'the next page by cursor';
};

subtest 'not modified' => sub {
    my ($http, $requests) = fake({ status => 304, headers => { etag => '"c1"' }, body => '' },
        { status => 304, headers => {}, body => '' });
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my $response = $client->get_content_response(57, { if_none_match => '"c1"' });
    is $requests->[0]{headers}{'If-None-Match'}, '"c1"', 'If-None-Match is sent';
    ok $response->not_modified, 'not_modified';
    is $response->value, undef, 'no value';
    is $client->get_content(57, { if_none_match => '"c1"' }), undef, 'the plain method answers undef';
};

subtest 'errors' => sub {
    my ($http) = fake(
        { status => 404, headers => { 'content-type' => 'application/problem+json' }, body => fixture('not-found.json') },
        { status => 429, headers => { 'retry-after' => '7' },
          body => '{"type":"about:blank","title":"Too many","status":429,"code":"rate_limited"}' },
        { status => 502, headers => { 'x-request-id' => 'r9' }, body => '<html>bad gateway</html>' },
        { status => 200, headers => {}, body => 'not json' },
        { error => 'connection refused' },
        { status => 403, headers => {}, body => '{"title":"Forbidden","code":"forbidden","status":403}' },
    );
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);

    my $err = dies { $client->get_content(999) };
    isa_ok $err, 'ExponentialCMS::Client::Error';
    is $err->kind, 'api', 'api';
    is $err->status, 404, 'the status';
    is $err->code, 'not_found', 'the code';
    is $err->title, 'Not found', 'the title';
    is $err->detail, 'No content with the id 999.', 'the detail';
    is $err->request_id, 'req-4711', 'the request id';
    ok $err->is_not_found, 'is_not_found';
    like "$err", qr/^exponentialcms: getContent 404 not_found: No content/, 'the message';

    $err = dies { $client->get_version };
    ok $err->is_rate_limited, 'is_rate_limited';
    is $err->retry_after, 7, 'Retry-After';

    $err = dies { $client->get_version };
    is $err->kind, 'status', 'an answer without problem details';
    is $err->status, 502, 'its status';
    is $err->request_id, 'r9', 'its request id';

    $err = dies { $client->get_version };
    is $err->kind, 'decode', 'a 2xx answer that is not JSON';

    $err = dies { $client->get_version };
    is $err->kind, 'transport', 'no answer';
    like $err->message, qr/connection refused/, 'the reason';

    $err = dies { $client->get_version };
    ok $err->is_unauthorized, 'is_unauthorized';
};

subtest 'arguments are checked before anything is sent' => sub {
    my ($http, $requests) = fake();
    my $client = ExponentialCMS::Client->new(base_url => $base, http => $http);
    my %cases = (
        'content_id is required'          => sub { $client->get_content },
        'content_id must be an integer'   => sub { $client->get_content('abc') },
        'depth must be at most 10'        => sub { $client->list_children(2, { depth => 11 }) },
        'limit must be at least 1'        => sub { $client->list_children(2, { limit => 0 }) },
        'sort must be one of'             => sub { $client->list_children(2, { sort => 'SIZE' }) },
        'no parameter colour'             => sub { $client->list_children(2, { colour => 'red' }) },
        'must be a hash reference'        => sub { $client->list_children(2, 'limit') },
        'too many arguments'              => sub { $client->get_version(1, {}) },
        'no operation deleteContent'      => sub { $client->call('deleteContent') },
    );
    for my $message (sort keys %cases) {
        my $err = dies { $cases{$message}->() };
        is $err->kind, 'invalid', "invalid: $message";
        like $err->message, qr/\Q$message\E/, $message;
    }
    is scalar @$requests, 0, 'nothing was sent';
};

subtest 'the constructor' => sub {
    like dies { ExponentialCMS::Client->new }, qr/base_url is required/, 'base_url is required';
    like dies { ExponentialCMS::Client->new('ftp://x') }, qr/not an http or https address/, 'http or https';
    like dies { ExponentialCMS::Client->new(base_url => $base, colour => 1) }, qr/unknown option colour/,
        'unknown options';
    like dies { ExponentialCMS::Client->new(base_url => $base, http => 'curl') }, qr/unknown http curl/,
        'unknown transports';
    my $client = ExponentialCMS::Client->new($base);
    isa_ok $client->http, 'ExponentialCMS::Client::HTTP::Tiny';
    is $client->timeout, 30, 'the default timeout';
    is(ExponentialCMS::Client->operation('listChildren')->{method}, 'list_children', 'an operation by its id');
    ok exists ExponentialCMS::Client->schemas->{ContentPage}, 'the schemas';
};

done_testing;
