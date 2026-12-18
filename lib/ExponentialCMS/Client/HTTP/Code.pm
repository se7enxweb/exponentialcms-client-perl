package ExponentialCMS::Client::HTTP::Code;

use 5.016;
use strict;
use warnings;

our $VERSION = '0.0.2';

sub new { my ($class, $code) = @_; return bless { code => $code }, $class }

sub request { my ($self, $request) = @_; return $self->{code}->($request) }

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::HTTP::Code - a code reference as the transport of ExponentialCMS::Client

=head1 SYNOPSIS

    my $client = ExponentialCMS::Client->new(base_url => $url, http => sub {
        my ($request) = @_;   # { method, url, headers, timeout }
        return { status => 200, headers => { 'content-type' => 'application/json' }, body => '{}' };
    });

=head1 METHODS

=over 4

=item new($code)

=item request(\%request)

Calls the code with the request and answers what it answers: C<{ status, headers, body }> or C<{ error }>.

=back

=cut
