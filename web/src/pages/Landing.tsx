import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { addDoc, collection, serverTimestamp } from 'firebase/firestore';
import { contact, db } from '../lib/firebase';
import FieldMini, { passLines } from '../components/FieldMini';

const FEATURES = [
  { icon: '↕', title: 'Straight AB lines', text: 'Set field length, width, implement and overlap — the system lays out evenly spaced passes from edge to edge.' },
  { icon: '↺', title: 'Smart headland turns', text: 'U-turns or bulb turns chosen from your tractor’s turning radius, with a check that turns fit the headland.' },
  { icon: '▦', title: 'Less overlap, less waste', text: 'Accurate spacing saves seed, fertiliser, diesel and hours — every pass at true implement width.' },
  { icon: '📡', title: 'Live fleet view', text: 'Owners and dealers see every tractor’s progress, speed and worked acres from any phone or computer.' },
  { icon: '🧾', title: 'Job reports', text: 'Every job is saved with field size, passes, distance, worked area and time — ready to share on WhatsApp.' },
  { icon: '🔑', title: 'Licensed per tractor', text: 'Each kit is activated with its own licence key and linked to the owner and the dealer who installed it.' },
];

const STEPS = [
  { title: 'Enter the field', text: 'Length, width, headland and your implement width — or load a saved field.' },
  { title: 'Generate the plan', text: 'Passes and headland turns are planned instantly, with acres and estimated time.' },
  { title: 'Start the job', text: 'Follow the active guidance line pass by pass; progress is tracked live.' },
  { title: 'Share the report', text: 'Worked acres, distance and time are saved to the cloud and can be copied.' },
];

const DEMO_FIELD = { length: 100, width: 60, implementWidth: 6, headland: 8, overlapPercent: 5, minTurnRadius: 3 };
const DEMO_LINES = passLines(DEMO_FIELD);

export default function Landing() {
  return (
    <>
      <nav className="site-nav">
        <img src="/logo.png" alt="RT Smart Steer X1 PRO" />
        <b>ROBOTRAC</b>
        <div className="links">
          <a href="#features">Features</a>
          <a href="#how">How it works</a>
          <a href="#specs">Specifications</a>
          <a href="#contact">Contact</a>
        </div>
        <div className="spacer" />
        <Link className="btn ghost small" to="/login">Login</Link>
        <a className="btn small red" href="#contact">Book a demo</a>
      </nav>

      <header className="hero">
        <div className="hero-grid">
          <div>
            <div className="eyebrow">Automatic tractor guidance system</div>
            <h1>
              Straight lines.<br />Every pass. <em>Every acre.</em>
            </h1>
            <p className="lead">
              RT Smart Steer X1 PRO plans your field into perfectly spaced AB lines with headland turns,
              guides each pass and reports worked acres — built by ROBOTRAC for Indian farms.
            </p>
            <div className="row" style={{ marginTop: 24 }}>
              <a className="btn red" href="#contact">Book a field demo</a>
              <a className="btn ghost" href="#contact">Become a dealer</a>
            </div>
            <div className="pill-row">
              <span className="pill">Works with any implement width</span>
              <span className="pill">Acres &amp; hectares</span>
              <span className="pill">Android tablet</span>
              <span className="pill">Live fleet dashboard</span>
            </div>
          </div>
          <img className="shot" src="/splash.png" alt="RT Smart Steer X1 PRO screen" />
        </div>
      </header>

      <section className="block" id="features">
        <div className="eyebrow">Why X1 PRO</div>
        <h2>Everything the operator and the owner need</h2>
        <div className="features">
          {FEATURES.map((f) => (
            <div className="card feature" key={f.title}>
              <div className="icon" aria-hidden>{f.icon}</div>
              <h3>{f.title}</h3>
              <p className="muted">{f.text}</p>
            </div>
          ))}
        </div>
      </section>

      <div className="band">
        <section className="block" id="how">
          <div className="hero-grid" style={{ alignItems: 'start' }}>
            <div>
              <div className="eyebrow">How it works</div>
              <h2>From empty field to finished job in four steps</h2>
              <div className="steps">
                {STEPS.map((s) => (
                  <div className="card" key={s.title}>
                    <h3>{s.title}</h3>
                    <p className="muted small">{s.text}</p>
                  </div>
                ))}
              </div>
            </div>
            <div className="card device">
              <div className="row" style={{ marginBottom: 10 }}>
                <b>Example plan · 100 × 60 m</b>
                <div className="spacer" />
                <span className="badge green"><span className="dot" />WORKING</span>
              </div>
              <FieldMini field={DEMO_FIELD} passesDone={4} x={DEMO_LINES[4]} y={60} heading={Math.PI / 2} working />
              <div className="stats">
                <div><b>1.48 ac</b><span>Field</span></div>
                <div><b>{DEMO_LINES.length}</b><span>Passes</span></div>
                <div><b>{(DEMO_LINES[1] - DEMO_LINES[0]).toFixed(1)} m</b><span>Spacing</span></div>
              </div>
            </div>
          </div>
        </section>
      </div>

      <section className="block" id="specs">
        <div className="eyebrow">Specifications</div>
        <h2>Guidance software</h2>
        <div className="card table-wrap specs" style={{ marginTop: 20 }}>
          <table>
            <tbody>
              <tr><td>Guidance pattern</td><td>Straight AB lines, serpentine (back-and-forth)</td></tr>
              <tr><td>Headland turns</td><td>U-turn or bulb (omega) turn, automatic from minimum turning radius</td></tr>
              <tr><td>Field size</td><td>Up to 5 km × 5 km, up to 2,000 passes</td></tr>
              <tr><td>Implement width</td><td>0.3 m – 30 m, overlap 0 – 50 %</td></tr>
              <tr><td>Units</td><td>Metres, acres, hectares, km/h</td></tr>
              <tr><td>Display</td><td>Android phone or tablet, landscape, screen stays on</td></tr>
              <tr><td>Cloud</td><td>Live fleet, saved fields, job reports, licences, dealer accounts</td></tr>
            </tbody>
          </table>
        </div>
      </section>

      <div className="band">
        <section className="block" id="contact">
          <div className="contact-grid">
            <div>
              <div className="eyebrow">Contact</div>
              <h2>See it working on your field</h2>
              <p className="muted">
                Leave your number and our team will call you to arrange a demo, dealer partnership or support.
              </p>
              <ul className="checks">
                <li>Free demonstration on your own field</li>
                <li>Dealer and service partnerships across India</li>
                <li>Installation, training and support for every kit</li>
              </ul>
              {contact.phone && <p>📞 <a href={`tel:${contact.phone.replace(/\s/g, '')}`}>{contact.phone}</a></p>}
              {contact.email && <p>✉ <a href={`mailto:${contact.email}`}>{contact.email}</a></p>}
            </div>
            <EnquiryForm />
          </div>
        </section>
      </div>

      <footer className="site">
        © {new Date().getFullYear()} ROBOTRAC · RT Smart Steer X1 PRO ·{' '}
        <Link to="/login">Owner &amp; dealer login</Link>
      </footer>
    </>
  );
}

function EnquiryForm() {
  const [sent, setSent] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const value = (k: string) => String(f.get(k) ?? '').trim();
    if (value('name').length < 2 || value('phone').replace(/\D/g, '').length < 7) {
      setError('Please enter your name and a valid phone number.');
      return;
    }
    if (!db) {
      setError('Online form is not active yet — please call or email us.');
      return;
    }
    setBusy(true);
    setError('');
    try {
      await addDoc(collection(db, 'enquiries'), {
        name: value('name').slice(0, 80),
        phone: value('phone').slice(0, 20),
        email: value('email').slice(0, 120),
        village: value('village').slice(0, 120),
        message: value('message').slice(0, 1000),
        type: value('type') || 'demo',
        status: 'new',
        createdAt: serverTimestamp(),
      });
      setSent(true);
    } catch {
      setError('Could not send. Please check your connection and try again.');
    } finally {
      setBusy(false);
    }
  }

  if (sent) {
    return (
      <div className="card">
        <h3>Thank you!</h3>
        <p className="muted">We have your details and will call you soon.</p>
      </div>
    );
  }

  return (
    <form className="card form" onSubmit={submit}>
      <div className="two">
        <label className="field">Name *<input name="name" autoComplete="name" required /></label>
        <label className="field">Mobile *<input name="phone" type="tel" autoComplete="tel" required /></label>
      </div>
      <div className="two">
        <label className="field">Email<input name="email" type="email" autoComplete="email" /></label>
        <label className="field">Village / City<input name="village" /></label>
      </div>
      <label className="field">
        I am interested in
        <select name="type" defaultValue="demo">
          <option value="demo">A field demo</option>
          <option value="dealer">Becoming a dealer</option>
          <option value="support">Support for my kit</option>
        </select>
      </label>
      <label className="field">Message<textarea name="message" rows={3} /></label>
      {error && <div className="error">{error}</div>}
      <button className="btn red" disabled={busy}>{busy ? 'Sending…' : 'Send enquiry'}</button>
    </form>
  );
}
