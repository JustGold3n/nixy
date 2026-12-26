{
  lib,
  c,
  bookmarkList,
  polish ? false,
}: let
  # Align embedded assets with the surrounding HTML without changing their content.
  indent = text:
    lib.concatMapStringsSep "\n"
    (line:
      if line == ""
      then ""
      else "    ${line}")
    (lib.splitString "\n" (lib.removeSuffix "\n" text));

  stripProtocol = url: lib.removePrefix "https://" (lib.removePrefix "http://" url);
  stripDomain = url: builtins.head (lib.splitString "/" (stripProtocol url));

  mkCard = item: let
    domain = stripDomain item.url;
    initial = builtins.substring 0 1 item.name;
  in ''
    <a href="${item.url}" class="card">
      <div class="favicon-wrapper">
        <img class="favicon" src="https://icons.duckduckgo.com/ip3/${domain}.ico" alt="" aria-hidden="true" loading="lazy" onerror="this.style.display='none';this.nextElementSibling.style.display='flex'">
        <span class="favicon-fallback" style="display:none">${initial}</span>
      </div>
      <div class="card-info">
        <span class="card-name">${item.name}</span>
        <span class="card-url">${stripProtocol item.url}</span>
      </div>
    </a>'';

  mkFolderContent = items: let
    step = acc: item:
      if item ? url
      then acc // {pending = acc.pending ++ [item];}
      else {
        chunks =
          acc.chunks
          ++ lib.optional (acc.pending != []) {
            isCards = true;
            items = acc.pending;
          }
          ++ [
            {
              isCards = false;
              folder = item;
            }
          ];
        pending = [];
      };
    result =
      lib.foldl' step {
        chunks = [];
        pending = [];
      }
      items;
    chunks =
      result.chunks
      ++ lib.optional (result.pending != []) {
        isCards = true;
        items = result.pending;
      };
  in
    lib.concatMapStrings (
      chunk:
        if chunk.isCards
        then ''
          <div class="cards">
            ${lib.concatMapStrings mkCard chunk.items}
          </div>''
        else mkFolder chunk.folder
    )
    chunks;

  mkFolder = folder: let
    iconHtml =
      if folder ? icon
      then ''<span class="material-symbols-outlined folder-icon" aria-hidden="true">${folder.icon}</span>''
      else "";
  in ''
    <details class="folder-section" open>
      <summary class="folder-title">
        ${iconHtml}<span class="folder-name">${folder.name}</span>
        <svg class="chevron" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="6 9 12 15 18 9"/></svg>
      </summary>
      <div class="folder-content">
        ${mkFolderContent folder.bookmarks}
      </div>
    </details>'';

  grouped = let
    step = acc: item:
      if item ? url
      then acc // {pending = acc.pending ++ [item];}
      else {
        groups =
          acc.groups
          ++ lib.optional (acc.pending != []) {
            isRoot = true;
            items = acc.pending;
          }
          ++ [
            {
              isRoot = false;
              inherit item;
            }
          ];
        pending = [];
      };
    result =
      lib.foldl' step {
        groups = [];
        pending = [];
      }
      bookmarkList;
  in
    result.groups
    ++ lib.optional (result.pending != []) {
      isRoot = true;
      items = result.pending;
    };

  mkSection = group:
    if group.isRoot
    then ''
      <div class="root-section">
        <div class="cards">
          ${lib.concatMapStrings mkCard group.items}
        </div>
      </div>''
    else mkFolder group.item;
in ''
  <!DOCTYPE html>
  <html lang="en">
  <head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Bookmarks</title>
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20,300,0,0">
    <style>
  ${indent (import ./styles.nix {inherit c polish;})}
    </style>
  </head>
  <body>
    <div class="header">
      <h1 class="page-title">Bookmarks</h1>
      <input id="search" class="search-bar" type="text" placeholder="Search…" autocomplete="off" spellcheck="false"${lib.optionalString polish " data-chatgpt-shortcut aria-label=\"Search bookmarks, enter a URL, or use :p for temporary ChatGPT\""}>
      <button id="collapse-btn" class="collapse-btn" title="Collapse all folders" aria-label="Collapse all folders">
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
          <polyline points="4 14 10 14 10 20"/><polyline points="20 10 14 10 14 4"/><line x1="10" y1="14" x2="3" y2="21"/><line x1="21" y1="3" x2="14" y2="10"/>
        </svg>
      </button>
    </div>
    <div class="bookmarks-container">
      <p id="no-results" class="no-results"${lib.optionalString polish " role=\"status\""}>No results</p>
      ${lib.concatMapStrings mkSection grouped}
    </div>
    <script>
  ${indent (builtins.readFile ./search.js)}
    </script>
  </body>
  </html>
''
