import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "profile", "bankFields", "connectionName", "empty", "searchPanel",
    "nativePicker", "results", "more", "source",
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
    this.matches = query
      ? this.options.filter(({ searchable }) => searchable.includes(query))
      : [];
    this.rendered = 0;
    this.resultsTarget.replaceChildren();
    this.resultsTarget.hidden = this.matches.length === 0;
    this.emptyTarget.hidden = !query || this.matches.length > 0;
    this.sourceTarget.hidden = this.matches.length === 0;
    this.showMore();
  }

  update(event) {
    const option = this.profileTarget.selectedOptions[0];
    const bank = option?.dataset ?? {};
    for (const field of this.bankFieldsTarget.querySelectorAll("[data-bank-field]")) {
      const key = field.dataset.bankField;
      field.readOnly =
        bank.preset === "true" || (Boolean(bank.bankCode) && key !== "endpoint");
      if (event) field.value = bank[key] ?? "";
    }

    if (event) {
      const currentName = this.connectionNameTarget.value;
      if (!currentName.trim() || currentName === this.suggestedName) {
        this.connectionNameTarget.value = bank.bankName ?? "";
      }
    }
    this.suggestedName = bank.bankName ?? "";
  }

  #normalize(value) {
    return value.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();
  }
}
