import http from "node:http";
import { createReadStream, existsSync, mkdirSync, statSync, writeFileSync } from "node:fs";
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

function saveRecording(request, response, key) {
  if (!/^shout\.collector(?:_taunt|_spin)?_\d+$/.test(key || "")) {
    response.writeHead(400, { "Content-Type": "application/json; charset=utf-8" });
    response.end(JSON.stringify({ error: "Invalid collector line key" }));
    return;
  }
  const chunks = [];
  let size = 0;
  let tooLarge = false;
  request.on("data", chunk => {
    size += chunk.length;
    if (size > 25 * 1024 * 1024) tooLarge = true;
    else chunks.push(chunk);
  });
  request.on("end", () => {
    const data = Buffer.concat(chunks);
    if (tooLarge || size < 44 || data.toString("ascii", 0, 4) !== "RIFF" || data.toString("ascii", 8, 12) !== "WAVE") {
      response.writeHead(400, { "Content-Type": "application/json; charset=utf-8" });
      response.end(JSON.stringify({ error: "Expected a WAV recording smaller than 25 MB" }));
      return;
    }
    const folder = path.join(repoRoot, "packs", "voice-comparison", "recordings");
    mkdirSync(folder, { recursive: true });
    writeFileSync(path.join(folder, `${key}.wav`), data);
    response.writeHead(200, { "Content-Type": "application/json; charset=utf-8" });
    response.end(JSON.stringify({ file: `${key}.wav`, bytes: data.length }));
  });
}

const server = http.createServer((request, response) => {
  const url = new URL(request.url, "http://localhost");
  const pathname = decodeURIComponent(url.pathname);
  if (pathname === "/api/save-recording" && request.method === "POST") {
    saveRecording(request, response, url.searchParams.get("key"));
    return;
  }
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
