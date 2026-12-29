import assert from "node:assert/strict";
import test from "node:test";
import { handler, makeAnswers } from "./lib/answers.js";
import { checkCode, limiter, newCode } from "./lib/codes.js";
import { whoIs } from "./lib/google.js";

const secret = "s".repeat(40), mia = { sub: "1", email: "mia@example.com" }, tom = { sub: "2", email: "tom@example.com" };

test("a code is right only for its person, its ticket and ten minutes", () => {
  const now = 1_000_000, { code, ticket } = newCode(secret, mia, now);
  assert.match(code, /^\d{6}$/);
  assert.equal(checkCode(secret, mia, code, ticket, now + 599_000), "yes");
  assert.equal(checkCode(secret, mia, code, ticket, now + 601_000), "old");
  assert.equal(checkCode(secret, tom, code, ticket, now), "no");
  assert.equal(checkCode("x".repeat(40), mia, code, ticket, now), "no");
  assert.equal(checkCode(secret, mia, code === "000000" ? "000001" : "000000", ticket, now), "no");
  const later = ticket.replace(/^\d+/, String(now + 9_999_999));
  assert.equal(checkCode(secret, mia, code, later, now), "no");                 // the time cannot be changed
  for (const strange of [undefined, null, "", "1", "a.b", {}, []]) assert.equal(checkCode(secret, mia, code, strange, now), "no");
  assert.ok(!ticket.includes(code));
});

test("the code goes only to the address that Google knows, and is in no answer", async () => {
  const sent = [];
  const answers = makeAnswers({ secret, whoIs: async (id) => (id === "mia" ? mia : null), send: async (to, message) => sent.push([to, message]) });
  const [status, body] = await answers.code({ identity: "mia", email: "somebody@example.com" });
  assert.equal(status, 200);
  assert.equal(sent[0][0], "mia@example.com");
  const code = sent[0][1].text.match(/\d{6}/)[0];
  assert.deepEqual(Object.keys(body), ["ticket"]);
  assert.deepEqual(await answers.check({ identity: "mia", code, ticket: body.ticket }), [200, { answer: "yes" }]);
  assert.equal((await answers.code({ identity: "stranger" }))[0], 401);
  assert.equal((await answers.check({ identity: "stranger", code, ticket: body.ticket }))[0], 401);
  assert.equal(sent.length, 1);
});

test("nobody can ask or guess without end", async () => {
  const answers = makeAnswers({ secret, whoIs: async () => mia, send: async () => {} });
  const asked = [], tried = [];
  for (let i = 0; i < 7; i++) asked.push((await answers.code({ identity: "x" }))[0]);
  for (let i = 0; i < 12; i++) tried.push((await answers.check({ identity: "x", code: "000000", ticket: "1.x" }))[0]);
  assert.deepEqual(asked, [200, 200, 200, 200, 200, 429, 429]);
  assert.equal(tried.filter((s) => s === 200).length, 10);
  const may = limiter(1, 1000);
  assert.deepEqual([may("a", 5000), may("a", 5500), may("b", 5500), may("a", 6001)], [true, false, true, true]);
});

test("a mailbox that does not work is said so", async () => {
  const answers = makeAnswers({ secret, whoIs: async () => mia, send: async () => { throw new Error("mia@example.com refused"); } });
  assert.deepEqual(await answers.code({ identity: "x" }), [503, { error: "mail" }]);
});

test("only somebody who signed in to this app counts", async () => {
  const person = { aud: "app", email_verified: "true", sub: "1", email: "mia@example.com", iss: "https://accounts.google.com", exp: String(Date.now() / 1000 + 100) };
  const ask = (change, ok = true) => async () => ({ ok, json: async () => ({ ...person, ...change }) });
  assert.deepEqual(await whoIs("t", "app", ask({})), mia);
  for (const change of [{ aud: "other" }, { email_verified: "false" }, { iss: "evil" }, { exp: "1" }, { email: "" }]) assert.equal(await whoIs("t", "app", ask(change)), null);
  assert.equal(await whoIs("t", "app", ask({}, false)), null);
  assert.equal(await whoIs("t", "", ask({ aud: "" })), null);
  assert.equal(await whoIs({}, "app", ask({})), null);
});

test("other questions get no answer", async () => {
  const seen = [];
  const response = { setHeader() {}, status(s) { seen.push(s); return this; }, json(b) { seen.push(b); } };
  await handler(async () => [200, {}])({ method: "GET" }, response);
  await handler(async () => { throw new Error("mia@example.com"); })({ method: "POST", body: {} }, response);
  assert.deepEqual(seen, [400, { error: "question" }, 500, { error: "server" }]);
});
