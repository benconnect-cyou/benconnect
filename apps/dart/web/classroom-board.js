(() => {
  const form = document.getElementById('classroom-board-editor');
  if (!form) return;
  const list = document.getElementById('classroom-board-cards');
  const names = {welcome: 'Willkommen', announcements: 'Nachrichten', assignments: 'Hausaufgaben', note: 'Textkarte'};
  let cards;
  try { cards = JSON.parse(form.dataset.layout); } catch { cards = []; }
  const el = (tag, text) => {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    return node;
  };
  function render() {
    list.replaceChildren();
    cards.forEach((card, index) => {
      const box = el('div');
      box.className = 'card stack';
      box.draggable = true;
      box.style.cursor = 'grab';
      box.style.border = '2px solid #d5dbe7';
      box.append(el('h3', names[card.type] || 'Karte'));
      const visible = el('label');
      const check = el('input');
      check.type = 'checkbox'; check.checked = card.visible;
      check.addEventListener('change', () => { card.visible = check.checked; });
      visible.append(check, document.createTextNode(' Auf Homepage anzeigen'));
      box.append(visible);
      if (card.type === 'note') {
        const title = el('input'); title.value = card.title || ''; title.maxLength = 100;
        title.placeholder = 'Titel'; title.setAttribute('aria-label', 'Kartentitel');
        title.addEventListener('input', () => { card.title = title.value; });
        const body = el('textarea'); body.value = card.body || ''; body.maxLength = 500;
        body.placeholder = 'Text'; body.setAttribute('aria-label', 'Kartentext');
        body.addEventListener('input', () => { card.body = body.value; });
        box.append(title, body);
        const remove = el('button', 'Karte entfernen'); remove.type = 'button';
        remove.addEventListener('click', () => { cards.splice(index, 1); render(); });
        box.append(remove);
      }
      const controls = el('div');
      const up = el('button', '← Zurück'); up.type = 'button'; up.disabled = index === 0;
      up.addEventListener('click', () => { [cards[index - 1], cards[index]] = [cards[index], cards[index - 1]]; render(); });
      const down = el('button', 'Weiter →'); down.type = 'button'; down.disabled = index === cards.length - 1;
      down.addEventListener('click', () => { [cards[index + 1], cards[index]] = [cards[index], cards[index + 1]]; render(); });
      controls.append(up, down); box.append(controls);
      box.addEventListener('dragstart', event => { event.dataTransfer.setData('text/plain', String(index)); });
      box.addEventListener('dragover', event => event.preventDefault());
      box.addEventListener('drop', event => {
        event.preventDefault();
        const from = Number(event.dataTransfer.getData('text/plain'));
        if (!Number.isInteger(from) || from < 0 || from >= cards.length || from === index) return;
        cards.splice(index, 0, cards.splice(from, 1)[0]); render();
      });
      list.append(box);
    });
  }
  document.getElementById('classroom-board-add').addEventListener('click', () => {
    if (cards.length >= 20) return;
    cards.push({type: 'note', title: 'Neue Karte', body: '', visible: true}); render();
  });
  form.addEventListener('submit', event => {
    if (cards.some(card => card.type === 'note' && !card.title.trim())) {
      event.preventDefault(); alert('Bitte gib jeder Textkarte einen Titel.'); return;
    }
    document.getElementById('classroom-board-layout').value = JSON.stringify(cards);
  });
  render();
})();
