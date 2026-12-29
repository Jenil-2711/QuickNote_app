// Who is asking? Google itself says so, and only for people who signed in to this app a moment ago.
// So the server never sends anything to an address that somebody just typed.
export async function whoIs(identity, clientID, ask = fetch) {
  if (typeof identity !== "string" || identity.length > 4096 || !clientID) return null;
  const answer = await ask("https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(identity));
  if (!answer.ok) return null;
  const person = await answer.json();
  const isRight = person.aud === clientID && String(person.email_verified) === "true" && person.sub && person.email
    && ["accounts.google.com", "https://accounts.google.com"].includes(person.iss) && Number(person.exp) * 1000 > Date.now();
  return isRight ? { sub: person.sub, email: person.email } : null;
}
