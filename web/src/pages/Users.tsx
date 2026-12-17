import { useState } from 'react';
import { doc, updateDoc } from 'firebase/firestore';
import { useAuth } from '../lib/auth';
import { requireDb } from '../lib/firebase';
import { useScoped } from '../lib/useCollection';
import { dateTime } from '../lib/format';
import type { Role, UserProfile } from '../lib/types';
import { Empty, Loading } from '../components/ui';

export default function Users() {
  const { profile } = useAuth();
  const isAdmin = profile?.role === 'admin';
  const { items, loading, error } = useScoped<UserProfile>('users', 'dealerUid');
  const [actionError, setActionError] = useState<string | null>(null);
  const [savingId, setSavingId] = useState<string | null>(null);
  const users = [...items].sort((a, b) => a.name.localeCompare(b.name));
  const dealers = users.filter((u) => u.role === 'dealer');

  async function update(u: UserProfile, patch: Partial<Pick<UserProfile, 'role' | 'dealerUid'>>) {
    if (u.id === profile?.id && patch.role && patch.role !== 'admin') {
      if (!confirm('Remove your own admin access?')) return;
    }
    setActionError(null);
    setSavingId(u.id);
    try {
      await updateDoc(doc(requireDb(), 'users', u.id), patch);
    } catch (err) {
      setActionError(err instanceof Error ? err.message : 'Could not update this account.');
    } finally {
      setSavingId(null);
    }
  }

  return (
    <>
      <header>
        <h1>{isAdmin ? 'Users' : 'My customers'}</h1>
      </header>
      {!isAdmin && (
        <p className="muted small" style={{ marginTop: -10 }}>Operators linked to your dealership by ROBOTRAC.</p>
      )}
      {error && <div className="error">{error}</div>}
      {actionError && <div className="error">{actionError}</div>}
      {loading ? (
        <Loading />
      ) : users.length === 0 ? (
        <Empty>No users yet.</Empty>
      ) : (
        <div className="card table-wrap">
          <table>
            <thead>
              <tr><th>Name</th><th>Email</th><th>Mobile</th><th>Role</th>{isAdmin && <th>Dealer</th>}<th>Joined</th></tr>
            </thead>
            <tbody>
              {users.map((u) => (
                <tr key={u.id}>
                  <td><b>{u.name}</b></td>
                  <td>{u.email}</td>
                  <td>{u.phone || '—'}</td>
                  <td>
                    {isAdmin ? (
                      <select disabled={savingId === u.id} value={u.role} onChange={(e) => update(u, { role: e.target.value as Role })}>
                        <option value="operator">Operator</option>
                        <option value="dealer">Dealer</option>
                        <option value="admin">Admin</option>
                      </select>
                    ) : (
                      u.role
                    )}
                  </td>
                  {isAdmin && (
                    <td>
                      {u.role === 'operator' ? (
                        <select disabled={savingId === u.id} value={u.dealerUid ?? ''} onChange={(e) => update(u, { dealerUid: e.target.value || null })}>
                          <option value="">— none —</option>
                          {dealers.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
                        </select>
                      ) : '—'}
                    </td>
                  )}
                  <td>{dateTime(u.createdAt)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {isAdmin && (
        <p className="muted small" style={{ marginTop: 14 }}>
          Assign a dealer before the operator saves fields or jobs — records keep the dealer they were created with.
        </p>
      )}
    </>
  );
}
