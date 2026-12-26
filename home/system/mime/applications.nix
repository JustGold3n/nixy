{isNixtop}: let
  fileManager =
    if isNixtop
    then "io.github.lgse.Strata.desktop"
    else "loaf.desktop";
in {
  text = ["nvim-foot.desktop"];
  code = ["nvim-foot.desktop"];
  image = ["imv-dir.desktop"];
  audio = ["kew.desktop"];
  video = ["vlc.desktop"];
  directory = [fileManager];
  office = ["onlyoffice-desktopeditors.desktop"];
  pdf = ["zen-twilight.desktop"];
  archive = [fileManager];
  browser = ["zen-twilight.desktop"];
  mail = ["thunderbird.desktop"];
}
