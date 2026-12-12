import assert from 'node:assert/strict';
import { test } from 'node:test';
import { handler } from '../src/lambda.js';

const get = rawPath => handler({ rawPath, requestContext: { http: { method: 'GET' } } });

test('is healthy', async () => {
  const response = await get('/healthz');
  assert.equal(response.statusCode, 200);
  assert.deepEqual(JSON.parse(response.body), { status: 'ok' });
});

test('answers 404 to unknown addresses', async () => {
  assert.equal((await get('/nothing')).statusCode, 404);
});
