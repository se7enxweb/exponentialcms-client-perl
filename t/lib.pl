# Helpers of the tests: the fixtures and a fake transport that records the requests.
use strict;
use warnings;

sub fixture {
    my ($name) = @_;
    open my $fh, '<:raw', "t/fixtures/$name" or die "t/fixtures/$name: $!";
    local $/;
    return scalar <$fh>;
}

# fake(@answers): a code reference transport answering the given answers in turn, and the list of requests it got.
sub fake {
    my @answers = @_;
    my @requests;
    my $transport = sub {
        my ($request) = @_;
        push @requests, $request;
        my $answer = shift @answers;
        die "no answer left for $request->{url}\n" unless $answer;
        return ref $answer eq 'CODE' ? $answer->($request) : $answer;
    };
    return ($transport, \@requests);
}

sub json_answer {
    my ($status, $body, %headers) = @_;
    return { status => $status, headers => { 'content-type' => 'application/json', %headers }, body => $body };
}

1;
