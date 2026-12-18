package ExponentialCMS::Client::HTTP::Tiny;

use 5.016;
use strict;
use warnings;

use HTTP::Tiny ();

our $VERSION = '0.0.2';

sub new {
    my ($class, %settings) = @_;
    my $tiny = HTTP::Tiny->new(
        agent      => $settings{user_agent},
        timeout    => $settings{timeout},
        verify_SSL => $settings{ssl_verify} ? 1 : 0,
    );
    return bless { tiny => $tiny }, $class;
}

sub request {
    my ($self, $request) = @_;
    my %headers = %{ $request->{headers} };
    delete $headers{'User-Agent'};
    my $answer = $self->{tiny}->request($request->{method}, $request->{url},
        { headers => \%headers, defined $request->{body} ? (content => $request->{body}) : () });
    # 599: HTTP::Tiny's own status for no answer (connection, TLS, timeout); the reason is in the content
    if ($answer->{status} == 599) {
        my $why = $answer->{content} // 'no answer';
        $why =~ s/\s+\z//;
        return { error => $why };
    }
    return { status => $answer->{status}, headers => $answer->{headers}, body => $answer->{content} };
}

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::HTTP::Tiny - the default transport of ExponentialCMS::Client

=head1 DESCRIPTION

L<HTTP::Tiny> (a core module) with L<IO::Socket::SSL> and L<Net::SSLeay> for https, certificates checked
(C<verify_SSL>). Chosen with C<< http =E<gt> 'tiny' >>, the default.

=head1 METHODS

=over 4

=item new(timeout => $seconds, user_agent => $agent, ssl_verify => 1)

=item request(\%request)

Sends C<{ method, url, headers }> and answers C<{ status, headers, body }> or C<{ error }>.

=back

=cut
