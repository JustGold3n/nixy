{
  inputs,
  callPackage,
}:
callPackage "${inputs.strata}/package.nix" {
  # Keep RAR browsing available alongside the other archive formats.
  rarSupport = true;
  buildCommit = inputs.strata.shortRev or null;
}
