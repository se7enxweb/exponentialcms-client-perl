# Changelog

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json`
  (schema `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with the editorial, media and access feature sets. The scripts take
  `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and eztags
  fields carry `<field>_tags`.
- Added: Every operation of the contract is a method, POST, PUT, PATCH and DELETE too: the generated table carries the HTTP method and the request body; a required body is the argument after the parameters, an optional one the option `body`, a hash reference sent as `application/json` by every transport (HTTP::Tiny, LWP::UserAgent, Mojo::UserAgent, a code reference).
- Added: List parameters (`style: form, explode: false`) take an array reference and are sent comma separated; a `oneOf` of several shapes or a list of several types is checked as any JSON value; validation keywords are read and left to the API.
- Added: `$client->resolve($alias)` sends the alias as `urlAlias` and as `path`, which kernels from before `urlAlias` require; the stand-in server of the integration tests expects both, and answers a POST with a body.
- Updated: `$VERSION` 0.0.2 in every module. The Contract workflow authenticates the kernel API call with the workflow token, and a run dispatched on a branch commits the regenerated client to that branch.

## 0.0.1

- Added: The Perl client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): every schema and every operation as data
  (`ExponentialCMS::Client::Generated`), and a method for every operation, with its arguments checked against the
  contract before anything is sent.
- Added: Perl 5.16 and later, plain object orientation without dependencies beyond the core and TLS: HTTP::Tiny with
  IO::Socket::SSL by default, optional transports for LWP::UserAgent and Mojo::UserAgent (loaded only when chosen) or
  a code reference; JSON through Cpanel::JSON::XS where it is installed and JSON::PP otherwise.
- Added: Errors as `ExponentialCMS::Client::Error` with the RFC 9457 problem details of the API and `Retry-After`;
  `_response` methods with the status and headers (ETag, schema hash, cache tags, request id) and 304 to
  `if_none_match` as `not_modified`; `each_child` through the cursors; `check` against a schema of the contract.
- Added: CI validates the contract, checks that the generated module is current, runs the Test2 tests on Perl 5.16
  to 5.40, the three transports against a stand-in server, the POD checks and the distribution build; the Contract
  workflow regenerates the client from the kernel's current contract and opens a pull request; the Release workflow
  attaches the CPAN distribution to the GitHub release and uploads it to CPAN once the owner has set the PAUSE
  credentials.
