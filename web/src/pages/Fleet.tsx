import { useNow, useScoped } from '../lib/useCollection';
import { ago, isOnline, pct } from '../lib/format';
import type { Device } from '../lib/types';
import FieldMini from '../components/FieldMini';
import { Empty, Loading, Progress, StateBadge } from '../components/ui';

export default function Fleet() {
  const now = useNow(2000);
  const { items, loading, error } = useScoped<Device>('devices');
  const sorted = [...items].sort(
    (a, b) => Number(isOnline(b.lastSeen, now)) - Number(isOnline(a.lastSeen, now)) || a.name.localeCompare(b.name),
  );

  return (
    <>
      <header>
        <h1>Simulation fleet</h1>
        <span className="muted small">Prototype simulation updates only — not real vehicle location or speed</span>
      </header>
      {error && <div className="error">{error}</div>}
      {loading ? (
        <Loading />
      ) : sorted.length === 0 ? (
        <Empty>
          No simulation devices yet. In the Android app open <b>Account</b>, sign in and activate a licence key.
        </Empty>
      ) : (
        <div className="grid cards">
          {sorted.map((d) => {
            const online = isOnline(d.lastSeen, now);
            return (
              <div className="card device" key={d.id}>
                <div className="row" style={{ marginBottom: 10 }}>
                  <div>
                    <b>{d.name}</b>
                    <div className="muted small">{d.fieldName || 'No field'} · {ago(d.lastSeen, now)} · SIMULATION</div>
                  </div>
                  <div className="spacer" />
                  {online ? <StateBadge state={d.state} /> : <span className="badge grey">OFFLINE</span>}
                </div>
                <FieldMini
                  field={d.field}
                  passesDone={Math.max(0, (d.pass ?? 1) - 1)}
                  x={d.x}
                  y={d.y}
                  heading={d.heading}
                  working={online && d.working}
                />
                <div style={{ marginTop: 12 }}><Progress value={d.progress} /></div>
                <div className="stats">
                  <div><b>{pct(d.progress)}</b><span>Progress</span></div>
                  <div><b>{d.pass ?? 0}/{d.passCount ?? 0}</b><span>Pass</span></div>
                  <div><b>{online && d.state === 'running' ? (d.speedKmh ?? 0).toFixed(1) : '0.0'}</b><span>Simulated km/h</span></div>
                </div>
                <div className="muted small" style={{ marginTop: 10 }}>
                  Licence <span className="mono">{d.licenceKey}</span>
                  {d.appVersion && <> · App {d.appVersion}</>}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </>
  );
}
