{ ... }:
{
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.nvidia = {
    modesetting.enable = true;
    # Required for Wayland/Hyprland suspend/resume: enables VRAM preservation
    # (and kernel suspend notifiers with open modules on driver 595+).
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
  };

  # Store saved VRAM allocations on persistent NVMe (/var/tmp) rather than small /tmp tmpfs
  boot.extraModprobeConfig = ''
    options nvidia NVreg_TemporaryFilePath=/var/tmp
  '';

  hardware.enableRedistributableFirmware = true;
}
