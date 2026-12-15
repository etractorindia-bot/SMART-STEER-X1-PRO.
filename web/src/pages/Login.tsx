import { useState, type FormEvent } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { authMessage, useAuth } from '../lib/auth';
import { firebaseConfigured } from '../lib/firebase';
import { NotConfigured } from '../components/Layout';

type Mode = 'login' | 'register' | 'reset';

export default function Login() {
  const { user, signIn, register, resetPassword } = useAuth();
  const [mode, setMode] = useState<Mode>('login');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [info, setInfo] = useState('');

  if (!firebaseConfigured) return <NotConfigured />;
  if (user) return <Navigate to="/app" replace />;

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const v = (k: string) => String(f.get(k) ?? '');
    setBusy(true);
    setError('');
    setInfo('');
    try {
      if (mode === 'login') await signIn(v('email'), v('password'));
      else if (mode === 'register') {
        if (v('name').trim().length < 2) throw new Error('Please enter your name.');
        await register(v('name'), v('email'), v('password'), v('phone'));
      } else {
        await resetPassword(v('email'));
        setInfo('Password reset email sent. Check your inbox.');
      }
    } catch (err) {
      setError(authMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="auth-page">
      <div className="card auth-card">
        <div className="logo"><img src="/logo.png" alt="RT Smart Steer X1 PRO" /></div>
        <h2 style={{ textAlign: 'center' }}>X1 PRO Cloud</h2>
        <p className="muted small" style={{ textAlign: 'center', marginTop: -4 }}>
          Owners, operators and dealers
        </p>
        <div className="tabs">
          <button className={mode === 'login' ? 'on' : ''} onClick={() => setMode('login')} type="button">Sign in</button>
          <button className={mode === 'register' ? 'on' : ''} onClick={() => setMode('register')} type="button">Create account</button>
        </div>
        <form className="form" onSubmit={submit}>
          {mode === 'register' && (
            <>
              <label className="field">Full name<input name="name" autoComplete="name" required /></label>
              <label className="field">Mobile<input name="phone" type="tel" autoComplete="tel" /></label>
            </>
          )}
          <label className="field">Email<input name="email" type="email" autoComplete="email" required /></label>
          {mode !== 'reset' && (
            <label className="field">
              Password
              <input
                name="password"
                type="password"
                minLength={6}
                autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                required
              />
            </label>
          )}
          {error && <div className="error">{error}</div>}
          {info && <div className="ok">{info}</div>}
          <button className="btn" disabled={busy}>
            {busy ? 'Please wait…' : mode === 'login' ? 'Sign in' : mode === 'register' ? 'Create account' : 'Send reset link'}
          </button>
          <div className="row small">
            {mode === 'reset' ? (
              <a href="#" onClick={(e) => { e.preventDefault(); setMode('login'); }}>Back to sign in</a>
            ) : (
              <a href="#" onClick={(e) => { e.preventDefault(); setMode('reset'); }}>Forgot password?</a>
            )}
            <div className="spacer" />
            <Link to="/">Website</Link>
          </div>
        </form>
      </div>
    </div>
  );
}
