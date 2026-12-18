package ExponentialCMS::Client::HTTP::LWP;

use 5.016;
use strict;
use warnings;

our $VERSION = '0.0.2';

sub new {
    my ($class, %settings) = @_;
    require LWP::UserAgent;
    require HTTP::Request;
    my $ua = $settings{ua} || LWP::UserAgent->new(
        agent    => $settings{user_agent},
        timeout  => $settings{timeout},
        ssl_opts => { verify_hostname => $settings{ssl_verify} ? 1 : 0,
                      $settings{ssl_verify} ? () : (SSL_verify_mode => 0) },
    );
    return bless { ua => $ua }, $class;
}

sub ua { return $_[0]{ua} }

sub request {
    my ($self, $request) = @_;
    my %headers = %{ $request->{headers} };
    delete $headers{'User-Agent'};
    my $http = HTTP::Request->new($request->{method}, $request->{url}, [%headers], $request->{body});
    my $answer = $self->{ua}->request($http);
    # LWP answers a failed connection with a response it made itself, marked "Client-Warning: Internal response"
    if (($answer->header('Client-Warning') // '') eq 'Internal response') {
        my $why = $answer->message // 'no answer';
        return { error => $why };
    }
    my %out;
    for my $name ($answer->headers->header_field_names) {
        $out{ lc $name } = join ', ', $answer->headers->header($name);
    }
    return { status => $answer->code, headers => \%out, body => $answer->content };
}

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::HTTP::LWP - the LWP::UserAgent transport of ExponentialCMS::Client

=head1 SYNOPSIS

    my $client = ExponentialCMS::Client->new(base_url => $url, http => 'lwp');

    # or with a user agent of your own (proxy, cookie jar, handlers)
    use ExponentialCMS::Client::HTTP::LWP;
    my $client = ExponentialCMS::Client->new(base_url => $url,
        http => ExponentialCMS::Client::HTTP::LWP->new(ua => $my_lwp_useragent));

=head1 DESCRIPTION

L<LWP::UserAgent> (with L<LWP::Protocol::https> for https), loaded only when this transport is chosen; it is not a
dependency of the distribution.

=head1 METHODS

=over 4

=item new(timeout => $seconds, user_agent => $agent, ssl_verify => 1, ua => $lwp)

=item ua

The LWP::UserAgent.

=item request(\%request)

Sends C<{ method, url, headers }> and answers C<{ status, headers, body }> or C<{ error }>.

=back

=cut
