"use client";
export default function ErrorPage({ reset }: { reset: () => void }) {
  return <div className="stack"><h1>Seite vorübergehend nicht verfügbar</h1><p>Bitte versuche es erneut.</p><button onClick={reset}>Erneut versuchen</button></div>;
}
