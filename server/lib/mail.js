export function words(code, minutes) {
  return {
    subject: `${code} is your code for Cozy Quick-Note Desk`,
    text: `Hello,\n\nyour code is ${code}\n\nType it in the app. It works for ${minutes} minutes.\n\nIf you did not sign up, you can ignore this email. Nothing happens without the code, and your address is not kept.\n`,
  };
}

export async function send(to, message) {
  const { default: nodemailer } = await import("nodemailer");
  const box = nodemailer.createTransport({
    host: "smtp.gmail.com", port: 465, secure: true,
    auth: { user: process.env.MAIL_ADDRESS, pass: process.env.MAIL_PASSWORD },
  });
  await box.sendMail({ from: `"Cozy Quick-Note Desk" <${process.env.MAIL_ADDRESS}>`, to, ...message });
}
