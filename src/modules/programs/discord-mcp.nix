{ inputs, ... }:
let
  # The server the tools act on by default: with it set, `guildId` is optional
  # on every tool. Not a secret, unlike the token.
  guildId = "1581994711554461718";

  # The same module for nixos and harmonix; `class` only picks which home-manager it imports.
  module =
    class:
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = with inputs.self.modules.${class}; [
        secrets
        home-manager
      ];

      # Owned by the user rather than agenix's root default: the server is
      # started by claude, as the user, not read through systemd credentials.
      # The file holds the raw token only - no KEY=, no trailing newline.
      age.secrets.discord-mcp-token = {
        rekeyFile = ../../secrets/master/discord-mcp/token.age;
        owner = user;
      };

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.discord-mcp ];
    };

  package =
    {
      lib,
      maven,
      fetchFromGitHub,
      jdk21_headless,
      makeWrapper,
    }:
    maven.buildMavenPackage {
      pname = "discord-mcp";
      # Upstream has one tag (v1.0.0) from long before most of the tools; the
      # pom still says 1.0.0, so track master by commit.
      version = "1.0.0-unstable-2026-10-23";

      src = fetchFromGitHub {
        owner = "SaseQ";
        repo = "discord-mcp";
        rev = "e134c03714cfadf786b686e3045b92537042a240";
        hash = "sha256-4BIPmShJydtM9IkjOXOoZUKY10aWhU1I+EVWbq4YEqY=";
      };

      mvnJdk = jdk21_headless;
      mvnHash = "sha256-F1bRgRVdi9ndfMc8sW5obmrV03xLMaaVnDwOkm04rNI=";
      mvnParameters = "-DskipTests";

      nativeBuildInputs = [ makeWrapper ];

      installPhase = ''
        runHook preInstall
        install -Dm644 target/discord-mcp-1.0.0.jar $out/share/discord-mcp/discord-mcp.jar
        makeWrapper ${jdk21_headless}/bin/java $out/bin/discord-mcp \
          --add-flags "-jar $out/share/discord-mcp/discord-mcp.jar"
        runHook postInstall
      '';

      meta = {
        homepage = "https://github.com/SaseQ/discord-mcp";
        description = "MCP server for managing a Discord server through a bot";
        license = lib.licenses.mit;
        mainProgram = "discord-mcp";
      };
    };
in
{
  # Opt-in per session: nothing registers this with Claude Code globally, since
  # the bot can kick, ban and delete channels. `discord-claude` starts a Claude
  # session with it loaded; the server lives exactly as long as that session.
  flake.modules.homeManager.discord-mcp =
    {
      config,
      pkgs,
      osConfig,
      ...
    }:
    let
      tokenFile = osConfig.age.secrets.discord-mcp-token.path;

      discord-mcp = pkgs.callPackage package { };

      # stdio transport (upstream's HTTP mode is a long-running server, which is
      # what we are avoiding), so SPRING_PROFILES_ACTIVE must stay unset. The
      # jar's default log path is ./target/logs, i.e. wherever claude was
      # started - and stdout is the protocol, so point it at a fixed path in the
      # state dir instead. logback creates the missing directories itself.
      server = pkgs.writeShellApplication {
        name = "discord-mcp-stdio";
        text = ''
          if [ ! -r "${tokenFile}" ]; then
            echo "discord-mcp: cannot read ${tokenFile} (agenix secret discord-mcp-token)" >&2
            exit 1
          fi
          DISCORD_TOKEN=$(< "${tokenFile}")
          export DISCORD_TOKEN DISCORD_GUILD_ID=${guildId}
          unset SPRING_PROFILES_ACTIVE

          exec ${pkgs.lib.getExe discord-mcp} --logging.file.name=${config.xdg.stateHome}/discord-mcp/discord-mcp.log
        '';
      };

      mcpConfig = pkgs.writeText "discord-mcp.json" (
        builtins.toJSON {
          mcpServers.discord.command = pkgs.lib.getExe server;
        }
      );

      launcher = pkgs.writeShellScriptBin "discord-claude" ''
        exec claude --mcp-config ${mcpConfig} "$@"
      '';
    in
    {
      home.packages = [ launcher ];

      # The same config, for `claude --mcp-config ~/.config/discord-mcp/mcp.json`.
      xdg.configFile."discord-mcp/mcp.json".source = mcpConfig;
    };

  flake.modules.nixos.discord-mcp = module "nixos";
  flake.modules.harmonix.discord-mcp = module "harmonix";
}
