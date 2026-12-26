// server.mjs <folder> <port>: serves the Safari version with a probe that reports what the page is doing. A file called /tmp/server-down takes the "internet" away.
import { createServer } from "node:http"; import { readFileSync, writeFileSync, appendFileSync, existsSync } from "node:fs"; import { join, extname, resolve } from "node:path";
const root = resolve(process.argv[2]), types = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".png": "image/png", ".webmanifest": "application/manifest+json" }, probe = readFileSync(new URL("probe.js", import.meta.url), "utf8");
createServer((q, a) => {
  if (existsSync("/tmp/server-down")) { q.socket.destroy(); return; }
  let p = new URL(q.url, "http://x").pathname;
  if (p === "/report") { let b = ""; q.on("data", (d) => b += d); q.on("end", () => { writeFileSync("/tmp/report.json", b); appendFileSync("/tmp/reports.jsonl", b + "\n"); a.writeHead(204).end(); }); return; }
  if (!p.startsWith("/apps/living-blob/")) { a.writeHead(404).end(); return; }
  p = p.slice(17); if (p.endsWith("/")) p += "index.html";
  try { let b = readFileSync(join(root, p)); if (p === "/index.html") b = b.toString().replace(/<head>/, `<head><script data-web>${probe}</script>`); a.writeHead(200, { "content-type": types[extname(p)] || "application/octet-stream" }).end(b); } catch { a.writeHead(404).end(); }
}).listen(+process.argv[3], () => console.log("serving"));
