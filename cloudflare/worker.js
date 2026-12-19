// vtex.win Worker: serves this repo as static assets and forwards /api/* to the
// existing Vercel deployment, which stays the API of record.

// Mirrors the "rewrites" block in vercel.json.
const REWRITES = {
	"/": "/src/frontend/index.html",
	"/projects": "/src/frontend/projects.html",
	"/projects/scripts": "/src/frontend/projects/scripts.html",
	"/projects/scripts.json": "/src/frontend/projects/scripts.json",
	"/projects/games": "/src/frontend/projects/games.html",
	"/projects/games.json": "/src/frontend/projects/games.json",
	"/projects/misc": "/src/frontend/projects/misc.html",
	"/projects/misc.json": "/src/frontend/projects/misc.json",
	"/stats": "/src/frontend/stats.html",
	"/setup": "/src/frontend/setup.html",
	"/key-system": "/src/frontend/key-system/index.html",
};

// Mirrors the "redirects" block in vercel.json.
const REDIRECTS = {};

// Mirrors the vercel.json rewrite that gates browser visits to /src/* behind gate.html.
const GATE_PATH = "/gate.html";
const RAW_HEADER = "x-voltex-raw";

// Mirrors the "headers" block in vercel.json.
const SECURITY_HEADERS = {
	"X-Content-Type-Options": "nosniff",
	"X-Frame-Options": "DENY",
	"X-XSS-Protection": "1; mode=block",
	"Referrer-Policy": "strict-origin-when-cross-origin",
	"Strict-Transport-Security": "max-age=31536000; includeSubDomains",
};

export default {
	async fetch(request, env) {
		const url = new URL(request.url);
		const { pathname } = url;

		const redirect = REDIRECTS[pathname];
		if (redirect) return Response.redirect(url.origin + redirect, 301);

		if (pathname === "/api" || pathname.startsWith("/api/")) {
			return proxyApi(request, url, env);
		}

		if (shouldGate(request, pathname)) return serveGate(request, url, env);

		const assetPath = resolveAssetPath(pathname);
		const assetRequest =
			assetPath === pathname ? request : new Request(new URL(assetPath + url.search, url.origin), request);

		return withSecurityHeaders(await env.ASSETS.fetch(assetRequest));
	},
};

function resolveAssetPath(pathname) {
	return REWRITES[pathname] ?? pathname;
}

function isSrcPath(pathname) {
	return pathname === "/src" || pathname.startsWith("/src/");
}

// Browsers navigating a URL send Sec-Fetch-Mode: navigate. Executors fetching
// with game:HttpGet and gate.html's own raw fetch do not, so they get the file.
function shouldGate(request, pathname) {
	if (!isSrcPath(pathname)) return false;
	if (request.method !== "GET" && request.method !== "HEAD") return false;
	if (request.headers.get(RAW_HEADER) === "1") return false;

	const mode = request.headers.get("sec-fetch-mode");
	if (mode) return mode === "navigate";

	const accept = request.headers.get("accept") || "";
	const userAgent = request.headers.get("user-agent") || "";
	return userAgent.includes("Mozilla") && accept.includes("text/html");
}

async function serveGate(request, url, env) {
	const gateRequest = new Request(url.origin + GATE_PATH, { method: request.method, headers: request.headers });
	const response = await env.ASSETS.fetch(gateRequest);
	const headers = new Headers(response.headers);
	headers.set("Content-Type", "text/html; charset=utf-8");
	headers.set("Cache-Control", "no-store");

	return withSecurityHeaders(new Response(response.body, { status: response.status, statusText: response.statusText, headers }));
}

async function proxyApi(request, url, env) {
	const target = new URL(url.pathname + url.search, env.API_ORIGIN);
	const headers = new Headers(request.headers);
	headers.delete("host");

	const init = { method: request.method, headers, redirect: "manual" };
	if (request.method !== "GET" && request.method !== "HEAD") init.body = request.body;

	return fetch(target, init);
}

// Asset responses carry immutable headers, so rebuild instead of mutating.
function withSecurityHeaders(response) {
	const headers = new Headers(response.headers);
	for (const [key, value] of Object.entries(SECURITY_HEADERS)) headers.set(key, value);

	return new Response(response.body, {
		status: response.status,
		statusText: response.statusText,
		headers,
	});
}
