#!/bin/bash

set -ex

# The launcher binary is `proton-bridge`; it spawns a child worker named
# `bridge`. Match both by full path so neither is missed. || true keeps these
# calls no-ops when nothing is running.
kill_bridge() {
    pkill -TERM -f /protonmail/bridge        || true  # worker (stateful) first
    pkill -TERM -f /protonmail/proton-bridge || true  # then the launcher
}

# Gracefully tear the bridge down when the container is stopped/restarted so
# `docker stop` / `docker restart` (e.g. from protonmail-bridge-guardian) is
# fast and clean instead of waiting out the SIGKILL grace period.
shutdown() {
    kill_bridge
    tmux kill-server 2>/dev/null || true
    exit 0
}
trap shutdown SIGTERM SIGINT

# The launcher runs any newer bridge that the built-in updater downloaded
# (Proton publishes such updates for amd64) instead of the image's binaries.
# Those are Proton's official builds without X-GM-EXT-1, so remove them and
# always run the image's own build.
rm -rf "$HOME/.local/share/protonmail/bridge-v3/updates"

# Bridge keeps its credentials in a password store encrypted with a GPG key.
# Create both on the first start, so that a new volume needs no separate init
# step: log in through the CLI in the tmux session. Only when missing, so a
# second "pass-key" key is never created.
if ! gpg --list-secret-keys pass-key >/dev/null 2>&1; then
    gpg --generate-key --batch /protonmail/gpgparams
fi
if [ ! -d "$HOME/.password-store" ]; then
    pass init pass-key
fi

# Initialize. Kept for existing setups; the normal start below does the same
# and also serves the IMAP and SMTP ports.
if [[ $1 == init ]]; then
    shift  # drop `init` so it is not passed through to the bridge CLI

    # Kill any other instance as only one can be running at a time. This
    # allows users to run `entrypoint init` inside a running container,
    # which is useful in a k8s environment.
    kill_bridge

    # Login. tmux runs the command string through a shell; "$*" keeps it a
    # single string even when arguments are passed.
    tmux new-session -d -s bridge-init "/protonmail/proton-bridge --cli --enable-gmail-labels $*"
    echo "ProtonMail Bridge init running inside tmux session 'bridge-init'"
    echo "Attach with: docker exec -it <container> tmux attach -t bridge-init"

    # `& wait` so the SIGTERM/SIGINT trap can interrupt us (a foreground
    # `sleep infinity` would defer the trap until docker SIGKILLs us).
    sleep infinity & wait $!

else

    # socat will make the conn appear to come from 127.0.0.1
    # ProtonMail Bridge currently expects that.
    # It also allows us to bind to the real ports :)
    socat TCP-LISTEN:25,fork TCP:127.0.0.1:1025 &
    socat TCP-LISTEN:143,fork TCP:127.0.0.1:1143 &

    tmux new-session -d -s bridge "/protonmail/proton-bridge --cli --enable-gmail-labels $*"
    echo "ProtonMail Bridge running inside tmux session 'bridge'"
    echo "Attach with: docker exec -it <container> tmux attach -t bridge"

    # Block until the bridge session ends, then exit non-zero so Docker's
    # restart policy replaces the container instead of it lingering with a
    # dead bridge. Tracing is disabled so the poll loop doesn't flood
    # `docker logs`. `& wait` keeps the trap responsive.
    set +x
    sleep 5  # give the tmux server time to come up before the first check
    while tmux has-session -t bridge 2>/dev/null; do
        sleep 5 & wait $!
    done
    echo "Bridge tmux session ended; exiting so the container can restart."
    exit 1

fi
