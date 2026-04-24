const http = require('http');

const PORT = process.env.PORT || 3000;

const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', uptime: process.uptime() }));
    return;
  }

  res.writeHead(200, { 'Content-Type': 'text/plain' });
  res.end(`Hello from ehi-app — commit ${process.env.COMMIT_SHA || 'unknown'}\n`);
});

server.listen(PORT, () => {
  console.log(`ehi-app listening on port ${PORT}`);
});
