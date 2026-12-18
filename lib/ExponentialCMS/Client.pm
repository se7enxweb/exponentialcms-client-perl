package ExponentialCMS::Client;

use 5.016;
use strict;
use warnings;

use Carp ();
use Scalar::Util ();
use ExponentialCMS::Client::Generated ();
use ExponentialCMS::Client::JSON ();
use ExponentialCMS::Client::Error ();
use ExponentialCMS::Client::Response ();

our $VERSION = '0.0.2';

our $USER_AGENT = "exponentialcms-client-perl/$VERSION";
our $SCHEMA_HASH = $ExponentialCMS::Client::Generated::SCHEMA_HASH;
our $DEFAULT_TIMEOUT = 30;

my %TRANSPORTS = (
    tiny => 'ExponentialCMS::Client::HTTP::Tiny',
    lwp  => 'ExponentialCMS::Client::HTTP::LWP',
    mojo => 'ExponentialCMS::Client::HTTP::Mojo',
);

my %OPERATIONS;
for my $op (@ExponentialCMS::Client::Generated::OPERATIONS) {
    $OPERATIONS{ $op->{method} } = $op;
    $OPERATIONS{ $op->{id} } = $op;
}

sub schemas { return \%ExponentialCMS::Client::Generated::SCHEMAS }
sub operations { return [@ExponentialCMS::Client::Generated::OPERATIONS] }
sub operation { my (undef, $name) = @_; return $OPERATIONS{ $name // '' } }

sub new {
    my ($class, @args) = @_;
    my %options = @args == 1 && !ref $args[0] ? (base_url => $args[0])
                : @args == 1 && ref $args[0] eq 'HASH' ? %{ $args[0] }
                : @args;
    my $base = $options{base_url};
    Carp::croak('ExponentialCMS::Client->new: base_url is required') unless defined $base && !ref $base;
    $base =~ s/^\s+//;
    $base =~ s/\s+\z//;
    $base =~ s{/+\z}{};
    Carp::croak("ExponentialCMS::Client->new: base_url is not an http or https address: $base")
        unless $base =~ m{^https?://[^/]+}i;
    my $aliases = $options{image_aliases};
    $aliases = join ',', @$aliases if ref $aliases eq 'ARRAY';
    my $timeout = $options{timeout} // $DEFAULT_TIMEOUT;
    my %known = map { $_ => 1 } qw(base_url language image_aliases token user_agent timeout http ssl_verify);
    for my $key (sort keys %options) {
        Carp::croak("ExponentialCMS::Client->new: unknown option $key") unless $known{$key};
    }
    my $self = bless {
        base_url      => $base,
        language      => $options{language},
        image_aliases => $aliases,
        token         => $options{token},
        user_agent    => $options{user_agent} // $USER_AGENT,
        timeout       => $timeout,
    }, $class;
    $self->{http} = _transport($options{http}, {
        timeout    => $timeout,
        user_agent => $self->{user_agent},
        ssl_verify => $options{ssl_verify} // 1,
    });
    return $self;
}

sub _transport {
    my ($http, $settings) = @_;
    $http //= 'tiny';
    if (!ref $http) {
        my $module = $TRANSPORTS{ lc $http } // Carp::croak("ExponentialCMS::Client->new: unknown http $http");
        (my $file = "$module.pm") =~ s{::}{/}g;
        require $file;
        return $module->new(%$settings);
    }
    return $http if Scalar::Util::blessed($http) && $http->can('request');
    if (ref $http eq 'CODE') {
        require ExponentialCMS::Client::HTTP::Code;
        return ExponentialCMS::Client::HTTP::Code->new($http);
    }
    Carp::croak('ExponentialCMS::Client->new: http is tiny, lwp, mojo, an object with request() or a code reference');
}

sub base_url      { return $_[0]{base_url} }
sub language      { return $_[0]{language} }
sub image_aliases { return $_[0]{image_aliases} }
sub token         { return $_[0]{token} }
sub user_agent    { return $_[0]{user_agent} }
sub timeout       { return $_[0]{timeout} }
sub http          { return $_[0]{http} }

sub _invalid {
    my ($op, $message) = @_;
    return ExponentialCMS::Client::Error->new(
        kind => 'invalid', operation => $op ? $op->{id} : undef,
        message => ($op ? "$op->{method}: " : '') . $message,
    );
}

sub _is_integer {
    my ($value) = @_;
    return defined $value && !ref $value && $value =~ /\A-?[0-9]+\z/;
}

# The text a parameter is sent as, or undef and a message. A list parameter (style form, explode false) answers its
# values percent-encoded and comma separated; an array reference gives the values, a string is taken as the values
# written comma separated.
sub _param_text {
    my ($param, $value) = @_;
    my $kind = $param->{type}{kind};
    my $name = $param->{name};
    if ($kind eq 'list') {
        return join ',', map { _encode($_) } split /,/, $value, -1 if !ref $value;
        return (undef, "$name must be a list") unless ref $value eq 'ARRAY';
        my $item = { %$param, type => $param->{type}{of} };
        my @texts;
        for my $index (0 .. $#$value) {
            my ($text, $message) = _param_text($item, $value->[$index]);
            return (undef, "$message (item " . ($index + 1) . ')') unless defined $text;
            push @texts, _encode($text);
        }
        return join ',', @texts;
    }
    return (undef, "$name must be a single value") if ref $value && !_is_boolean($value);
    if ($kind eq 'integer') {
        return (undef, "$name must be an integer") unless _is_integer($value);
        return (undef, "$name must be at least $param->{minimum}")
            if defined $param->{minimum} && $value < $param->{minimum};
        return (undef, "$name must be at most $param->{maximum}")
            if defined $param->{maximum} && $value > $param->{maximum};
        return (0 + $value) . '';
    }
    if ($kind eq 'number') {
        return (undef, "$name must be a number") unless Scalar::Util::looks_like_number($value);
        return "$value";
    }
    if ($kind eq 'boolean') {
        return $value ? 'true' : 'false';
    }
    if ($kind eq 'enum') {
        my @allowed = @{ $ExponentialCMS::Client::Generated::SCHEMAS{ $param->{type}{name} }{values} || [] };
        return $value if grep { $_ eq $value } @allowed;
        return (undef, "$name must be one of " . join(', ', @allowed));
    }
    return "$value";
}

sub _encode {
    my ($text) = @_;
    utf8::encode($text) if utf8::is_utf8($text);
    $text =~ s/([^A-Za-z0-9\-._~])/sprintf('%%%02X', ord $1)/ge;
    return $text;
}

# The request an operation makes from its arguments (by name); dies with an invalid error.
sub build_request {
    my ($self, $op, $args) = @_;
    my %values;
    my %known = $op->{body} ? (body => 1) : ();
    for my $param (@{ $op->{params} }) {
        @known{ $param->{name}, $param->{wire} } = (1, 1);
        my $value = exists $args->{ $param->{name} } ? $args->{ $param->{name} } : $args->{ $param->{wire} };
        $value = $self->{language} if !defined $value && $param->{name} eq 'lang';
        $value = $self->{image_aliases} if !defined $value && $param->{name} eq 'image_aliases';
        $value = join ',', @$value if ref $value eq 'ARRAY' && $param->{name} eq 'image_aliases';
        if (!defined $value) {
            die _invalid($op, "$param->{name} is required") if $param->{required};
            next;
        }
        my ($text, $message) = _param_text($param, $value);
        die _invalid($op, $message) unless defined $text;
        $values{ $param->{name} } = $text;
    }
    for my $key (sort keys %$args) {
        die _invalid($op, "no parameter $key") unless $known{$key};
    }
    my @path = map { ref $_ ? _encode($values{ $_->{param} }) : $_ } @{ $op->{segments} };
    my @query;
    my %headers = (
        'Accept'     => 'application/json, application/problem+json',
        'User-Agent' => $self->{user_agent},
    );
    $headers{Authorization} = "Bearer $self->{token}" if defined $self->{token} && length $self->{token};
    for my $param (@{ $op->{params} }) {
        my $value = $values{ $param->{name} };
        next unless defined $value;
        if ($param->{location} eq 'query') {
            # a list parameter is percent-encoded already, its commas stay
            push @query, _encode($param->{wire}) . '=' . ($param->{type}{kind} eq 'list' ? $value : _encode($value));
        }
        elsif ($param->{location} eq 'header') {
            $headers{ $param->{wire} } = $value;
        }
    }
    my $url = $self->{base_url} . '/' . join('/', @path);
    $url .= '?' . join('&', @query) if @query;
    my $body;
    if ($op->{body}) {
        my $given = $args->{body};
        if (!defined $given) {
            die _invalid($op, 'body is required') if $op->{body}{required};
        }
        else {
            die _invalid($op, 'body must be a hash reference') unless ref $given eq 'HASH';
            $body = eval { ExponentialCMS::Client::JSON::encode($given) };
            if (my $why = $@) {
                $why =~ s/ at \S+ line \d+.*//s;
                die _invalid($op, "body: $why");
            }
            $headers{'Content-Type'} = 'application/json';
        }
    }
    return { method => $op->{http_method} // 'GET', url => $url, headers => \%headers,
             defined $body ? (body => $body) : (), timeout => $self->{timeout} };
}

# The ExponentialCMS::Client::Response of an answer of the transport; dies with an error for anything but 2xx and
# 304.
sub read_response {
    my ($self, $op, $answer) = @_;
    if (!$answer || defined $answer->{error}) {
        my $why = $answer ? $answer->{error} : 'no answer';
        die ExponentialCMS::Client::Error->new(kind => 'transport', operation => $op->{id},
            message => "$op->{id}: $why");
    }
    my $status = 0 + ($answer->{status} || 0);
    my $body = $answer->{body} // '';
    my $response = ExponentialCMS::Client::Response->new(status => $status, headers => $answer->{headers});
    return $response if $status == 304;
    if ($status >= 200 && $status < 300) {
        my $value = eval { ExponentialCMS::Client::JSON::decode($body) };
        if (my $why = $@) {
            $why =~ s/ at \S+ line \d+.*//s;
            die ExponentialCMS::Client::Error->new(kind => 'decode', operation => $op->{id}, status => $status,
                response => $response, body => $body, message => "$op->{id}: the answer is not JSON: $why");
        }
        $response->{value} = $value;
        return $response;
    }
    my $problem = eval { ExponentialCMS::Client::JSON::decode($body) };
    if (ref $problem eq 'HASH' && defined $problem->{code} && defined $problem->{title}) {
        die ExponentialCMS::Client::Error->new(
            kind => 'api', operation => $op->{id}, status => $status, response => $response, problem => $problem,
            code => $problem->{code}, title => $problem->{title}, detail => $problem->{detail},
            request_id => $problem->{requestId} // $response->request_id, body => $body,
        );
    }
    die ExponentialCMS::Client::Error->new(kind => 'status', operation => $op->{id}, status => $status,
        response => $response, body => $body, request_id => $response->request_id);
}

sub call_response {
    my ($self, $name, $args) = @_;
    my $op = $OPERATIONS{ $name // '' } or die _invalid(undef, 'no operation ' . ($name // 'undef'));
    die _invalid($op, 'the arguments must be a hash reference') if defined $args && ref $args ne 'HASH';
    my $request = $self->build_request($op, $args || {});
    my $answer = eval { $self->{http}->request($request) };
    if (my $why = $@) {
        die $why if ref $why;
        $answer = { error => $why };
    }
    return $self->read_response($op, $answer);
}

sub call {
    my ($self, $name, $args) = @_;
    return $self->call_response($name, $args)->value;
}

for my $op (@ExponentialCMS::Client::Generated::OPERATIONS) {
    my @required = map { $_->{name} } grep { $_->{required} } @{ $op->{params} };
    # a required request body is the argument after the required parameters
    push @required, 'body' if $op->{body} && $op->{body}{required};
    my $method = $op->{method};
    my $arguments = sub {
        my ($positional) = @_;
        my @values = @$positional;
        my $options = @values > @required ? pop @values : undef;
        die _invalid($op, 'the options after ' . scalar(@required) . ' argument(s) must be a hash reference')
            if defined $options && ref $options ne 'HASH';
        die _invalid($op, 'too many arguments') if @values > @required;
        my %args = %{ $options || {} };
        for my $index (0 .. $#required) {
            $args{ $required[$index] } = $values[$index] if defined $values[$index];
        }
        return \%args;
    };
    no strict 'refs';
    *{"ExponentialCMS::Client::${method}_response"} = sub {
        my ($self, @rest) = @_;
        return $self->call_response($method, $arguments->(\@rest));
    };
    *{"ExponentialCMS::Client::$method"} = sub {
        my ($self, @rest) = @_;
        return $self->call_response($method, $arguments->(\@rest))->value;
    };
}

sub each_child {
    my ($self, $location_id, @rest) = @_;
    my $callback = pop @rest;
    Carp::croak('each_child: the last argument is a code reference') unless ref $callback eq 'CODE';
    my %options = %{ $rest[0] || {} };
    delete @options{qw(offset cursor)};
    my $cursor;
    my $count = 0;
    while (1) {
        my $page = $self->list_children($location_id, { %options, defined $cursor ? (cursor => $cursor) : () });
        my $items = $page->{items} || [];
        for my $item (@$items) {
            $count++;
            $callback->($item);
        }
        $cursor = $page->{nextCursor};
        last if !defined $cursor || !length $cursor || !@$items;
    }
    return $count;
}

# The content at a URL alias ('/about-us'; '/' is the root of the siteaccess), with the options of resolve_path. The
# alias is sent as urlAlias and as path: a current kernel takes urlAlias when both are there, and an older one, which
# asks for path, still answers.
sub resolve {
    my ($self, $alias, $options) = @_;
    die _invalid($OPERATIONS{resolve_path}, 'the options must be a hash reference')
        if defined $options && ref $options ne 'HASH';
    return $self->call('resolve_path', { %{ $options || {} }, url_alias => $alias, path => $alias });
}

sub field {
    my (undef, $content, $name) = @_;
    return undef unless ref $content eq 'HASH' && ref $content->{fields} eq 'HASH';
    return $content->{fields}{$name};
}

sub _is_boolean {
    my ($value) = @_;
    return Scalar::Util::blessed($value)
        && ($value->isa('JSON::PP::Boolean') || $value->isa('Cpanel::JSON::XS::Boolean')
            || $value->isa('Types::Serialiser::Boolean'));
}

sub _check {
    my ($type, $value, $path) = @_;
    my $kind = $type->{kind};
    if ($kind eq 'null') {
        return undef unless defined $value;
        return _check($type->{of}, $value, $path);
    }
    return "$path is null" unless defined $value;
    if ($kind eq 'integer') {
        return "$path is not an integer" unless _is_integer($value);
    }
    elsif ($kind eq 'number') {
        return "$path is not a number" if ref $value || !Scalar::Util::looks_like_number($value);
    }
    elsif ($kind eq 'boolean') {
        return "$path is not a boolean" unless _is_boolean($value);
    }
    elsif ($kind eq 'string' || $kind eq 'datetime' || $kind eq 'enum') {
        # an enum of an answer is open: a newer installation may send a value this client does not know
        return "$path is not a string" if ref $value;
    }
    elsif ($kind eq 'map') {
        return "$path is not an object" unless ref $value eq 'HASH';
    }
    elsif ($kind eq 'any') {
        # a oneOf of several shapes, a list of several types: any JSON value
    }
    elsif ($kind eq 'list') {
        return "$path is not a list" unless ref $value eq 'ARRAY';
        for my $index (0 .. $#$value) {
            my $why = _check($type->{of}, $value->[$index], "$path\[$index\]");
            return $why if defined $why;
        }
    }
    elsif ($kind eq 'ref') {
        my $schema = $ExponentialCMS::Client::Generated::SCHEMAS{ $type->{name} }
            or return "no schema $type->{name}";
        return _check($schema->{type}, $value, $path) if $schema->{kind} eq 'alias';
        return _check({ kind => 'enum' }, $value, $path) if $schema->{kind} eq 'enum';
        return "$path is not an object ($type->{name})" unless ref $value eq 'HASH';
        for my $field (@{ $schema->{fields} }) {
            if (!exists $value->{ $field->{name} }) {
                return "$path.$field->{name} is missing ($type->{name})" if $field->{required};
                next;
            }
            my $why = _check($field->{type}, $value->{ $field->{name} }, "$path.$field->{name}");
            return $why if defined $why;
        }
    }
    return undef;
}

sub check {
    my (undef, $name, $value) = @_;
    my $why = defined $name && $ExponentialCMS::Client::Generated::SCHEMAS{$name}
        ? _check({ kind => 'ref', name => $name }, $value, $name)
        : 'no schema ' . ($name // 'undef');
    my $ok = defined $why ? 0 : 1;
    return wantarray ? ($ok, $why) : $ok;
}

1;

__END__

=encoding utf8

=head1 NAME

ExponentialCMS::Client - Perl client of the Exponential content REST API

=head1 SYNOPSIS

    use ExponentialCMS::Client;

    my $client = ExponentialCMS::Client->new(
        base_url => 'https://www.example.com/api/content/v1',
        language => 'eng-GB',
        token    => $ENV{EXPONENTIAL_API_KEY},
    );

    my $page = $client->list_children(2, { limit => 10, sort => 'PUBLISHED', order => 'DESC' });
    for my $item (@{ $page->{items} }) {
        printf "%d %s\n", $item->{id}, $item->{name};
    }

    my $content = eval { $client->get_content(57) };
    if (my $err = $@) {
        die $err unless ref $err && $err->is_not_found;
        print "not there, or not readable\n";
    }

=head1 DESCRIPTION

The client of the Exponential content REST API (C</api/content/v1>), generated from the kernel's core contract
(OpenAPI 3.1). Every operation of the contract (L<ExponentialCMS::Client::Generated>) is a method of the client, GET,
POST, PUT, PATCH and DELETE alike: C<get_content>, C<list_children>, C<search>, C<resolve_path>, the editorial
operations (C<editorial_drafts_create>, C<editorial_drafts_publish>, C<editorial_location_move> ...), the media and
access operations and the rest of the list in L<ExponentialCMS::Client::Generated>. The required parameters are
positional, in contract order, then the request body when the operation requires one; the optional ones go in a hash
reference after them, by their snake_case name (C<limit>, C<offset>, C<cursor>, C<sort>, C<order>, C<class>,
C<depth>, C<lang>, C<image_aliases>, C<if_none_match> ..., and C<body> for an optional request body) or their name in
the contract. A body is a hash reference with the names of the API, sent as C<application/json>; a list parameter
is an array reference, sent comma separated. Arguments are checked against the contract (types, enums, ranges)
before anything is sent.

A method answers the decoded JSON (hashes and arrays; JSON null is C<undef>, true and false are JSON::PP::Boolean
objects). Every method has a C<_response> variant that answers an L<ExponentialCMS::Client::Response> with the value,
the status and the headers. Anything but a success dies with an L<ExponentialCMS::Client::Error>.

=head1 CONSTRUCTOR

=head2 new

    ExponentialCMS::Client->new(base_url => $url, %options)
    ExponentialCMS::Client->new($url)

=over 4

=item base_url

The API, e.g. C<https://www.example.com/api/content/v1> (required).

=item language

The translation every request reads unless it sets C<lang> (C<eng-GB>).

=item image_aliases

The image aliases every request lists unless it sets C<image_aliases>: a string C<"a,b"> or an array reference.

=item token

A personal API key (C<expk_...>) or an OAuth2 access token, sent as C<Authorization: Bearer>. Without it the
requests run as the anonymous user.

=item user_agent

The User-Agent; default C<exponentialcms-client-perl/VERSION>.

=item timeout

Seconds a request may take (30).

=item http

The transport: C<tiny> (L<HTTP::Tiny> with L<IO::Socket::SSL>, the default), C<lwp> (L<LWP::UserAgent>), C<mojo>
(L<Mojo::UserAgent>), an object with a C<request> method or a code reference. The LWP and Mojo adaptors load their
module only when chosen. A transport gets a hash reference C<{ method, url, headers, timeout }> and answers
C<{ status, headers, body }> (header names in lower case); a request with a body also has C<body> (JSON text) or C<{ error =E<gt> $message }> when there is no answer.

=item ssl_verify

0 switches certificate checks off (for tests against a server with a self-signed certificate); default 1.

=back

=head1 METHODS

=head2 Operations

    my $content = $client->get_content(57, { lang => 'ger-DE', image_aliases => [qw(small large)] });
    my $response = $client->get_content_response(57, { if_none_match => $etag });

One method and one C<_response> method per operation of the contract (list above).

    my $result = $client->editorial_location_move(59, { newParentNodeId => 2 });
    $client->editorial_location_remove(59, { body => { moveToTrash => JSON::PP::false } });

=head2 resolve

    my $content = $client->resolve('/about-us', { lang => 'eng-GB' });

The content at a URL alias. The alias is sent as C<urlAlias> and as C<path>, so that kernels from before
C<urlAlias> answer too.

=head2 call, call_response

    $client->call('listChildren', { location_id => 2, limit => 10 });

Runs an operation by its method name or operationId, with every argument by name.

=head2 each_child

    my $count = $client->each_child(2, { limit => 50 }, sub { my ($item) = @_; ... });

Every child of a location, following the cursors page by page; answers how many there were.

=head2 field

    my $image = ExponentialCMS::Client->field($content, 'image');

A field of a content (C<< $content->{fields}{$name} >>), C<undef> when it is not there or null.

=head2 check

    my ($ok, $why) = ExponentialCMS::Client->check('ContentPage', $page);

Does a decoded value follow a schema of the contract? In list context the answer and, when it does not, where
(the first place); in scalar context only the answer (1 or 0). Properties the schema does not name are allowed (a newer
installation may send more), and so are enum values this client does not know.

=head2 schemas, operations, operation

The contract as data: the schemas by name, the operations in contract order, an operation by method name or
operationId.

=head2 Accessors

C<base_url>, C<language>, C<image_aliases>, C<token>, C<user_agent>, C<timeout>, C<http>.

=head1 VARIABLES

C<$ExponentialCMS::Client::VERSION>, C<$ExponentialCMS::Client::USER_AGENT> and
C<$ExponentialCMS::Client::SCHEMA_HASH>, the schema hash of the contract this client was generated from (compare it
with C<< $response->schema_hash >> or use C<< $response->schema_matches >>).

=head1 SEE ALSO

L<ExponentialCMS::Client::Error>, L<ExponentialCMS::Client::Response>, L<ExponentialCMS::Client::Generated>,
L<https://github.com/se7enxweb/exponentialcms-client-perl>.

=head1 LICENSE

Copyright (c) 2026 7x (se7enx.com); Copyright (C) Exponential Foundation and 7x.

Available under the MIT License, the GNU Lesser General Public License 2.1 or later, or the GNU General Public
License 2.0 or later, at your choice (C<MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later>).

=cut
