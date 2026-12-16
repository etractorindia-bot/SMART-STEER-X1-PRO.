import { Link } from 'react-router-dom';
import { useAuth } from '../lib/auth';
import { useNow, useScoped } from '../lib/useCollection';
import { acres, ago, hectares, isOnline, pct } from '../lib/format';
import type { Device, Job, Licence } from '../lib/types';
import { Kpi, Progress, StateBadge } from '../components/ui';

export default function Overview() {
  const { profile } = useAuth();
  const now = useNow();
  const devices = useScoped<Device>('devices');
  const jobs = useScoped<Job>('jobs');
  const canLicences = profile?.role === 'admin' || profile?.role === 'dealer';

  const online = devices.items.filter((d) => isOnline(d.lastSeen, now));
  const running = devices.items.filter((d) => d.state === 'running' && isOnline(d.lastSeen, now));
  const worked = jobs.items.reduce((s, j) => s + (j.workedAreaM2 || 0), 0);
  const completed = jobs.items.filter((j) => j.state === 'completed').length;
  const recent = [...jobs.items]
    .sort((a, b) => (b.updatedAt?.toMillis() ?? 0) - (a.updatedAt?.toMillis() ?? 0))
    .slice(0, 6);

  return (
    <>
      <header>
        <h1>Welcome, {profile?.name?.split(' ')[0]}</h1>
        <span className="muted small">Simulation records, not measured tractor operations</span>
      </header>
      <div className="grid kpi">
        <Kpi label="Simulator devices online" value={`${online.length} / ${devices.items.length}`} sub={`${running.length} simulating now`} />
        <Kpi label="Simulated acres" value={acres(worked)} sub={hectares(worked)} />
        <Kpi label="Simulations completed" value={completed} sub={`${jobs.items.length} jobs in total`} />
        {canLicences && <LicenceKpi />}
      </div>

      <div className="grid" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', marginTop: 20 }}>
        <div className="card">
          <div className="row" style={{ marginBottom: 10 }}>
            <h3 style={{ margin: 0 }}>Simulation devices</h3>
            <div className="spacer" />
            <Link to="/app/fleet" className="small">Simulation view →</Link>
          </div>
          {devices.items.length === 0 ? (
            <p className="muted small">No tractors yet. Activate a licence in the Android app to add one.</p>
          ) : (
            <table>
              <tbody>
                {devices.items.slice(0, 6).map((d) => (
                  <tr key={d.id}>
                    <td><b>{d.name}</b><div className="muted small">{ago(d.lastSeen, now)}</div></td>
                    <td>{isOnline(d.lastSeen, now) ? <StateBadge state={d.state} /> : <span className="badge grey">OFFLINE</span>}</td>
                    <td style={{ width: 120 }}><Progress value={d.progress} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
        <div className="card">
          <div className="row" style={{ marginBottom: 10 }}>
            <h3 style={{ margin: 0 }}>Recent jobs</h3>
            <div className="spacer" />
            <Link to="/app/jobs" className="small">All jobs →</Link>
          </div>
          {recent.length === 0 ? (
            <p className="muted small">Jobs appear here when a simulation starts.</p>
          ) : (
            <table>
              <tbody>
                {recent.map((j) => (
                  <tr key={j.id}>
                    <td><b>{j.fieldName}</b><div className="muted small">{ago(j.updatedAt, now)}</div></td>
                    <td>{pct(j.progress)}</td>
                    <td>{acres(j.workedAreaM2)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </div>
    </>
  );
}

function LicenceKpi() {
  const licences = useScoped<Licence>('licences', 'dealerUid');
  const active = licences.items.filter((l) => l.status === 'active').length;
  const unused = licences.items.filter((l) => l.status === 'unused').length;
  return <Kpi label="Licences" value={`${active} active`} sub={`${unused} unused`} />;
}
