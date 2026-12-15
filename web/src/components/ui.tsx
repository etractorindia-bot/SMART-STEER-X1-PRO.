import { useEffect, type ReactNode } from 'react';
import type { SimState } from '../lib/types';

export function Kpi({ label, value, sub }: { label: string; value: ReactNode; sub?: ReactNode }) {
  return (
    <div className="card kpi">
      <div className="label">{label}</div>
      <div className="value">{value}</div>
      {sub && <div className="muted small">{sub}</div>}
    </div>
  );
}

const stateColor: Record<SimState, string> = {
  idle: 'grey',
  ready: 'blue',
  running: 'green',
  paused: 'amber',
  completed: 'green',
};

export function StateBadge({ state }: { state?: SimState }) {
  const s = state ?? 'idle';
  return (
    <span className={`badge ${stateColor[s]}`}>
      <span className="dot" />
      {s.toUpperCase()}
    </span>
  );
}

export function Progress({ value }: { value?: number }) {
  const v = Math.max(0, Math.min(1, value ?? 0));
  return (
    <div className="bar" aria-label={`${Math.round(v * 100)}%`}>
      <span style={{ width: `${v * 100}%` }} />
    </div>
  );
}

export function Modal({ title, onClose, children }: { title: string; onClose(): void; children: ReactNode }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);
  return (
    <div className="overlay" onClick={onClose}>
      <div className="card modal" onClick={(e) => e.stopPropagation()} role="dialog" aria-label={title}>
        <div className="row" style={{ marginBottom: 12 }}>
          <h3 style={{ margin: 0 }}>{title}</h3>
          <div className="spacer" />
          <button className="btn ghost small" onClick={onClose}>Close</button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="card empty">{children}</div>;
}

export function Loading() {
  return <div className="empty">Loading…</div>;
}
