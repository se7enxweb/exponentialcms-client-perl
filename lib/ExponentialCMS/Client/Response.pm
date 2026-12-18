package ExponentialCMS::Client::Response;

use 5.016;
use strict;
use warnings;

our $VERSION = '0.0.2';

sub new {
    my ($class, %fields) = @_;
    my %headers;
    my $given = $fields{headers} || {};
    for my $name (keys %$given) {
        my $value = $given->{$name};
        $headers{ lc $name } = ref $value eq 'ARRAY' ? join(', ', @$value) : $value;
    }
    return bless { status => $fields{status}, headers => \%headers, value => $fields{value} }, $class;
}

sub value        { return $_[0]{value} }
sub status       { return $_[0]{status} }
sub headers      { return $_[0]{headers} }
sub header       { my ($self, $name) = @_; return $self->{headers}{ lc $name } }
sub not_modified { return ($_[0]{status} // 0) == 304 }
sub etag         { return $_[0]->header('ETag') }
sub schema_hash  { return $_[0]->header('X-Exponential-Schema') }
sub request_id   { return $_[0]->header('X-Request-Id') }

sub schema_matches {
    my ($self) = @_;
    my $hash = $self->schema_hash;
    return undef unless defined $hash;
    require ExponentialCMS::Client::Generated;
    no warnings qw(once);
    return $hash eq $ExponentialCMS::Client::Generated::SCHEMA_HASH ? 1 : 0;
}

sub cache_tags {
    my ($self) = @_;
    return grep { length } split /[,\s]+/, $self->header('X-Exponential-Cache-Tags') // '';
}

sub _integer {
    my ($value) = @_;
    return defined $value && $value =~ /\A\s*([0-9]+)\s*\z/ ? 0 + $1 : undef;
}

sub retry_after          { return _integer($_[0]->header('Retry-After')) }
sub rate_limit_remaining { return _integer($_[0]->header('X-RateLimit-Remaining')) }

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::Response - an answer of the Exponential content REST API with its status and headers

=head1 SYNOPSIS

    my $response = $client->get_content_response(57);
    my $etag = $response->etag;
    ...
    my $again = $client->get_content_response(57, { if_none_match => $etag });
    print "unchanged\n" if $again->not_modified;

=head1 METHODS

=over 4

=item value

The decoded JSON; C<undef> when C<not_modified>.

=item status, headers, header($name)

The HTTP status; the headers (names in lower case); one header by its name in any case.

=item not_modified

True for 304 Not Modified: what was read before with C<etag> is still current.

=item etag

The ETag, to send as C<if_none_match> next time.

=item schema_hash, schema_matches

The schema hash of the server's contract (C<X-Exponential-Schema>), and whether it is the one this client was
generated from (1, 0, or C<undef> when the server did not say).

=item cache_tags

The cache tags of the answer (C<X-Exponential-Cache-Tags>), as a list.

=item request_id, retry_after, rate_limit_remaining

C<X-Request-Id>, C<Retry-After> in seconds, C<X-RateLimit-Remaining>.

=item new

Makes a response from C<status>, C<headers> and C<value>.

=back

=cut
