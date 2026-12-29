// The two questions the app can ask. They are functions of their own, so that they can be tested without Google and mail.
import { checkCode, limiter, MINUTES, newCode } from "./codes.js";
import { words } from "./mail.js";

export function makeAnswers({ secret, whoIs, send, mayAsk = limiter(5, 3_600_000), mayTry = limiter(10, 600_000) }) {
  return {
    async code({ identity }) {
      const person = await whoIs(identity);
      if (!person) return [401, { error: "who" }];
      if (!mayAsk(person.sub)) return [429, { error: "often" }];
      const { code, ticket } = newCode(secret, person);
      try {
        await send(person.email, words(code, MINUTES));
      } catch {
        return [503, { error: "mail" }];
      }
      return [200, { ticket }];
    },
    async check({ identity, code, ticket }) {
      const person = await whoIs(identity);
      if (!person) return [401, { error: "who" }];
      if (!mayTry(person.sub)) return [429, { error: "often" }];
      return [200, { answer: checkCode(secret, person, code, ticket) }];
    },
  };
}

// For Vercel: one question is one POST with a little JSON.
export function handler(question) {
  return async (request, response) => {
    response.setHeader("Cache-Control", "no-store");
    if (request.method !== "POST" || typeof request.body !== "object" || !request.body) return response.status(400).json({ error: "question" });
    try {
      const [status, body] = await question(request.body);
      return response.status(status).json(body);
    } catch {
      return response.status(500).json({ error: "server" });          // never what went wrong, and never an address
    }
  };
}
