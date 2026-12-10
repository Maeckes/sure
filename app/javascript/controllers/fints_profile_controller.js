import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "profile", "custom", "details", "empty", "searchPanel", "nativePicker",
    "results", "more",
  ];

  connect() {
    this.options = [...this.profileTarget.options]
      .filter((option) => option.value !== "custom")
      .map((option) => ({ option, searchable: this.#normalize(option.text) }));
    this.searchPanelTarget.hidden = false;
    this.nativePickerTarget.hidden = true;
    this.#search("");
    this.update();
  }

  filter(event) {
    this.#search(this.#normalize(event.target.value.trim()));
  }

  showMore() {
    const end = this.rendered + 40;
    for (const { option } of this.matches.slice(this.rendered, end)) {
      const item = document.createElement("li");
      const button = document.createElement("button");
      button.type = "button";
      button.className = "w-full px-3 py-2 text-left text-sm hover:bg-container-inset";
      button.textContent = option.text;
      button.dataset.action = "fints-profile#chooseBank";
      button.dataset.bankProfile = option.value;
      button.setAttribute("aria-pressed", String(option.selected));
      item.append(button);
      this.resultsTarget.append(item);
    }
    this.rendered = Math.min(end, this.matches.length);
    this.moreTarget.hidden = this.rendered >= this.matches.length;
  }

  chooseBank(event) {
    this.#choose(event.currentTarget.dataset.bankProfile);
  }

  chooseCustom() {
    this.#choose("custom");
  }

  #choose(id) {
    this.profileTarget.value = id;
    this.update(true);
    for (const button of this.resultsTarget.querySelectorAll("button")) {
      button.setAttribute("aria-pressed", String(button.dataset.bankProfile === id));
    }
  }

  #search(query) {
    this.matches = this.options.filter(({ searchable }) => searchable.includes(query));
    this.rendered = 0;
    this.resultsTarget.replaceChildren();
    this.resultsTarget.hidden = this.matches.length === 0;
    this.emptyTarget.hidden = this.matches.length > 0;
    this.showMore();
  }

  update(event) {
    const option = this.profileTarget.selectedOptions[0];
    const details = option?.dataset.details;
    const usesPreset = Boolean(details);
    this.customTarget.hidden = usesPreset;
    this.customTarget.disabled = usesPreset;
    this.detailsTarget.hidden = !usesPreset && !option?.dataset.bankCode;
    this.detailsTarget.textContent =
      details ?? (option?.dataset.bankCode ? option.text : "");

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
