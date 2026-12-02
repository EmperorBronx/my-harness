/* Hub v2 — Interactions de la maquette interactive */
(() => {
  const root = document.documentElement;
  const qs = new URLSearchParams(location.search);
  const urlTheme = qs.get('theme');
  if (urlTheme === 'dark' || urlTheme === 'light') {
    root.dataset.theme = urlTheme;
  } else {
    root.dataset.theme = matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }

  const win = document.getElementById('hub-window');
  const settings = document.getElementById('hub-settings');
  const picker = document.getElementById('model-picker');
  const modelBtn = document.getElementById('model-btn');
  const inspBtn = document.getElementById('insp-btn');

  // Helper pour groupes segmentés
  function bindSegmented(groupId, onChange) {
    const group = document.getElementById(groupId);
    if (!group) return;
    const buttons = [...group.querySelectorAll('button')];
    buttons.forEach((btn) => {
      btn.addEventListener('click', () => {
        buttons.forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
        onChange(btn.dataset.val);
      });
    });
  }

  // Thème clair / sombre
  const themeBtns = document.querySelectorAll('#seg-theme button');
  themeBtns.forEach((b) => {
    b.setAttribute('aria-pressed', String(b.dataset.val === root.dataset.theme));
  });
  bindSegmented('seg-theme', (val) => {
    root.dataset.theme = val;
  });

  // Palettes de couleurs
  const PALETTES = {
    petrol: ['#274653', '#299d8f', '#e9c46a', '#f4a261', '#e76f51'],
    forest: ['#1f332c', '#3a7d5c', '#d9cbb8', '#c9933b', '#c45a47'],
    indigo: ['#1e2438', '#4658b5', '#7c8ce0', '#cf7c4e', '#c9444c'],
    plum:   ['#2d1e2f', '#8c4a78', '#c87d92', '#d99b43', '#d15656'],
    nord:   ['#2e3440', '#4c7ca8', '#76a9c9', '#5e9e97', '#bf535c'],
    'prune-ambre': ['#2a1c2d', '#7d3f69', '#e8b0d2', '#b36a00', '#a63232'],
  };
  const paletteBtns = [...document.querySelectorAll('#palette-bar .palette-btn')];
  const headerDots = [...document.querySelectorAll('.palette-dots i')];

  function setPalette(key) {
    if (!PALETTES[key]) return;
    root.dataset.palette = key;
    paletteBtns.forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.palette === key)));
    PALETTES[key].forEach((hex, idx) => {
      if (headerDots[idx]) {
        headerDots[idx].style.background = hex;
        headerDots[idx].title = hex;
      }
    });
  }
  const urlPalette = qs.get('palette');
  // Palette par défaut : prune-ambre (les autres restent accessibles via ?palette=… ou la barre)
  setPalette(PALETTES[urlPalette] ? urlPalette : 'prune-ambre');
  paletteBtns.forEach((btn) => {
    btn.addEventListener('click', () => setPalette(btn.dataset.palette));
  });

  // Vue : Fenêtre principale / Réglages
  bindSegmented('seg-view', (val) => {
    const isSettings = val === 'settings';
    win.classList.toggle('is-hidden', isSettings);
    settings.classList.toggle('is-active', isSettings);
  });

  // État du Chat : streaming / empty / error
  const stateStreaming = document.getElementById('state-streaming');
  const stateEmpty = document.getElementById('state-empty');
  const stateError = document.getElementById('state-error');
  const composerInput = document.getElementById('composer-input');
  const btnSend = document.getElementById('btn-send');
  const btnStop = document.getElementById('btn-stop');
  const convTitle = document.getElementById('h-conv');
  const inspMsgCount = document.getElementById('insp-msg-count');
  const inspCopyMd = document.getElementById('insp-copy-md');
  const inspDelete = document.getElementById('insp-delete');
  const firstConv = document.querySelector('.conv-list .conv');

  function setChatState(state) {
    stateStreaming.hidden = state !== 'streaming';
    stateEmpty.hidden = state !== 'empty';
    stateError.hidden = state !== 'error';

    const isStreaming = state === 'streaming';
    const isEmpty = state === 'empty';
    composerInput.disabled = isStreaming;
    if (isStreaming) {
      composerInput.value = '';
      btnSend.disabled = true;
    }
    btnStop.hidden = !isStreaming;
    btnSend.hidden = isStreaming;

    if (convTitle) {
      convTitle.textContent = isEmpty ? 'Nouvelle conversation' : 'Plan de migration SwiftData';
    }
    if (inspMsgCount) {
      inspMsgCount.textContent = isEmpty ? '0' : '2';
    }
    if (firstConv) {
      if (isEmpty) firstConv.removeAttribute('aria-current');
      else firstConv.setAttribute('aria-current', 'true');
    }
    if (inspCopyMd) inspCopyMd.disabled = isEmpty;
    if (inspDelete) inspDelete.disabled = isEmpty;
  }
  bindSegmented('seg-state', setChatState);

  // Taille de fenêtre : 1280 / 900
  bindSegmented('seg-size', (val) => {
    win.classList.toggle('is-compact', val === 'compact');
  });

  // Inspecteur
  const inspClose = document.getElementById('insp-close');
  const inspScrim = document.getElementById('insp-scrim');
  function setInspector(open) {
    win.classList.toggle('has-inspector', open);
    inspBtn?.setAttribute('aria-pressed', String(open));
    inspBtn?.setAttribute('aria-label', open ? 'Masquer l’inspecteur' : 'Afficher l’inspecteur');
  }
  inspBtn?.addEventListener('click', () => {
    setInspector(!win.classList.contains('has-inspector'));
  });
  inspClose?.addEventListener('click', () => {
    setInspector(false);
    inspBtn?.focus();
  });
  inspScrim?.addEventListener('click', () => {
    setInspector(false);
  });

  // Chips d'amorce dans l'état vide
  document.querySelectorAll('.chip').forEach((chip) => {
    chip.addEventListener('click', () => {
      composerInput.value = chip.textContent.trim();
      composerInput.disabled = false;
      btnSend.disabled = false;
      composerInput.focus();
    });
  });

  // Raccourci Gérer les modèles depuis l'inspecteur
  document.getElementById('insp-open-settings')?.addEventListener('click', () => {
    document.querySelector('#seg-view button[data-val="settings"]')?.click();
  });

  // Sélecteur de modèle
  if (modelBtn && picker) {
    modelBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      const open = picker.classList.toggle('is-open');
      modelBtn.setAttribute('aria-expanded', String(open));
    });

    picker.querySelectorAll('.pick-item').forEach((item) => {
      item.addEventListener('click', () => {
        picker.querySelectorAll('.pick-item').forEach((i) => {
          i.setAttribute('aria-checked', 'false');
          const chk = i.querySelector('.chk');
          if (chk) chk.textContent = '';
        });
        item.setAttribute('aria-checked', 'true');
        const chk = item.querySelector('.chk');
        if (chk) chk.textContent = '✓';

        const name = item.querySelector('.nm')?.textContent || 'Claude Sonnet';
        const dotClass = item.dataset.prov || 'is-anthropic';
        modelBtn.querySelector('.model-label').textContent = name;
        const dot = modelBtn.querySelector('.prov-dot');
        dot.className = 'prov-dot ' + dotClass;
        composerInput.placeholder = `Écrire un message à ${name}…`;

        const inspModel = document.getElementById('insp-model');
        const inspProv = document.getElementById('insp-prov');
        if (inspModel) inspModel.textContent = name;
        if (inspProv) {
          inspProv.textContent = dotClass === 'is-openai' ? 'OpenAI' : dotClass === 'is-gemini' ? 'Google Gemini' : 'Anthropic';
        }

        picker.classList.remove('is-open');
        modelBtn.setAttribute('aria-expanded', 'false');
      });
    });

    document.addEventListener('click', (e) => {
      if (!picker.contains(e.target) && !modelBtn.contains(e.target)) {
        picker.classList.remove('is-open');
        modelBtn.setAttribute('aria-expanded', 'false');
      }
    });

    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && picker.classList.contains('is-open')) {
        picker.classList.remove('is-open');
        modelBtn.setAttribute('aria-expanded', 'false');
        modelBtn.focus();
      }
    });
  }

  // Bouton Réglages dans la sidebar
  document.getElementById('open-settings')?.addEventListener('click', () => {
    document.querySelector('#seg-view button[data-val="settings"]')?.click();
  });

  // Disclosure Modèles dans Réglages
  document.querySelectorAll('.disclosure').forEach((btn) => {
    btn.addEventListener('click', () => {
      const target = document.getElementById(btn.getAttribute('aria-controls'));
      if (!target) return;
      const expanded = btn.getAttribute('aria-expanded') === 'true';
      btn.setAttribute('aria-expanded', String(!expanded));
      target.hidden = expanded;
    });
  });

  // Switches dans Réglages
  document.querySelectorAll('.switch').forEach((sw) => {
    sw.addEventListener('click', () => {
      const checked = sw.getAttribute('aria-checked') === 'true';
      sw.setAttribute('aria-checked', String(!checked));
      sw.closest('.model-row')?.classList.toggle('is-hidden', checked);
    });
  });

  // Saisie dynamique : activer le bouton Envoyer
  composerInput?.addEventListener('input', () => {
    btnSend.disabled = composerInput.value.trim().length === 0;
  });

  // Copier le bloc de code
  document.querySelectorAll('.code-copy').forEach((btn) => {
    btn.addEventListener('click', () => {
      const label = btn.querySelector('span');
      if (label) {
        label.textContent = 'Copié';
        setTimeout(() => { label.textContent = 'Copier'; }, 1600);
      }
    });
  });
})();
