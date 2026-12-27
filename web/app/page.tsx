import Link from "next/link";

const highlights = [
  { number: "01", title: "Today & streaks", copy: "Keep habits, goals, and everyday items in one gentle daily check-in." },
  { number: "02", title: "Natural-language quick add", copy: "Capture an intention in plain words and keep moving." },
  { number: "03", title: "Focus timer", copy: "Pair a Pomodoro-style focus and rest rhythm with a habit or goal." },
  { number: "04", title: "Spending & budgets", copy: "Notice spending by category and set weekly or monthly boundaries." },
  { number: "05", title: "Local-first sync", copy: "Keep your data close; connect an optional Supabase project when you want sync." },
  { number: "06", title: "iPhone shortcuts", copy: "Log expenses with Shortcuts and Back Tap on supported iPhones." },
  { number: "07", title: "Make it your own", copy: "Shape routines, schedules, focus length, category limits, theme, and your personal brief around your real life." },
];

export default function LandingPage() {
  return (
    <main className="landing">
      <header className="site-nav">
        <Link href="/" className="brand" aria-label="ResoDeck home"><span className="brand-mark">r.</span> resodeck</Link>
        <nav aria-label="Main navigation">
          <a href="#approach">Features</a>
          <a href="#open-source">Open source</a>
          <Link className="nav-login" href="/app">Open Web App <span aria-hidden="true">↗</span></Link>
        </nav>
      </header>

      <section className="hero">
        <div className="hero-copy">
          <span className="eyebrow"><span className="eyebrow-dot" /> A quieter kind of progress</span>
          <h1>Make room for<br /><em>what matters.</em></h1>
          <p className="hero-lede">Offline-first habits, goals, and expenses across iPhone, Mac, and Web — 100% open source.</p>
          <div className="hero-actions">
            <Link href="/app" className="button button-dark">Open Web App <span className="button-arrow">↗</span></Link>
            <a className="hero-note" href="https://github.com/param20h/ResoDeck" target="_blank" rel="noreferrer">Star ResoDeck on GitHub ↗</a>
          </div>
          <div className="hero-footnote"><span className="footline" /> A slower, more human dashboard</div>
        </div>
        <div className="hero-art" aria-label="Preview of your personal ResoDeck dashboard">
          <div className="art-sun" />
          <div className="art-leaf leaf-one" />
          <div className="art-leaf leaf-two" />
          <div className="preview-shell">
            <div className="preview-card">
              <div className="preview-top"><span className="preview-date">MONDAY, MAY 20</span><span className="preview-avatar">S</span></div>
              <p className="preview-greeting">A good day<br />to begin again.</p>
              <div className="preview-line" />
              <div className="preview-habit"><span className="preview-check checked">✓</span><span>Read a few pages</span><small>4 day rhythm</small></div>
              <div className="preview-habit"><span className="preview-check" /><span>Step outside</span><small>just 10 minutes</small></div>
              <div className="preview-habit"><span className="preview-check" /><span>Make something</span><small>for the joy of it</small></div>
              <div className="preview-spend"><div><small>THIS WEEK</small><strong>₹84.20</strong></div><span className="spend-spark">⌁</span></div>
            </div>
          </div>
          <div className="art-caption"><span className="caption-orbit" /> A little more in tune, every day</div>
        </div>
      </section>

      <section id="approach" className="approach">
        <div className="section-intro">
          <span className="eyebrow"><span className="eyebrow-dot" /> Made for the everyday</span>
          <h2>Small things add<br />up to a <em>full life.</em></h2>
        </div>
        <div className="approach-list">
          {highlights.map((item) => (
            <article className="approach-item" key={item.number}>
              <span className="item-number">{item.number}</span>
              <div><h3>{item.title}</h3><p>{item.copy}</p></div>
              <span className="item-arrow" aria-hidden="true">↗</span>
            </article>
          ))}
        </div>
      </section>

      <section className="approach">
        <div className="section-intro">
          <span className="eyebrow"><span className="eyebrow-dot" /> Architecture &amp; privacy</span>
          <h2>Your data stays<br />close to <em>home.</em></h2>
        </div>
        <div className="approach-list">
          <article className="approach-item"><span className="item-number">01</span><div><h3>Local-first by design</h3><p>Native data lives in SwiftData and the web client keeps a browser-local copy, so the core experience does not require an account.</p></div></article>
          <article className="approach-item"><span className="item-number">02</span><div><h3>Optional Supabase sync</h3><p>Use your own Supabase project for email sign-in, Postgres storage, and Realtime updates. Row-level security scopes data to its owner.</p></div></article>
          <article className="approach-item"><span className="item-number">03</span><div><h3>No required cloud lock-in</h3><p>Export your data as JSON or CSV, self-host the web client, or keep the apps entirely local.</p></div></article>
        </div>
      </section>

      <section id="open-source" className="approach">
        <div className="section-intro">
          <span className="eyebrow"><span className="eyebrow-dot" /> Open source, open door</span>
          <h2>Make it yours.<br /><em>Build together.</em></h2>
        </div>
        <div className="approach-list">
          <article className="approach-item"><span className="item-number">↗</span><div><h3>Read the project guide</h3><p>Set up the Apple apps, optional Supabase sync, and web client from the repository README.</p></div><a className="item-arrow" href="https://github.com/param20h/ResoDeck#readme" target="_blank" rel="noreferrer" aria-label="Open README">↗</a></article>
          <article className="approach-item"><span className="item-number">↗</span><div><h3>Self-host the web app</h3><p>Run the Next.js client with your own Supabase URL and publishable key.</p></div><a className="item-arrow" href="https://github.com/param20h/ResoDeck#web-app" target="_blank" rel="noreferrer" aria-label="Open self-hosting setup">↗</a></article>
          <article className="approach-item"><span className="item-number">MIT</span><div><h3>Use and contribute freely</h3><p>ResoDeck is released under the MIT License. Issues and pull requests are welcome.</p></div><a className="item-arrow" href="https://github.com/param20h/ResoDeck/blob/main/LICENSE" target="_blank" rel="noreferrer" aria-label="Read the MIT License">↗</a></article>
        </div>
      </section>

      <section className="closing">
        <span className="eyebrow"><span className="eyebrow-dot" /> Your next chapter, at your pace</span>
        <h2>Begin where<br /><em>you are.</em></h2>
        <Link href="/app" className="button button-light">Step inside <span className="button-arrow">↗</span></Link>
        <p>Try the web app, make it yours, and star the open-source project on GitHub.</p>
        <a className="closing-star-link" href="https://github.com/param20h/ResoDeck" target="_blank" rel="noreferrer">Star ResoDeck on GitHub ↗</a>
      </section>

      <footer className="site-footer"><Link href="/" className="brand"><span className="brand-mark">r.</span> resodeck</Link><span>A gentle place to keep going.</span><span>© {new Date().getFullYear()} ResoDeck</span></footer>
    </main>
  );
}
