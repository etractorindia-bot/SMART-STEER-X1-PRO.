import { useState, type FormEvent } from 'react';
import { doc, serverTimestamp, updateDoc, writeBatch } from 'firebase/firestore';
import { useAuth } from '../lib/auth';
import { requireDb } from '../lib/firebase';
import { useCollection, useScoped } from '../lib/useCollection';
import { dateTime, newLicenceKey } from '../lib/format';
import type { Licence, UserProfile } from '../lib/types';
import { Empty, Loading, Modal } from '../components/ui';

const STATUS_BADGE = { unused: 'blue', active: 'green', revoked: 'red' } as const;

export default function Licences() {
  const { profile } = useAuth();
  const isAdmin = profile?.role === 'admin';
  const { items, loading, error } = useScoped<Licence>('licences', 'dealerUid');
  const users = useCollection<UserProfile>('users', isAdmin ? [] : null, isAdmin ? 'all' : 'none');
  const dealers = users.items.filter((u) => u.role === 'dealer');
  const nameOf = (id?: string | null) => (id ? users.items.find((u) => u.id === id)?.name ?? '—' : '—');
  const [creating, setCreating] = useState(false);
  const [filter, setFilter] = useState('');

  const list = [...items]
    .filter((l) => !filter || [l.id, l.serial, l.customerName].join(' ').toLowerCase().includes(filter.toLowerCase()))
    .sort((a, b) => (b.createdAt?.toMillis() ?? 0) - (a.createdAt?.toMillis() ?? 0));

  async function setStatus(l: Licence, status: 'unused' | 'revoked') {
    const msg = status === 'unused'
      ? `Reset ${l.id}? The tractor will need to activate again (e.g. after replacing the tablet).`
      : `Revoke ${l.id}? The tractor will stop syncing.`;
    if (!confirm(msg)) return;
    await updateDoc(doc(requireDb(), 'licences', l.id), {
      status,
      ...(status === 'unused' ? { deviceId: null, activatedBy: null, activatedAt: null } : {}),
    });
  }

  async function setDealer(l: Licence, dealerUid: string) {
    await updateDoc(doc(requireDb(), 'licences', l.id), { dealerUid: dealerUid || null });
  }

  async function setCustomer(l: Licence) {
    const name = prompt('Customer name', l.customerName ?? '');
    if (name === null) return;
    await updateDoc(doc(requireDb(), 'licences', l.id), { customerName: name.trim().slice(0, 80) });
  }

  return (
    <>
      <header>
        <h1>Licences</h1>
        <div className="spacer" />
        <input placeholder="Search key, serial, customer…" value={filter} onChange={(e) => setFilter(e.target.value)} style={{ maxWidth: 260 }} />
        {isAdmin && <button className="btn" onClick={() => setCreating(true)}>+ Generate keys</button>}
      </header>
      {error && <div className="error">{error}</div>}
      {loading ? (
        <Loading />
      ) : list.length === 0 ? (
        <Empty>{isAdmin ? 'No licences yet. Generate keys for your kits.' : 'No licences assigned to you yet.'}</Empty>
      ) : (
        <div className="card table-wrap">
          <table>
            <thead>
              <tr>
                <th>Key</th><th>Serial</th><th>Model</th><th>Status</th><th>Customer</th>
                {isAdmin && <th>Dealer</th>}<th>Activated</th><th />
              </tr>
            </thead>
            <tbody>
              {list.map((l) => (
                <tr key={l.id}>
                  <td className="mono">
                    {l.id}{' '}
                    <button className="btn ghost small" onClick={() => navigator.clipboard.writeText(l.id)} title="Copy key">⧉</button>
                  </td>
                  <td>{l.serial}</td>
                  <td>{l.model}</td>
                  <td><span className={`badge ${STATUS_BADGE[l.status]}`}>{l.status.toUpperCase()}</span></td>
                  <td>
                    <a href="#" onClick={(e) => { e.preventDefault(); setCustomer(l); }}>{l.customerName || 'Add'}</a>
                  </td>
                  {isAdmin && (
                    <td>
                      <select value={l.dealerUid ?? ''} onChange={(e) => setDealer(l, e.target.value)} style={{ minWidth: 150 }}>
                        <option value="">— none —</option>
                        {dealers.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
                      </select>
                    </td>
                  )}
                  <td>{l.status === 'active' ? <>{dateTime(l.activatedAt)}<div className="muted small">{nameOf(l.activatedBy)}</div></> : '—'}</td>
                  <td>
                    {isAdmin && (
                      <div className="row" style={{ gap: 6, flexWrap: 'nowrap' }}>
                        {l.status !== 'unused' && <button className="btn ghost small" onClick={() => setStatus(l, 'unused')}>Reset</button>}
                        {l.status !== 'revoked' && <button className="btn danger small" onClick={() => setStatus(l, 'revoked')}>Revoke</button>}
                      </div>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {creating && <Generate dealers={dealers} onClose={() => setCreating(false)} />}
    </>
  );
}

function Generate({ dealers, onClose }: { dealers: UserProfile[]; onClose(): void }) {
  const [created, setCreated] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const count = Math.min(100, Math.max(1, Number(f.get('count')) || 1));
    const prefix = String(f.get('prefix') || 'X1P').trim().toUpperCase();
    const start = Math.max(1, Number(f.get('start')) || 1);
    const model = String(f.get('model') || 'X1 PRO').trim();
    const dealerUid = String(f.get('dealer') || '') || null;
    setBusy(true);
    setError('');
    try {
      const db = requireDb();
      const batch = writeBatch(db);
      const keys: string[] = [];
      for (let i = 0; i < count; i++) {
        const key = newLicenceKey();
        keys.push(key);
        batch.set(doc(db, 'licences', key), {
          serial: `${prefix}-${String(start + i).padStart(5, '0')}`,
          model,
          status: 'unused',
          dealerUid,
          customerName: '',
          deviceId: null,
          activatedBy: null,
          activatedAt: null,
          createdAt: serverTimestamp(),
        });
      }
      await batch.commit();
      setCreated(keys);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed');
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal title="Generate licence keys" onClose={onClose}>
      {created.length ? (
        <>
          <p className="ok">{created.length} keys created.</p>
          <pre className="report">{created.join('\n')}</pre>
          <button className="btn small" onClick={() => navigator.clipboard.writeText(created.join('\n'))}>Copy all</button>
        </>
      ) : (
        <form className="form" onSubmit={submit}>
          <div className="two">
            <label className="field">How many<input name="count" type="number" min={1} max={100} defaultValue={1} /></label>
            <label className="field">Model<input name="model" defaultValue="X1 PRO" /></label>
          </div>
          <div className="two">
            <label className="field">Serial prefix<input name="prefix" defaultValue="X1P" /></label>
            <label className="field">First serial number<input name="start" type="number" min={1} defaultValue={1} /></label>
          </div>
          <label className="field">
            Assign to dealer
            <select name="dealer" defaultValue="">
              <option value="">— none —</option>
              {dealers.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
            </select>
          </label>
          {error && <div className="error">{error}</div>}
          <button className="btn" disabled={busy}>{busy ? 'Creating…' : 'Generate'}</button>
        </form>
      )}
    </Modal>
  );
}
