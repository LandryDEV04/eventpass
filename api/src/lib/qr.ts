import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';
import { config } from '../config.js';
import { unprocessable } from './errors.js';

/**
 * Format du QR : EP1.<eventId>.<ticketId>.<nonce>.<signature>
 * signature = HMAC-SHA256(QR_SECRET, "EP1.<eventId>.<ticketId>.<nonce>") en base64url.
 * Le nonce change à chaque émission du billet : un ancien QR est donc invalidé.
 */
const VERSION = 'EP1';
const HEX24 = /^[a-f0-9]{24}$/;
const NONCE = /^[A-Za-z0-9_-]{16,32}$/;

export const newNonce = (): string => randomBytes(16).toString('base64url');

const sign = (data: string, secret: string): string => createHmac('sha256', secret).update(data).digest('base64url');

export function signQr(eventId: string, ticketId: string, nonce: string, secret = config.QR_SECRET): string {
  const data = `${VERSION}.${eventId}.${ticketId}.${nonce}`;
  return `${data}.${sign(data, secret)}`;
}

export interface QrContent {
  eventId: string;
  ticketId: string;
  nonce: string;
}

/** Vérifie la signature SANS accès base de données (un faux QR ne coûte rien au serveur). */
export function verifyQr(payload: string, secret = config.QR_SECRET): QrContent {
  const invalid = () => unprocessable('QR_INVALID', 'Code QR invalide');
  const parts = payload.split('.');
  if (parts.length !== 5 || parts[0] !== VERSION) throw invalid();
  const [, eventId, ticketId, nonce, signature] = parts as [string, string, string, string, string];
  if (!HEX24.test(eventId) || !HEX24.test(ticketId) || !NONCE.test(nonce)) throw invalid();

  const expected = Buffer.from(sign(`${VERSION}.${eventId}.${ticketId}.${nonce}`, secret));
  const received = Buffer.from(signature);
  if (expected.length !== received.length || !timingSafeEqual(expected, received)) throw invalid();
  return { eventId, ticketId, nonce };
}
