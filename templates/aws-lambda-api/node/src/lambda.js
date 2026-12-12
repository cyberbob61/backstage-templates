const routes = {
  'GET /': () => ({ service: '${{ values.name }}' }),
  'GET /healthz': () => ({ status: 'ok' }),
};

export const handler = async event => {
  const key = `${event.requestContext.http.method} ${event.rawPath}`;
  const route = Object.hasOwn(routes, key) ? routes[key] : undefined;
  return {
    statusCode: route ? 200 : 404,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(route ? await route(event) : { error: 'not found' }),
  };
};
