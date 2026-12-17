package ExponentialCMS::Client::Error;

use 5.016;
use strict;
use warnings;

use overload '""' => sub { $_[0]->message }, 'bool' => sub { 1 }, fallback => 1;

our $VERSION = '0.0.2';

sub new {
    my ($class, %fields) = @_;
    my $self = bless {%fields}, $class;
    $self->{retry_after} //= $self->{response}->retry_after if $self->{response};
    $self->{message} //= $self->_summary;
    return $self;
}

sub _summary {
    my ($self) = @_;
    my $operation = $self->{operation} // 'request';
    my $kind = $self->{kind} // '';
    if ($kind eq 'api') {
        my $text = defined $self->{detail} ? ": $self->{detail}" : defined $self->{title} ? ": $self->{title}" : '';
        return sprintf '%s %d %s%s', $operation, $self->{status} // 0, $self->{code} // '', $text;
    }
    return sprintf '%s answered %d', $operation, $self->{status} // 0 if $kind eq 'status';
    return $kind;
}

sub throw { my $class = shift; die $class->new(@_) }

sub kind        { return $_[0]{kind} }
sub message     { return 'exponentialcms: ' . $_[0]{message} }
sub operation   { return $_[0]{operation} }
sub status      { return $_[0]{status} }
sub code        { return $_[0]{code} }
sub title       { return $_[0]{title} }
sub detail      { return $_[0]{detail} }
sub request_id  { return $_[0]{request_id} }
sub retry_after { return $_[0]{retry_after} }
sub problem     { return $_[0]{problem} }
sub body        { return $_[0]{body} }
sub response    { return $_[0]{response} }

sub is_not_found    { return ($_[0]{status} // 0) == 404 }
sub is_rate_limited { return ($_[0]{status} // 0) == 429 }
sub is_unauthorized { my $s = $_[0]{status} // 0; return $s == 401 || $s == 403 }

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::Error - the error of a request of ExponentialCMS::Client

=head1 SYNOPSIS

    my $content = eval { $client->get_content(999) };
    if (my $err = $@) {
        die $err unless ref $err && $err->isa('ExponentialCMS::Client::Error');
        if ($err->is_not_found) { ... }
        elsif ($err->is_rate_limited) { sleep($err->retry_after // 1) }
        else { warn "$err\n" }   # exponentialcms: getContent 500 internal ...
    }

=head1 DESCRIPTION

Every method of L<ExponentialCMS::Client> dies with this object when a request does not succeed. It stringifies to
its message.

=head1 METHODS

=over 4

=item kind

C<api> (an error answer with RFC 9457 problem details), C<status> (an error answer without them), C<decode> (a
2xx answer that is not JSON), C<transport> (no answer: connection, TLS, timeout) or C<invalid> (the call itself is
wrong, nothing was sent). A 304 to C<if_none_match> is not an error: the method answers C<undef> and the
C<_response> method a response whose C<not_modified> is true.

=item message, operation, status, body, response

The text, the operationId, the HTTP status, the body as sent and the L<ExponentialCMS::Client::Response> (headers).

=item code, title, detail, request_id, problem

The problem details of the API (C<not_found>, C<forbidden>, C<rate_limited> ...), and the whole problem as a hash.

=item retry_after

Seconds to wait before the next request, from C<Retry-After> (429).

=item is_not_found, is_rate_limited, is_unauthorized

404; 429; 401 or 403.

=item new, throw

Make an error from its fields; make one and die with it.

=back

=cut
