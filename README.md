# proton-bridge-headless

[Proton Mail Bridge](https://github.com/ProtonMail/proton-bridge) as a container image for
**arm64 and amd64**, **headless**: the Go bridge alone, built from Proton's source, with no Qt
GUI and no launcher. Proton publishes no arm64 build, and its packages include the GUI.

**Unofficial**, not made or supported by Proton. Bridge needs a paid Proton plan.

```
ghcr.io/sectorbob/proton-bridge-headless:<Bridge version>   (see bridge.env)
```

## What's built

- `bridge.env` pins Bridge's release tag **and** the commit it named; the build stops if the tag
  has moved.
- Proton's Makefile target `proton-bridge` builds `./cmd/Desktop-Bridge` into `bridge`: the
  bridge with its CLI and no frontend. `bridge-gui` (Qt, C++) and the launcher aren't built;
  the build fails if `bridge` links any Qt library.
- Base images and GitHub Actions are pinned by digest/commit.
- GitHub Actions builds each architecture on its own native runner and publishes one
  multi-arch tag (`.github/workflows/build.yml`). Pull requests build and smoke-test only.

## Using it

Everything Bridge keeps lives under `/data` (its vault, the message cache, the GPG key and
`pass` store holding the vault's key). The container runs as uid/gid 8143: the volume must be
writable by it. Bridge listens on **127.0.0.1 only** (fixed in Bridge's code), so whatever
talks to it must share its network namespace (`network_mode: service:…` in compose).

```sh
# once, with a terminal: makes the vault key, applies the settings, opens the CLI to log in
docker run --rm -it -v /path/to/bridge:/data -e BRIDGE_IMAP_PORT=2143 -e BRIDGE_SMTP_PORT=2025 \
  ghcr.io/sectorbob/proton-bridge-headless:3.27.2 init
#   login, then info (shows the Bridge password for mail clients), then exit

# then, as a service
docker run -d -v /path/to/bridge:/data ghcr.io/sectorbob/proton-bridge-headless:3.27.2
```

| Command | Does |
|---|---|
| `run` (default) | `bridge --noninteractive` |
| `init` | first time: GPG key + `pass init`, `configure`, then the CLI |
| `configure` | sets IMAP/SMTP ports (`BRIDGE_IMAP_PORT`, default 1143; `BRIDGE_SMTP_PORT`, default 1025), turns off automatic updates and telemetry |
| `cli` | Bridge's CLI; stop the running Bridge first |

The vault's GPG key has no passphrase (Bridge runs unattended), so the volume's permissions are
what protect it: treat `/data` as holding your whole mailbox, decrypted.

## Updating Bridge

Set the new tag and its commit in `bridge.env`
(`gh api repos/ProtonMail/proton-bridge/commits/vX.Y.Z --jq .sha`), open a pull request (it
builds and smoke-tests), merge: main publishes the new tag.

## License

GPL-3.0, like Proton Mail Bridge (`LICENSE` is Bridge's). The source of the binary in each image
is Proton's repository at the commit in `bridge.env` (also the image's
`org.opencontainers.image.revision` label).
