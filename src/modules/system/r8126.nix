_:
let
  # built against `boot.kernelPackages`, which both classes have
  driverFor =
    config:
    config.boot.kernelPackages.callPackage (
      {
        stdenv,
        lib,
        fetchFromGitHub,
        kernel,
        kernelModuleMakeFlags,
      }:
      stdenv.mkDerivation (finalAttrs: {
        pname = "r8126";
        # On update, verify (via `diff -r`) that the source still matches
        # Realtek's official tarball at
        # https://www.realtek.com/Download/List?cate_id=584 (no
        # non-interactive downloads there, hence the openwrt mirror).
        version = "10.016.00";

        src = fetchFromGitHub {
          owner = "openwrt";
          repo = "rtl8126";
          tag = finalAttrs.version;
          hash = "sha256-Smf512av6B8b5dAwOLVRelBf6goLdLqSJ0bLCf+f2b8=";
        };

        hardeningDisable = [ "pic" ];

        nativeBuildInputs = kernel.moduleBuildDependencies;

        preBuild = ''
          substituteInPlace Makefile --replace-fail "BASEDIR :=" "BASEDIR ?="
          substituteInPlace Makefile --replace-fail "modules_install" "INSTALL_MOD_PATH=$out modules_install"
        '';

        # the kernel's toolchain (CC, LD, ...): Cerberus's CachyOS kernel is built with clang
        makeFlags = kernelModuleMakeFlags ++ [
          "BASEDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}"
        ];

        buildFlags = [ "modules" ];

        meta = {
          homepage = "https://github.com/openwrt/rtl8126";
          description = "Realtek RTL8126 5GbE out-of-tree driver";
          license = lib.licenses.gpl2Only;
          platforms = lib.platforms.linux;
        };
      })
    ) { };

  driver =
    { config, ... }:
    {
      boot.extraModulePackages = [ (driverFor config) ];
      boot.kernelModules = [ "r8126" ];
    };
in
{
  # r8169 (in-tree) also probes the RTL8126 and wins the race, so it is blacklisted. nixos and
  # harmonix spell the blacklist differently.
  flake.modules.nixos.r8126 = {
    imports = [ driver ];
    boot.blacklistedKernelModules = [ "r8169" ];
  };

  flake.modules.harmonix.r8126 = {
    imports = [ driver ];
    programs.modprobe.blacklist = [ "r8169" ];
  };
}
