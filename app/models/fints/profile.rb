# frozen_string_literal: true

class Fints::Profile
  InvalidProfile = Class.new(ArgumentError)

  ING = {
    bank_name: "ING Deutschland",
    bank_code: "50010517",
    endpoint: "https://fints.ing.de/fints/"
  }.freeze

  PRESETS = {
    "ing" => ING,
    # https://raw.githubusercontent.com/hbci4j/hbci4java/master/src/main/resources/blz.properties
    "naspa" => {
      bank_name: "Nassauische Sparkasse", bank_code: "51050015", endpoint: "https://banking-hs7.s-fints-pt-hs.de/fints30"
    }.freeze,
    # https://www.dkb.de/geschaeftskunden/electronic-banking
    "dkb" => {
      bank_name: "DKB", bank_code: "12030000", endpoint: "https://fints.dkb.de/fints"
    }.freeze,
    # https://www.sparkasse-dachau.de/fi/home/produkte/banking-und-software/apps-und-software/kommunikationsadressen.html
    "sparkasse_dachau" => {
      bank_name: "Sparkasse Dachau", bank_code: "70051540", endpoint: "https://banking-by3.s-fints-pt-by.de/fints30"
    }.freeze
  }.freeze

  def self.resolve(id:, bank_name: nil, bank_code: nil, endpoint: nil)
    return { bank_name: bank_name, bank_code: bank_code, endpoint: endpoint } if id.to_s == "custom"

    PRESETS.fetch(id.to_s) do
      raise InvalidProfile, "Select a supported FinTS bank profile."
    end
  end
end
