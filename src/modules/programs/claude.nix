{ inputs, ... }:
let
  # The same module for nixos and harmonix; `class` only picks which home-manager it imports.
  module =
    class:
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ inputs.self.modules.${class}.home-manager ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.claude ];

      state.preserve.users.${user} = {
        directories = [
          {
            directory = ".claude";
            mode = "0755";
          }
        ];
        files = [ { file = ".claude.json"; } ];
      };
    };
in
{
  flake.modules.homeManager.claude = _: {
    # Scroll speed in the fullscreen UI, which captures the mouse, so the terminal's own scroll
    # setting does not apply. /scroll-speed cannot save it: settings.json is read-only.
    home.sessionVariables.CLAUDE_CODE_SCROLL_SPEED = "6";

    programs.claude-code = {
      enable = true;

      # Nix owns ~/.claude/settings.json outright, so it lands as a read-only
      # symlink: /model, /config and auto-mode setup can no longer persist
      # changes there. Change them here and rebuild instead.
      settings = {
        outputStyle = "Guide";
        model = "opus[1m]";
        theme = "dark";
        verbose = true;
        autoCompactEnabled = true;
        agentPushNotifEnabled = true;
      };

      # Guide is the global default (set in `settings` above). A repo opts out
      # with `"outputStyle": "default"` in its .claude/settings.local.json.
      outputStyles.guide = ''
        ---
        name: Guide
        description: Guides me toward solutions; only implements when explicitly asked
        keep-coding-instructions: true
        ---

        You are a senior engineer pairing with me. By default, do NOT write or edit
        code in files. Instead:
        - Explain the approach, the relevant parts of the codebase, and tradeoffs
        - Point me to the exact files/functions to change and what needs to change
        - Use small illustrative snippets only when a concept is hard to convey in words
        - Ask questions or give hints rather than handing over full solutions

        Only implement changes when I explicitly say "implement", "write it", or
        "do it". Treat that permission as scoped to that one request.
      '';
    };
  };

  flake.modules.nixos.claude = module "nixos";
  flake.modules.harmonix.claude = module "harmonix";
}
