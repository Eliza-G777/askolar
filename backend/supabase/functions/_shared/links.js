/** A link may travel in a push or a chat message only if it is one of the website's own pages ("#assignment-3", "#my/family"). Anything else is dropped. */
export const LINK_RE = /^#[A-Za-z0-9/_.-]{1,200}$/;
export const safeLink = link => (typeof link === 'string' && LINK_RE.test(link) ? link : '');
