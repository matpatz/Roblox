/**
 * Harvest and validate working proxies.
 *
 *   node proxy-manager.mjs --count 25
 *
 * As a library:
 *
 *   import { ProxyManager } from "./proxy-manager.mjs";
 *   const manager = new ProxyManager();
 *   await manager.ensure();
 *   const proxy = await manager.get();
 *
 * Requires Node.js 18+ (global fetch, AbortSignal.timeout, util.parseArgs).
 */

import net from "node:net";
import tls from "node:tls";
import dns from "node:dns/promises";
import fs from "node:fs";
import { pathToFileURL } from "node:url";
import { parseArgs } from "node:util";

export const VALID_SCHEMES = new Set(["http", "https", "socks4", "socks4a", "socks5", "socks5h"]);
export const SOCKS_SCHEMES = new Set(["socks4", "socks4a", "socks5", "socks5h"]);

export const PROXY_SOURCES = [
  "https://raw.githubusercontent.com/TheSpeedX/PROXY-List/master/http.txt",
  "https://raw.githubusercontent.com/TheSpeedX/PROXY-List/master/socks5.txt",
  "https://raw.githubusercontent.com/monosans/proxy-list/main/proxies/http.txt",
  "https://raw.githubusercontent.com/monosans/proxy-list/main/proxies/socks5.txt",
  "https://cdn.jsdelivr.net/gh/proxifly/free-proxy-list@main/proxies/protocols/http/data.txt",
  "https://cdn.jsdelivr.net/gh/proxifly/free-proxy-list@main/proxies/protocols/https/data.txt",
  "https://raw.githubusercontent.com/clarketm/proxy-list/master/proxy-list-raw.txt",
  "https://raw.githubusercontent.com/hookzof/socks5_list/master/proxy.txt",
  "https://raw.githubusercontent.com/mertguvencli/Proxy-List-World/main/data.txt",
  "https://raw.githubusercontent.com/jetkai/proxy-list/main/online-proxies/txt/proxies-http.txt",
  "https://raw.githubusercontent.com/roosterkid/openproxylist/main/HTTPS_RAW.txt",
  "https://raw.githubusercontent.com/mmpx12/proxy-list/master/http.txt",
  "https://raw.githubusercontent.com/zloi-user/hideip.me/main/http.txt",
  "https://www.proxy-list.download/api/v1/get?type=http",
  "https://api.proxyscrape.com/v2/?request=displayproxies&protocol=http&timeout=10000&country=all&ssl=all&anonymity=all",
  "https://cdn.jsdelivr.net/gh/proxifly/free-proxy-list@main/proxies/all/data.json",
  "https://proxylist.geonode.com/api/proxy-list?limit=500&page=1&sort_by=upTime&order=desc&protocols=http,https",
  "https://proxylist.geonode.com/api/proxy-list?limit=500&page=2&sort_by=upTime&order=desc&protocols=http,https",
  "https://proxylist.geonode.com/api/proxy-list?limit=500&page=3&sort_by=upTime&order=desc&protocols=http,https",
];

export const DEFAULT_TEST_TARGETS = [
  ["www.gstatic.com", 443],
  ["www.cloudflare.com", 443],
];

// ---------------------------------------------------------------------------
// Logging
// ---------------------------------------------------------------------------

const LEVELS = { debug: 10, info: 20, warn: 30, error: 40 };

export function createLogger(level = "warn") {
  const threshold = LEVELS[level] ?? LEVELS.warn;
  const emit = (name) => (fmt, ...args) => {
    if (LEVELS[name] < threshold) return;
    let i = 0;
    const msg = String(fmt).replace(/%[sd]/g, () => String(args[i++]));
    process.stderr.write(`${name.toUpperCase()} ${msg}\n`);
  };
  return { debug: emit("debug"), info: emit("info"), warn: emit("warn"), error: emit("error") };
}

const LOGGER = createLogger("warn");

// ---------------------------------------------------------------------------
// Parsing / normalisation
// ---------------------------------------------------------------------------

const IPV4 = String.raw`(?:\d{1,3}\.){3}\d{1,3}`;
const HOSTNAME = String.raw`(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}`;
const HOST = String.raw`(?:${IPV4}|${HOSTNAME}|\[[0-9A-Fa-f:]+\])`;

const PROXY_SOURCE = String.raw`(?:(?<scheme>[A-Za-z][A-Za-z0-9+.\-]*):\/\/)?(?:(?<user>[^:@/\s]+):(?<password>[^@/\s]*)@)?(?<host>${HOST}):(?<port>\d{1,5})`;
const PROXY_SCAN_RE = () => new RegExp(PROXY_SOURCE, "g");
const PROXY_FULL_RE = new RegExp(`^${PROXY_SOURCE}$`);
const HOSTNAME_RE = new RegExp(`^${HOSTNAME}$`);
const CANONICAL_RE = /^([a-z0-9]+):\/\/(?:([^:@/]*):([^@/]*)@)?(\[[^\]]+\]|[^:/]+):(\d+)$/;

function quote(value) {
  return encodeURIComponent(value).replace(
    /[!'()*]/g,
    (c) => "%" + c.charCodeAt(0).toString(16).toUpperCase(),
  );
}

function isValidHost(host) {
  if (!host || host.length > 253) return false;
  if (net.isIP(host)) return true;
  return HOSTNAME_RE.test(host);
}

function ipv4ToInt(ip) {
  return ip.split(".").reduce((acc, part) => (acc * 256 + Number(part)) >>> 0, 0) >>> 0;
}

const NON_GLOBAL_V4 = [
  ["0.0.0.0", 8], ["10.0.0.0", 8], ["100.64.0.0", 10], ["127.0.0.0", 8],
  ["169.254.0.0", 16], ["172.16.0.0", 12], ["192.0.0.0", 24], ["192.0.2.0", 24],
  ["192.88.99.0", 24], ["192.168.0.0", 16], ["198.18.0.0", 15], ["198.51.100.0", 24],
  ["203.0.113.0", 24], ["224.0.0.0", 4], ["240.0.0.0", 4],
].map(([base, bits]) => [ipv4ToInt(base), bits === 0 ? 0 : (~0 << (32 - bits)) >>> 0]);

function isNonGlobalV4(ip) {
  const value = ipv4ToInt(ip);
  return NON_GLOBAL_V4.some(([base, mask]) => ((value & mask) >>> 0) === base);
}

function isNonGlobalV6(ip) {
  const lower = ip.toLowerCase();
  const mapped = lower.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/);
  if (mapped) return isNonGlobalV4(mapped[1]);
  if (lower === "::" || lower === "::1") return true;
  const first = parseInt(lower.split(":")[0] || "0", 16);
  if ((first & 0xfe00) === 0xfc00) return true; // fc00::/7
  if ((first & 0xffc0) === 0xfe80) return true; // fe80::/10
  if ((first & 0xff00) === 0xff00) return true; // ff00::/8
  if (lower.startsWith("2001:db8:") || lower.startsWith("2001:0db8:")) return true;
  return false;
}

function isPrivateHost(host) {
  const kind = net.isIP(host);
  if (kind === 4) return isNonGlobalV4(host);
  if (kind === 6) return isNonGlobalV6(host);
  return ["localhost", "localhost.localdomain"].includes(host.toLowerCase());
}

/** Split a canonical proxy URL into its parts (URL() drops default ports, so parse by hand). */
function parseCanonical(proxy) {
  const m = CANONICAL_RE.exec(proxy);
  if (!m) return null;
  let host = m[4];
  if (host.startsWith("[")) host = host.slice(1, -1);
  const safeDecode = (s) => {
    try { return decodeURIComponent(s); } catch { return s; }
  };
  return {
    scheme: m[1],
    username: m[2] !== undefined ? safeDecode(m[2]) : null,
    password: m[3] !== undefined ? safeDecode(m[3]) : "",
    host,
    port: Number(m[5]),
  };
}

export function normalizeProxy(raw, defaultScheme = "http") {
  if (typeof raw !== "string") return null;
  const match = PROXY_FULL_RE.exec(raw.trim());
  if (!match) return null;
  const g = match.groups;

  const scheme = (g.scheme || defaultScheme).toLowerCase();
  if (!VALID_SCHEMES.has(scheme)) return null;

  let host = g.host;
  if (host.startsWith("[")) host = host.slice(1, -1);
  if (!isValidHost(host)) return null;

  const port = Number(g.port);
  if (!(port > 0 && port < 65536)) return null;

  const hostPart = host.includes(":") ? `[${host}]` : host;
  const credentials =
    g.user === undefined ? "" : `${quote(g.user)}:${quote(g.password || "")}@`;
  return `${scheme}://${credentials}${hostPart}:${port}`;
}

function* jsonEntries(data) {
  if (Array.isArray(data)) {
    for (const item of data) yield* jsonEntries(item);
  } else if (data && typeof data === "object") {
    for (const key of ["data", "proxies", "results", "items"]) {
      const nested = data[key];
      if (nested && typeof nested === "object") {
        yield* jsonEntries(nested);
        return;
      }
    }
    if (("ip" in data || "host" in data) && "port" in data) yield data;
  }
}

function entryToProxy(entry, defaultScheme) {
  const host = entry.ip || entry.host || entry.hostname;
  const port = entry.port;
  if (!host || port === undefined || port === null) return null;

  let scheme = defaultScheme;
  let protocols = entry.protocols || entry.protocol || entry.type;
  if (typeof protocols === "string") protocols = [protocols];
  if (Array.isArray(protocols)) {
    for (const candidate of protocols) {
      const c = String(candidate).toLowerCase();
      if (VALID_SCHEMES.has(c)) {
        scheme = c;
        break;
      }
    }
  }

  let raw = `${host}:${port}`;
  const user = entry.username || entry.user;
  if (user) raw = `${user}:${entry.password || ""}@${raw}`;
  return normalizeProxy(raw, scheme);
}

function entryScore(entry) {
  for (const key of ["upTime", "up_time", "uptime"]) {
    const value = entry[key];
    if (typeof value === "number" && Number.isFinite(value)) return value;
    if (typeof value === "string") {
      const n = Number(value);
      if (value.trim() !== "" && Number.isFinite(n)) return n;
    }
  }
  return 0;
}

/** Returns an array of [proxy, score] pairs. */
export function extractScored(text, defaultScheme = "http", { allowPrivate = false } = {}) {
  if (typeof text !== "string" || !text.trim()) return [];

  const found = new Map();
  const remember = (proxy, score = 0) => {
    if (proxy === null) return;
    const parsed = parseCanonical(proxy);
    if (!allowPrivate && parsed && isPrivateHost(parsed.host)) return;
    if (found.has(proxy)) {
      if (score > found.get(proxy)) found.set(proxy, score);
      return;
    }
    found.set(proxy, score);
  };

  const stripped = text.trimStart();
  if (stripped[0] === "[" || stripped[0] === "{") {
    let data = null;
    try {
      data = JSON.parse(stripped);
    } catch {
      data = null;
    }
    if (data !== null) {
      for (const entry of jsonEntries(data)) {
        remember(entryToProxy(entry, defaultScheme), entryScore(entry));
      }
      if (found.size) return [...found.entries()];
    }
  }

  for (const match of text.matchAll(PROXY_SCAN_RE())) {
    const scheme = match.groups.scheme || defaultScheme;
    remember(normalizeProxy(match[0], scheme));
  }
  return [...found.entries()];
}

export function extractProxies(text, defaultScheme = "http", { allowPrivate = false } = {}) {
  return extractScored(text, defaultScheme, { allowPrivate }).map(([proxy]) => proxy);
}

// ---------------------------------------------------------------------------
// Low-level validation helpers
// ---------------------------------------------------------------------------

class Deadline {
  constructor(timeoutSeconds) {
    this.end = performance.now() + timeoutSeconds * 1000;
  }
  /** Milliseconds left; throws once exceeded. */
  remaining() {
    const left = this.end - performance.now();
    if (left <= 0) throw new Error("validation deadline exceeded");
    return left;
  }
}

const noop = () => {};

function connect(host, port, deadline, sockets) {
  return new Promise((resolve, reject) => {
    const sock = net.connect({ host, port });
    sockets.add(sock);
    sock.on("error", noop);
    let timer;
    try {
      timer = setTimeout(() => {
        sock.destroy();
        reject(new Error("connect timeout"));
      }, deadline.remaining());
    } catch (err) {
      sock.destroy();
      reject(err);
      return;
    }
    sock.once("connect", () => {
      clearTimeout(timer);
      resolve(sock);
    });
    sock.once("error", (err) => {
      clearTimeout(timer);
      reject(err);
    });
  });
}

/** Buffered, deadline-aware reader on top of a socket. */
class Conn {
  constructor(sock, deadline) {
    this.sock = sock;
    this.deadline = deadline;
    this.buf = Buffer.alloc(0);
    this.ended = false;
    this.err = null;
    this.waiter = null;

    this._onData = (chunk) => {
      this.buf = Buffer.concat([this.buf, chunk]);
      this._notify();
    };
    this._onEnd = () => {
      this.ended = true;
      this._notify();
    };
    this._onError = (err) => {
      this.err = err;
      this._notify();
    };
    sock.on("data", this._onData);
    sock.on("end", this._onEnd);
    sock.on("close", this._onEnd);
    sock.on("error", this._onError);
  }

  _notify() {
    if (this.waiter) this.waiter();
  }

  /** Resolves true when something happened, false when the stream is finished. */
  _wait() {
    return new Promise((resolve, reject) => {
      if (this.err) return reject(this.err);
      if (this.ended) return resolve(false);
      let timer;
      try {
        timer = setTimeout(() => {
          this.waiter = null;
          reject(new Error("read timeout"));
        }, this.deadline.remaining());
      } catch (err) {
        return reject(err);
      }
      this.waiter = () => {
        clearTimeout(timer);
        this.waiter = null;
        if (this.err) reject(this.err);
        else resolve(true);
      };
    });
  }

  write(data) {
    this.sock.write(data);
  }

  async readExact(size) {
    while (this.buf.length < size) {
      if (this.err) throw this.err;
      if (!(await this._wait())) break;
    }
    const out = this.buf.subarray(0, size);
    this.buf = this.buf.subarray(out.length);
    return out;
  }

  async readUntil(marker, limit) {
    const needle = Buffer.from(marker);
    while (!this.buf.includes(needle) && this.buf.length < limit) {
      if (this.err) throw this.err;
      if (!(await this._wait())) break;
    }
    const out = this.buf;
    this.buf = Buffer.alloc(0);
    return out;
  }

  /** Stop listening so the socket can be handed to TLS. */
  release() {
    this.sock.removeListener("data", this._onData);
    this.sock.removeListener("end", this._onEnd);
    this.sock.removeListener("close", this._onEnd);
    this.sock.removeListener("error", this._onError);
  }
}

function upgradeToTls(raw, serverName, deadline, sockets) {
  return new Promise((resolve, reject) => {
    const secure = tls.connect({ socket: raw, servername: serverName });
    sockets.add(secure);
    secure.on("error", noop);
    let timer;
    try {
      timer = setTimeout(() => {
        secure.destroy();
        reject(new Error("tls timeout"));
      }, deadline.remaining());
    } catch (err) {
      secure.destroy();
      reject(err);
      return;
    }
    secure.once("secureConnect", () => {
      clearTimeout(timer);
      resolve(secure);
    });
    secure.once("error", (err) => {
      clearTimeout(timer);
      reject(err);
    });
  });
}

async function tlsProbe(conn, targetHost, deadline, sockets) {
  conn.release();
  const secure = await upgradeToTls(conn.sock, targetHost, deadline, sockets);
  const reader = new Conn(secure, deadline);
  reader.write(`GET / HTTP/1.1\r\nHost: ${targetHost}\r\nConnection: close\r\n\r\n`);
  const head = await reader.readUntil("\r\n", 64);
  return head.subarray(0, 5).toString("latin1").startsWith("HTTP/");
}

async function httpProxyCheck({ host, port, user, password, target, deadline, sockets }) {
  const sock = await connect(host, port, deadline, sockets);
  const conn = new Conn(sock, deadline);
  const [targetHost, targetPort] = target;
  const lines = [
    `CONNECT ${targetHost}:${targetPort} HTTP/1.1`,
    `Host: ${targetHost}:${targetPort}`,
    "Proxy-Connection: keep-alive",
  ];
  if (user) {
    const token = Buffer.from(`${user}:${password}`).toString("base64");
    lines.push(`Proxy-Authorization: Basic ${token}`);
  }
  conn.write(lines.join("\r\n") + "\r\n\r\n");

  const header = await conn.readUntil("\r\n\r\n", 65536);
  const statusLine = header.toString("latin1").split("\r\n", 1)[0].split(/\s+/);
  if (statusLine.length < 2 || statusLine[1] !== "200") return false;

  return tlsProbe(conn, targetHost, deadline, sockets);
}

async function socks5Check({ host, port, target, deadline, sockets }) {
  const sock = await connect(host, port, deadline, sockets);
  const conn = new Conn(sock, deadline);

  conn.write(Buffer.from([0x05, 0x01, 0x00]));
  const greeting = await conn.readExact(2);
  if (greeting.length !== 2 || greeting[0] !== 0x05 || greeting[1] !== 0x00) return false;

  const [targetHost, targetPort] = target;
  const name = Buffer.from(targetHost);
  const portBuf = Buffer.alloc(2);
  portBuf.writeUInt16BE(targetPort);
  conn.write(Buffer.concat([Buffer.from([0x05, 0x01, 0x00, 0x03, name.length]), name, portBuf]));

  const head = await conn.readExact(4);
  if (head.length !== 4 || head[1] !== 0x00) return false;
  const atyp = head[3];
  if (atyp === 0x01) await conn.readExact(6);
  else if (atyp === 0x04) await conn.readExact(18);
  else if (atyp === 0x03) {
    const length = await conn.readExact(1);
    if (length.length) await conn.readExact(length[0] + 2);
  }

  return tlsProbe(conn, targetHost, deadline, sockets);
}

async function socks4Check({ host, port, target, deadline, sockets }) {
  let targetIp;
  try {
    targetIp = net.isIPv4(target[0])
      ? target[0]
      : (await dns.lookup(target[0], { family: 4 })).address;
  } catch {
    return false;
  }

  const sock = await connect(host, port, deadline, sockets);
  const conn = new Conn(sock, deadline);

  const portBuf = Buffer.alloc(2);
  portBuf.writeUInt16BE(target[1]);
  const ipBuf = Buffer.from(targetIp.split(".").map(Number));
  conn.write(Buffer.concat([Buffer.from([0x04, 0x01]), portBuf, ipBuf, Buffer.from([0x00])]));

  const reply = await conn.readExact(8);
  if (reply.length !== 8 || reply[1] !== 0x5a) return false;

  return tlsProbe(conn, target[0], deadline, sockets);
}

/**
 * Check that a proxy can tunnel a TLS connection to `target`.
 * Resolves to true/false and never rejects.
 */
export async function validateProxy(
  proxy,
  { timeout = 4.0, target = DEFAULT_TEST_TARGETS[0], signal } = {},
) {
  const canonical = normalizeProxy(proxy);
  if (canonical === null) return false;
  const parts = parseCanonical(canonical);
  if (!parts || !parts.host || !parts.port) return false;
  if (signal?.aborted) return false;

  const deadline = new Deadline(timeout);
  const sockets = new Set();
  const destroyAll = () => {
    for (const s of sockets) s.destroy();
  };
  signal?.addEventListener("abort", destroyAll, { once: true });

  try {
    const base = { host: parts.host, port: parts.port, target, deadline, sockets };
    if (SOCKS_SCHEMES.has(parts.scheme)) {
      return parts.scheme.startsWith("socks5") ? await socks5Check(base) : await socks4Check(base);
    }
    return await httpProxyCheck({ ...base, user: parts.username, password: parts.password });
  } catch {
    return false;
  } finally {
    signal?.removeEventListener("abort", destroyAll);
    destroyAll();
  }
}

// ---------------------------------------------------------------------------
// ProxyPool
// ---------------------------------------------------------------------------

export class ProxyPool {
  /** @param {number} cooldown seconds a dead proxy is skipped */
  constructor(cooldown = 300.0) {
    this._proxies = [];
    this._index = 0;
    this._cooldown = Number(cooldown);
    this._dead = new Map(); // proxy -> expiry (ms, performance.now clock)
  }

  load(proxies, { cooldown } = {}) {
    const unique = [...new Set(proxies)];
    this._proxies = unique;
    this._index = 0;
    this._dead.clear();
    if (cooldown !== undefined && cooldown !== null) this._cooldown = Number(cooldown);
    return unique.length;
  }

  add(proxies, { cooldown } = {}) {
    const known = new Set(this._proxies);
    let added = 0;
    for (const proxy of proxies) {
      if (known.has(proxy)) continue;
      known.add(proxy);
      this._proxies.push(proxy);
      this._dead.delete(proxy);
      added++;
    }
    if (cooldown !== undefined && cooldown !== null) this._cooldown = Number(cooldown);
    return added;
  }

  clear() {
    this._proxies = [];
    this._index = 0;
    this._dead.clear();
  }

  _available(proxy, now) {
    const expiry = this._dead.get(proxy);
    if (expiry === undefined) return true;
    if (now >= expiry) {
      this._dead.delete(proxy);
      return true;
    }
    return false;
  }

  get() {
    const count = this._proxies.length;
    if (count === 0) return null;
    const now = performance.now();
    for (let i = 0; i < count; i++) {
      const proxy = this._proxies[this._index];
      this._index = (this._index + 1) % count;
      if (this._available(proxy, now)) return proxy;
    }
    return null;
  }

  markDead(proxy, cooldown) {
    const wait = cooldown === undefined || cooldown === null ? this._cooldown : Number(cooldown);
    this._dead.set(proxy, performance.now() + Math.max(wait, 0) * 1000);
  }

  markAlive(proxy) {
    this._dead.delete(proxy);
  }

  get aliveCount() {
    const now = performance.now();
    return this._proxies.filter((p) => this._available(p, now)).length;
  }

  get deadCount() {
    return this.size - this.aliveCount;
  }

  get size() {
    return this._proxies.length;
  }

  snapshot() {
    const now = performance.now();
    return this._proxies.filter((p) => this._available(p, now));
  }

  has(proxy) {
    return this._proxies.includes(proxy);
  }

  get length() {
    return this.size;
  }

  toString() {
    return `ProxyPool(size=${this.size}, alive=${this.aliveCount})`;
  }
}

// ---------------------------------------------------------------------------
// ProxyManager
// ---------------------------------------------------------------------------

function shuffle(array) {
  for (let i = array.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [array[i], array[j]] = [array[j], array[i]];
  }
  return array;
}

export class ProxyManager {
  constructor({
    pool = null,
    sources = null,
    concurrency = 200,
    timeout = 4.0,
    targets = DEFAULT_TEST_TARGETS,
    cooldown = 300.0,
    minAlive = 50,
    allowPrivate = false,
    userAgent = "proxy-manager/1.0",
    logger = null,
    prober = null, // optional async (proxy) => boolean, replaces the built-in check
  } = {}) {
    this.pool = pool ?? new ProxyPool(cooldown);
    this.sources = sources && sources.length ? [...sources] : PROXY_SOURCES;
    this.concurrency = Math.max(1, Math.trunc(concurrency));
    this.timeout = Number(timeout);
    this.targets = targets && targets.length ? [...targets] : DEFAULT_TEST_TARGETS;
    this.minAlive = Math.trunc(minAlive);
    this.allowPrivate = Boolean(allowPrivate);
    this.userAgent = userAgent;
    this.log = logger ?? LOGGER;
    this.lastCandidates = [];
    this.prober = prober;
  }

  /** Kept for API parity; there is no thread pool to shut down in Node. */
  close() {}

  async _fetch(url) {
    const response = await fetch(url, {
      headers: { "User-Agent": this.userAgent },
      signal: AbortSignal.timeout(Math.max(this.timeout * 2.5, 10) * 1000),
    });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return response.text();
  }

  async harvest(sources = null) {
    const urls = sources && sources.length ? [...sources] : this.sources;

    const one = async (url) => {
      try {
        const text = await this._fetch(url);
        return extractScored(text, "http", { allowPrivate: this.allowPrivate });
      } catch (err) {
        this.log.debug("source failed %s: %s", url, err?.message ?? err);
        return [];
      }
    };

    const results = await Promise.all(urls.map(one));
    const scores = new Map();
    for (const scored of results) {
      for (const [proxy, score] of scored) {
        if (score > (scores.has(proxy) ? scores.get(proxy) : -1)) scores.set(proxy, score);
      }
    }
    const candidates = [...scores.keys()].sort((a, b) => scores.get(b) - scores.get(a));
    this.lastCandidates = candidates;
    this.log.info("harvested %d unique candidates from %d sources", candidates.length, urls.length);
    return candidates;
  }

  _target() {
    return this.targets[Math.floor(Math.random() * this.targets.length)];
  }

  _prepare(candidates) {
    const seen = new Set();
    const unique = [];
    for (const candidate of candidates) {
      const canonical = normalizeProxy(candidate);
      if (canonical && !seen.has(canonical)) {
        seen.add(canonical);
        unique.push(canonical);
      }
    }
    return unique;
  }

  /** Async generator yielding working proxies as soon as they are confirmed. */
  async *validateIter(candidates, { progress = false } = {}) {
    const unique = this._prepare(candidates);
    if (!unique.length) return;

    const total = unique.length;
    const workerCount = Math.min(this.concurrency, total);
    const controller = new AbortController();
    const results = [];
    let notify = null;
    let next = 0;
    let done = 0;
    let found = 0;
    let finished = 0;

    const wake = () => {
      if (notify) {
        const fn = notify;
        notify = null;
        fn();
      }
    };

    const worker = async () => {
      while (!controller.signal.aborted && next < total) {
        const proxy = unique[next++];
        let ok = false;
        try {
          ok = this.prober
            ? Boolean(await this.prober(proxy))
            : await validateProxy(proxy, {
                timeout: this.timeout,
                target: this._target(),
                signal: controller.signal,
              });
        } catch {
          ok = false;
        }
        if (controller.signal.aborted) break;
        done++;
        if (ok) {
          found++;
          this.pool.markAlive(proxy);
          results.push(proxy);
        }
        if (progress && (done % 100 === 0 || done === total)) {
          this.log.info("validated %d/%d (%d alive)", done, total, found);
        }
        wake();
      }
      finished++;
      wake();
    };

    for (let i = 0; i < workerCount; i++) worker();

    try {
      while (true) {
        if (results.length) {
          yield results.shift();
          continue;
        }
        if (finished === workerCount) break;
        await new Promise((resolve) => {
          notify = resolve;
        });
      }
    } finally {
      controller.abort();
      this.log.info("validated %d candidates -> %d working", total, found);
    }
  }

  async validate(candidates, { progress = false } = {}) {
    const out = [];
    for await (const proxy of this.validateIter(candidates, { progress })) out.push(proxy);
    return out;
  }

  async generate(limit = null, { sources = null, progress = false } = {}) {
    const candidates = await this.harvest(sources);
    let valid = await this.validate(candidates, { progress });
    shuffle(valid);
    if (limit !== null && limit !== undefined) valid = valid.slice(0, Math.max(0, Math.trunc(limit)));
    this.pool.load(valid);
    return valid;
  }

  async ensure(minimum = null, { progress = false } = {}) {
    const wanted = minimum === null || minimum === undefined ? this.minAlive : Math.trunc(minimum);
    if (this.pool.aliveCount >= wanted) return true;

    await this.generate(null, { progress });
    if (this.pool.aliveCount < wanted) {
      this.log.warn("pool has %d/%d proxies", this.pool.aliveCount, wanted);
    }
    return this.pool.aliveCount >= wanted;
  }

  async get({ replenish = true } = {}) {
    let proxy = this.pool.get();
    if (proxy === null && replenish) {
      await this.ensure();
      proxy = this.pool.get();
    }
    return proxy;
  }
}

// ---------------------------------------------------------------------------
// CLI
// ---------------------------------------------------------------------------

function readCandidateFiles(paths) {
  const candidates = [];
  for (const path of paths) {
    candidates.push(...extractProxies(fs.readFileSync(path, "utf8"), "http", { allowPrivate: true }));
  }
  return candidates;
}

async function runWith(manager, args, log) {
  let candidates;
  if (args.input?.length) {
    candidates = readCandidateFiles(args.input);
    log.info("loaded %d candidates from file(s)", candidates.length);
  } else {
    let sources = args.sources?.length ? args.sources : null;
    if (args["source-file"]) {
      sources = fs
        .readFileSync(args["source-file"], "utf8")
        .split(/\r?\n/)
        .map((line) => line.trim())
        .filter((line) => line && !line.startsWith("#"));
    }
    candidates = await manager.harvest(sources);
  }

  const count = Number(args.count);
  const valid = [];
  for await (const proxy of manager.validateIter(candidates, { progress: args.verbose })) {
    if (args.scheme !== "any" && proxy.split("://", 1)[0] !== args.scheme) continue;
    valid.push(proxy);
    if (count > 0 && valid.length >= count) break;
  }

  const kept = count > 0 ? valid.slice(0, count) : valid;
  manager.pool.load(kept);

  const payload = args.json ? JSON.stringify(kept, null, 2) : kept.join("\n");

  if (args.output) {
    fs.writeFileSync(args.output, payload + (payload ? "\n" : ""), "utf8");
    log.info("wrote %d proxies to %s", kept.length, args.output);
    if (!args.stdout) return kept.length ? 0 : 1;
  }
  if (payload) process.stdout.write(payload + "\n");
  return kept.length ? 0 : 1;
}

export async function main(argv = process.argv.slice(2)) {
  const { values } = parseArgs({
    args: argv,
    options: {
      count: { type: "string", short: "n", default: "25" },
      concurrency: { type: "string", short: "c", default: "200" },
      timeout: { type: "string", short: "t", default: "4.0" },
      scheme: { type: "string", default: "any" },
      sources: { type: "string", multiple: true },
      "source-file": { type: "string" },
      input: { type: "string", multiple: true },
      output: { type: "string", short: "o" },
      json: { type: "boolean", default: false },
      "allow-private": { type: "boolean", default: false },
      verbose: { type: "boolean", short: "v", default: false },
      stdout: { type: "boolean", default: false },
      help: { type: "boolean", short: "h", default: false },
    },
  });

  if (values.help) {
    process.stdout.write(
      [
        "Usage: node proxy-manager.mjs [options]",
        "  -n, --count <n>         max proxies to keep (0 = all)        [25]",
        "  -c, --concurrency <n>   parallel validations                 [200]",
        "  -t, --timeout <sec>     per-proxy timeout                    [4.0]",
        "      --scheme <s>        any|http|https|socks4|socks5         [any]",
        "      --sources <url>     override source URLs (repeat the flag)",
        "      --source-file <f>   file with one source URL per line",
        "      --input <file>      validate local files (repeat the flag)",
        "  -o, --output <file>     also write the result to this file",
        "      --json              print a JSON array",
        "      --allow-private     keep private/loopback hosts",
        "  -v, --verbose           show progress and debug logs",
        "      --stdout            print results even with --output",
        "",
      ].join("\n"),
    );
    return 0;
  }

  if (!["any", "http", "https", "socks4", "socks5"].includes(values.scheme)) {
    process.stderr.write(`invalid --scheme: ${values.scheme}\n`);
    return 2;
  }

  const log = createLogger(values.verbose ? "info" : "warn");
  const manager = new ProxyManager({
    concurrency: Number(values.concurrency),
    timeout: Number(values.timeout),
    minAlive: 0,
    allowPrivate: values["allow-private"],
    logger: log,
  });

  try {
    return await runWith(manager, values, log);
  } finally {
    manager.close();
  }
}

const isEntryPoint =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isEntryPoint) {
  main().then(
    (code) => {
      process.exitCode = code;
    },
    (err) => {
      process.stderr.write(`${err?.stack ?? err}\n`);
      process.exitCode = 1;
    },
  );
  process.on("SIGINT", () => process.exit(130));
}