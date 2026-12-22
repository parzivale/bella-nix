{ inputs, ... }:
{
  # Only modules that evaluate under any class: nixos and harmonix hosts both import `base`. Taking the
  # list from `modules.generic` makes a class-specific name an evaluation error.
  flake.modules.generic.base = {
    imports = with inputs.self.modules.generic; [
      constants
      preserve
      keybinds
    ];
  };
}
