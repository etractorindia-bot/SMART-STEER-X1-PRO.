import { initializeApp, type FirebaseApp } from 'firebase/app';
import { getAuth, type Auth } from 'firebase/auth';
import { getFirestore, type Firestore } from 'firebase/firestore';

const config = {
  apiKey: import.meta.env.VITE_FB_API_KEY as string | undefined,
  authDomain: import.meta.env.VITE_FB_AUTH_DOMAIN as string | undefined,
  projectId: import.meta.env.VITE_FB_PROJECT_ID as string | undefined,
  appId: import.meta.env.VITE_FB_APP_ID as string | undefined,
};

/** False until the Firebase secrets are set; the public site still works. */
export const firebaseConfigured = Boolean(config.apiKey && config.projectId);

let app: FirebaseApp | null = null;
export let auth: Auth | null = null;
export let db: Firestore | null = null;

if (firebaseConfigured) {
  app = initializeApp(config);
  auth = getAuth(app);
  db = getFirestore(app);
}

export function requireDb(): Firestore {
  if (!db) throw new Error('Firebase is not configured');
  return db;
}

export const contact = {
  phone: (import.meta.env.VITE_CONTACT_PHONE as string | undefined) || '',
  email: (import.meta.env.VITE_CONTACT_EMAIL as string | undefined) || '',
};
