{ config, lib, pkgs, ... }:

{
  # WhatsApp desktop client. The Edge PWA stays installed as a fallback, but the
  # wrapper is what runs in the session: it keeps a real tray icon, stays alive when
  # the window is closed, and keeps its web profile in a directory of its own.
  #
  # Nothing is restored from the NAS: after a reinstall ZapZap starts as a fresh
  # linked device, so scan the QR once and let WhatsApp sync the recent history.
  # A restored profile looked faster, but a linked device only receives history at
  # link time, so it came back with conversations frozen at the snapshot date.
  # The package lives HERE, not in modules/packages.nix, on purpose: one file owns the
  # whole app, so deleting this file removes ZapZap completely - no second place to
  # clean up. The same file seeds the settings below.
  home.packages = [ pkgs.zapzap ];

  # A one-time seed, deliberately NOT home.file: ZapZap rewrites this file on every exit,
  # so a store symlink would either break that write or be restored over the app's own
  # settings on each activation. Only created when it does not exist yet.

  home.activation.zapzapSeedSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    conf="$HOME/.config/ZapZap/ZapZap.conf"
    if [ ! -e "$conf" ]; then
      run mkdir -p "$(dirname "$conf")"
      run install -m 600 ${./zapzap/ZapZap.conf} "$conf"
    fi
  '';
}
