{ ... }:
{
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.nvidia = {
    modesetting.enable = true;
    # Required for Wayland/Hyprland suspend/resume: enables nvidia-suspend/resume
    # services and NVreg_PreserveVideoMemoryAllocations=1 so VRAM survives sleep.
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = false;
    nvidiaSettings = true;
  };

  # Store saved VRAM allocations on persistent NVMe (/var/tmp) rather than small /tmp tmpfs
  boot.extraModprobeConfig = ''
    options nvidia NVreg_TemporaryFilePath=/var/tmp
  '';

  hardware.enableRedistributableFirmware = true;
}
