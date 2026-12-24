import { useEffect, useState } from 'react';
import { Link, Navigate, NavLink, Outlet, useLocation } from 'react-router-dom';
import { doc, serverTimestamp, setDoc } from 'firebase/firestore';
import { useAuth } from '../lib/auth';
import { db, firebaseConfigured } from '../lib/firebase';
import { deletion } from '../lib/deleteAccount';
import type { Role } from '../lib/types';
import { Loading } from './ui';

const NAV: { to: string; label: string; icon: string; roles: Role[] }[] = [
  { to: '/app', label: 'Overview', icon: '◎', roles: ['admin', 'dealer', 'operator'] },
  { to: '/app/fleet', label: 'Live fleet', icon: '🚜', roles: ['admin', 'dealer', 'operator'] },
  { to: '/app/jobs', label: 'Jobs & reports', icon: '🧾', roles: ['admin', 'dealer', 'operator'] },
  { to: '/app/fields', label: 'Fields', icon: '▦', roles: ['admin', 'dealer', 'operator'] },
  { to: '/app/licences', label: 'Licences', icon: '🔑', roles: ['admin', 'dealer'] },
  { to: '/app/users', label: 'Users', icon: '👥', roles: ['admin', 'dealer'] },
  { to: '/app/enquiries', label: 'Enquiries', icon: '✉', roles: ['admin'] },
];

export function NotConfigured() {
  return (
    <div className="auth-page">
      <div className="card auth-card">
        <h2>Cloud not connected yet</h2>
        <p className="muted">
          The dashboard needs a Firebase project. Follow <b>SETUP.md</b> in the repository, add the
          GitHub secrets and run the <b>Web</b> workflow again.
        </p>
        <Link className="btn" to="/">Back to website</Link>
      </div>
    </div>
  );
}

export default function Layout() {
  const { user, profile, loading, logout } = useAuth();
  const [open, setOpen] = useState(false);
  const loc = useLocation();

  useEffect(() => setOpen(false), [loc.pathname]);

  // Accounts created outside the website (e.g. in the console) get a profile.
  useEffect(() => {
    if (!loading && user && !profile && db && !deletion.active) {
      setDoc(doc(db, 'users', user.uid), {
        name: user.displayName || user.email?.split('@')[0] || 'Operator',
        email: user.email || '',
        phone: '',
        role: 'operator',
        dealerUid: null,
        createdAt: serverTimestamp(),
      }).catch(() => undefined);
    }
  }, [loading, user, profile]);

  if (!firebaseConfigured) return <NotConfigured />;
  if (loading) return <Loading />;
  if (!user) return <Navigate to="/login" replace />;
  if (!profile) return <Loading />;

  const items = NAV.filter((n) => n.roles.includes(profile.role));
  const allowed = items.some((n) => n.to === loc.pathname || (n.to !== '/app' && loc.pathname.startsWith(n.to)));
  if (!allowed) return <Navigate to="/app" replace />;

  return (
    <div className="shell">
      <aside className={`side ${open ? 'open' : ''}`}>
        <Link to="/" className="brand">
          <img src="/logo.png" alt="" />
          <div>
            <b>RT SMART STEER</b>
            <div className="muted small">X1 PRO · Cloud</div>
          </div>
        </Link>
        {items.map((n) => (
          <NavLink key={n.to} to={n.to} end={n.to === '/app'} className="nav">
            <span aria-hidden>{n.icon}</span>
            {n.label}
          </NavLink>
        ))}
        <div className="me">
          <div><b>{profile.name}</b></div>
          <div className="muted">{profile.email}</div>
          <div style={{ margin: '8px 0' }}>
            <span className="badge blue">{profile.role.toUpperCase()}</span>
          </div>
          <button className="btn ghost small" onClick={() => logout()}>Sign out</button>
          <div className="small" style={{ marginTop: 8 }}><Link to="/delete-account">Delete account</Link></div>
        </div>
      </aside>
      <main className="main">
        <button className="btn ghost small menu-btn" onClick={() => setOpen((o) => !o)} style={{ marginBottom: 12 }}>
          ☰ Menu
        </button>
        <Outlet />
      </main>
    </div>
  );
}
