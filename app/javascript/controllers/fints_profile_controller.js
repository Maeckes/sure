import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["profile", "custom", "details", "empty"];

  connect() {
    this.options = [...this.profileTarget.options];
    this.update();
  }

  filter(event) {
    const query = this.#normalize(event.target.value.trim());
    const selected = this.profileTarget.value;
    const matches = this.options.filter(
      (option) =>
        option.value !== "custom" && this.#normalize(option.text).includes(query),
    );
    const visible = new Set(matches);
    this.profileTarget.replaceChildren(
      ...this.options.filter(
        (option) =>
          visible.has(option) ||
          option.value === "custom" ||
          option.value === selected,
      ),
    );
    this.profileTarget.value = selected;
    this.emptyTarget.hidden = matches.length > 0;
  }

  update(event) {
    const option = this.profileTarget.selectedOptions[0];
    const details = option?.dataset.details;
    const usesPreset = Boolean(details);
    this.customTarget.hidden = usesPreset;
    this.customTarget.disabled = usesPreset;
    this.detailsTarget.hidden = !usesPreset;
    this.detailsTarget.textContent = details ?? "";

    for (const field of this.customTarget.querySelectorAll("[data-bank-field]")) {
      const key = field.dataset.bankField;
      field.readOnly = Boolean(option?.dataset.bankCode) && key !== "endpoint";
      if (event) field.value = option?.dataset[key] ?? "";
    }
  }

  #normalize(value) {
    return value.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();
  }
}
