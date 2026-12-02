// Maquettes uniquement : ?theme=dark|light force le theme, ?scale=1.5 simule le texte agrandi.
const p = new URLSearchParams(location.search);
if (p.get('theme')) document.documentElement.dataset.theme = p.get('theme');
if (p.get('scale')) document.documentElement.style.fontSize = (13 * Number(p.get('scale'))) + 'px';
