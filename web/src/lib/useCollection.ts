import { useEffect, useState } from 'react';
import { collection, onSnapshot, query, where, type QueryConstraint } from 'firebase/firestore';
import { db } from './firebase';
import { useAuth } from './auth';
import type { UserProfile } from './types';

/**
 * Live list of a collection, scoped to what the signed-in role may read:
 * admin → everything, dealer → their customers, operator → own records.
 * (The security rules enforce the same thing server-side.)
 */
export function scopeFor(profile: UserProfile | null, ownerField = 'ownerUid'): QueryConstraint[] | null {
  if (!profile) return null;
  if (profile.role === 'admin') return [];
  if (profile.role === 'dealer') return [where('dealerUid', '==', profile.id)];
  return [where(ownerField, '==', profile.id)];
}

export function useCollection<T extends { id: string }>(
  name: string,
  constraints: QueryConstraint[] | null,
  key = '',
) {
  const [items, setItems] = useState<T[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!db || constraints === null) {
      setLoading(false);
      return;
    }
    setLoading(true);
    return onSnapshot(
      query(collection(db, name), ...constraints),
      (snap) => {
        setItems(snap.docs.map((d) => ({ id: d.id, ...d.data() }) as T));
        setLoading(false);
        setError(null);
      },
      (e) => {
        setError(e.message);
        setLoading(false);
      },
    );
    // `key` identifies the constraint set; QueryConstraint objects are not comparable.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [name, key, constraints === null]);

  return { items, loading, error };
}

/** Convenience: role-scoped live collection. */
export function useScoped<T extends { id: string }>(name: string, ownerField = 'ownerUid') {
  const { profile } = useAuth();
  const constraints = scopeFor(profile, ownerField);
  return useCollection<T>(name, constraints, `${profile?.id}:${profile?.role}`);
}

/** Re-render every `ms` so "x seconds ago" and online badges stay fresh. */
export function useNow(ms = 5000): number {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), ms);
    return () => clearInterval(t);
  }, [ms]);
  return now;
}
