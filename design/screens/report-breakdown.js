const typeButtons = document.querySelectorAll("[data-report-type]");
const breakdowns = document.querySelectorAll("[data-breakdown]");

for (const button of typeButtons) {
  button.addEventListener("click", () => {
    const selectedType = button.dataset.reportType;

    for (const option of typeButtons) {
      option.setAttribute("aria-pressed", String(option === button));
    }

    for (const breakdown of breakdowns) {
      breakdown.hidden = breakdown.dataset.breakdown !== selectedType;
    }
  });
}
