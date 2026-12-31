// Static Maven repository front-end for the `conic-lwjgl-natives` R2 bucket.
// Serves immutable Maven artifacts (`org/...`) with long-lived CDN caching and
// `natives-index.json` with short caching so `api-server` picks up new builds.

export default {
  async fetch(request, env) {
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('Method Not Allowed', {
        status: 405,
        headers: { Allow: 'GET, HEAD' },
      });
    }

    const url = new URL(request.url);
    const key = decodeURIComponent(url.pathname.replace(/^\/+/, ''));
    if (!key || key.endsWith('/')) {
      return new Response('Conic Maven Repository (https://maven.conicmc.app/)\n', {
        status: 200,
        headers: {
          'Content-Type': 'text/plain; charset=utf-8',
          'Cache-Control': 'public, max-age=300',
        },
      });
    }

    const object =
      request.method === 'HEAD'
        ? await env.REPO.head(key)
        : await env.REPO.get(key, {
            onlyIf: request.headers,
          });

    if (!object) {
      return new Response('Not Found', { status: 404 });
    }

    const headers = new Headers();
    object.writeHttpMetadata(headers);
    headers.set('ETag', object.httpEtag);
    headers.set('Access-Control-Allow-Origin', '*');
    headers.set(
      'Cache-Control',
      key === 'natives-index.json' || key.endsWith('maven-metadata.xml')
        ? 'public, max-age=300'
        : 'public, max-age=31536000, immutable',
    );

    if (request.method === 'HEAD') {
      headers.set('Content-Length', String(object.size));
      return new Response(null, { status: 200, headers });
    }

    if (!('body' in object) || !object.body) {
      return new Response(null, { status: 304, headers });
    }

    return new Response(object.body, { status: 200, headers });
  },
};
