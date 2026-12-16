use 5.016;
use strict;
use warnings;
use ExtUtils::MakeMaker;

WriteMakefile(
    NAME             => 'ExponentialCMS::Client',
    AUTHOR           => '7x <info@se7enx.com>',
    VERSION_FROM     => 'lib/ExponentialCMS/Client.pm',
    ABSTRACT_FROM    => 'lib/ExponentialCMS/Client.pm',
    LICENSE          => 'mit',
    MIN_PERL_VERSION => '5.016',
    CONFIGURE_REQUIRES => { 'ExtUtils::MakeMaker' => '6.64' },
    PREREQ_PM => {
        'Carp'            => 0,
        'HTTP::Tiny'      => '0.070',
        'IO::Socket::SSL' => '1.968',
        'JSON::PP'        => '2.27300',
        'Net::SSLeay'     => '1.49',
        'Scalar::Util'    => 0,
        'overload'        => 0,
    },
    TEST_REQUIRES => { 'Test2::V0' => '0.000060' },
    META_MERGE => {
        'meta-spec' => { version => 2 },
        license     => [qw(mit lgpl_2_1 gpl_2)],
        resources   => {
            license    => ['https://spdx.org/licenses/MIT.html', 'https://spdx.org/licenses/LGPL-2.1-or-later.html',
                           'https://spdx.org/licenses/GPL-2.0-or-later.html'],
            repository => {
                type => 'git',
                url  => 'https://github.com/se7enxweb/exponentialcms-client-perl.git',
                web  => 'https://github.com/se7enxweb/exponentialcms-client-perl',
            },
            bugtracker => { web => 'https://github.com/se7enxweb/exponentialcms-client-perl/issues' },
            homepage   => 'https://github.com/se7enxweb/exponentialcms-client-perl',
        },
        prereqs => {
            runtime => {
                recommends => { 'Cpanel::JSON::XS' => '4.00' },
                suggests   => { 'LWP::UserAgent' => '6.00', 'LWP::Protocol::https' => '6.00', 'Mojolicious' => '9.00' },
            },
        },
        x_spdx_expression => 'MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later',
    },
    dist  => { COMPRESS => 'gzip -9f', SUFFIX => 'gz' },
    clean => { FILES => 'ExponentialCMS-Client-*' },
);
