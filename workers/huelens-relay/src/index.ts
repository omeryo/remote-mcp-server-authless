import { RelaySession } from "./RelaySession";

export { RelaySession };

export interface Env {
	RELAY_SESSION: DurableObjectNamespace;
	TOKENS: KVNamespace;
}

export default {
	async fetch(request: Request, env: Env): Promise<Response> {
		const url = new URL(request.url);

		if (request.headers.get("Upgrade") === "websocket") {
			const userId = await validateToken(request, env);
			if (!userId) {
				return new Response("Unauthorized", { status: 401 });
			}
			const id = env.RELAY_SESSION.idFromName(userId);
			return env.RELAY_SESSION.get(id).fetch(request);
		}

		// Internal: directive forwarding from Alexa skill worker
		if (url.pathname === "/internal/directive" && request.method === "POST") {
			const userId = request.headers.get("X-User-Id");
			if (!userId) return new Response("Missing user id", { status: 400 });
			const id = env.RELAY_SESSION.idFromName(userId);
			return env.RELAY_SESSION.get(id).fetch(request);
		}

		return new Response("Not Found", { status: 404 });
	},
} satisfies ExportedHandler<Env>;

async function validateToken(request: Request, env: Env): Promise<string | null> {
	const auth = request.headers.get("Authorization");
	if (!auth?.startsWith("Bearer ")) return null;
	const token = auth.slice(7);
	return env.TOKENS.get(`token:${token}`);
}
