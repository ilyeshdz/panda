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

const channelData = {
  stable: {
    id: 'dev.panda.app',
    ver: 'v0.1.0',
    desc: 'Everyday builds for macOS. Separate storage from canary.',
    cta: 'Download Stable',
    url: 'https://github.com/ilyeshdz/panda/releases',
  },
  canary: {
    id: 'dev.panda.app.canary',
    ver: 'v0.1.1-canary.1',
    desc: 'Preview builds with experimental toggles inside Settings.',
    cta: 'Download Canary',
    url: 'https://github.com/ilyeshdz/panda/releases',
  },
};

document.querySelectorAll('.tab[data-channel]').forEach((tab) => {
  tab.addEventListener('click', () => {
    const data = channelData[tab.getAttribute('data-channel')];
    if (!data) return;

    document.querySelectorAll('.tab[data-channel]').forEach((t) => {
      const active = t === tab;
      t.classList.toggle('active', active);
      t.setAttribute('aria-selected', String(active));
    });

    document.getElementById('channelId').textContent = data.id;
    document.getElementById('channelVer').textContent = data.ver;
    document.getElementById('channelDesc').textContent = data.desc;
    const cta = document.getElementById('channelCta');
    cta.textContent = data.cta;
    cta.href = data.url;
  });
});

fetch('https://api.github.com/repos/ilyeshdz/panda/releases?per_page=6')
  .then((res) => (res.ok ? res.json() : []))
  .then((releases) => {
    if (!Array.isArray(releases) || releases.length === 0) return;
    const stable = releases.find((r) => !r.prerelease);
    const canary = releases.find((r) => r.prerelease);

    if (stable) {
      const dmg = (stable.assets || []).find((a) => a.name.endsWith('.dmg'));
      const href = dmg ? dmg.browser_download_url : stable.html_url;
      document.getElementById('heroDownload').href = href;
      document.getElementById('navDownload').href = href;
      channelData.stable.ver = stable.tag_name;
      channelData.stable.url = href;
      if (document.querySelector('.tab.active')?.getAttribute('data-channel') === 'stable') {
        document.getElementById('channelVer').textContent = stable.tag_name;
        document.getElementById('channelCta').href = href;
      }
    }
    if (canary) {
      const dmg = (canary.assets || []).find((a) => a.name.endsWith('.dmg'));
      channelData.canary.ver = canary.tag_name;
      channelData.canary.url = dmg ? dmg.browser_download_url : canary.html_url;
    }
  })
  .catch(() => {});
