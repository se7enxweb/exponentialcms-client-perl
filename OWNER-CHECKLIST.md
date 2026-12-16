# Owner checklist: CPAN for ExponentialCMS::Client

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
CPAN distribution `ExponentialCMS-Client-<version>.tar.gz` and `SHA256SUMS`. CPAN has no trusted publishing: an upload
goes through PAUSE (the Perl Authors Upload Server) with the account of the author. The workflow uploads only when the
repository secrets `PAUSE_USERNAME` and `PAUSE_PASSWORD` are set, and never a version that is on CPAN already. The
namespace `ExponentialCMS::Client` (and the distribution `ExponentialCMS-Client`) was free on 2026-12-16; PAUSE gives
the first upload of a namespace its first-come permission, so nothing has to be reserved before.

**State (2026-12-16): waiting for the owner.** 0.0.1 is a GitHub release; it is not on CPAN yet.

## 1. The PAUSE account

1. Request an account at <https://pause.perl.org/pause/query?ACTION=request_id>: the full name, an email address under
   the owner's control (an organization address, not a person's), the wanted user id (for example `SEVENX`, 3 to 9
   capital letters) and, as the reason, one line such as "Upload the Perl client of the Exponential CMS content REST
   API, https://github.com/se7enxweb/exponentialcms-client-perl". A human admin approves it; that takes from hours to a
   few days, and the password arrives by email.
2. Sign in at <https://pause.perl.org/> with it and set a new password (**Change Password**).

## 2. Upload 0.0.1 (either way)

- **By hand**: download `ExponentialCMS-Client-0.0.1.tar.gz` from
  <https://github.com/se7enxweb/exponentialcms-client-perl/releases/tag/v0.0.1>, check it against `SHA256SUMS`
  (`sha256sum -c SHA256SUMS`), then on PAUSE **Upload a file to CPAN**, choose the file, **Upload this file from my
  disk**. The same tarball as the GitHub release goes to CPAN.
- **By the workflow**: set the secrets (step 3), then Actions, **Release**, **Run workflow**, tag `v0.0.1`. The GitHub
  release exists and stays unchanged; the PAUSE step uploads the tarball it builds from the tag with `cpan-upload`
  (CPAN::Uploader).

PAUSE mails the indexing report within about an hour. The distribution then shows on
<https://metacpan.org/dist/ExponentialCMS-Client> and installs with `cpanm ExponentialCMS::Client`.

## 3. The repository secrets (for every later version)

Keep the credentials on the server as a root-only file first, the same convention as the other registries:

```sh
install -d -m 0700 /root/.config/pause
(umask 077; cat > /root/.config/pause/credentials)   # two lines: user id, password; then Ctrl-D
gh secret set PAUSE_USERNAME -R se7enxweb/exponentialcms-client-perl --body "$(sed -n 1p /root/.config/pause/credentials)"
gh secret set PAUSE_PASSWORD -R se7enxweb/exponentialcms-client-perl --body "$(sed -n 2p /root/.config/pause/credentials)"
```

From then on every tag `v<version>` is uploaded by itself. The workflow asks MetaCPAN first
(`https://fastapi.metacpan.org/v1/release/_search?q=name:ExponentialCMS-Client-<version>`) and never uploads a version
that is there; PAUSE itself refuses a file name it has seen before, even after a deletion.

## Afterwards

- Add co-maintainers on PAUSE (**Change Permissions**, `ExponentialCMS::Client` and its submodules) as needed.
- A password that leaks: change it on PAUSE and repeat step 3.
