{ pkgs, ... }:

# PhotoCraft (ArtCraft) — open-source, native image editor with layered PSD support,
# the Photoshop replacement he has no other stand-in for.
#
# Package: nixpkgs `photocraft` (0.23.1 as of the pinned revision). The version follows the
# pin, so upgrading is `nix flake update` + rebuild — no version literal, no AppImage hash.
# This module used to wrap the official AppImage by hand because nixpkgs did not carry the
# attribute yet; it does now, so the local packaging was dropped.
#
# The app ships its own .desktop entry, mime types and icons, so nothing else needs wiring:
# it appears in the launcher and opens image files by itself.
#
# Removal: delete this file and its line in the configuration.nix imports list.

{
  environment.systemPackages = [ pkgs.photocraft ];
}
