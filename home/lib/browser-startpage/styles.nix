{
  c,
  polish ? false,
}:
''
  *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

  body {
    background-color: #${c.base00};
    color: #${c.base05};
    font-family: 'Source Sans Pro', sans-serif;
    font-size: 14px;
    min-height: 100vh;
    padding: 2.5rem 2rem;
  }

  .header {
    max-width: 1100px;
    margin: 0 auto 2rem;
    display: flex;
    align-items: center;
    gap: 1.5rem;
  }

  .page-title {
    font-size: 1.3rem;
    font-weight: 700;
    color: #${c.base0D};
    letter-spacing: -0.01em;
    flex-shrink: 0;
  }

  .search-bar {
    flex: 1;
    background-color: #${c.base01};
    border: 1px solid #${c.base02};
    border-radius: 8px;
    color: #${c.base05};
    font-family: 'Source Sans Pro', sans-serif;
    font-size: 0.9rem;
    padding: 0.5rem 0.9rem;
    outline: none;
    transition: border-color 0.15s ease;
  }

  .search-bar::placeholder { color: #${c.base03}; }
  .search-bar:focus { border-color: #${c.base0D}; }

  .collapse-btn {
    flex-shrink: 0;
    background: none;
    border: 1px solid #${c.base02};
    border-radius: 8px;
    color: #${c.base03};
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 0.47rem;
    transition: color 0.15s ease, border-color 0.15s ease;
  }

  .collapse-btn:hover {
    color: #${c.base0D};
    border-color: #${c.base0D};
  }

  .collapse-btn svg { width: 16px; height: 16px; }

  .bookmarks-container {
    max-width: 1100px;
    margin: 0 auto;
    display: flex;
    flex-direction: column;
    gap: 0.75rem;
  }

  .root-section { margin-bottom: 1rem; }

  details.folder-section { border-radius: 8px; }

  details.folder-section > summary {
    list-style: none;
    cursor: pointer;
    display: flex;
    align-items: center;
    gap: 0.5rem;
    padding: 0.45rem 0.5rem;
    border-radius: 8px;
    user-select: none;
    transition: background-color 0.12s ease;
  }

  details.folder-section > summary::-webkit-details-marker { display: none; }

  details.folder-section > summary:hover {
    background-color: #${c.base01};
    color: #${c.base0D};
  }

  details.folder-section > summary:hover .folder-name { color: #${c.base0D}; }
  details.folder-section > summary:hover .folder-icon { color: #${c.base0D}; }

  .folder-icon {
    font-size: 14px;
    line-height: 1;
    flex-shrink: 0;
    color: #${c.base04};
    user-select: none;
  }

  .folder-name {
    font-size: 0.72rem;
    font-weight: 700;
    letter-spacing: 0.12em;
    text-transform: uppercase;
    color: #${c.base03};
    flex: 1;
  }

  .chevron {
    width: 13px;
    height: 13px;
    color: #${c.base03};
    transition: transform 0.2s ease;
    flex-shrink: 0;
  }

  details[open] > summary > .chevron { transform: rotate(180deg); }

  .folder-content {
    padding: 0.4rem 0 0.5rem 0;
    display: flex;
    flex-direction: column;
    gap: 0.25rem;
  }

  .folder-content > details.folder-section > summary { padding-left: 1.2rem; }
  .folder-content > details.folder-section > .folder-content { padding-left: 1rem; }

  .cards {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
    gap: 0.4rem;
  }

  .card {
    display: flex;
    align-items: center;
    gap: 0.7rem;
    padding: 0.6rem 0.8rem;
    background-color: #${c.base01};
    border: 1px solid #${c.base02};
    border-radius: 10px;
    text-decoration: none;
    transition: background-color 0.12s ease, border-color 0.12s ease;
    overflow: hidden;
  }

  .card:hover {
    background-color: #${c.base02};
    border-color: #${c.base0D};
  }

  .favicon-wrapper { position: relative; width: 18px; height: 18px; flex-shrink: 0; }

  .favicon {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    object-fit: contain;
    border-radius: 3px;
  }

  .favicon-fallback {
    position: absolute;
    inset: 0;
    display: flex;
    align-items: center;
    justify-content: center;
    background-color: #${c.base02};
    border-radius: 4px;
    color: #${c.base04};
    font-size: 10px;
    font-weight: 700;
    text-transform: uppercase;
    user-select: none;
  }

  .card-info {
    display: flex;
    flex-direction: column;
    gap: 0.05rem;
    overflow: hidden;
    flex: 1;
  }

  .card-name {
    color: #${c.base05};
    font-size: 0.86rem;
    font-weight: 500;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
    transition: color 0.12s ease;
  }

  .card:hover .card-name { color: #${c.base0D}; }

  .card-url {
    color: #${c.base03};
    font-family: 'Maple Mono NF', monospace;
    font-size: 0.7rem;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .no-results {
    color: #${c.base03};
    font-size: 0.9rem;
    padding: 0.5rem 0.2rem;
    display: none;
  }
''
+ (
  if polish
  then ''

    :root {
      color-scheme: dark;
      scrollbar-color: #${c.base04} #${c.base00};
    }

    body { font-family: 'Rubik', sans-serif; }
    .search-bar { font-family: inherit; min-width: 0; min-height: 40px; caret-color: #${c.base0D}; }
    .collapse-btn { min-width: 40px; min-height: 40px; }
    details.folder-section > summary { min-height: 36px; }
    .cards { grid-template-columns: repeat(auto-fill, minmax(min(100%, 220px), 1fr)); }
    .card { min-width: 0; }

    .search-bar::placeholder,
    .collapse-btn,
    .folder-name,
    .chevron,
    .card-url,
    .no-results { color: #${c.base04}; }

    .search-bar::placeholder { opacity: 1; }

    :is(.search-bar, .collapse-btn, .folder-title, .card):focus-visible {
      outline: 2px solid #${c.base0D};
      outline-offset: 3px;
    }

    .card:focus-visible { background-color: #${c.base02}; }
    .card:focus-visible .card-name { color: #${c.base0D}; }
    ::selection { background-color: #${c.base0D}; color: #${c.base00}; }

    @media (max-width: 40rem) {
      body { padding: 1.5rem 1rem; }
      .header { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 1rem; }
      .search-bar { grid-column: 1 / -1; grid-row: 2; width: 100%; }
      .collapse-btn { grid-column: 2; grid-row: 1; }
    }

    @media (prefers-reduced-motion: reduce) {
      *, *::before, *::after { transition: none !important; }
    }
  ''
  else ""
)
