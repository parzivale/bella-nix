_:
{
  lib,
  pkgs,
  modules,
  ...
}:
{
  # facter turns the report into initrd modules, the GPU module, amd_pstate, microcode and
  # firmware.
  imports = [ modules.facter ];

  hardware.facter.reportPath = ./facter.json;

  # all firmware, not only the redistributable blobs
  hardware.enableAllFirmware = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    # ROCm's OpenCL driver (nixos' `hardware.amdgpu.opencl`)
    extraPackages = [ pkgs.rocmPackages.clr.icd ];
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
