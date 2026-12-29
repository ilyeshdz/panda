export function withBase(path: string): string {
  const base = import.meta.env.BASE_URL.replace(/\/+$/, '');
  const clean = path.startsWith('/') ? path : `/${path}`;
  return `${base}${clean}`;
}

export const LINKS = {
  github: 'https://github.com/ilyeshdz/panda',
  releases: 'https://github.com/ilyeshdz/panda/releases',
  changelogFile: 'https://github.com/ilyeshdz/panda/blob/main/CHANGELOG.md',
  license: 'https://github.com/ilyeshdz/panda/blob/main/LICENSE',
  issues: 'https://github.com/ilyeshdz/panda/issues',
  downloadStable:
    'https://github.com/ilyeshdz/panda/releases/latest/download/panda-latest-macOS.dmg',
  downloadCanary:
    'https://github.com/ilyeshdz/panda/releases/latest/download/panda-canary-latest-macOS.dmg',
} as const;
