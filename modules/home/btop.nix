{ pkgs, host, ... }:
{
  programs.btop = {
    enable = true;

    # Use GPU-enabled btop builds per host (NVIDIA on desktop, AMD on p14s)
    package =
      if host == "desktop" then
        pkgs.btop-cuda
      else if host == "p14s" then
        pkgs.btop-rocm
      else
        pkgs.btop;

    settings = {
      color_theme = "TTY";
      theme_background = false;
      update_ms = 500;
      rounded_corners = true;
      show_gpu_info = "Auto";
      shown_boxes =
        if (host == "desktop" || host == "p14s") then "cpu gpu0 mem net proc" else "cpu mem net proc";
    };
  };
}
