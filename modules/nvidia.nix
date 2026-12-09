{ config, lib, ... }:

let
  # The driver the system actually runs.
  driverVersion = config.hardware.nvidia.package.version;

  # Hash of nvidia/open-gpu-kernel-modules@515.43.04 with the patch series
  # regenerated through a driver NEWER than the tags this nixpkgs pin already
  # patches. Only read in that case; otherwise the pin's own hash is used, so a
  # pin that already knows the running driver stays fully substitutable. When a
  # driver bump needs this value, build once with lib.fakeHash and paste the
  # "got" hash out of the fixed-output hash mismatch error.
  openGpuHash = lib.fakeHash;
in
{
  nixpkgs.overlays = [
    (final: prev:
      let
        # nixpkgs generates nvibrant's open-gpu header patches up to the tag
        # stored in nvibrant.passthru.latestDriverVersion (620.73.04 in this
        # pin). Read that value from the pinned nixpkgs instead of hardcoding a
        # copy of it: a hardcoded tag silently stops matching after an input
        # bump, the replaceStrings below then rewrites nothing, and the build
        # dies on a fixed-output hash mismatch whose "got" hash is just the one
        # nixpkgs already ships.
        patchEnd = prev.nvibrant.passthru.latestDriverVersion;
        openGpuSrc = prev.nvibrant.passthru.srcAttrs.open-gpu;
      in
      {
        # The 615 branch changed the NVAPI struct layout, so a binary built
        # against older headers fails every ioctl ("AllocDevice ioctl failed")
        # and exits 1, which kills the cs2 launcher before Steam ever starts.
        # Walk the tag chain up to the running driver when it is past what the
        # pin patches; when it is not, this override is the identity and the
        # pin's own hash keeps the result substitutable from the binary cache.
        nvibrant = prev.nvibrant.overrideAttrs (old: {
          version = "${old.passthru.nvibrantVersion}-unstable-${driverVersion}";

          srcs = [
            old.passthru.srcAttrs.nvibrant
            (openGpuSrc.overrideAttrs (openGpu: {
              # The tag walk lives in postCheckout, and the stop tag is already
              # interpolated into that script, so rewrite it there. postUnpack
              # only moves directories and never contains a driver version.
              postCheckout = builtins.replaceStrings
                [ patchEnd ]
                [ driverVersion ]
                openGpu.postCheckout;

              hash =
                if lib.versionOlder patchEnd driverVersion then
                  openGpuHash
                else
                  openGpuSrc.hash;
            }))
          ];
        });
      })
  ];

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.nvidia = {
    open = false;

    modesetting.enable = true;

    powerManagement.enable = true;

    nvidiaSettings = true;

    # New feature branch (615.x) instead of production (595.x): on 595 the driver
    # exhausts BAR1 mapping space after long uptimes, then fails the atomic modeset
    # and freezes the desktop (NVIDIA/open-gpu-kernel-modules #1132, #1411, #1449).
    package = config.boot.kernelPackages.nvidiaPackages.latest;
  };
}
