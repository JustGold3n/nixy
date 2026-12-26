{
  inputs,
  config,
  lib,
  pkgs,
  pkgs-unstable,
  ...
}: let
  strata = pkgs-unstable.callPackage ../../../nixos/packages/strata {inherit inputs;};
  desktop = "io.github.lgse.Strata.desktop";
  colors = config.lib.stylix.colors;
  fallbackTheme = (pkgs.formats.toml {}).generate "strata-wallpaper.toml" {
    name = "Wallpaper";
    background = "#${colors.base00}";
    surface = "#${colors.base01}";
    text = "#${colors.base05}";
    accent = "#${colors.base0D}";
    danger = "#${colors.base08}";
    muted = "#${colors.base02}";
    highlight = "#${colors.base02}";
    border = "#${colors.base03}";
    dim_text = "#${colors.base04}";
  };
in
  lib.mkIf ((config.var.hostname or "") == "nixtop") {
    home.packages = [strata];

    home.activation.strataWallpaperTheme = lib.hm.dag.entryBetween ["reloadSystemd"] ["writeBoundary"] ''
      run ${lib.getExe pkgs.python3} ${./wallpaper-theme.py} \
        ${lib.escapeShellArg "${config.xdg.configHome}/strata"} ${fallbackTheme}
    '';

    xdg.configFile."strata/style.css".text = ''
      window {
        background: alpha(@strata_bg, 0.68);
      }

      headerbar,
      .tab-strip,
      .mode-pane-header,
      .active-column .column-header,
      .list-headings,
      .sidebar-shell,
      .preview-pane,
      .shortcut-footer,
      .chooser-details,
      .chooser-actions {
        background: alpha(@strata_surface, 0.42);
      }

      /* Paint the glass once; nested content must not hide the backdrop. */
      .sidebar,
      .sidebar-scroll,
      .sidebar-scroll viewport,
      .columns,
      .directory-column,
      .directory-column scrolledwindow,
      .directory-column viewport,
      .directory-column listview,
      .file-list,
      .icons-pane,
      .list-pane,
      .mode-icons,
      .mode-icons viewport,
      .mode-icons gridview,
      .mode-list,
      .mode-list viewport,
      .mode-list listview,
      .preview-content,
      .preview-content scrolledwindow,
      .preview-content viewport,
      .preview-text,
      .preview-text text,
      .preview-text border.left,
      .preview-document,
      .preview-document text,
      .preview-virtual-list,
      .preview-virtual-list > row,
      .preview-virtual-row,
      .preview-source-row,
      .preview-source-lines,
      .preview-archive,
      .preview-pdf-list,
      .preview-pdf-list > row {
        background: transparent;
      }
    '';

    # File dialogs use Strata's native portal, registered by nixos/niri.nix.
    home.sessionVariables = {
      GTK_USE_PORTAL = "1";
      QT_QPA_PLATFORMTHEME = lib.mkForce "xdgdesktopportal";
    };

    xdg.mimeApps = {
      associations.added."x-scheme-handler/trash" = [desktop];
      defaultApplications."x-scheme-handler/trash" = lib.mkForce [desktop];
    };

    services.udiskie.settings.program_options.file_manager = lib.getExe strata;

    home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
      directories = [".config/strata"];
    };
  }
