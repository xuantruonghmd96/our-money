const query = new URLSearchParams(location.search);
const vietnamese = query.get('lang') === 'vi';
const labels = {
  categories: ['Categories', 'Danh mục'],
  expense: ['Expense', 'Chi tiêu'],
  income: ['Income', 'Thu nhập'],
  debt: ['Debt', 'Vay nợ'],
  reorder: ['Reorder categories', 'Sắp xếp danh mục'],
  instructions: ['Drag the handles to change the order in your transaction picker.', 'Kéo tay nắm để đổi thứ tự danh mục khi chọn cho giao dịch.'],
  reparentHelp: ['Drop a custom category onto its new parent.', 'Thả danh mục tùy chỉnh lên danh mục cha mới.'],
  topLevel: ['Top level', 'Cấp cao nhất'],
  newParent: ['New parent', 'Danh mục cha mới'],
  keyboard: ['Use the up and down arrow keys to move this category.', 'Dùng phím mũi tên lên và xuống để di chuyển danh mục.'],
  cancel: ['Cancel', 'Hủy'],
  done: ['Done', 'Xong'],
  choose: ['Choose category', 'Chọn danh mục'],
  add: ['Add category', 'Thêm danh mục'],
  more: ['Show more...', 'Xem thêm...'],
  less: ['Show less', 'Thu gọn'],
  hidden: ['Hidden from new transactions', 'Ẩn khỏi giao dịch mới'],
  system: ['System category', 'Danh mục hệ thống'],
  move: ['Move', 'Di chuyển'],
};
const strings = (pair) => pair[vietnamese ? 1 : 0];
const t = (key) => strings(labels[key]);
const previewLimit = 3;
const category = (id, en, vi, icon, options = {}) => ({ id, name: strings([en, vi]), icon, ...options });
const samples = {
  expense: [
    category('food', 'Food & drink', 'Ăn uống', 'utensils', { system: true, children: [
      category('meals', 'Meals', 'Bữa ăn', 'soup', { system: true }),
      category('snacks', 'Snacks', 'Đồ ăn vặt', 'utensils', { system: true }),
      category('groceries', 'Groceries', 'Thực phẩm và hàng tạp hóa', 'shopping-bag'),
      category('takeout', 'Takeout', 'Đồ ăn mang đi', 'soup'),
    ] }),
    category('transport', 'Transport', 'Đi lại', 'car', { system: true, children: [
      category('taxi', 'Taxi', 'Taxi', 'car-taxi-front', { system: true }),
      category('fuel', 'Fuel', 'Nhiên liệu', 'fuel', { system: true }),
    ] }),
    category('health', 'Health', 'Sức khỏe', 'heart-pulse'),
    category('entertainment', 'Entertainment', 'Giải trí', 'ticket-check', { system: true, hidden: true }),
    category('sent', 'Sent money', 'Chuyển tiền đi', 'arrow-up-right', { system: true }),
    category('withdraw', 'Withdraw', 'Rút tiền', 'arrow-down-to-line', { system: true }),
    category('lost', 'Lost', 'Mất tiền', 'wallet', { system: true }),
    category('other-expense', 'Other', 'Khác', 'ellipsis', { system: true }),
  ],
  income: [
    category('salary', 'Salary', 'Lương', 'briefcase-business', { system: true }),
    category('received', 'Received money', 'Nhận tiền', 'arrow-down-left', { system: true }),
    category('deposit', 'Deposit', 'Nạp tiền', 'arrow-up-from-line', { system: true }),
    category('profit', 'Profit', 'Lợi nhuận', 'hand-coins', { system: true }),
    category('other-income', 'Other', 'Khác', 'ellipsis', { system: true }),
  ],
  debt: [
    category('lend', 'Lend', 'Cho vay', 'hand-coins', { system: true }),
    category('collect', 'Collect', 'Thu nợ', 'banknote-arrow-down', { system: true }),
    category('borrow', 'Borrow', 'Đi vay', 'wallet', { system: true }),
    category('repay', 'Repay', 'Trả nợ', 'banknote-arrow-up', { system: true }),
  ],
};
const catalog = Object.fromEntries(Object.entries(samples).map(([kind, roots]) => [
  kind,
  roots.flatMap(({ children = [], ...root }) => [
    { ...root, parentId: null },
    ...children.map(child => ({ ...child, parentId: root.id })),
  ]),
]));
const icons = {
  chevron: 'M9 6l6 6-6 6',
  down: 'm6 9 6 6 6-6',
  check: 'm5 12 5 5 9-10',
  hidden: 'M3 3l18 18M9 5q7-1 13 7l-3 4M5 7l-3 5q6 9 13 7m-7-7a3 3 0 0 0 4 3',
  grip: 'M9 5h.01M15 5h.01M9 12h.01M15 12h.01M9 19h.01M15 19h.01',
};
const symbol = (name, width = 18, cssClass = '') =>
  `<svg class="${cssClass}" width="${width}" height="${width}" viewBox="0 0 24 24" aria-hidden="true"><path d="${icons[name]}" ${name === 'grip' ? 'stroke-width="3"' : ''}/></svg>`;
const avatar = (item) => `<img class="category-icon" src="../../shared/icons/assets/${item.icon}.svg" alt="">`;
const orderKey = 'our-money-category-preview-order';

function readPreferences() {
  try {
    const saved = JSON.parse(sessionStorage.getItem(orderKey));
    return { order: saved?.order ?? saved ?? {}, parents: saved?.parents ?? {} };
  } catch {
    return { order: {}, parents: {} };
  }
}

if (vietnamese) document.documentElement.lang = 'vi';
for (const element of document.querySelectorAll('[data-label]')) element.textContent = t(element.dataset.label);
const theme = query.get('theme');
if (theme === 'dark' || theme === 'image') document.body.dataset.theme = theme;
if (theme === 'image') document.querySelector('.category-preview').classList.add('image-preview');

const management = document.body.dataset.categoryScreen === 'management';
const tree = document.querySelector('[data-category-tree]');
const sheet = document.querySelector('.category-sheet');
const reorderButton = document.querySelector('[data-reorder]');
const reorderControls = document.querySelector('[data-reorder-controls]');
const addCategory = document.querySelector('[data-category-add]');
const status = document.querySelector('[data-category-status]');
const expanded = new Set();
let { order, parents } = readPreferences();
let type = 'expense';
let selected = 'food';
let reordering = false;

const categoryById = (id) => catalog[type].find(item => item.id === id);
const parentOf = (item) => Object.hasOwn(parents, item.id) ? parents[item.id] : item.parentId;
const hasChildren = (item, eligibleOnly = false) =>
  catalog[type].some(child => parentOf(child) === item.id && (!eligibleOnly || !child.hidden));
const canChangeParent = (item) => type !== 'debt' && !item.system && !hasChildren(item);

function groupItems(group) {
  const isRoot = group === type;
  const original = catalog[type].filter(item => parentOf(item) === (isRoot ? null : group));
  const ranked = (order[group] ?? []).map(id => original.find(item => item.id === id)).filter(Boolean);
  const items = [...ranked, ...original.filter(item => !ranked.includes(item))];
  return management ? items : items.filter(item => !item.hidden || (isRoot && hasChildren(item, true)));
}

function row(item) {
  const contents = `${avatar(item)}<span class="category-name">${item.name}</span>`;
  const system = item.system ? `<span class="category-sr">${t('system')}</span>` : '';
  const hidden = item.hidden ? `<span class="category-sr">${t('hidden')}</span>${symbol('hidden', 18, 'category-muted')}` : '';
  const handle = `<button class="category-handle" type="button" aria-label="${t('move')} ${item.name}" aria-describedby="category-keyboard-help">${symbol('grip', 24)}</button>`;
  if (reordering) {
    const dropLabel = parentOf(item) === null ? `<span class="category-drop-label" aria-hidden="true">${t('newParent')}</span>` : '';
    return `<div class="category-entry"><span class="category-row">${contents}${hidden}${system}</span>${handle}${dropLabel}</div>`;
  }
  if (management) return `<div class="category-entry"><a class="category-row" href="EditCategory.html">${contents}${hidden}${system}${item.system ? symbol('chevron', 18, 'category-muted') : ''}</a></div>`;
  if (item.hidden) return `<div class="category-entry"><span class="category-row category-muted">${contents}${hidden}</span></div>`;
  return `<div class="category-entry"><button class="category-row" type="button" data-choose="${item.id}" aria-pressed="${selected === item.id}">${contents}${selected === item.id ? symbol('check', 20, 'category-check') : ''}</button></div>`;
}

function branch(parent) {
  const children = groupItems(parent.id);
  if (!children.length) return '';
  const hasMore = children.length > previewLimit;
  const open = reordering || expanded.has(parent.id);
  const disclosure = hasMore && !reordering ? `<li data-last-visible>
    <button class="category-action category-disclosure" type="button" data-disclose="${parent.id}"
      aria-expanded="${open}" aria-controls="branch-${parent.id}" aria-label="${t(open ? 'less' : 'more')} ${parent.name}">
      ${t(open ? 'less' : 'more')}${symbol('down', 16)}
    </button></li>` : '';
  const rows = children.map((item, index) => `<li data-item="${item.id}"
    ${index >= previewLimit && disclosure ? 'data-extra' : ''}
    ${index >= previewLimit && !open ? 'hidden' : ''}
    ${!disclosure && index === children.length - 1 ? 'data-last-visible' : ''}>${row(item)}</li>`);
  return `<ul class="category-children" id="branch-${parent.id}" role="list" data-group="${parent.id}">${rows.join('')}${disclosure}</ul>`;
}

function render() {
  if (management) document.querySelector('[data-reparent-help]').hidden = type === 'debt';
  tree.innerHTML = `<ul class="category-tree" role="list" data-group="${type}">${groupItems(type).map(item =>
    `<li data-item="${item.id}">${row(item)}${branch(item)}</li>`).join('')}</ul>`;
}

for (const button of document.querySelectorAll('[data-category-type]')) {
  button.addEventListener('click', () => {
    type = button.dataset.categoryType;
    for (const tab of document.querySelectorAll('[data-category-type]')) {
      tab.setAttribute('aria-pressed', String(tab === button));
    }
    if (!management) {
      selected = '';
      document.querySelector('[data-selected-category]').textContent = t('choose');
      document.querySelector('[data-selected-icon]').src = '../../shared/icons/assets/ellipsis.svg';
    }
    addCategory.hidden = type === 'debt';
    render();
  });
}

function setReordering(active, save = false) {
  if (save) {
    try {
      sessionStorage.setItem(orderKey, JSON.stringify({ order, parents }));
    } catch {
      // The mockup can still be used when browser storage is disabled.
    }
  } else {
    ({ order, parents } = readPreferences());
  }
  reordering = active;
  reorderButton.hidden = active;
  reorderControls.hidden = !active;
  render();
  (active ? tree.querySelector('.category-handle') : reorderButton).focus();
}

function moveItem(id, group, targetId, after = false) {
  const item = categoryById(id);
  const previousGroup = parentOf(item) ?? type;
  if (group !== previousGroup) {
    const parent = group === type ? null : categoryById(group);
    if (!canChangeParent(item) || (parent && (parent.id === id || parentOf(parent) !== null))) return;
    order[previousGroup] = groupItems(previousGroup).filter(entry => entry.id !== id).map(entry => entry.id);
    parents[id] = parent?.id ?? null;
  }
  const ids = groupItems(group).map(entry => entry.id).filter(entry => entry !== id);
  const index = targetId ? ids.indexOf(targetId) + Number(after) : ids.length;
  ids.splice(index, 0, id);
  order[group] = ids;
  render();
  tree.querySelector(`[data-item="${id}"] > .category-entry > .category-handle`).focus();
  const location = group === type ? t('topLevel') : categoryById(group).name;
  status.textContent = `${item.name}. ${location}. ${index + 1} / ${ids.length}`;
}

tree.addEventListener('click', (event) => {
  const disclosure = event.target.closest('[data-disclose]');
  if (disclosure) {
    const id = disclosure.dataset.disclose;
    const open = !expanded.delete(id);
    if (open) expanded.add(id);
    disclosure.setAttribute('aria-expanded', String(open));
    disclosure.setAttribute('aria-label', `${t(open ? 'less' : 'more')} ${categoryById(id).name}`);
    disclosure.firstChild.textContent = t(open ? 'less' : 'more');
    const branchList = document.getElementById(disclosure.getAttribute('aria-controls'));
    for (const extra of branchList.querySelectorAll('[data-extra]')) extra.hidden = !open;
    if (open) branchList.querySelector('[data-extra] .category-row').focus();
  }
  const choice = event.target.closest('[data-choose]');
  if (choice) {
    selected = choice.dataset.choose;
    document.querySelector('[data-selected-category]').textContent = choice.querySelector('.category-name').textContent;
    document.querySelector('[data-selected-icon]').src = choice.querySelector('img').src;
    sheet.close();
  }
});

if (management) {
  reorderButton.addEventListener('click', () => setReordering(true));
  document.querySelector('[data-cancel]').addEventListener('click', () => setReordering(false));
  document.querySelector('[data-done]').addEventListener('click', () => setReordering(false, true));

  tree.addEventListener('keydown', (event) => {
    if (!event.target.matches('.category-handle')) return;
    const item = event.target.closest('[data-item]');
    const down = event.key === 'ArrowDown';
    if (!down && event.key !== 'ArrowUp') return;
    event.preventDefault();
    const target = down ? item.nextElementSibling : item.previousElementSibling;
    if (target) moveItem(item.dataset.item, item.parentElement.dataset.group, target.dataset.item, down);
  });

  tree.addEventListener('pointerdown', (event) => {
    const handle = event.target.closest('.category-handle');
    if (!handle || !event.isPrimary || event.button !== 0) return;
    const item = handle.closest('[data-item]');
    const id = item.dataset.item;
    const originalGroup = item.parentElement.dataset.group;
    const canReparent = canChangeParent(categoryById(id));
    handle.setPointerCapture(event.pointerId);
    item.dataset.dragging = '';
    let drop;
    function clearDrop() {
      if (drop) delete drop.target.dataset.dropPosition;
      drop = undefined;
    }
    function drag(pointer) {
      clearDrop();
      const hit = document.elementFromPoint(pointer.clientX, pointer.clientY);
      const target = hit?.closest('[data-item]');
      if (!target || target === item || !tree.contains(target)) return;
      const group = target.parentElement.dataset.group;
      const rowBounds = target.firstElementChild.getBoundingClientRect();
      const rowOffset = (pointer.clientY - rowBounds.top) / rowBounds.height;
      const inside = canReparent && group === type && rowOffset > 0.25 && rowOffset < 0.75;
      if (!inside && group !== originalGroup && !canReparent) return;
      const position = inside ? 'inside' : rowOffset > 0.5 ? 'after' : 'before';
      target.dataset.dropPosition = position;
      drop = { target, group, position };
    }
    function finish(pointer) {
      handle.removeEventListener('pointermove', drag);
      handle.removeEventListener('lostpointercapture', finish);
      handle.removeEventListener('pointerup', finish);
      delete item.dataset.dragging;
      const destination = drop;
      clearDrop();
      if (pointer.type !== 'pointerup' || !destination) return;
      const { target, group, position } = destination;
      if (position === 'inside') {
        moveItem(id, target.dataset.item);
      } else {
        moveItem(id, group, target.dataset.item, position === 'after');
      }
    }
    handle.addEventListener('pointermove', drag);
    handle.addEventListener('lostpointercapture', finish);
    handle.addEventListener('pointerup', finish);
  });

  if (query.has('reorder')) setReordering(true);
} else {
  const pickerButton = document.querySelector('[data-open-category]');
  document.querySelector('[data-selected-category]').textContent = samples.expense[0].name;
  function openPicker() {
    ({ order, parents } = readPreferences());
    expanded.clear();
    render();
    sheet.showModal();
    sheet.scrollTop = 0;
  }
  pickerButton.addEventListener('click', openPicker);
  document.querySelector('[data-close-category]').addEventListener('click', () => sheet.close());
  sheet.addEventListener('click', (event) => {
    if (event.target !== sheet) return;
    const bounds = sheet.getBoundingClientRect();
    if (event.clientY < bounds.top || event.clientY > bounds.bottom ||
      event.clientX < bounds.left || event.clientX > bounds.right) sheet.close();
  });
  if (query.has('picker')) openPicker();
}

render();
