{polkit_gnome, ...}:
polkit_gnome.overrideAttrs (old: {
  patches = (old.patches or []) ++ [./compact-dialog.patch];
  postPatch =
    (old.postPatch or "")
    + ''
      substituteInPlace src/polkitgnomeauthenticationdialog.c \
        --replace-fail '@dialogCss@' "$out/share/polkit-gnome/permission-dialog.css"
    '';
  postInstall =
    (old.postInstall or "")
    + ''
      install -Dm644 ${./permission-dialog.css} $out/share/polkit-gnome/permission-dialog.css
    '';
})
