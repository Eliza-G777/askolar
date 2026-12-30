// The two files Apple and Google read before they let a web link open the Supademy app. They answer 404 until the owner sets the signing
// details in Netlify (ANDROID_CERT_SHA256, APPLE_TEAM_ID; see docs/app-links.md), because a made-up value would look real and not be.
import { appleLinks, assetLinks } from '../lib/phone-app.mjs';

export default async (req) => {
  const body = new URL(req.url).pathname.endsWith('/assetlinks.json') ? assetLinks(process.env.ANDROID_CERT_SHA256) : appleLinks(process.env.APPLE_TEAM_ID);
  return new Response(JSON.stringify(body || { error: 'Not set up yet' }), {
    status: body ? 200 : 404,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': body ? 'public, max-age=3600' : 'no-store' },
  });
};

export const config = { path: ['/.well-known/assetlinks.json', '/.well-known/apple-app-site-association'] };
