window.addEventListener('DOMContentLoaded', function () {
  const input = document.getElementById('search');
  const noResults = document.getElementById('no-results');
  const collapseBtn = document.getElementById('collapse-btn');

  input.focus();

  collapseBtn.addEventListener('click', function () {
    document.querySelectorAll('details.folder-section').forEach(function (d) {
      d.open = false;
    });
  });

  input.addEventListener('input', function () {
    const query = this.value.toLowerCase().trim();
    let anyVisible = false;

    if (query) {
      document.querySelectorAll('details.folder-section').forEach(function (d) {
        d.open = true;
      });
    }

    document.querySelectorAll('.folder-section, .root-section').forEach(function (section) {
      let sectionVisible = false;
      section.querySelectorAll('.card').forEach(function (card) {
        const name = card.querySelector('.card-name').textContent.toLowerCase();
        const url = card.querySelector('.card-url').textContent.toLowerCase();
        const match = !query || name.includes(query) || url.includes(query);
        card.style.display = match ? '' : 'none';
        if (match) { sectionVisible = true; anyVisible = true; }
      });
      section.style.display = sectionVisible ? '' : 'none';
    });

    noResults.style.display = anyVisible || !query ? 'none' : 'block';
  });

  input.addEventListener('keydown', function (e) {
    if (e.key === 'Enter') {
      const val = this.value.trim();
      if (input.hasAttribute('data-chatgpt-shortcut') && /^:p(?:\s|$)/i.test(val)) {
        location.href = 'https://chatgpt.com/?temporary-chat=true&q=' + encodeURIComponent(val.slice(2).trim());
        return;
      }
      const isUrl = /^https?:\/\//i.test(val) || /^[a-zA-Z0-9-]+(\.[a-zA-Z]{2,})(\/.*)?$/.test(val);
      if (isUrl) {
        location.href = /^https?:\/\//i.test(val) ? val : 'https://' + val;
      } else {
        const first = document.querySelector('.card:not([style*="none"])');
        if (first) {
          location.href = first.href;
        } else {
          const q = encodeURIComponent(val);
          if (q) location.href = 'https://duckduckgo.com/?q=' + q;
        }
      }
    }
    if (e.key === 'Escape') {
      this.value = '';
      this.dispatchEvent(new Event('input'));
    }
  });
});
