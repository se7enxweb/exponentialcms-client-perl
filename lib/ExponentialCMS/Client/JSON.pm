package ExponentialCMS::Client::JSON;

use 5.016;
use strict;
use warnings;

our $VERSION = '0.0.2';

my ($BACKEND, $CODER);

sub _select {
    my $wanted = $ENV{EXPONENTIALCMS_JSON} // '';
    for my $module ($wanted eq 'JSON::PP' ? () : ('Cpanel::JSON::XS'), 'JSON::PP') {
        (my $file = "$module.pm") =~ s{::}{/}g;
        next unless eval { require $file; 1 };
        $BACKEND = $module;
        $CODER = $module->new->utf8->allow_nonref;
        return;
    }
    die "exponentialcms: neither Cpanel::JSON::XS nor JSON::PP can be loaded\n";
}

sub backend { _select() unless $BACKEND; return $BACKEND }
sub decode  { _select() unless $CODER; return $CODER->decode($_[0]) }
sub encode  { _select() unless $CODER; return $CODER->encode($_[0]) }

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client::JSON - the JSON backend of ExponentialCMS::Client

=head1 DESCRIPTION

L<Cpanel::JSON::XS> when it is installed, L<JSON::PP> (a core module) otherwise. Set the environment variable
C<EXPONENTIALCMS_JSON=JSON::PP> before the first request to use JSON::PP anyway. Both decode true and false as
JSON::PP::Boolean objects and null as C<undef>.

=head1 FUNCTIONS

=over 4

=item backend

The module in use.

=item decode($bytes), encode($value)

UTF-8 encoded JSON text to a Perl value, and back.

=back

=cut
