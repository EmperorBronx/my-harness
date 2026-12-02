// Maquettes lots 4a/4b : active la palette « Prune & Ambre » (equivalent minimal de l'activation de redesign/hub-v2.js,
// qui lui-meme depend des identifiants de la maquette interactive du Chat et n'est donc pas charge ici).
// A charger APRES hub.js (qui gere ?theme=dark|light et ?scale=1.5).
(() => {
  const root = document.documentElement;
  root.dataset.palette = 'prune-ambre';
  // Sans ?theme=..., suit la preference systeme (comme hub-v2.js) ; hub.js a deja applique ?theme s'il est present.
  if (!root.dataset.theme) {
    root.dataset.theme = matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }
})();
