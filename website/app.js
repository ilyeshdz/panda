const menuToggle = document.getElementById('menuToggle');
const navLinks = document.getElementById('navLinks');
if (menuToggle && navLinks) {
  menuToggle.addEventListener('click', () => {
    const isOpen = navLinks.classList.toggle('open');
    menuToggle.setAttribute('aria-expanded', String(isOpen));
  });
  navLinks.querySelectorAll('a').forEach((link) => {
    link.addEventListener('click', () => {
      navLinks.classList.remove('open');
      menuToggle.setAttribute('aria-expanded', 'false');
    });
  });
}

// Hydrate direct .dmg download links from GitHub Releases
fetch('https://api.github.com/repos/ilyeshdz/panda/releases?per_page=10')
  .then((res) => (res.ok ? res.json() : []))
  .then((releases) => {
    if (!Array.isArray(releases) || releases.length === 0) return;

    const stable = releases.find((r) => !r.prerelease);
    const canary = releases.find((r) => r.prerelease);

    if (stable) {
      const dmg = (stable.assets || []).find(
        (a) => a.name.endsWith('.dmg') && !a.name.includes('canary'),
      );
      if (dmg) {
        document.querySelectorAll('[data-download="stable"]').forEach((el) => {
          el.href = dmg.browser_download_url;
          el.setAttribute('download', dmg.name);
        });
      }
      document.querySelectorAll('[data-version="stable"]').forEach((el) => {
        el.textContent = stable.tag_name;
      });
    }

    if (canary) {
      const dmg = (canary.assets || []).find((a) => a.name.endsWith('.dmg'));
      if (dmg) {
        document.querySelectorAll('[data-download="canary"]').forEach((el) => {
          el.href = dmg.browser_download_url;
          el.setAttribute('download', dmg.name);
        });
      }
      document.querySelectorAll('[data-version="canary"]').forEach((el) => {
        el.textContent = canary.tag_name;
      });
    }
  })
  .catch(() => {});
