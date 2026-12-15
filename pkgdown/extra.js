// pkgdown rewrites inline script tags on the shared 404 page to src=".../NA".
document.addEventListener('DOMContentLoaded', () => {
  const dev = /\/dev(?:\/|$)/.test(location.pathname);
  const links = document.querySelectorAll('.pm-switch a');
  links[dev ? 1 : 0]?.setAttribute('aria-current', 'true');
});

// Keep the static links usable when either public status service is unavailable.
document.addEventListener('DOMContentLoaded', () => {
  if (!document.querySelector('.pm-package')) return;
  async function update(id, url, label) {
    try {
      const response = await fetch(url, { credentials: 'omit', referrerPolicy: 'no-referrer' });
      if (!response.ok) return;
      const value = label(await response.json());
      if (value) document.getElementById(id).textContent = value;
    } catch {
      // Offline, blocked or invalid response. Leave the link unchanged.
    }
  }

  update('pm-version', 'https://data-wise.r-universe.dev/api/packages/probmed?fields=Version',
    ({ Version }) => /^\d+(?:[.-]\d+)+$/.test(Version) ? Version : null);
  update('pm-build',
    'https://api.github.com/repos/Data-Wise/probmed/actions/workflows/pkgdown.yaml/runs?branch=main&per_page=1',
    data => {
      const run = data.workflow_runs?.[0];
      if (run?.head_branch !== 'main') return;
      if (run.status === 'in_progress') return 'Building';
      if (run.status === 'queued') return 'Queued';
      if (run.status !== 'completed') return;
      if (run.conclusion === 'success') return 'Passing';
      if (run.conclusion === 'failure') return 'Failed';
    });
});
