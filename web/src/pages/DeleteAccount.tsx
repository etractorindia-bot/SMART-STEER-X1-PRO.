import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { authMessage, useAuth } from '../lib/auth';
import { deleteAccount } from '../lib/deleteAccount';
import { auth, contact, db, firebaseConfigured } from '../lib/firebase';

/** Public page linked from the Google Play listing; works without the app. */
export default function DeleteAccount() {
  const { signIn, logout, user, profile } = useAuth();
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState(false);
  const [error, setError] = useState('');

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const email = String(f.get('email') ?? '');
    const password = String(f.get('password') ?? '');
    if (!window.confirm('Delete your account and all its cloud data? This cannot be undone.')) return;
    setBusy(true);
    setError('');
    try {
      await signIn(email, password);
      if (!auth?.currentUser || !db) throw new Error('Cloud not configured');
      await deleteAccount(db, auth.currentUser, password);
      setDone(true);
    } catch (err) {
      setError(authMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="legal">
      <Link to="/">← RT Smart Steer X1 PRO</Link>
      <h1>Delete your RT Smart Steer X1 PRO account</h1>
      <p>For the RT Smart Steer X1 PRO app and X1 PRO Cloud by ROBOTRAC.</p>
      <h2>What is deleted</h2>
      <p>Your login, name, email, mobile number, tractors, saved fields, jobs and synced readings. This happens at once and cannot be undone.</p>
      <h2>What is kept</h2>
      <p>The licence record, so one key cannot be used twice. See the <Link to="/privacy">privacy policy</Link>. To use the same key with a new account, ask your dealer to reset it.</p>
      <p>Records saved only on a tablet stay there until you uninstall the app.</p>
      <h2>Delete now</h2>
      {done ? (
        <div className="ok">Your account and its cloud data have been deleted.</div>
      ) : !firebaseConfigured ? (
        <p>Online deletion is not available yet. Contact us{contact.email ? ` at ${contact.email}` : ' with the form on this website'}.</p>
      ) : (
        <form className="form card" onSubmit={submit}>
          {user && !busy && (
            <p className="muted small">
              Signed in as {profile?.email ?? user.email}. <a href="#" onClick={(e) => { e.preventDefault(); void logout(); }}>Sign out</a>
            </p>
          )}
          <label className="field">Email<input name="email" type="email" autoComplete="email" required /></label>
          <label className="field">Password<input name="password" type="password" autoComplete="current-password" required /></label>
          {error && <div className="error" role="alert">{error}</div>}
          <button className="btn red" disabled={busy}>{busy ? 'Deleting…' : 'Delete my account'}</button>
          <p className="small muted">
            Forgot your password? Reset it on the <Link to="/login">sign-in page</Link>
            {contact.email && <> or write to {contact.email}</>}.
          </p>
        </form>
      )}
    </main>
  );
}
