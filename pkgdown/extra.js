// pkgdown rewrites inline script tags on the shared 404 page to src=".../NA".
document.addEventListener('DOMContentLoaded', () => {
  const dev = /\/dev(?:\/|$)/.test(location.pathname);
  const links = document.querySelectorAll('.pm-switch a');
  links[dev ? 1 : 0]?.setAttribute('aria-current', 'true');
});
