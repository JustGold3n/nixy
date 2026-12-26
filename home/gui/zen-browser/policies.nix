{
  lib,
  startpage,
}: {
  AutofillAddressEnabled = false;
  AutofillCreditCardEnabled = false;
  DisableFeedbackCommands = true;
  DisableFirefoxAccounts = false;
  DisableFirefoxStudies = true;
  DisablePocket = true;
  DisableTelemetry = true;
  DontCheckDefaultBrowser = true;
  NoDefaultBookmarks = lib.mkForce true;
  OfferToSaveLogins = false;
  PasswordManagerEnabled = false;

  EnableTrackingProtection = {
    Value = true;
    Locked = true;
    Cryptomining = true;
    Fingerprinting = true;
  };

  Homepage = {
    URL = startpage;
    StartPage = "previous-session";
  };

  DNSOverHTTPS = {
    Enabled = true;
    ProviderURL = "https://dns.quad9.net/dns-query";
    Locked = true;
  };

  Permissions = {
    Location.BlockNewRequests = true;
    Notifications.BlockNewRequests = true;
  };
}
