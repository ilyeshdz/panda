// Mobile navigation drawer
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

// Mandatory word-by-word scroll tagline reveal
const taglineEl = document.getElementById('taglineReveal');
const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

if (taglineEl) {
  const words = taglineEl.textContent.trim().split(/\s+/);
  taglineEl.innerHTML = words
    .map((word) => `<span class="word">${word}</span>`)
    .join(' ');
  const wordNodes = Array.from(taglineEl.querySelectorAll('.word'));

  if (reducedMotion) {
    wordNodes.forEach((n) => n.classList.add('lit'));
  } else {
    let ticking = false;
    const updateReveal = () => {
      const rect = taglineEl.getBoundingClientRect();
      const vh = window.innerHeight || 800;
      const start = vh * 0.88;
      const end = vh * 0.34;
      const progress = Math.max(0, Math.min(1, (start - rect.top) / (start - end)));
      const litCount = Math.round(progress * wordNodes.length);
      wordNodes.forEach((node, idx) => {
        node.classList.toggle('lit', idx < litCount);
      });
      ticking = false;
    };
    window.addEventListener(
      'scroll',
      () => {
        if (!ticking) {
          requestAnimationFrame(updateReveal);
          ticking = true;
        }
      },
      { passive: true },
    );
    updateReveal();
  }
}

// Scroll reveal observer for Bento & Steps cards
const revealItems = document.querySelectorAll('.reveal');
if (!reducedMotion && 'IntersectionObserver' in window) {
  const io = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('visible');
          io.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.04, rootMargin: '0px 0px -20px 0px' },
  );
  revealItems.forEach((el) => {
    const rect = el.getBoundingClientRect();
    if (rect.top < window.innerHeight * 1.05) {
      el.classList.add('visible');
    } else {
      io.observe(el);
    }
  });
} else {
  revealItems.forEach((el) => el.classList.add('visible'));
}

// Stable vs Canary interactive switcher
const channelData = {
  stable: {
    id: 'dev.panda.app',
    ver: 'v0.1.0',
    title: 'Recommended for everyday use.',
    desc: 'Verified builds with Auto routing, proactive web search, sandboxed Python/JavaScript, LaTeX math, isolated projects, and offline voice input.',
    cta: 'Download Stable',
    url: 'https://github.com/ilyeshdz/panda/releases',
  },
  canary: {
    id: 'dev.panda.app.canary',
    ver: 'v0.1.1-canary.1',
    title: 'Early features, isolated from your main chats.',
    desc: 'Preview upcoming capabilities and unlock the Experimental toggle panel inside Settings → Advanced without touching your Stable data.',
    cta: 'Download Canary',
    url: 'https://github.com/ilyeshdz/panda/releases',
  },
};

document.querySelectorAll('.tab[data-channel]').forEach((tab) => {
  tab.addEventListener('click', () => {
    const key = tab.getAttribute('data-channel');
    const data = channelData[key];
    if (!data) return;

    document.querySelectorAll('.tab[data-channel]').forEach((t) => {
      const active = t === tab;
      t.classList.toggle('active', active);
      t.setAttribute('aria-selected', String(active));
    });

    document.getElementById('channelId').textContent = data.id;
    document.getElementById('channelVer').textContent = data.ver;
    document.getElementById('channelTitle').textContent = data.title;
    document.getElementById('channelDesc').textContent = data.desc;
    const cta = document.getElementById('channelCta');
    cta.textContent = data.cta;
    cta.href = data.url;
  });
});

// Dynamically hydrate latest release label & DMG link from GitHub Releases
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
      document.getElementById('versionLabel').textContent =
        `panda ${stable.tag_name} for macOS · GPL 3.0`;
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
