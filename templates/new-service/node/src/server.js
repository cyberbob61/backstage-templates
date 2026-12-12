import { createServer } from 'node:http';

const routes = {
  '/': () => ({ service: '${{ values.name }}' }),
  '/healthz': () => ({ status: 'ok' }),
};

export const server = createServer((req, res) => {
  const { pathname } = new URL(req.url, 'http://localhost');
  const route = Object.hasOwn(routes, pathname) ? routes[pathname] : undefined;
  res.writeHead(route ? 200 : 404, { 'content-type': 'application/json' });
  res.end(JSON.stringify(route ? route() : { error: 'not found' }));
});
