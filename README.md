# Proton Mail Bridge with X-GM-LABELS

A Docker image recipe for [Proton Mail Bridge](https://proton.me/mail/bridge) with the Gmail IMAP
extension **X-GM-EXT-1**: `X-GM-LABELS` for `FETCH`, `STORE` and `SEARCH`, mapped onto Proton labels.

It exists for [Paperless-NGX](https://github.com/paperless-ngx/paperless-ngx). The Paperless mail action
"Tag the mail with specified tag" uses Gmail labels on servers that advertise X-GM-EXT-1. Proton's
Bridge does not, so tagging fails and Paperless picks up the same mails again on every run. With this
image, the tag becomes a Proton label, and the mail stays in its folder.

## Status

The extension is not part of Proton's code. It lives in two forks, offered upstream as pull requests:

| Component | Fork | Upstream pull request |
|---|---|---|
| gluon, Bridge's IMAP server | [bolausson/gluon](https://github.com/bolausson/gluon), branch `dev` | [ProtonMail/gluon#450](https://github.com/ProtonMail/gluon/pull/450) |
| Proton Mail Bridge | [bolausson/proton-bridge](https://github.com/bolausson/proton-bridge), branch `master` | [ProtonMail/proton-bridge#521](https://github.com/ProtonMail/proton-bridge/pull/521) |

Both forks are kept up to date with Proton's code. The extension stays off unless Bridge is started
with `--enable-gmail-labels`, which this image does.

**This is an unofficial build of software that handles your Proton credentials.** Read what the forks
change before you use it: [gluon](https://github.com/ProtonMail/gluon/compare/dev...bolausson:gluon:dev),
[proton-bridge](https://github.com/ProtonMail/proton-bridge/compare/master...bolausson:proton-bridge:master).

There are no ready-made images. You build the image yourself, and the build compiles Bridge from the
forks.

## Setup

Add the bridge to the `docker-compose.yml` of your Paperless installation. The full example is in
[docker-compose.yml](docker-compose.yml):

```yaml
services:
  protonmail-bridge:
    build: https://github.com/bolausson/protonmail-bridge-x-gm-labels.git#main:build
    container_name: protonmail-bridge
    restart: unless-stopped
    volumes:
      - protonmail:/root

volumes:
  protonmail:
```

Build the image. This compiles Bridge and takes a few minutes:

```sh
docker compose build protonmail-bridge
```

### Log in once

```sh
docker compose run -d --name protonmail-bridge-init protonmail-bridge init
docker exec -it protonmail-bridge-init tmux attach -t bridge-init
```

At the `>>>` prompt, run `login` and follow the steps. Then run `info` and note the IMAP username and
password. Detach from tmux with `Ctrl-b` followed by `d`, then replace the init container with the
real one:

```sh
docker stop protonmail-bridge-init && docker rm protonmail-bridge-init
docker compose up -d protonmail-bridge
```

The login is kept in the `protonmail` volume.

### Configure Paperless

Add a mail account in Paperless:

- IMAP server: `protonmail-bridge`, the container name
- IMAP port: `143`
- IMAP security: No encryption. The connection stays inside the Docker network.
- Username and password: from `info` above

In the mail rule, choose the action "Tag the mail with specified tag, don't process tagged mails" and a
tag such as `Paperless`. When it works, the Paperless mail log shows `GMAIL Label Support: True`.

## Using the Bridge CLI

Bridge runs in a tmux session inside the container, so you can use its CLI without stopping it:

```sh
docker exec -it protonmail-bridge tmux attach -t bridge
```

Detach with `Ctrl-b` followed by `d`. Typing `exit` ends Bridge; the container then exits, and Docker
restarts it.

## Updating

The build clones the forks, so rebuild without the cache to get their latest commits:

```sh
docker compose build --no-cache protonmail-bridge
docker compose up -d protonmail-bridge
```

## Other differences from the usual Bridge images

- Bridge runs in tmux, see above.
- If Bridge exits, the container exits too, so Docker's restart policy brings it back.
- `docker stop` ends Bridge at once instead of after Docker's 10-second wait.
- Updates that Bridge's built-in updater downloads are ignored. They are Proton's official builds,
  without the extension, so the image always runs its own build.
- Running `init` again keeps the existing keychain.

For a health check that restarts Bridge when IMAP stops answering, see
[protonmail-bridge-guardian](https://github.com/bolausson/protonmail-bridge-guardian).

## Credits and license

Based on [shenxn/protonmail-bridge-docker](https://github.com/shenxn/protonmail-bridge-docker), whose
history this repository keeps, with ideas from
[dancwilliams/protonmail-bridge-docker](https://github.com/dancwilliams/protonmail-bridge-docker).
Licensed under the GNU General Public License v3, see [LICENSE](LICENSE).
