const icons = {
  home: '<path d="M3 11l9-7 9 7M5 10v10h14V10M10 20v-6h4v6"/>',
  food: '<path d="M7 3v7M10 3v7M7 7h3M8.5 10v11M17 3c-2 2-2 6 0 8v10"/>',
  bag: '<path d="M5 8h14l1 12H4L5 8ZM9 8V6a3 3 0 0 1 6 0v2"/>',
  receipt: '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6"/>',
  car: '<path d="M5 16V9l2-4h10l2 4v7M3 16h18M7 19h.01M17 19h.01"/>',
  more: '<circle cx="6" cy="12" r="1.5"/><circle cx="12" cy="12" r="1.5"/><circle cx="18" cy="12" r="1.5"/>',
  deposit: '<path d="M12 19V5M6 11l6-6 6 6"/>',
};

const categories = {
  expense: [
    { id: "rent", name: "Rent", icon: "home", color: "red",
      months: [0, 0, 10_000_000, 0, 0, 0, 0, 0, 10_000_000, 0, 0, 0] },
    { id: "food", name: "Food & drink", icon: "food", color: "orange", children: [
      { id: "groceries", name: "Groceries", icon: "bag", color: "teal",
        months: [1_100_000, 1_000_000, 1_300_000, 1_220_000, 1_180_000, 950_000, 1_420_000, 1_310_000, 1_090_000, 1_240_000, 1_350_000, 1_480_000] },
      { id: "eating-out", name: "Eating out", icon: "food", color: "orange",
        months: [600_000, 550_000, 750_000, 630_000, 680_000, 520_000, 810_000, 680_000, 570_000, 770_000, 810_000, 920_000] },
    ] },
    { id: "bills", name: "Bills", icon: "receipt", color: "purple",
      months: [870_000, 790_000, 820_000, 850_000, 810_000, 780_000, 820_000, 840_000, 780_000, 820_000, 790_000, 880_000] },
    { id: "others", name: "Others", icon: "more", color: "gray",
      months: [620_000, 670_000, 710_000, 600_000, 680_000, 640_000, 760_000, 610_000, 690_000, 650_000, 700_000, 810_000] },
    { id: "transport", name: "Transport", icon: "car", color: "blue",
      months: [590_000, 520_000, 580_000, 600_000, 470_000, 520_000, 570_000, 610_000, 510_000, 590_000, 550_000, 580_000] },
  ],
  income: [
    { id: "deposit", name: "Deposit", icon: "deposit", color: "blue",
      months: [12_800_000, 12_600_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 12_800_000, 13_400_000] },
  ],
};

const panel = document.querySelector("[data-report-breakdown]");
const plot = panel.querySelector("[data-report-plot]");
const list = panel.querySelector("[data-report-rows]");
const typeButtons = panel.querySelectorAll("[data-report-type]");
const trail = [];
const format = new Intl.NumberFormat("en-US");
const axisFormat = new Intl.NumberFormat("en-US", { notation: "compact", maximumFractionDigits: 1 });
const monthNames = ["January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"];
const yearPreview = new URLSearchParams(location.search).get("period") === "year";
const monthCount = yearPreview ? monthNames.length : 3;
let type = "expense";

const periodMonths = category => category.months.slice(0, monthCount);
const amount = category => category.children
  ? category.children.reduce((total, child) => total + amount(child), 0)
  : periodMonths(category).reduce((total, value) => total + value, 0);
const tone = () => type === "expense" ? "out" : "in";
const label = value => value.replaceAll("&", "&amp;");
const avatar = category => `<span class="av" style="background:var(--cat-${category.color})"><svg width="16" height="16" viewBox="0 0 24 24" stroke-width="1.8" aria-hidden="true">${icons[category.icon]}</svg></span>`;
const chevron = '<svg class="report-chevron" width="16" height="16" viewBox="0 0 24 24" stroke-width="1.8" aria-hidden="true"><path d="m9 6 6 6-6 6"/></svg>';

function render() {
  const current = trail.at(-1)?.category;
  const rows = current ? current.children ?? [] : categories[type];
  const total = rows.reduce((sum, row) => sum + amount(row), 0);
  const percentages = roundedPercentages(rows, total);
  plot.innerHTML = (current ? drilldownHeader(current) : "") +
    (rows.length ? donut(rows, total, percentages) : trend(current));
  list.hidden = !rows.length;
  list.innerHTML = rows.toSorted((a, b) => amount(b) - amount(a)).map(row => `
    <button class="r category-row" data-category="${row.id}">
      ${avatar(row)}
      <span class="v">${label(row.name)}</span>
      <span class="category-amount">
        <span class="n ${tone()}">${format.format(amount(row))}</span>
        <span class="sub">${percentages.get(row.id)}%</span>
      </span>
      ${chevron}
    </button>`).join("");
}

function roundedPercentages(rows, total) {
  const shares = rows.map(row => {
    const exact = amount(row) / total * 100;
    const whole = Math.floor(exact);
    return { id: row.id, whole, remainder: exact - whole };
  });
  const remaining = 100 - shares.reduce((sum, share) => sum + share.whole, 0);
  shares.sort((a, b) => b.remainder - a.remainder);
  return new Map(shares.map((share, index) => [share.id, share.whole + (index < remaining ? 1 : 0)]));
}

function donut(rows, total, percentages) {
  const width = 350;
  const height = 218;
  const center = { x: width / 2, y: height / 2 };
  const radius = 64;
  const rotation = -145;
  let offset = 0;
  const slices = rows.map(row => {
    const share = amount(row) / total * 100;
    const angle = (rows.length === 1 ? 0 : rotation + (offset + share / 2) * 3.6) * Math.PI / 180;
    const x = center.x + (radius + 9) * Math.cos(angle);
    const y = center.y + (radius + 9) * Math.sin(angle);
    const slice = { row, share, offset, x, y, right: x >= center.x, labelY: y };
    offset += share;
    return slice;
  });

  for (const right of [false, true]) {
    const side = slices.filter(slice => slice.right === right).sort((a, b) => a.y - b.y);
    const labelSpacing = 58;
    const labelInset = 28;
    let next = labelInset;
    for (const [index, slice] of side.entries()) {
      const bottom = height - labelInset - (side.length - index - 1) * labelSpacing;
      slice.labelY = Math.max(next, Math.min(slice.y, bottom));
      next = slice.labelY + labelSpacing;
    }
  }

  const segments = slices.map(({ row, share, offset }) => {
    const length = rows.length === 1 ? 100 : share - 0.65;
    return `<circle class="report-slice" cx="${center.x}" cy="${center.y}" r="${radius}" pathLength="100"
      stroke-dasharray="${length} ${100 - length}" stroke-dashoffset="${-offset}"
      transform="rotate(${rotation} ${center.x} ${center.y})" style="--slice-color:var(--cat-${row.color})"/>`;
  }).join("");
  const lines = slices.map(({ x, y, labelY, right }) => `<polyline class="report-leader"
    points="${x},${y} ${right ? 270 : 80},${labelY} ${right ? 280 : 70},${labelY}"/>`).join("");
  const callouts = slices.map(({ row, labelY, right }) => {
    const share = percentages.get(row.id) + "%";
    return `<button class="chart-callout ${right ? "right" : "left"}" data-category="${row.id}"
      style="--label-top:${labelY / height * 100}%" aria-label="${label(row.name)}, ${share}">
      ${avatar(row)}<span>${share}</span></button>`;
  }).join("");

  return `<div class="report-chart">
    <svg class="report-chart-graphics" viewBox="0 0 ${width} ${height}" aria-hidden="true">
      <circle class="report-ring" cx="${center.x}" cy="${center.y}" r="${radius}"/>
      ${segments}${lines}
    </svg>
    <div class="report-chart-total"><b class="${tone()}">${format.format(total)}</b></div>
    ${callouts}
  </div>`;
}

function drilldownHeader(current) {
  const previous = trail.at(-2)?.category.name ?? (type === "expense" ? "Expense" : "Income");
  return `<div class="report-drilldown">
    <button class="report-drilldown-back" data-report-back aria-label="Back to ${label(previous)}">
      <svg width="20" height="20" viewBox="0 0 24 24" stroke-width="1.8" aria-hidden="true"><path d="M19 12H5M11 6l-6 6 6 6"/></svg>
    </button>
    <h2 tabindex="-1">${label(current.name)}</h2>
    ${current.children ? "" : `<b class="n ${tone()}">${format.format(amount(current))}</b>`}
  </div>`;
}

function trend(current) {
  const months = periodMonths(current);
  const initialMonth = months.indexOf(Math.max(...months));
  const initialAmount = format.format(months[initialMonth]);
  const { top, ticks } = trendScale(months);
  const average = Math.round(amount(current) / months.length);
  const monthlyBars = months.map((value, index) => {
    return `<div class="trend-month-cell" data-report-month="${index}" data-amount="${format.format(value)}"
      data-selected="${index === initialMonth}" aria-hidden="true">
      <span class="trend-column" style="--bar-height:${value / top * 100}%">
        <span class="trend-bar ${tone()}"></span>
      </span>
      <span class="trend-month">${monthNames[index].slice(0, 3)}</span>
    </div>`;
  }).join("");
  const grid = ticks.map(value => `<div class="trend-tick" style="--tick-height:${value / top * 100}%">
    <span>${axisFormat.format(value)}</span>
  </div>`).join("");

  return `<figure class="report-trend${yearPreview ? " report-trend-year" : ""}">
    <figcaption><span>Monthly average</span><b class="n ${tone()}">${format.format(average)}</b></figcaption>
    <div class="trend-plot">
      <div class="trend-grid" aria-hidden="true">${grid}</div>
      <div class="trend-months">
        ${monthlyBars}
        <input type="range" class="trend-range" data-trend-range min="0" max="${months.length - 1}"
          value="${initialMonth}" aria-label="Chart month" aria-valuetext="${monthNames[initialMonth]}, ${initialAmount}">
      </div>
    </div>
    <output class="trend-selected-month" aria-live="off">
      <span data-trend-month-name>${monthNames[initialMonth]}</span>
      <b data-trend-month-amount>${initialAmount}</b>
    </output>
  </figure>`;
}

function trendScale(values) {
  const largest = Math.max(1, ...values);
  const targetStep = Math.max(1, largest / 3);
  const magnitude = 10 ** Math.floor(Math.log10(targetStep));
  const step = Math.ceil([1, 2, 2.5, 5, 10].find(value => value * magnitude >= targetStep) * magnitude);
  const divisions = Math.ceil(largest / step);
  return { top: divisions * step, ticks: Array.from({ length: divisions + 1 }, (_, index) => index * step) };
}

function selectTrendMonth(chart, index) {
  const month = chart.querySelector(`[data-report-month="${index}"]`);
  const range = chart.querySelector("[data-trend-range]");
  chart.querySelector('[data-selected="true"]').dataset.selected = "false";
  month.dataset.selected = "true";
  range.value = index;
  range.setAttribute("aria-valuetext", `${monthNames[index]}, ${month.dataset.amount}`);
  chart.querySelector("[data-trend-month-name]").textContent = monthNames[index];
  chart.querySelector("[data-trend-month-amount]").textContent = month.dataset.amount;
}

function setupYearPreview() {
  const tabs = document.querySelectorAll(".periods .tab");
  tabs.forEach((tab, index) => { tab.textContent = 2025 + index; });
  document.querySelector(".periods .jump").setAttribute("aria-label", "Jump to this year");

  const opening = -6_454_000;
  const [income, expenses] = [categories.income, categories.expense]
    .map(group => group.reduce((sum, row) => sum + amount(row), 0));
  // The fixtures under Debt and Other occur in the first quarter.
  const net = income - expenses - 1_200_000 + 380_000;
  document.querySelectorAll(".report-balances dd").forEach((element, index) => {
    const value = [opening, opening + net, net][index];
    element.textContent = (value < 0 ? "−" : "+") + format.format(Math.abs(value));
    element.className = value < 0 ? "out" : "in";
  });

  const food = categories.expense.find(row => row.id === "food");
  const groceries = food.children.find(row => row.id === "groceries");
  trail.push({ category: food, container: list }, { category: groceries, container: list });
}

for (const button of typeButtons) {
  button.addEventListener("click", () => {
    type = button.dataset.reportType;
    trail.length = 0;
    for (const option of typeButtons) option.setAttribute("aria-pressed", String(option === button));
    render();
  });
}

panel.addEventListener("click", event => {
  const back = event.target.closest("[data-report-back]");
  const opener = event.target.closest("[data-category]");
  const month = event.target.closest("[data-report-month]");
  if (month) {
    const chart = month.closest(".report-trend");
    selectTrendMonth(chart, month.dataset.reportMonth);
    chart.querySelector("[data-trend-range]").focus({ preventScroll: true });
  } else if (back) {
    const previous = trail.pop();
    render();
    previous.container.querySelector(`[data-category="${previous.category.id}"]`)?.focus();
  } else if (opener) {
    const current = trail.at(-1)?.category;
    const rows = current ? current.children : categories[type];
    const category = rows.find(row => row.id === opener.dataset.category);
    trail.push({ category, container: plot.contains(opener) ? plot : list });
    render();
    plot.querySelector("h2").focus();
  }
});

panel.addEventListener("input", event => {
  const range = event.target.closest("[data-trend-range]");
  if (range) selectTrendMonth(range.closest(".report-trend"), range.value);
});

if (yearPreview) setupYearPreview();
render();
