(() => {
  const form = document.getElementById('classroom-board-editor');
  if (!form) return;
  const list = document.getElementById('classroom-board-cards');
  const names = {
    welcome: 'Willkommen',
    announcements: 'Nachrichten',
    assignments: 'Hausaufgaben',
    note: 'Textkarte',
    link: 'Linkkarte',
    api: 'API-Schnittstelle',
  };
  const methods = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'];
  const maxCards = 20;
  let data;
  try { data = JSON.parse(form.dataset.layout); } catch { data = null; }
  if (!data || !Array.isArray(data.cards)) data = {template: 'pinnwand', cards: []};
  let template = ['pinnwand', 'raster', 'liste'].includes(data.template) ? data.template : 'pinnwand';
  const cards = data.cards;

  const el = (tag, text) => {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    return node;
  };
  const labelled = (caption, control) => {
    const label = el('label');
    label.append(document.createTextNode(caption), control);
    return label;
  };
  const textInput = (value, maxLength, placeholder, aria) => {
    const input = el('input');
    input.type = 'text';
    input.value = value || '';
    input.maxLength = maxLength;
    input.placeholder = placeholder;
    input.setAttribute('aria-label', aria);
    return input;
  };
  const textArea = (value, maxLength, aria) => {
    const area = el('textarea');
    area.value = value || '';
    area.maxLength = maxLength;
    area.setAttribute('aria-label', aria);
    return area;
  };

  function fieldsFor(card, box) {
    if (card.type === 'note') {
      const title = textInput(card.title, 100, 'Titel', 'Kartentitel');
      title.addEventListener('input', () => { card.title = title.value; });
      const body = textArea(card.body, 2000, 'Kartentext');
      body.addEventListener('input', () => { card.body = body.value; });
      box.append(title, body);
    }
    if (card.type === 'link' || card.type === 'api') {
      const title = textInput(card.title, 100, 'Name, z. B. Lernplattform', 'Name der Karte');
      title.addEventListener('input', () => { card.title = title.value; });
      const url = el('input');
      url.type = 'url';
      url.value = card.url || '';
      url.maxLength = 500;
      url.placeholder = 'https://…';
      url.setAttribute('aria-label', 'Adresse');
      url.addEventListener('input', () => { card.url = url.value; });
      box.append(title, labelled('Adresse (https)', url));
      if (card.type === 'api') {
        const select = el('select');
        methods.forEach(method => {
          const option = el('option', method);
          option.value = method;
          option.selected = (card.method || 'GET') === method;
          select.append(option);
        });
        select.addEventListener('change', () => { card.method = select.value; });
        box.append(labelled('HTTP-Methode', select));
      }
      const body = textArea(card.body, 2000, 'Beschreibung');
      body.placeholder = 'Kurze Beschreibung (optional)';
      body.addEventListener('input', () => { card.body = body.value; });
      box.append(labelled('Beschreibung', body));
    }
  }

  function render() {
    list.replaceChildren();
    list.dataset.template = template;
    cards.forEach((card, index) => {
      const box = el('div');
      box.className = 'card stack board-editor-card';
      box.draggable = true;
      box.append(el('h3', names[card.type] || 'Karte'));
      const visible = el('label');
      const check = el('input');
      check.type = 'checkbox';
      check.checked = card.visible;
      check.addEventListener('change', () => { card.visible = check.checked; });
      visible.append(check, document.createTextNode(' Auf Homepage anzeigen'));
      box.append(visible);
      fieldsFor(card, box);

      const controls = el('div');
      controls.className = 'cluster';
      const up = el('button', '← Zurück'); up.type = 'button'; up.disabled = index === 0;
      up.addEventListener('click', () => { [cards[index - 1], cards[index]] = [cards[index], cards[index - 1]]; render(); });
      const down = el('button', 'Weiter →'); down.type = 'button'; down.disabled = index === cards.length - 1;
      down.addEventListener('click', () => { [cards[index + 1], cards[index]] = [cards[index], cards[index + 1]]; render(); });
      controls.append(up, down);
      if (!['welcome', 'announcements', 'assignments'].includes(card.type)) {
        const remove = el('button', 'Karte entfernen'); remove.type = 'button';
        remove.addEventListener('click', () => { cards.splice(index, 1); render(); });
        controls.append(remove);
      }
      box.append(controls);
      box.addEventListener('dragstart', event => { event.dataTransfer.setData('text/plain', String(index)); });
      box.addEventListener('dragover', event => event.preventDefault());
      box.addEventListener('drop', event => {
        event.preventDefault();
        const from = Number(event.dataTransfer.getData('text/plain'));
        if (!Number.isInteger(from) || from < 0 || from >= cards.length || from === index) return;
        cards.splice(index, 0, cards.splice(from, 1)[0]);
        render();
      });
      list.append(box);
    });
  }

  form.querySelectorAll('input[name="template"]').forEach(radio => {
    radio.checked = radio.value === template;
    radio.addEventListener('change', () => {
      if (radio.checked) { template = radio.value; list.dataset.template = template; }
    });
  });

  const newCard = type => {
    const card = {type, visible: true, title: names[type], body: ''};
    if (type === 'link') { card.url = ''; }
    if (type === 'api') { card.url = ''; card.method = 'GET'; }
    if (type === 'note') { card.title = 'Neue Karte'; }
    return card;
  };
  form.querySelectorAll('.board-add').forEach(button => {
    button.addEventListener('click', () => {
      if (cards.length >= maxCards) { alert('Mehr als 20 Karten sind nicht möglich.'); return; }
      cards.push(newCard(button.dataset.type));
      render();
    });
  });

  form.addEventListener('submit', event => {
    const isBlank = card => ['note', 'link', 'api'].includes(card.type) && !(card.title || '').trim();
    const badUrl = card => {
      if (card.type !== 'link' && card.type !== 'api') return false;
      try { return new URL(card.url || '').protocol !== 'https:'; } catch { return true; }
    };
    if (cards.some(isBlank)) {
      event.preventDefault();
      alert('Bitte gib jeder Karte einen Namen.');
      return;
    }
    if (cards.some(badUrl)) {
      event.preventDefault();
      alert('Bitte gib eine vollständige https-Adresse ein, z. B. https://example.org/api.');
      return;
    }
    document.getElementById('classroom-board-layout').value = JSON.stringify({template, cards});
  });

  render();
})();
