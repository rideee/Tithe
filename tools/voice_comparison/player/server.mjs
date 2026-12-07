import http from "node:http";
import { createReadStream, existsSync, statSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const playerRoot = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(playerRoot, "../../..");
const args = process.argv.slice(2);
const valueAfter = flag => {
  const index = args.indexOf(flag);
  return index >= 0 ? args[index + 1] : undefined;
};
const port = Number(valueAfter("--port") || process.env.PORT || 7100);
const host = valueAfter("--host") || "127.0.0.1";
const types = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8", ".wav": "audio/wav",
  ".ogg": "audio/ogg", ".css": "text/css; charset=utf-8",
};

const server = http.createServer((request, response) => {
  const pathname = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
  let file;
  if (pathname === "/" || pathname === "/index.html") file = path.join(playerRoot, "index.html");
  else if (pathname.startsWith("/src/")) file = path.join(playerRoot, pathname);
  else file = path.join(repoRoot, pathname);
  if (!file.startsWith(repoRoot + path.sep) || !existsSync(file) || !statSync(file).isFile()) {
    response.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    response.end("Nie znaleziono pliku");
    return;
  }
  response.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" });
  createReadStream(file).pipe(response);
});
server.listen(port, host, () => console.log(`Tithe voice comparison: http://${host}:${port}/`));
