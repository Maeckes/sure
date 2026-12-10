# frozen_string_literal: true

require "test_helper"

class Fints::BankDirectoryTest < ActiveSupport::TestCase
  test "uses active main entries from the bundled sort code file" do
    csv = <<~CSV
      Bankleitzahl;Merkmal;Bezeichnung;BIC;Änderungskennzeichen;Bankleitzahllöschung
      12345678;2;Branch;TESTDE01XXX;U;0
      12345678;1;Münchner Bank;TESTDE01XXX;M;0
      23456789;1;Removed;TESTDE02XXX;D;0
      34567890;1;Pending Removal;TESTDE03XXX;U;1
      50010517;1;ING;INGDDEFFXXX;U;0
    CSV

    banks = Fints::BankDirectory.new(html: nil, properties: nil, sort_codes: csv).banks

    assert_equal [ "directory-12345678" ], banks.keys
    assert_equal({ bank_code: "12345678", bank_name: "Münchner Bank", endpoint: nil }, banks.values.first)
  end

  test "matches unique HTTPS FinTS 3.0 endpoints by BLZ and BIC" do
    html = <<~HTML
      <table>
        <tr><th>Nr.</th><th>BLZ</th><th>BIC</th><th>Bankname</th><th>TAN-Verfahren</th></tr>
        <tr><td>1</td><td>12345678</td><td>TESTDE01XXX</td><td>Example &amp; Bank</td><td>pushTAN</td></tr>
        <tr><td>2</td><td>22222222</td><td>TESTDE02</td><td>Other Bank</td><td>pushTAN</td></tr>
        <tr><td>3</td><td>33333333</td><td>TESTDE03</td><td>Conflicting Bank</td><td>pushTAN</td></tr>
        <tr><td>4</td><td>50010517</td><td>INGDDEFF</td><td>ING</td><td>pushTAN</td></tr>
      </table>
    HTML
    properties = <<~PROPERTIES
      12345678=Example||TESTDE01|||https://bank.example/fints||300|
      22222222=Other||TESTDE09|||https://wrong.example/fints||300|
      22222222=Other||TESTDE02|||https://127.0.0.1/fints||300|
      22222222=Other||TESTDE02|||http://bank.example/fints||300|
      22222222=Other||TESTDE02|||https://bank.example/hbci||220|
      33333333=Conflicting||TESTDE03|||https://first.example/fints||300|
      33333333=Conflicting||TESTDE03|||https://second.example/fints||300|
    PROPERTIES

    banks = Fints::BankDirectory.new(html: html, properties: properties).banks

    assert_equal "Example & Bank", banks.fetch("directory-12345678").fetch(:bank_name)
    assert_equal "https://bank.example/fints", banks.fetch("directory-12345678").fetch(:endpoint)
    assert_nil banks.fetch("directory-22222222").fetch(:endpoint)
    assert_nil banks.fetch("directory-33333333").fetch(:endpoint)
    refute banks.key?("directory-50010517")
  end
end
