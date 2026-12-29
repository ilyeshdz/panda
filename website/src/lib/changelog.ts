import fs from 'node:fs';
import path from 'node:path';
import { env } from 'node:process';

export interface ChangelogSection {
  category: string;
  items: string[];
}

export interface ChangelogRelease {
  version: string;
  date: string | null;
  channel: 'stable' | 'canary' | 'unreleased';
  sections: ChangelogSection[];
  downloadUrl?: string;
  releaseUrl?: string;
  source: 'github' | 'local';
}

/**
 * Parses the repository root CHANGELOG.md (Keep a Changelog format)
 * automatically at build time.
 */
function parseChangelogText(raw: string): ChangelogRelease[] {
  const lines = raw.split(/\r?\n/);

  const releases: ChangelogRelease[] = [];
  let current: ChangelogRelease | null = null;
  let currentSection: ChangelogSection | null = null;

  for (const line of lines) {
    const versionMatch = line.match(/^## \[([^\]]+)\](?:\s*-\s*(\d{4}-\d{2}-\d{2}))?/);
    if (versionMatch) {
      if (current && current.sections.length > 0) {
        releases.push(current);
      }
      const version = versionMatch[1].trim();
      const date = versionMatch[2] ?? null;
      const isUnreleased = version.toLowerCase() === 'unreleased';
      const isCanary = version.toLowerCase().includes('canary');
      current = {
        version,
        date,
        channel: isUnreleased ? 'unreleased' : isCanary ? 'canary' : 'stable',
        sections: [],
        source: 'local',
        downloadUrl: isUnreleased
          ? undefined
          : isCanary
            ? `https://github.com/ilyeshdz/panda/releases/download/v${version}/panda-canary-${version}-macOS.dmg`
            : `https://github.com/ilyeshdz/panda/releases/download/v${version}/panda-${version}-macOS.dmg`,
      };
      currentSection = null;
      continue;
    }

    if (!current) continue;

    const sectionMatch = line.match(/^### (.+)/);
    if (sectionMatch) {
      currentSection = {
        category: sectionMatch[1].trim(),
        items: [],
      };
      current.sections.push(currentSection);
      continue;
    }

    const itemMatch = line.match(/^- (.+)/);
    if (itemMatch && currentSection) {
      currentSection.items.push(itemMatch[1].trim());
    }
  }

  if (current && current.sections.length > 0) {
    releases.push(current);
  }

  return releases;
}

/** Local changelog fallback for offline builds and repositories without a published release. */
export function parseChangelog(): ChangelogRelease[] {
  const changelogPath = path.resolve(process.cwd(), '..', 'CHANGELOG.md');
  if (!fs.existsSync(changelogPath)) return [];
  return parseChangelogText(fs.readFileSync(changelogPath, 'utf-8'));
}

interface GitHubRelease {
  tag_name?: string;
  name?: string;
  body?: string | null;
  draft?: boolean;
  prerelease?: boolean;
  published_at?: string | null;
  html_url?: string;
  assets?: Array<{ name: string; browser_download_url: string }>;
}

/**
 * GitHub Releases are the published source of truth. Static builds fetch this
 * list, while the checked-in changelog keeps local/offline previews useful.
 */
let releaseFeed: Promise<ChangelogRelease[]> | undefined;

export function getReleases(): Promise<ChangelogRelease[]> {
  releaseFeed ??= loadGitHubReleases();
  return releaseFeed;
}

async function loadGitHubReleases(): Promise<ChangelogRelease[]> {
  try {
    const response = await fetch(
      'https://api.github.com/repos/ilyeshdz/panda/releases?per_page=100',
      {
        headers: {
          Accept: 'application/vnd.github+json',
          ...(env.GITHUB_TOKEN
            ? { Authorization: `Bearer ${env.GITHUB_TOKEN}` }
            : {}),
        },
        signal: AbortSignal.timeout(8_000),
      },
    );
    if (!response.ok) throw new Error(`GitHub Releases returned ${response.status}`);

    const published = (await response.json()) as GitHubRelease[];
    const releases = published
      .filter((release) => !release.draft && release.tag_name)
      .map((release): ChangelogRelease => {
        const version = release.tag_name!.replace(/^v/i, '');
        const sections = parseChangelogText(release.body ?? '')[0]?.sections ?? [];
        const dmg = release.assets?.find((asset) => asset.name.endsWith('.dmg'));
        return {
          version,
          date: release.published_at?.slice(0, 10) ?? null,
          channel: release.prerelease || version.includes('canary') ? 'canary' : 'stable',
          sections,
          downloadUrl: dmg?.browser_download_url,
          releaseUrl: release.html_url,
          source: 'github',
        };
      })

    return releases.length > 0 ? releases : parseChangelog();
  } catch (error) {
    console.warn('Could not load GitHub Releases; using the checked-in changelog.', error);
    return parseChangelog();
  }
}

/**
 * Converts tiny inline markdown (**bold**, `code`, [label](url)) to safe HTML.
 */
export function renderInlineMarkdown(input: string): string {
  const escaped = input
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
  return escaped
    .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    .replace(/`([^`]+)`/g, '<code>$1</code>')
    .replace(
      /\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g,
      '<a href="$2" target="_blank" rel="noreferrer">$1</a>',
    );
}
