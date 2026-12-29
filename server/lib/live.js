import { makeAnswers } from "./answers.js";
import { whoIs } from "./google.js";
import { send } from "./mail.js";

const { CODE_SECRET, GOOGLE_CLIENT_ID } = process.env;
if (!CODE_SECRET || CODE_SECRET.length < 32 || !GOOGLE_CLIENT_ID) throw new Error("CODE_SECRET or GOOGLE_CLIENT_ID is missing");

export const answers = makeAnswers({ secret: CODE_SECRET, whoIs: (identity) => whoIs(identity, GOOGLE_CLIENT_ID), send });
