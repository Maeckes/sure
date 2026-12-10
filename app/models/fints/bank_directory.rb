# frozen_string_literal: true

require "nokogiri"
require "csv"

class Fints::BankDirectory
  MAX_FILE_SIZE = 4.megabytes
  HEADERS = %w[Nr. BLZ BIC Bankname TAN-Verfahren].freeze

  def self.load
    sort_codes = read_local_file(ENV.fetch("FINTS_BANK_SORT_CODES_CSV", "/opt/fints-bank-directory.csv"), encoding: "ISO-8859-1:UTF-8")
    banks = read_local_file(ENV["FINTS_BANK_DIRECTORY_HTML"])
    endpoints = read_local_file(ENV["FINTS_BANK_ENDPOINTS_PROPERTIES"])
    new(html: banks, properties: endpoints, sort_codes: sort_codes)
  end

  def self.read_local_file(path, encoding: "UTF-8")
    return if path.blank? || !File.file?(path)

    content = File.binread(path, MAX_FILE_SIZE + 1)
    source, destination = encoding.split(":")
    content.force_encoding(source)
    content = content.encode(destination) if destination
    content if content.bytesize <= MAX_FILE_SIZE && content.valid_encoding?
  rescue SystemCallError
    nil
  end
  private_class_method :read_local_file

  attr_reader :banks

  def initialize(html:, properties:, sort_codes: nil)
    endpoints = read_endpoints(properties)
    preset_codes = Fints::Profile::PRESETS.values.map { |preset| preset.fetch(:bank_code) }.to_set
    @banks = (read_banks(html) + read_sort_codes(sort_codes)).each_with_object({}) do |(code, bic, name), banks|
      next if preset_codes.include?(code)

      bank = { bank_code: code, bank_name: name, endpoint: endpoints[[ code, bic ]] }
      banks["directory-#{code}"] ||= bank
    end
  end

  private

    def read_sort_codes(csv)
      return [] if csv.blank?

      CSV.parse(csv, headers: true, col_sep: ";").filter_map do |row|
        code = row["Bankleitzahl"]
        name = row["Bezeichnung"].to_s.strip
        next unless row["Merkmal"] == "1" && %w[A M U].include?(row["Änderungskennzeichen"])
        next if row["Bankleitzahllöschung"] == "1"

        [ code, normalized_bic(row["BIC"]), name ] if code&.match?(/\A[0-9]{8}\z/) && name.present?
      end
    rescue CSV::MalformedCSVError
      []
    end

    def read_banks(html)
      return [] if html.blank?

      table = Nokogiri::HTML(html).css("table").find do |candidate|
        candidate.at_css("tr")&.css("th")&.map { |header| header.text.strip } == HEADERS
      end
      return [] unless table

      table.css("tr").filter_map do |row|
        _, code, bic, name = row.css("td").map { |cell| cell.text.squish }
        [ code, normalized_bic(bic), name ] if code&.match?(/\A[0-9]{8}\z/) && name.present?
      end
    end

    def read_endpoints(properties)
      return {} if properties.blank?

      candidates = Hash.new { |hash, key| hash[key] = Set.new }
      properties.each_line do |line|
        code, fields = line.strip.split("=", 2)
        next unless code&.match?(/\A[0-9]{8}\z/) && fields

        _, _, bic, _, _, endpoint, _, version = fields.split("|", -1)
        next unless version == "300" && endpoint.present? && normalized_bic(bic).present?

        Fints::EndpointValidator.validate!(endpoint)
        candidates[[ code, normalized_bic(bic) ]] << endpoint
      rescue Fints::EndpointValidator::InvalidEndpoint
        next
      end
      candidates.transform_values { |urls| urls.first if urls.one? }
    end

    def normalized_bic(bic)
      bic.to_s.strip.upcase.sub(/\A([A-Z0-9]{8})XXX\z/, '\\1')
    end
end
