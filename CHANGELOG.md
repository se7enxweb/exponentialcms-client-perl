# Changelog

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
