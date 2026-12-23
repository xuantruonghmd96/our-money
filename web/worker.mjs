export default {
  fetch(request, env) {
    const { pathname, search } = new URL(request.url);
    if (pathname !== '/api' && !pathname.startsWith('/api/')) {
      return env.ASSETS.fetch(request);
    }

    const upstream = new URL(env.API_ORIGIN);
    upstream.pathname = pathname;
    upstream.search = search;

    const apiRequest = new Request(upstream, request);
    apiRequest.headers.delete('Host');
    return fetch(apiRequest, { redirect: 'manual', cache: 'no-store' });
  },
};
