# ExponentialCMS::Client (Perl)

The Perl client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

Perl 5.16 and later, plain object orientation, no framework. Three transports:

| Transport | `http =>` | Needs |
|---|---|---|
| HTTP::Tiny (default) | `'tiny'` | HTTP::Tiny (core), IO::Socket::SSL and Net::SSLeay for https (dependencies) |
| LWP | `'lwp'` | `cpanm LWP::UserAgent LWP::Protocol::https` |
| Mojolicious | `'mojo'` | `cpanm Mojolicious` |

The LWP and Mojo adaptors load their module only when chosen; an object with a `request` method or a code reference
is a transport of your own. JSON goes through Cpanel::JSON::XS where it is installed and through JSON::PP (core)
otherwise.

Nothing in `lib/ExponentialCMS/Client/Generated.pm` is written by hand: `scripts/generate.sh` generates it from the
contract (every schema with its fields, every operation with its parameters, the schema hash), and CI fails when the
committed file differs from what the contract generates. The Contract workflow takes the kernel's current contract
every day, validates it as OpenAPI 3.1, regenerates the client and opens a pull request.

## Install

```sh
cpanm ExponentialCMS::Client
```

Until the distribution is on CPAN, install the tarball of a
[GitHub release](https://github.com/se7enxweb/exponentialcms-client-perl/releases):

```sh
cpanm https://github.com/se7enxweb/exponentialcms-client-perl/releases/download/v0.0.1/ExponentialCMS-Client-0.0.1.tar.gz
```

## Use

```perl
use ExponentialCMS::Client;

my $client = ExponentialCMS::Client->new(
    base_url => 'https://www.example.com/api/content/v1',
    language => 'eng-GB',
    token    => $ENV{EXPONENTIAL_API_KEY},
);

my $page = $client->list_children(2, { limit => 10, sort => 'PUBLISHED', order => 'DESC' });
for my $item (@{ $page->{items} }) {
    print "$item->{id} $item->{name} $item->{classIdentifier}\n";
    my $image = ExponentialCMS::Client->field($item, 'image');
    print "  image $image->{url}\n" if $image;
}

my $content = eval { $client->get_content(57) };
if (my $err = $@) {
    die $err unless ref $err && $err->is_not_found;
    print "not there, or not readable\n";
}
```

- Every operation of the contract is a method of the client: `list_classes`, `get_class`, `get_content`,
  `get_content_by_remote_id`, `get_location`, `list_children`, `resolve_path`, `search`, `get_version`,
  `get_open_api_document`. The required parameters are positional, in contract order; the optional ones go in a hash
  reference after them by their snake_case name (`limit`, `offset`, `cursor`, `sort`, `order`, `class`, `depth`,
  `lang`, `image_aliases`, `if_none_match` ...) or their name in the contract. `$client->call('listChildren',
  { location_id => 2, limit => 10 })` takes every argument by name. Arguments are checked against the contract
  (types, enums, ranges) before anything is sent.
- A method answers the decoded JSON: hashes and arrays, `undef` for null, JSON::PP::Boolean objects for true and false.
- Anything but a success dies with an `ExponentialCMS::Client::Error`: `kind` (`api`, `status`, `decode`,
  `transport`, `invalid`), `status`, the problem details of the API (`code`, `title`, `detail`, `request_id`),
  `retry_after` and `message` (the object stringifies to it); `is_not_found`, `is_rate_limited` and
  `is_unauthorized` answer the usual questions.
- Every method has a `_response` variant (`get_content_response` ...) that answers an
  `ExponentialCMS::Client::Response`: `value`, `status`, `headers`, `etag`, `schema_hash` (`X-Exponential-Schema`),
  `schema_matches` (against `$ExponentialCMS::Client::SCHEMA_HASH`, the hash this client was generated from),
  `cache_tags`, `request_id`, `retry_after`, `rate_limit_remaining`.
- ETag: pass `if_none_match => $response->etag` of an earlier answer; when the content is unchanged the answer is a
  response whose `not_modified` is true (the plain method answers `undef`), and the copy you have is current.
- `$client->each_child(2, { limit => 50 }, sub { my ($item) = @_; ... })` walks every child through the cursors.
- The options of `new`: `base_url`, `language`, `image_aliases` (string or array reference), `token` (a personal API
  key `expk_...` or an OAuth2 access token; without one the requests run as the anonymous user), `user_agent`,
  `timeout` (seconds, 30), `http`, `ssl_verify`.
- `ExponentialCMS::Client->check('ContentPage', $page)` checks a value against a schema of the contract;
  `ExponentialCMS::Client->schemas` and `->operations` are the contract as data. `perldoc ExponentialCMS::Client`
  documents everything.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Content` with its fields as JSON values. For the schemas of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Rust: [exponentialcms-client](https://crates.io/crates/exponentialcms-client) on crates.io
- Ruby: [exponentialcms-client](https://rubygems.org/gems/exponentialcms-client) on RubyGems
- Lua: [exponentialcms-client-lua](https://github.com/se7enxweb/exponentialcms-client-lua/releases), GitHub releases
- Elixir and Erlang: [exponentialcms-client-elixir](https://github.com/se7enxweb/exponentialcms-client-elixir)
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)

## Versions

The first version is 0.0.1 (`$ExponentialCMS::Client::VERSION`, the distribution `ExponentialCMS-Client-0.0.1`). A
version is a tag `v<version>` on `main`; a published version is never changed or replaced. The supported Perl versions
only grow in a new version.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md).
