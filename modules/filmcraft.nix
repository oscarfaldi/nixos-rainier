{ config, lib, pkgs, ... }:

# FilmCraft (ArtCraft) — open-source, native video editor (Premiere/Resolve-shaped UI).
#
# Package: nixpkgs `filmcraft`. The version is whatever the pinned nixpkgs carries, so the
# upgrade path is `nix flake update` + rebuild — there is no version literal and no AppImage
# hash to edit here. This module used to wrap the official AppImage by hand, which pinned
# 0.15.0 forever; nixpkgs now packages the app, so the local packaging was dropped.
#
# Declarative here:
#   - the launch wrapper that turns FilmCraft's control channel on. The app reads
#     FILMCRAFT_CONTROL_TOKEN and FILMCRAFT_CONTROL_PORT, which `filmcraft-control` and
#     `auto-cut` talk to. The token is generated once into the data dir (mode 600) and
#     reused; the app rewrites its own data dir, so that file is runtime state, not a seed.
#   - the .fcpxml mime type plus a hidden handler entry, so double-clicking a rough cut opens
#     the timeline in FilmCraft (the playback types the app ships already cover video files).
#   - two seed files in assets/filmcraft/: the "Premiere Pro Compatible" shortcut set and a
#     preferences.json pinning the English UI and an empty project at startup. They are copied
#     into ~/.local/share/filmcraft only when the live file is missing, so the app keeps
#     ownership of them afterwards (a store symlink would break its own saves).
# Everything else the app writes — window layout, recent projects, autosave, cache — is
# runtime state and is deliberately not managed here.
#
# Removal: delete this file, delete its line in the configuration.nix imports list, and delete
# assets/filmcraft/. Live settings under ~/.local/share/filmcraft stay behind by design.

let
  inherit (pkgs) filmcraft;

  seed = ../assets/filmcraft;

  # Loopback port for FilmCraft's JSON-lines control server. It binds 127.0.0.1 only, so the
  # channel is reachable from this machine (and from an ssh session on it), never from the LAN.
  controlPort = 9878;

  # Everything the package ships except the GUI binary: share/ (desktop entry, hicolor icons,
  # the app's own mime type) and the headless CLI. The GUI binary is reached through the
  # wrapper below, so it is not linked here — two entries named `filmcraft` in one profile
  # would collide.
  filmcraftFiles = pkgs.runCommandLocal "filmcraft-files" { } ''
    mkdir -p $out/bin
    cp -r ${filmcraft}/share $out/share
    ln -s ${filmcraft}/bin/filmcraft-cli $out/bin/filmcraft-cli
  '';

  # Launch wrapper, so EVERY entry point - desktop icon, .fcpxml double-click, terminal,
  # compositor spawn - starts the app with its control channel on.
  filmcraftLaunch = pkgs.writeShellScriptBin "filmcraft" ''
    dataDir="''${XDG_DATA_HOME:-$HOME/.local/share}/filmcraft"
    tokenFile="$dataDir/control.token"

    if [ ! -s "$tokenFile" ]; then
      mkdir -p "$dataDir"
      (umask 077; od -An -tx1 -N32 /dev/urandom | tr -d ' \n' >"$tokenFile")
    fi

    export FILMCRAFT_CONTROL_TOKEN="$(cat "$tokenFile")"
    export FILMCRAFT_CONTROL_PORT=${toString controlPort}
    exec ${filmcraft}/bin/filmcraft "$@"
  '';

  # The wrapper provides only bin/, so exposing it alone would drop the launcher entry and the
  # icons: join it with the package's share/. The entry keeps `Exec=filmcraft`, which now
  # resolves to the control-enabled wrapper.
  filmcraftPkg = pkgs.symlinkJoin {
    name = "filmcraft";
    paths = [ filmcraftFiles filmcraftLaunch ];
  };

  # .fcpxml is not a registered type (it falls back to application/xml, which opens Edge),
  # so double-clicking a rough cut did nothing useful. Ship a mime type for that extension
  # and a hidden handler entry, then make it the default below.
  fcpxmlMime = pkgs.runCommandLocal "filmcraft-fcpxml-mime" { } ''
    mkdir -p $out/share/mime/packages $out/share/applications

    cat > $out/share/mime/packages/x-fcpxml.xml <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="application/x-fcpxml">
    <comment>Final Cut Pro XML timeline</comment>
    <glob pattern="*.fcpxml"/>
  </mime-type>
</mime-info>
XML

    cat > $out/share/applications/filmcraft-fcpxml.desktop <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=FilmCraft Timeline
Exec=filmcraft %f
MimeType=application/x-fcpxml;
NoDisplay=true
Terminal=false
StartupNotify=false
DESKTOP

    # GTK/Thunar looks up a mime icon named application-x-fcpxml; without one a .fcpxml
    # gets the generic white page. Reuse FilmCraft's own icon at every size it ships.
    for src in ${filmcraft}/share/icons/hicolor/*/apps/ai.storyteller.filmcraft.png; do
      size=$(basename "$(dirname "$(dirname "$src")")")
      install -Dm644 "$src" "$out/share/icons/hicolor/$size/mimetypes/application-x-fcpxml.png"
    done
  '';
in

{
  # Double-clicking a .fcpxml timeline opens it in FilmCraft.
  xdg.mime.defaultApplications."application/x-fcpxml" = "filmcraft-fcpxml.desktop";

  environment.systemPackages = [
    fcpxmlMime
    filmcraftPkg
  ];

  # Seed only when absent: FilmCraft rewrites both files itself, so they must stay real files
  # in the data dir, never symlinks into the read-only store.
  home-manager.users.${config.my.username} = { lib, ... }: {
    home.activation.filmcraftSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      filmcraftData="$HOME/.local/share/filmcraft"
      run mkdir -p "$filmcraftData/Keyboard Shortcuts"

      if [ ! -e "$filmcraftData/preferences.json" ]; then
        run ${pkgs.coreutils}/bin/install -Dm644 ${seed}/preferences.json "$filmcraftData/preferences.json"
      fi

      if [ ! -e "$filmcraftData/Keyboard Shortcuts/active.json" ]; then
        run ${pkgs.coreutils}/bin/install -Dm644 ${seed}/active.json "$filmcraftData/Keyboard Shortcuts/active.json"
      fi
    '';
  };
}
