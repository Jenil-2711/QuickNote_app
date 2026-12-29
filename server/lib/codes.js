// Everything about the codes, without any connection. Nothing is stored: the app keeps a "ticket", and only this
// server can tell whether a code belongs to it.
import { createHmac, randomInt, timingSafeEqual } from "node:crypto";

export const MINUTES = 10;

function seal(secret, person, code, until) {
  return createHmac("sha256", secret).update([person.sub, person.email, code, until].join("\n")).digest("base64url");
}

export function newCode(secret, person, now = Date.now()) {
  const code = String(randomInt(0, 1_000_000)).padStart(6, "0");
  const until = now + MINUTES * 60_000;
  return { code, ticket: `${until}.${seal(secret, person, code, until)}` };
}

// "yes", "no" or "old"
export function checkCode(secret, person, code, ticket, now = Date.now()) {
  const [until, given] = String(ticket).split(".");
  if (!/^\d{6}$/.test(String(code)) || !/^\d+$/.test(until) || !given) return "no";
  const right = Buffer.from(seal(secret, person, code, until)), found = Buffer.from(given);
  if (Number(until) < now) return "old";
  return right.length === found.length && timingSafeEqual(right, found) ? "yes" : "no";
}

// Not too often for the same person. It is only remembered while this copy of the server runs.
export function limiter(most, milliseconds) {
  const times = new Map();
  return (key, now = Date.now()) => {
    for (const [k, list] of times) if (list.at(-1) <= now - milliseconds) times.delete(k);
    const recent = (times.get(key) ?? []).filter((t) => t > now - milliseconds);
    if (recent.length >= most) return false;
    times.set(key, [...recent, now]);
    return true;
  };
}
