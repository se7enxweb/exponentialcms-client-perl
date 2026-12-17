package ExponentialCMS::Client::HTTP::Mojo;

use 5.016;
use strict;
use warnings;

our $VERSION = '0.0.2';

sub new {
    my ($class, %settings) = @_;
    require Mojo::UserAgent;
    my $ua = $settings{ua} || Mojo::UserAgent->new;
    unless ($settings{ua}) {
        $ua->request_timeout($settings{timeout}) if $settings{timeout};
        $ua->transactor->name($settings{user_agent}) if $settings{user_agent};
        $ua->insecure(1) unless $settings{ssl_verify};
    }
    return bless { ua => $ua }, $class;
}

sub ua { return $_[0]{ua} }

sub request {
    my ($self, $request) = @_;
    my %headers = %{ $request->{headers} };
    delete $headers{'User-Agent'};
    my $tx = $self->{ua}->build_tx($request->{method} => $request->{url} => \%headers,
        defined $request->{body} ? ($request->{body}) : ());
    $tx = $self->{ua}->start($tx);
    my $res = $tx->res;
    unless ($res->code) {
        my $error = $tx->error;
        return { error => ($error && $error->{message}) // 'no answer' };
    }
    my %out;
    for my $name (@{ $res->headers->names }) {
        $out{ lc $name } = join ', ', @{ $res->headers->every_header($name) };
    }
    return { status => $res->code, headers => \%out, body => $res->body };
}

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::HTTP::Mojo - the Mojo::UserAgent transport of ExponentialCMS::Client

=head1 SYNOPSIS

    my $client = ExponentialCMS::Client->new(base_url => $url, http => 'mojo');

=head1 DESCRIPTION

L<Mojo::UserAgent> (with L<IO::Socket::SSL> for https), loaded only when this transport is chosen; it is not a
dependency of the distribution. The requests are blocking, as with the other transports.

=head1 METHODS

=over 4

=item new(timeout => $seconds, user_agent => $agent, ssl_verify => 1, ua => $mojo)

=item ua

The Mojo::UserAgent.

=item request(\%request)

Sends C<{ method, url, headers }> and answers C<{ status, headers, body }> or C<{ error }>.

=back

=cut
