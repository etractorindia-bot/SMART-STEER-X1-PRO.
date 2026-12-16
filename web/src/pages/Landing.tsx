import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { addDoc, collection, serverTimestamp } from 'firebase/firestore';
import { contact, db } from '../lib/firebase';
import { LANGS, TEXT, useLang, type Lang, type SiteText } from '../lib/i18n';
import FieldMini, { passLines } from '../components/FieldMini';

const FEATURE_ICONS = ['↕', '↺', '▦', '📡', '🧾', '🔑'];
const DEMO_FIELD = { length: 100, width: 60, implementWidth: 6, headland: 8, overlapPercent: 5, minTurnRadius: 3 };
const DEMO_LINES = passLines(DEMO_FIELD);
const digits = (s: string) => s.replace(/\D/g, '');

export default function Landing() {
  const [lang, setLang] = useLang();
  const t = TEXT[lang];
  const wa = digits(contact.phone);

  return (
    <>
      <nav className="site-nav">
        <img src="/logo.png" alt="RT Smart Steer X1 PRO" />
        <b>ROBOTRAC</b>
        <div className="links">
          <a href="#features">{t.nav.features}</a>
          <a href="#how">{t.nav.how}</a>
          <a href="#specs">{t.nav.specs}</a>
          <a href="#faq">{t.nav.faq}</a>
          <a href="#contact">{t.nav.contact}</a>
        </div>
        <div className="spacer" />
        <select className="lang" aria-label="Language" value={lang} onChange={(e) => setLang(e.target.value as Lang)}>
          {LANGS.map((l) => <option key={l.id} value={l.id}>{l.label}</option>)}
        </select>
        <Link className="btn ghost small" to="/login">{t.nav.login}</Link>
        <a className="btn small red hide-xs" href="#contact">{t.nav.demo}</a>
      </nav>

      <header className="hero">
        <div className="hero-grid">
          <div>
            <div className="eyebrow">{t.hero.eyebrow}</div>
            <h1>
              {t.hero.l1}<br />{t.hero.l2} <em>{t.hero.l3}</em>
            </h1>
            <p className="lead">{t.hero.lead}</p>
            <p className="prototype-notice" role="note">
              {lang === 'mr' ? 'अभियांत्रिकी प्रोटोटाइप: सिम्युलेशनसाठी. प्रत्यक्ष ट्रॅक्टरचे नियंत्रण किंवा RTK कनेक्शन उपलब्ध नाही.'
                : lang === 'hi' ? 'इंजीनियरिंग प्रोटोटाइप: केवल सिमुलेशन। वास्तविक ट्रैक्टर नियंत्रण या RTK कनेक्शन उपलब्ध नहीं है।'
                : 'Engineering prototype: simulation only. No live tractor steering or RTK connection.'}
            </p>
            <div className="row" style={{ marginTop: 24 }}>
              <a className="btn red" href="#contact">{t.hero.demo}</a>
              <a className="btn ghost" href="#contact">{t.hero.dealer}</a>
            </div>
            <div className="pill-row">
              {t.hero.pills.map((p) => <span className="pill" key={p}>{p}</span>)}
            </div>
          </div>
          <img className="shot" src="/splash.png" alt="RT Smart Steer X1 PRO" />
        </div>
      </header>

      <section className="block" id="features">
        <div className="eyebrow">{t.features.eyebrow}</div>
        <h2>{t.features.title}</h2>
        <div className="features">
          {t.features.items.map((f, i) => (
            <div className="card feature" key={f.title}>
              <div className="icon" aria-hidden>{FEATURE_ICONS[i]}</div>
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
              <div className="eyebrow">{t.how.eyebrow}</div>
              <h2>{t.how.title}</h2>
              <div className="steps">
                {t.how.steps.map((s) => (
                  <div className="card" key={s.title}>
                    <h3>{s.title}</h3>
                    <p className="muted small">{s.text}</p>
                  </div>
                ))}
              </div>
            </div>
            <div className="card device">
              <div className="row" style={{ marginBottom: 10 }}>
                <b>{t.how.example}</b>
                <div className="spacer" />
                <span className="badge green"><span className="dot" />{t.how.working}</span>
              </div>
              <FieldMini field={DEMO_FIELD} passesDone={4} x={DEMO_LINES[4]} y={60} heading={Math.PI / 2} working />
              <div className="stats">
                <div><b>1.48 ac</b><span>{t.how.field}</span></div>
                <div><b>{DEMO_LINES.length}</b><span>{t.how.passes}</span></div>
                <div><b>{(DEMO_LINES[1] - DEMO_LINES[0]).toFixed(1)} m</b><span>{t.how.spacing}</span></div>
              </div>
            </div>
          </div>
        </section>
      </div>

      <section className="block" id="specs">
        <div className="eyebrow">{t.specs.eyebrow}</div>
        <h2>{t.specs.title}</h2>
        <div className="card table-wrap specs" style={{ marginTop: 20 }}>
          <table>
            <tbody>
              {t.specs.rows.map(([k, v]) => <tr key={k}><td>{k}</td><td>{v}</td></tr>)}
            </tbody>
          </table>
        </div>
      </section>

      <div className="band">
        <section className="block" id="faq">
          <div className="eyebrow">{t.faq.eyebrow}</div>
          <h2>{t.faq.title}</h2>
          <div className="faq">
            {t.faq.items.map((q) => (
              <details className="card" key={q.title}>
                <summary>{q.title}</summary>
                <p className="muted">{q.text}</p>
              </details>
            ))}
          </div>
        </section>
      </div>

      <section className="block" id="contact">
        <div className="contact-grid">
          <div>
            <div className="eyebrow">{t.contact.eyebrow}</div>
            <h2>{t.contact.title}</h2>
            <p className="muted">{t.contact.lead}</p>
            <ul className="checks">
              {t.contact.points.map((p) => <li key={p}>{p}</li>)}
            </ul>
            {contact.phone && <p>📞 <a href={`tel:${digits(contact.phone)}`}>{contact.phone}</a></p>}
            {contact.email && <p>✉ <a href={`mailto:${contact.email}`}>{contact.email}</a></p>}
          </div>
          <EnquiryForm t={t.contact} key={lang} />
        </div>
      </section>

      <footer className="site">
        © {new Date().getFullYear()} ROBOTRAC · RT Smart Steer X1 PRO · <Link to="/login">{t.footer}</Link>
      </footer>

      {wa.length >= 10 && (
        <a
          className="wa"
          href={`https://wa.me/${wa}?text=${encodeURIComponent('Hello ROBOTRAC, I want to know about RT Smart Steer X1 PRO.')}`}
          target="_blank"
          rel="noreferrer"
          aria-label={t.contact.whatsapp}
        >
          💬 <span>{t.contact.whatsapp}</span>
        </a>
      )}
    </>
  );
}

function EnquiryForm({ t }: { t: SiteText['contact'] }) {
  const [sent, setSent] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const value = (k: string) => String(f.get(k) ?? '').trim();
    if (value('name').length < 2 || digits(value('phone')).length < 7) return setError(t.errRequired);
    if (!db) return setError(t.errOffline);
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
      setError(t.errSend);
    } finally {
      setBusy(false);
    }
  }

  if (sent) {
    return (
      <div className="card">
        <h3>{t.thanks}</h3>
        <p className="muted">{t.thanksText}</p>
      </div>
    );
  }

  return (
    <form className="card form" onSubmit={submit}>
      <div className="two">
        <label className="field">{t.name} *<input name="name" autoComplete="name" required /></label>
        <label className="field">{t.mobile} *<input name="phone" type="tel" autoComplete="tel" required /></label>
      </div>
      <div className="two">
        <label className="field">{t.email}<input name="email" type="email" autoComplete="email" /></label>
        <label className="field">{t.village}<input name="village" /></label>
      </div>
      <label className="field">
        {t.interest}
        <select name="type" defaultValue="demo">
          <option value="demo">{t.optDemo}</option>
          <option value="dealer">{t.optDealer}</option>
          <option value="support">{t.optSupport}</option>
        </select>
      </label>
      <label className="field">{t.message}<textarea name="message" rows={3} /></label>
      {error && <div className="error">{error}</div>}
      <button className="btn red" disabled={busy}>{busy ? t.sending : t.send}</button>
    </form>
  );
}
