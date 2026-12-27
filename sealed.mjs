// How a project that is not public reaches this machine, and how the finished app leaves it.
//   key          makes a key pair that exists only on this machine and shows its public half in the branch key-<app>-<system>
//   open <to>    waits for the project in the branch sealed-<app>-<system>, which only the private half can open
//   done <from>, pictures <from>   puts the finished files into the branch done-… or pictures-…
import { execFileSync } from "node:child_process"; import { constants, createDecipheriv, createHash, generateKeyPairSync, privateDecrypt } from "node:crypto"; import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
const [what, place] = process.argv.slice(2), { APP, SYSTEM, GH_TOKEN, GITHUB_REPOSITORY, GITHUB_RUN_ID } = process.env, tag = `${APP}-${SYSTEM}`, remote = `https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git`, mine = "/tmp/key";
const git = (dir, ...a) => execFileSync("git", ["-C", dir, ...a], { maxBuffer: 1 << 28, stdio: ["ignore", "pipe", "pipe"] });
const push = (branch, from) => { const d = "/tmp/push-" + branch; rmSync(d, { recursive: true, force: true }); cpSync(from, d, { recursive: true }); git(d, "init", "-q", "-b", branch); git(d, "add", "-A"); git(d, "-c", "user.name=github-actions[bot]", "-c", "user.email=41898282+github-actions[bot]@users.noreply.github.com", "commit", "-qm", `Run ${GITHUB_RUN_ID}`); git(d, "push", "-qf", remote, branch); console.log("pushed", branch); };
if (what === "key") {
  const k = generateKeyPairSync("rsa", { modulusLength: 3072, publicKeyEncoding: { type: "spki", format: "pem" }, privateKeyEncoding: { type: "pkcs8", format: "pem" } });
  mkdirSync(mine + "/public", { recursive: true, mode: 0o700 }); writeFileSync(mine + "/private.pem", k.privateKey, { mode: 0o600 }); writeFileSync(mine + "/public/key.pem", k.publicKey); push("key-" + tag, mine + "/public");
} else if (what === "open") {
  const me = createHash("sha256").update(readFileSync(mine + "/public/key.pem")).digest("hex"), d = "/tmp/fetch"; mkdirSync(d, { recursive: true }); git(d, "init", "-q"); let b;
  for (let i = 0; i < 240 && !b; i++) { try { git(d, "fetch", "-q", "--depth", "1", remote, "sealed-" + tag); if (git(d, "show", "FETCH_HEAD:for.txt").toString().trim() === me) b = git(d, "show", "FETCH_HEAD:project.bin"); } catch {} if (!b) await new Promise((r) => setTimeout(r, 5000)); }
  if (!b) throw new Error("no project came");
  const n = b.readUInt16BE(0), key = privateDecrypt({ key: readFileSync(mine + "/private.pem"), padding: constants.RSA_PKCS1_OAEP_PADDING, oaepHash: "sha256" }, b.subarray(2, 2 + n)), c = createDecipheriv("aes-256-gcm", key, b.subarray(2 + n, 14 + n)); c.setAuthTag(b.subarray(14 + n, 30 + n));
  writeFileSync("/tmp/project.tgz", Buffer.concat([c.update(b.subarray(30 + n)), c.final()])); mkdirSync(place, { recursive: true }); execFileSync("tar", ["-xzf", "/tmp/project.tgz", "-C", place]); rmSync("/tmp/project.tgz"); rmSync(mine, { recursive: true }); console.log("the project is here");
} else push(what + "-" + tag, place);
