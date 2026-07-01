export interface Env {
	RELAY_SESSION: DurableObjectNamespace;
	TOKENS: KVNamespace;
	RELAY_WORKER_URL: string;
}

// Alexa Smart Home Skill directive types
interface AlexaDirective {
	directive: {
		header: {
			namespace: string;
			name: string;
			messageId: string;
			payloadVersion: string;
		};
		endpoint?: {
			scope?: { type: string; token: string };
			endpointId?: string;
		};
		payload: {
			scope?: { type: string; token: string };
			grantee?: { type: string; token: string };
			[key: string]: unknown;
		};
	};
}

export default {
	async fetch(request: Request, env: Env): Promise<Response> {
		if (request.method !== "POST") {
			return new Response("Method Not Allowed", { status: 405 });
		}

		let body: AlexaDirective;
		try {
			body = (await request.json()) as AlexaDirective;
		} catch {
			return new Response("Bad Request", { status: 400 });
		}

		const namespace = body.directive.header.namespace;
		const name = body.directive.header.name;

		// Handle Alexa.Authorization.AcceptGrant (skill activation)
		if (namespace === "Alexa.Authorization" && name === "AcceptGrant") {
			return alexaResponse(body.directive.header.messageId, "Alexa.Authorization", "AcceptGrant.Response", {});
		}

		// Resolve bearer token → userId
		const token =
			body.directive.endpoint?.scope?.token ?? body.directive.payload?.scope?.token ?? body.directive.payload?.grantee?.token;

		if (!token) {
			return alexaErrorResponse("INVALID_AUTHORIZATION_CREDENTIAL", "Missing token");
		}

		const userId = await env.TOKENS.get(`token:${token}`);
		if (!userId) {
			return alexaErrorResponse("INVALID_AUTHORIZATION_CREDENTIAL", "Token not found");
		}

		// Forward directive to RelaySession DO via relay worker's internal endpoint
		const relayUrl = `${env.RELAY_WORKER_URL}/internal/directive`;
		const doResponse = await fetch(relayUrl, {
			method: "POST",
			headers: {
				"Content-Type": "application/json",
				"X-User-Id": userId,
			},
			body: JSON.stringify(body),
		});

		if (doResponse.status === 503) {
			return alexaErrorResponse("BRIDGE_UNREACHABLE", "iOS app is offline");
		}

		if (doResponse.status === 504) {
			return alexaErrorResponse("ENDPOINT_UNREACHABLE", "iOS app timed out");
		}

		// The iOS app returns a fully formed Alexa response
		return doResponse;
	},
} satisfies ExportedHandler<Env>;

function alexaResponse(messageId: string, namespace: string, name: string, payload: object): Response {
	return new Response(
		JSON.stringify({
			event: {
				header: {
					namespace,
					name,
					messageId: crypto.randomUUID(),
					correlationToken: messageId,
					payloadVersion: "3",
				},
				payload,
			},
		}),
		{ headers: { "Content-Type": "application/json" } },
	);
}

function alexaErrorResponse(type: string, message: string): Response {
	return new Response(
		JSON.stringify({
			event: {
				header: {
					namespace: "Alexa",
					name: "ErrorResponse",
					messageId: crypto.randomUUID(),
					payloadVersion: "3",
				},
				payload: { type, message },
			},
		}),
		{ headers: { "Content-Type": "application/json" } },
	);
}
