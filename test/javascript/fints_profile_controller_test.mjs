import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import vm from "node:vm";

const source = (
  await readFile(new URL("../../app/javascript/controllers/fints_profile_controller.js", import.meta.url), "utf8")
)
  .replace(/^import .*;\n/m, "")
  .replace("export default class", "globalThis.FintsProfileController = class");

function element() {
  return {
    children: [],
    dataset: {},
    value: "",
    append(child) { this.children.push(child); },
    replaceChildren() { this.children = []; },
    querySelectorAll() { return this.children.flatMap((item) => item.children); },
    setAttribute() {},
  };
}

function setup() {
  const context = vm.createContext({ Controller: class {}, document: { createElement: element } });
  vm.runInContext(source, context);
  const controller = new context.FintsProfileController();
  const options = [
    { value: "custom", text: "Other", dataset: {} },
    { value: "naspa", text: "Nassauische Sparkasse · 51050015", dataset: {
      preset: "true", bankName: "Nassauische Sparkasse", bankCode: "51050015",
      endpoint: "https://bank.example/fints",
    } },
    { value: "directory", text: "Example Bank · 12345678", dataset: {
      bankName: "Example Bank", bankCode: "12345678",
    } },
  ];
  controller.profileTarget = {
    options, value: "custom",
    get selectedOptions() { return options.filter((option) => option.value === this.value); },
  };
  for (const target of ["connectionName", "empty", "searchPanel", "nativePicker", "results", "more", "source"]) {
    controller[`${target}Target`] = element();
  }
  const fields = ["bankName", "bankCode", "endpoint"].map((bankField) => ({
    value: "", dataset: { bankField },
  }));
  controller.bankFieldsTarget = { querySelectorAll: () => fields };
  controller.connect();
  return { controller, fields };
}

test("blank and cleared searches show no results or more button", () => {
  const { controller } = setup();
  assert.equal(controller.resultsTarget.hidden, true);
  controller.filter({ target: { value: "Nassau" } });
  assert.equal(controller.resultsTarget.children.length, 1);
  controller.filter({ target: { value: " " } });
  assert.equal(controller.resultsTarget.children.length, 0);
  assert.equal(controller.moreTarget.hidden, true);
  assert.equal(controller.emptyTarget.hidden, true);
});

test("choosing a result fills the actual form and preserves a manually chosen name", () => {
  const { controller, fields } = setup();
  controller.filter({ target: { value: "Nassau" } });
  controller.chooseBank({ currentTarget: controller.resultsTarget.children[0].children[0] });
  assert.equal(controller.profileTarget.value, "naspa");
  assert.equal(controller.connectionNameTarget.value, "Nassauische Sparkasse");
  assert.deepEqual(fields.map((field) => field.value), ["Nassauische Sparkasse", "51050015", "https://bank.example/fints"]);
  assert.ok(fields.every((field) => field.readOnly));

  controller.connectionNameTarget.value = "My account";
  controller.chooseBank({ currentTarget: { dataset: { bankProfile: "directory" } } });
  assert.deepEqual(fields.map((field) => field.value), ["Example Bank", "12345678", ""]);
  assert.equal(fields[2].readOnly, false);
  assert.equal(controller.connectionNameTarget.value, "My account");
  controller.chooseCustom();
  assert.ok(fields.every((field) => !field.readOnly && field.value === ""));
});
