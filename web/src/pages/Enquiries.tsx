import { useState } from 'react';
import { doc, updateDoc } from 'firebase/firestore';
import { requireDb } from '../lib/firebase';
import { useCollection } from '../lib/useCollection';
import { dateTime } from '../lib/format';
import type { Enquiry } from '../lib/types';
import { Empty, Loading } from '../components/ui';

const BADGE = { new: 'amber', contacted: 'blue', closed: 'grey' } as const;

export default function Enquiries() {
  const { items, loading, error } = useCollection<Enquiry>('enquiries', [], 'all');
  const [actionError, setActionError] = useState<string | null>(null);
  const [savingId, setSavingId] = useState<string | null>(null);
  const list = [...items].sort((a, b) => (b.createdAt?.toMillis() ?? 0) - (a.createdAt?.toMillis() ?? 0));

  async function updateStatus(id: string, status: Enquiry['status']) {
    setActionError(null);
    setSavingId(id);
    try {
      await updateDoc(doc(requireDb(), 'enquiries', id), { status });
    } catch (err) {
      setActionError(err instanceof Error ? err.message : 'Could not update the enquiry.');
    } finally {
      setSavingId(null);
    }
  }

  return (
    <>
      <header>
        <h1>Enquiries</h1>
        <span className="badge amber">{items.filter((e) => e.status === 'new').length} new</span>
      </header>
      {error && <div className="error">{error}</div>}
      {actionError && <div className="error">{actionError}</div>}
      {loading ? (
        <Loading />
      ) : list.length === 0 ? (
        <Empty>No enquiries yet. They arrive from the contact form on the website.</Empty>
      ) : (
        <div className="card table-wrap">
          <table>
            <thead>
              <tr><th>Received</th><th>Name</th><th>Mobile</th><th>Type</th><th>Village</th><th>Message</th><th>Status</th></tr>
            </thead>
            <tbody>
              {list.map((e) => (
                <tr key={e.id}>
                  <td>{dateTime(e.createdAt)}</td>
                  <td><b>{e.name}</b><div className="muted small">{e.email}</div></td>
                  <td><a href={`tel:${e.phone}`}>{e.phone}</a></td>
                  <td>{e.type}</td>
                  <td>{e.village || '—'}</td>
                  <td style={{ whiteSpace: 'normal', minWidth: 220 }}>{e.message || '—'}</td>
                  <td>
                    <select
                      className={`badge ${BADGE[e.status]}`}
                      disabled={savingId === e.id}
                      value={e.status}
                      onChange={(ev) => updateStatus(e.id, ev.target.value as Enquiry['status'])}
                    >
                      <option value="new">New</option>
                      <option value="contacted">Contacted</option>
                      <option value="closed">Closed</option>
                    </select>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}
