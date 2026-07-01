export interface Env {
	TOKENS: KVNamespace;
	CODES: KVNamespace;
	CLIENT_ID: string;
	CLIENT_SECRET: string;
	// Universal Link base for iOS app deep-link
	IOS_APP_UNIVERSAL_LINK: string;
}

export default {
	async fetch(request: Request, env: Env): Promise<Response> {
		const url = new URL(request.url);

		// GET /authorize — Alexa initiates account linking, redirect to iOS app
		if (url.pathname === "/authorize" && request.method === "GET") {
			return handleAuthorize(url, env);
		}

		// GET /callback — iOS app calls back after user approves
		if (url.pathname === "/callback" && request.method === "GET") {
			return handleCallback(url, env);
		}

		// POST /token — exchange auth code for tokens
		if (url.pathname === "/token" && request.method === "POST") {
			return handleToken(request, env);
		}

		// GET /health
		if (url.pathname === "/health") {
			return new Response("OK");
		}

		return new Response("Not Found", { status: 404 });
	},
} satisfies ExportedHandler<Env>;

// Step 1: Alexa redirects here with client_id, redirect_uri, state
async function handleAuthorize(url: URL, env: Env): Promise<Response> {
	const clientId = url.searchParams.get("client_id");
	const redirectUri = url.searchParams.get("redirect_uri");
	const state = url.searchParams.get("state");
	const responseType = url.searchParams.get("response_type");

	if (clientId !== env.CLIENT_ID || responseType !== "code" || !redirectUri || !state) {
		return new Response("Bad Request", { status: 400 });
	}

	// Deep-link into iOS app with all Alexa params so user can approve
	const iosLink = new URL(`${env.IOS_APP_UNIVERSAL_LINK}/alexa-link`);
	iosLink.searchParams.set("redirect_uri", redirectUri);
	iosLink.searchParams.set("state", state);

	return Response.redirect(iosLink.toString(), 302);
}

// Step 2: iOS app POSTs here after user approves, providing userId
// Then we redirect Alexa back with the auth code
async function handleCallback(url: URL, env: Env): Promise<Response> {
	const userId = url.searchParams.get("user_id");
	const redirectUri = url.searchParams.get("redirect_uri");
	const state = url.searchParams.get("state");

	if (!userId || !redirectUri || !state) {
		return new Response("Bad Request", { status: 400 });
	}

	// Generate a short-lived auth code
	const code = crypto.randomUUID();
	await env.CODES.put(`code:${code}`, userId, { expirationTtl: 30 });

	// Redirect Alexa to its redirect_uri with the code
	const redirect = new URL(redirectUri);
	redirect.searchParams.set("code", code);
	redirect.searchParams.set("state", state);

	return Response.redirect(redirect.toString(), 302);
}

// Step 3: Alexa exchanges code for access + refresh tokens
async function handleToken(request: Request, env: Env): Promise<Response> {
	let body: URLSearchParams;
	try {
		const text = await request.text();
		body = new URLSearchParams(text);
	} catch {
		return new Response("Bad Request", { status: 400 });
	}

	const grantType = body.get("grant_type");

	if (grantType === "authorization_code") {
		return handleCodeExchange(body, env);
	}

	if (grantType === "refresh_token") {
		return handleRefresh(body, env);
	}

	return new Response(JSON.stringify({ error: "unsupported_grant_type" }), {
		status: 400,
		headers: { "Content-Type": "application/json" },
	});
}

async function handleCodeExchange(body: URLSearchParams, env: Env): Promise<Response> {
	const code = body.get("code");
	const clientId = body.get("client_id");
	const clientSecret = body.get("client_secret");

	if (clientId !== env.CLIENT_ID || clientSecret !== env.CLIENT_SECRET || !code) {
		return tokenError("invalid_client");
	}

	const userId = await env.CODES.get(`code:${code}`);
	if (!userId) return tokenError("invalid_grant");

	await env.CODES.delete(`code:${code}`);

	return await issueTokens(userId, env);
}

async function handleRefresh(body: URLSearchParams, env: Env): Promise<Response> {
	const refreshToken = body.get("refresh_token");
	const clientId = body.get("client_id");
	const clientSecret = body.get("client_secret");

	if (clientId !== env.CLIENT_ID || clientSecret !== env.CLIENT_SECRET || !refreshToken) {
		return tokenError("invalid_client");
	}

	const userId = await env.TOKENS.get(`token:${refreshToken}`);
	if (!userId) return tokenError("invalid_grant");

	// Revoke old refresh token
	await env.TOKENS.delete(`token:${refreshToken}`);

	return await issueTokens(userId, env);
}

async function issueTokens(userId: string, env: Env): Promise<Response> {
	const accessToken = crypto.randomUUID();
	const refreshToken = crypto.randomUUID();

	const oneYear = 365 * 24 * 60 * 60;
	const twoYears = 2 * oneYear;

	await Promise.all([
		env.TOKENS.put(`token:${accessToken}`, userId, { expirationTtl: oneYear }),
		env.TOKENS.put(`token:${refreshToken}`, userId, { expirationTtl: twoYears }),
	]);

	return new Response(
		JSON.stringify({
			access_token: accessToken,
			refresh_token: refreshToken,
			token_type: "Bearer",
			expires_in: oneYear,
		}),
		{ headers: { "Content-Type": "application/json" } },
	);
}

function tokenError(error: string): Response {
	return new Response(JSON.stringify({ error }), {
		status: 400,
		headers: { "Content-Type": "application/json" },
	});
}
