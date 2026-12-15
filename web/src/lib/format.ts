import type { Timestamp } from 'firebase/firestore';

export const M2_PER_ACRE = 4046.8564224;

export const acres = (m2 = 0) => `${(m2 / M2_PER_ACRE).toFixed(2)} ac`;
export const hectares = (m2 = 0) => `${(m2 / 10000).toFixed(2)} ha`;
export const pct = (p = 0) => `${(p * 100).toFixed(1)}%`;
export const km = (m = 0) => (m >= 1000 ? `${(m / 1000).toFixed(2)} km` : `${m.toFixed(0)} m`);

export function toDate(t?: Timestamp | null): Date | null {
  return t && typeof t.toDate === 'function' ? t.toDate() : null;
}

export function dateTime(t?: Timestamp | null): string {
  const d = toDate(t);
  return d
    ? d.toLocaleString('en-IN', { day: '2-digit', month: 'short', hour: '2-digit', minute: '2-digit' })
    : '—';
}

export function ago(t?: Timestamp | null, now = Date.now()): string {
  const d = toDate(t);
  if (!d) return 'never';
  const s = Math.max(0, Math.round((now - d.getTime()) / 1000));
  if (s < 60) return `${s}s ago`;
  if (s < 3600) return `${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `${Math.floor(s / 3600)} h ago`;
  return `${Math.floor(s / 86400)} d ago`;
}

/** A device counts as online if it reported in the last 30 seconds. */
export const ONLINE_MS = 30_000;
export function isOnline(t?: Timestamp | null, now = Date.now()): boolean {
  const d = toDate(t);
  return !!d && now - d.getTime() < ONLINE_MS;
}

/** Human-friendly licence key: XXXX-XXXX-XXXX-XXXX without look-alike characters. */
export function newLicenceKey(): string {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  const chars = Array.from(bytes, (b) => alphabet[b % alphabet.length]).join('');
  return chars.match(/.{4}/g)!.join('-');
}
