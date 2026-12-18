#!/bin/sh
# Proton Mail Bridge, headless. Commands:
#   run        (default) Bridge with no frontend: IMAP and SMTP on 127.0.0.1 only.
#   init       First time, with a terminal (docker run -it): makes the key that encrypts Bridge's
#              vault, applies the settings below, then opens Bridge's CLI to log in.
#   configure  Applies the settings below again (no terminal needed).
#   cli        Bridge's interactive CLI (login, info, logout...). Bridge must not be running.
# Settings, from the environment: BRIDGE_IMAP_PORT (default 1143), BRIDGE_SMTP_PORT (1025).
# Automatic updates and telemetry are turned off: a new Bridge comes as a new image.
set -eu
imap_port=${BRIDGE_IMAP_PORT:-1143}
smtp_port=${BRIDGE_SMTP_PORT:-1025}
say() { printf 'bridge: %s\n' "$*" >&2; }

keychain() {
  # Bridge keeps its vault key in a keychain; with no desktop that's `pass`, which encrypts
  # to a GPG key. The GPG key has no passphrase, as Bridge runs unattended: it protects the
  # vault no better than the volume's own file permissions do. Made once, kept in /data.
  umask 077
  if ! gpg --batch --list-secret-keys 2>/dev/null | grep -q .; then
    say "making the vault's GPG key (no passphrase)"
    gpg --batch --quiet --passphrase '' --quick-gen-key 'Proton Bridge vault' default default never
  fi
  if [ ! -f "$HOME/.password-store/.gpg-id" ]; then
    fpr=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1=="fpr"{print $10; exit}')
    pass init "$fpr" >/dev/null
    say "pass store set up for key $fpr"
  fi
}

configure() {
  # Bridge's CLI reads these from standard input like typed answers.
  say "settings: IMAP port $imap_port, SMTP port $smtp_port, no automatic updates, no telemetry"
  printf '%s\n' "change imap-port" "$imap_port" "change smtp-port" "$smtp_port" \
    "updates autoupdates disable" "telemetry disable" "exit" | bridge --cli >/dev/null
}

cmd=${1:-run}; [ $# -gt 0 ] && shift
case $cmd in
  run)
    [ -f "$HOME/.password-store/.gpg-id" ] || { say "not set up: run 'init' first"; exit 1; }
    exec bridge --noninteractive "$@" ;;
  init)
    [ -t 0 ] || { say "init needs a terminal: docker run -it ..."; exit 1; }
    keychain; configure
    cat >&2 <<'TXT'

bridge: Bridge's CLI opens now. Type:
  login     your Proton address, password, then the 2FA code if asked
  info      shows the IMAP/SMTP username and the *Bridge password* for mail clients
  exit      when done
TXT
    exec bridge --cli ;;
  configure) keychain; configure ;;
  cli) exec bridge --cli "$@" ;;
  *) exec "$cmd" "$@" ;;
esac
