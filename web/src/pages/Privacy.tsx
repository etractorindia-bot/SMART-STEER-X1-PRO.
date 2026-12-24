import { Link } from 'react-router-dom';
import policy from '../legal/privacy.json';
import { contact } from '../lib/firebase';

export default function Privacy() {
  const how = contact.email || 'the contact form on this website';
  return (
    <main className="legal">
      <Link to="/">← RT Smart Steer X1 PRO</Link>
      <h1>{policy.title}</h1>
      <p className="muted">Last updated: {policy.updated}</p>
      <p>{policy.intro}</p>
      {policy.sections.map((s) => (
        <section key={s.title}>
          <h2>{s.title}</h2>
          <ul>{s.items.map((i) => <li key={i}>{i.replace('{contact}', how)}</li>)}</ul>
        </section>
      ))}
      <Link className="btn" to="/delete-account">Delete my account</Link>
    </main>
  );
}
