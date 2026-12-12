import { server } from './server.js';

const port = Number(process.env.PORT ?? 8080);
server.listen(port, () => console.log(`Listening on ${port}`));

// Kubernetes sends SIGTERM and waits for running requests to finish.
process.on('SIGTERM', () => server.close(() => process.exit(0)));
