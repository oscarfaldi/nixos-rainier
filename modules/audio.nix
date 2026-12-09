{ config, pkgs, ... }:

{
  # --------------------------------------------------
  # PipeWire Audio and Low-Latency Scheduling
  # --------------------------------------------------

  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;

    # ALSA Support
    alsa.enable = true;
    alsa.support32Bit = true;

    # PulseAudio Compatibility Layer
    pulse.enable = true;

    # Session and Device Manager
    wireplumber.enable = true;

    # --------------------------------------------------
    # Default output: the monitor that actually has speakers
    # --------------------------------------------------
    #
    # The NVIDIA card exposes ONE HDMI profile at a time, and ACP picks the first available one
    # (HDMI 1) on a fresh system. That is the N27q, which has no speakers: its sink exists, so it
    # shows up in the volume popup, while the R27q - the monitor that does make sound - has no sink
    # at all, because its profile was never activated. Choosing a sink in the popup cannot fix that;
    # the sink is absent.
    #
    # EDID cannot break the tie: both monitors report `speakers FL/FR` and 2-channel LPCM, so
    # "detect the monitor with speakers" is not something that can be implemented. This is a
    # deliberate, explicit choice instead - the R27q is on HDMI 2, so the card is pinned to that
    # profile, and the sink it produces is pushed above the USB audio adapter (priority 1109).
    #
    # Two things this does NOT do:
    #   * a hand-picked default still wins. Choosing an output in pwvucontrol/pavucontrol writes
    #     ~/.local/state/wireplumber/default-nodes, which outranks any priority set here. So
    #     switching to headphones or a USB DAC keeps working and survives a reboot.
    #   * it is not keyed on the monitor's model name. `device.name` is the GPU's PCI sound card,
    #     so swapping the monitor keeps working as long as the R27q is plugged into the port that
    #     maps to HDMI 2. If it is plugged in elsewhere, this is the one line to edit.
    wireplumber.extraConfig."90-rainier-default-output" = {
      "monitor.alsa.rules" = [
        {
          matches = [
            { "device.name" = "alsa_card.pci-0000_07_00.1"; }
          ];
          actions = {
            "update-props" = {
              "api.acp.auto-profile" = false;
              "device.profile" = "output:hdmi-stereo-extra1";
            };
          };
        }
        {
          matches = [
            { "node.name" = "~alsa_output.*hdmi-stereo-extra1"; }
          ];
          actions = {
            "update-props" = {
              "priority.session" = 1500;
            };
          };
        }
      ];
    };
  };

  # Device and profile picker. One click to change the output, and the choice sticks.
  environment.systemPackages = [ pkgs.pwvucontrol ];
}
