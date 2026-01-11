moduleConfig:
{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.services.antigravity-server =
    let
      inherit (lib) mkEnableOption mkOption;
      inherit (lib.types)
        lines
        listOf
        nullOr
        package
        str
        ;
    in
    {
      enable = mkEnableOption "Antigravity Server";

      enableFHS = mkEnableOption "a FHS compatible environment";

      nodejsPackage = mkOption {
        type = nullOr package;
        default = null;
        example = pkgs.nodejs_20;
        description = ''
          Whether to use a specific Node.js rather than the version supplied by Antigravity server.
        '';
      };

      extraRuntimeDependencies = mkOption {
        type = listOf package;
        default = [ ];
        description = ''
          A list of extra packages to use as runtime dependencies.
          It is used to determine the RPATH to automatically patch ELF binaries with,
          or when a FHS compatible environment has been enabled,
          to determine its extra target packages.
        '';
      };

      installPath = mkOption {
        type = lib.types.coercedTo str (x: [ x ]) (listOf str);
        default = [ "$HOME/.antigravity-server" ];
        example = [
          "$HOME/.antigravity-server"
          "$HOME/.antigravity-server-oss"
          "$HOME/.antigravity-server-insiders"
        ];
        description = ''
          Path(s) where Antigravity Server will be installed.
          Accepts either a single path string or a list of paths.
          String values are automatically coerced to a single-element list for backwards compatibility.
        '';
      };

      postPatch = mkOption {
        type = lines;
        default = "";
        description = ''
          Lines of Bash that will be executed after the Antigravity server installation has been patched.
          This can be used as a hook for custom further patching.
        '';
      };
    };

  config =
    let
      inherit (lib) mkDefault mkIf mkMerge;
      cfg = config.services.antigravity-server;
      auto-fix-antigravity-server = pkgs.callPackage ../../pkgs/auto-fix-antigravity-server.nix (
        removeAttrs cfg [ "enable" ]
      );
    in
    mkIf cfg.enable (mkMerge [
      {
        services.antigravity-server.nodejsPackage = mkIf cfg.enableFHS (mkDefault pkgs.nodejs_20);
      }
      (moduleConfig {
        name = "auto-fix-antigravity-server";
        description = "Automatically fix the Antigravity server used by the remote SSH extension";
        serviceConfig = {
          # When a monitored directory is deleted, it will stop being monitored.
          # Even if it is later recreated it will not restart monitoring it.
          # Unfortunately the monitor does not kill itself when it stops monitoring,
          # so rather than creating our own restart mechanism, we leverage systemd to do this for us.
          Restart = "always";
          RestartSec = 5;
          ExecStart = "${auto-fix-antigravity-server}/bin/auto-fix-antigravity-server";
        };
      })
    ]);
}
