import { useState, type FormEvent } from 'react';
import { addDoc, collection, deleteDoc, doc, serverTimestamp, updateDoc } from 'firebase/firestore';
import { useAuth } from '../lib/auth';
import { requireDb } from '../lib/firebase';
import { useScoped } from '../lib/useCollection';
import { acres, dateTime } from '../lib/format';
import type { FieldDoc, FieldSetup } from '../lib/types';
import FieldMini, { passLines } from '../components/FieldMini';
import { Empty, Loading, Modal } from '../components/ui';

const LIMITS: Record<keyof FieldSetup, [string, number, number, string]> = {
  length: ['Length', 0.5, 5000, 'm'],
  width: ['Width', 0.5, 5000, 'm'],
  implementWidth: ['Implement width', 0.3, 30, 'm'],
  headland: ['Headland', 0, 100, 'm'],
  overlapPercent: ['Overlap', 0, 50, '%'],
  minTurnRadius: ['Min. turn radius', 0, 30, 'm'],
};
const KEYS = Object.keys(LIMITS) as (keyof FieldSetup)[];
const DEFAULTS: FieldSetup = { length: 100, width: 60, implementWidth: 1.8, headland: 10, overlapPercent: 5, minTurnRadius: 3.5 };

function validate(f: FieldSetup): string | null {
  for (const k of KEYS) {
    const [label, lo, hi, unit] = LIMITS[k];
    if (!Number.isFinite(f[k]) || f[k] < lo || f[k] > hi) return `${label} must be ${lo}–${hi} ${unit}`;
  }
  if (f.length - 2 * f.headland <= 0.5) return 'Headlands leave no room along the length';
  if (f.width - 2 * f.headland < f.implementWidth) return 'Field too narrow for implement + headlands';
  return null;
}

export default function Fields() {
  const { profile } = useAuth();
  const { items, loading, error } = useScoped<FieldDoc>('fields');
  const [editing, setEditing] = useState<FieldDoc | 'new' | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);
  const [deleting, setDeleting] = useState<string | null>(null);
  const fields = [...items].sort((a, b) => a.name.localeCompare(b.name));

  async function remove(f: FieldDoc) {
    if (!confirm(`Delete field "${f.name}"?`)) return;
    setActionError(null);
    setDeleting(f.id);
    try {
      await deleteDoc(doc(requireDb(), 'fields', f.id));
    } catch (err) {
      setActionError(err instanceof Error ? err.message : 'Could not delete the field.');
    } finally {
      setDeleting(null);
    }
  }

  return (
    <>
      <header>
        <h1>Fields</h1>
        <div className="spacer" />
        <button className="btn" onClick={() => setEditing('new')}>+ New field</button>
      </header>
      <p className="muted small" style={{ marginTop: -10 }}>
        Saved fields can be loaded on the tractor from the Android app (Field setup → Cloud fields).
      </p>
      {error && <div className="error">{error}</div>}
      {actionError && <div className="error">{actionError}</div>}
      {loading ? (
        <Loading />
      ) : fields.length === 0 ? (
        <Empty>No fields saved yet.</Empty>
      ) : (
        <div className="grid cards">
          {fields.map((f) => (
            <div className="card device" key={f.id}>
              <div className="row" style={{ marginBottom: 10 }}>
                <div>
                  <b>{f.name}</b>
                  <div className="muted small">{f.length} × {f.width} m · {acres(f.length * f.width)}</div>
                </div>
                <div className="spacer" />
                <span className="badge blue">{passLines(f).length} passes</span>
              </div>
              <FieldMini field={f} />
              <div className="row small" style={{ marginTop: 10 }}>
                <span className="muted">Implement {f.implementWidth} m · headland {f.headland} m · {dateTime(f.updatedAt ?? f.createdAt)}</span>
                <div className="spacer" />
                {f.ownerUid === profile?.id && (
                  <button className="btn ghost small" onClick={() => setEditing(f)}>Edit</button>
                )}
                {(f.ownerUid === profile?.id || profile?.role === 'admin') && (
                  <button className="btn danger small" disabled={deleting === f.id} onClick={() => remove(f)}>
                    {deleting === f.id ? 'Deleting…' : 'Delete'}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
      {editing && <FieldEditor field={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </>
  );
}

function FieldEditor({ field, onClose }: { field: FieldDoc | null; onClose(): void }) {
  const { profile } = useAuth();
  const [name, setName] = useState(field?.name ?? '');
  const [setup, setSetup] = useState<FieldSetup>(() =>
    field ? Object.fromEntries(KEYS.map((k) => [k, field[k]])) as unknown as FieldSetup : DEFAULTS,
  );
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  async function save(e: FormEvent) {
    e.preventDefault();
    const problem = name.trim() ? validate(setup) : 'Enter a field name';
    if (problem) return setError(problem);
    if (!profile) return;
    setBusy(true);
    try {
      const db = requireDb();
      if (field) {
        await updateDoc(doc(db, 'fields', field.id), { name: name.trim(), ...setup, updatedAt: serverTimestamp() });
      } else {
        await addDoc(collection(db, 'fields'), {
          name: name.trim(),
          ...setup,
          ownerUid: profile.id,
          dealerUid: profile.dealerUid ?? null,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }
      onClose();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not save');
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal title={field ? 'Edit field' : 'New field'} onClose={onClose}>
      <form className="form" onSubmit={save}>
        <label className="field">Field name<input value={name} onChange={(e) => setName(e.target.value)} maxLength={80} required /></label>
        <div className="two">
          {KEYS.map((k) => (
            <label className="field" key={k}>
              {LIMITS[k][0]} ({LIMITS[k][3]})
              <input
                type="number"
                step="any"
                value={Number.isFinite(setup[k]) ? setup[k] : ''}
                onChange={(e) => setSetup({ ...setup, [k]: e.target.value === '' ? NaN : Number(e.target.value) })}
              />
            </label>
          ))}
        </div>
        <div className="device"><FieldMini field={validate(setup) ? undefined : setup} /></div>
        {error && <div className="error">{error}</div>}
        <button className="btn" disabled={busy}>{busy ? 'Saving…' : 'Save field'}</button>
      </form>
    </Modal>
  );
}
