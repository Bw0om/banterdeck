// Erstatter web-push og nodemailer hos romverten: varsler i nettleseren og e-post er ikke med her.
const ikkeMed = async () => { throw new Error('Ikke med hos romverten'); };
export default { setVapidDetails() {}, sendNotification: ikkeMed, createTransport: () => ({ sendMail: ikkeMed }) };
export const createTransport = () => ({ sendMail: ikkeMed });
