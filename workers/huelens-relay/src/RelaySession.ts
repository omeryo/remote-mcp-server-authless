export interface Env {
	RELAY_SESSION: DurableObjectNamespace;
	TOKENS: KVNamespace;
}

interface PendingDirective {
	resolve: (r: Response) => void;
	reject: (e: Error) => void;
	timeout: ReturnType<typeof setTimeout>;
}

export class RelaySession implements DurableObject {
	private readonly state: DurableObjectState;
	private readonly env: Env;
	private pending = new Map<string, PendingDirective>();

	constructor(state: DurableObjectState, env: Env) {
		this.state = state;
		this.env = env;
	}

	async fetch(request: Request): Promise<Response> {
		const url = new URL(request.url);

		// iOS app WebSocket upgrade
		if (request.headers.get("Upgrade") === "websocket") {
			const pair = new WebSocketPair();
			const [client, server] = Object.values(pair);
			this.state.acceptWebSocket(server, ["ios-client"]);
			return new Response(null, { status: 101, webSocket: client });
		}

		// Alexa directive forwarded from skill worker
		if (url.pathname === "/internal/directive" && request.method === "POST") {
			const sockets = this.state.getWebSockets("ios-client");
			if (sockets.length === 0) {
				return new Response(
					JSON.stringify({ error: "ios_offline", message: "iOS app is not connected" }),
					{ status: 503, headers: { "Content-Type": "application/json" } },
				);
			}

			const directive = await request.json();
			const messageId = crypto.randomUUID();

			const responsePromise = new Promise<Response>((resolve, reject) => {
				const timeout = setTimeout(() => {
					this.pending.delete(messageId);
					reject(new Error("iOS response timeout after 7.5s"));
				}, 7500);
				this.pending.set(messageId, { resolve, reject, timeout });
			});

			sockets[0].send(JSON.stringify({ messageId, directive }));

			try {
				return await responsePromise;
			} catch (e) {
				return new Response(JSON.stringify({ error: "timeout" }), {
					status: 504,
					headers: { "Content-Type": "application/json" },
				});
			}
		}

		return new Response("Not Found", { status: 404 });
	}

	async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
		try {
			const payload = JSON.parse(message as string) as {
				messageId: string;
				response: unknown;
			};
			const pending = this.pending.get(payload.messageId);
			if (pending) {
				clearTimeout(pending.timeout);
				this.pending.delete(payload.messageId);
				pending.resolve(
					new Response(JSON.stringify(payload.response), {
						headers: { "Content-Type": "application/json" },
					}),
				);
			}
		} catch {
			// Malformed message — ignore
		}
	}

	async webSocketClose(ws: WebSocket, _code: number, _reason: string): Promise<void> {
		this.pending.forEach((p) => p.reject(new Error("WebSocket closed")));
		this.pending.clear();
	}

	async webSocketError(ws: WebSocket, error: unknown): Promise<void> {
		this.pending.forEach((p) => p.reject(new Error(`WebSocket error: ${error}`)));
		this.pending.clear();
	}
}
