# frozen_string_literal: true

require_relative "../support/fints_test_helper"

class FintsItemsControllerTest < ActionDispatch::IntegrationTest
  include FintsTestHelper

  setup do
    sign_in users(:family_admin)
    @family = families(:dylan_family)
    @item = FintsItem.create!(family: @family, name: "Dummy", bank_name: "Dummy", bank_code: "50010517", endpoint: "https://bank.example/fints", user_id: "dummy-user", pin: "dummy-pin")
    @remote = @item.fints_accounts.create!(remote_account_key: "a" * 64, name: "Extra-Konto", remote_account_type: "savings", currency: "EUR", iban_mask: "•••• 1234")
  end

  test "authorized admin can render the native credential form" do
    get new_fints_item_url

    assert_response :success
    assert_select "form[action=?][method=post]", fints_items_path
    assert_select "input[name='fints_item[pin]'][type=password][autocomplete=new-password]"
    assert_select "select[name='fints_item[profile_id]'] option[value=custom][selected]"
    assert_select "option[value=naspa]" do |options|
      assert_equal "Nassauische Sparkasse", options.first["data-bank-name"]
      assert_equal "51050015", options.first["data-bank-code"]
      assert_equal "https://banking-hs7.s-fints-pt-hs.de/fints30", options.first["data-endpoint"]
      assert_equal "true", options.first["data-preset"]
    end
    assert_select "#fints_bank_results[hidden]", text: ""
    assert_select "fieldset[data-fints-profile-target=bankFields]:not([disabled])" do
      %w[bank_name bank_code endpoint].each do |field|
        assert_select "input[name='fints_item[#{field}]']" do |inputs|
          assert_empty inputs.first["value"].to_s
        end
      end
    end
  end

  test "ING profile creates encrypted credentials from registered bank values without contacting the bank" do
    Fints::WorkerClient.any_instance.expects(:call).never

    assert_difference "FintsItem.count", 1 do
      post fints_items_url, params: {
        fints_item: {
          profile_id: "ing", name: "My ING", bank_name: "Untrusted",
          bank_code: "00000000", endpoint: "https://untrusted.example/fints",
          fints_user_id: "credential-ui-user", customer_id: "credential-ui-customer", pin: "credential-ui-pin"
        }
      }
    end

    created = FintsItem.order(:created_at).last
    assert_redirected_to accounts_fints_item_path(created)
    assert_equal "ING Deutschland", created.bank_name
    assert_equal "50010517", created.bank_code
    assert_equal "https://fints.ing.de/fints/", created.endpoint
    assert_equal "credential-ui-user", created.user_id
    assert_equal "credential-ui-customer", created.customer_id
    assert_equal "credential-ui-pin", created.pin

    raw = FintsItem.connection.select_one("SELECT user_id, customer_id, pin FROM fints_items WHERE id = #{FintsItem.connection.quote(created.id)}")
    %w[user_id customer_id pin].each do |field|
      assert_not_equal credential_value_for(field), raw.fetch(field)
      assert_not_includes raw.fetch(field), credential_value_for(field)
    end

    follow_redirect!
    assert_not_includes response.body, "credential-ui-pin"
    assert_not_includes response.body, "credential-ui-user"
  end

  test "custom profile rejects an unsafe endpoint" do
    assert_no_difference "FintsItem.count" do
      post fints_items_url, params: {
        fints_item: {
          profile_id: "custom", name: "Unsafe", bank_name: "Example", bank_code: "12345678",
          endpoint: "http://127.0.0.1/fints", fints_user_id: "dummy-user", pin: "dummy-pin"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_not_includes response.body, "dummy-pin"
  end

  test "Naspa preset uses its published bank details without contacting it" do
    Fints::WorkerClient.any_instance.expects(:call).never

    assert_difference "FintsItem.count", 1 do
      post fints_items_url, params: {
        fints_item: { profile_id: "naspa", name: "Naspa", fints_user_id: "dummy-user", pin: "dummy-pin" }
      }
    end

    created = @family.fints_items.find_by!(name: "Naspa")
    assert_redirected_to accounts_fints_item_path(created)
    assert_equal [ "Nassauische Sparkasse", "51050015", "https://banking-hs7.s-fints-pt-hs.de/fints30" ],
      [ created.bank_name, created.bank_code, created.endpoint ]
  end

  test "custom profile saves the supplied bank without contacting it" do
    Fints::WorkerClient.any_instance.expects(:call).never

    assert_difference "FintsItem.count", 1 do
      post fints_items_url, params: {
        fints_item: {
          profile_id: "custom", name: "My bank", bank_name: "Example Bank", bank_code: "12345678",
          endpoint: "https://bank.example/fints", fints_user_id: "dummy-user", pin: "dummy-pin"
        }
      }
    end

    created = @family.fints_items.find_by!(name: "My bank")
    assert_redirected_to accounts_fints_item_path(created)
    assert_equal [ "Example Bank", "12345678", "https://bank.example/fints" ],
      [ created.bank_name, created.bank_code, created.endpoint ]
  end

  test "another family cannot view a FinTS connection" do
    sign_in users(:empty)

    get accounts_fints_item_url(@item)

    assert_response :not_found
  end

  test "a directory bank keeps the selected name and BLZ and validates the endpoint" do
    Fints::BankDirectory.stubs(:load).returns(OpenStruct.new(banks: {
      "directory-12345678" => { bank_name: "Example Bank", bank_code: "12345678", endpoint: nil }
    }))
    Fints::WorkerClient.any_instance.expects(:call).never
    attributes = { profile_id: "directory-12345678", name: "Directory test", fints_user_id: "dummy-user", pin: "dummy-pin" }

    get new_fints_item_url
    assert_select "option[value=directory-12345678][data-bank-code='12345678']"

    assert_no_difference "FintsItem.count" do
      post fints_items_url, params: { fints_item: attributes }
    end
    assert_response :unprocessable_entity

    assert_difference "FintsItem.count", 1 do
      post fints_items_url, params: {
        fints_item: attributes.merge(bank_name: "Ignored", bank_code: "99999999", endpoint: "https://bank.example/fints")
      }
    end
    created = @family.fints_items.find_by!(name: "Directory test")
    assert_equal [ "Example Bank", "12345678", "https://bank.example/fints" ],
      created.attributes.values_at("bank_name", "bank_code", "endpoint")
  end

  test "credential creation remains protected by CSRF" do
    original = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    post fints_items_url, params: {
      fints_item: { profile_id: "ing", name: "ING", fints_user_id: "dummy-user", pin: "dummy-pin" }
    }

    assert_response :unprocessable_entity
  ensure
    ActionController::Base.allow_forgery_protection = original
  end

  test "product id is runtime-only configuration" do
    assert_not_includes FintsItem.column_names, "product_id"
    previous = Rails.configuration.x.fints.product_id
    Rails.configuration.x.fints.product_id = "1234567890123456789012345"

    client = Fints::WorkerClient.new

    assert_equal 25, client.instance_variable_get(:@product_id).length
  ensure
    Rails.configuration.x.fints.product_id = previous
  end

  test "lists only masked discovered accounts" do
    get accounts_fints_item_url(@item), as: :json
    assert_response :success
    assert_equal "•••• 1234", response.parsed_body.dig("accounts", 0, "identifier")
    assert_not_includes response.body, "dummy-user"
    assert_not_includes response.body, "dummy-pin"
  end

  test "mapping explicitly creates a local depository account" do
    assert_difference "Account.count", 1 do
      post map_account_fints_item_url(@item), params: { fints_account_id: @remote.id, subtype: "savings" }, as: :json
    end
    assert_response :created
    assert_equal "savings", @remote.reload.account.subtype
  end

  test "HTML mapping redirects with see other for Turbo navigation" do
    post map_account_fints_item_url(@item), params: { fints_account_id: @remote.id, subtype: "savings" }

    assert_response :see_other
    assert_redirected_to accounts_fints_item_path(@item)
    assert_equal "savings", @remote.reload.account.subtype
  end

  test "mapping can use an existing local depository account" do
    existing = @family.accounts.create!(accountable: Depository.create!(subtype: "checking"), name: "Existing", currency: "EUR", balance: 0)
    assert_no_difference "Account.count" do
      post map_account_fints_item_url(@item), params: { fints_account_id: @remote.id, account_id: existing.id }, as: :json
    end
    assert_response :created
    assert_equal existing, @remote.reload.account
  end

  test "maps a discovered depot without an IBAN to an investment account" do
    depot = @item.fints_accounts.create!(
      remote_account_key: "d" * 64, name: "Direkt-Depot", remote_account_type: "Depot",
      currency: "EUR", holdings_supported: true
    )

    assert_difference [ "Account.count", "Investment.count" ], 1 do
      post map_account_fints_item_url(@item), params: { fints_account_id: depot.id, subtype: "brokerage" }, as: :json
    end

    assert_response :created
    assert_equal "Investment", depot.reload.account.accountable_type
    assert_nil depot.iban_mask
  end

  test "does not map a cash account as an investment account" do
    investment = @family.accounts.create!(
      accountable: Investment.create!(subtype: "brokerage"), name: "Existing investment",
      currency: "EUR", balance: 0
    )

    post map_account_fints_item_url(@item), params: { fints_account_id: @remote.id, account_id: investment.id }, as: :json

    assert_response :unprocessable_entity
    assert_nil @remote.reload.account_provider
  end

  test "lists depot capability and holdings status without exposing an account number" do
    depot = @item.fints_accounts.create!(
      remote_account_key: "d" * 64, name: "Direkt-Depot", remote_account_type: "Depot",
      currency: "EUR", holdings_supported: true, holdings_status: "completed"
    )

    get accounts_fints_item_url(@item), as: :json

    payload = response.parsed_body.fetch("accounts").find { _1["id"] == depot.id }
    assert_equal "Investment", payload["suggested_accountable_type"]
    assert payload["supports_holdings"]
    assert_equal "completed", payload["holdings_status"]
    assert_nil payload["identifier"]
  end

  test "renders the native mapping screen for a discovered depot" do
    @item.fints_accounts.create!(
      remote_account_key: "d" * 64, name: "Direkt-Depot", remote_account_type: "Depot",
      currency: "EUR", holdings_supported: true, holdings_status: "not_requested"
    )

    get accounts_fints_item_url(@item)

    assert_response :success
    assert_select "h3", text: "Direkt-Depot"
    assert_select "form[action=?]", map_account_fints_item_path(@item), minimum: 1
    assert_no_match(/DE\d{20}/, response.body)
  end

  test "challenge response persists encrypted state without exposing it" do
    FintsItem.any_instance.expects(:discover_accounts!).returns(Fints::WorkerClient::Challenge.new("tan", "Confirm with bank", nil, nil, "private-state"))

    post discover_fints_item_url(@item), as: :json
    assert_response :conflict
    assert_equal "challenge_required", response.parsed_body["status"]
    assert_match(/\A[A-Za-z0-9_-]{40,100}\z/, response.parsed_body["challenge_id"])
    assert_not_includes response.body, "dummy-user"
    assert_not_includes response.body, "dummy-pin"
    assert_not_includes response.body, "private-state"
    assert_equal 1, FintsChallenge.count
  end

  test "manual combined sync persists the sync operation without enqueueing a job" do
    FintsItem.any_instance.expects(:import_latest_fints_data).returns(
      Fints::WorkerClient::Challenge.new("decoupled", "Approve in app", nil, nil, "private-state")
    )

    assert_no_enqueued_jobs do
      post sync_fints_item_url(@item), as: :json
    end

    assert_response :conflict
    assert_equal "decoupled", response.parsed_body["challenge_type"]
    assert_equal "sync", FintsChallenge.sole.operation
  end

  test "successful manual sync schedules linked account materialization" do
    FintsItem.any_instance.expects(:import_latest_fints_data).returns(success: true, accounts: [])
    FintsItem.any_instance.expects(:schedule_account_syncs).once.returns([])

    post sync_fints_item_url(@item), as: :json

    assert_response :success
    assert_equal "completed", response.parsed_body["status"]
  end

  private

    def credential_value_for(field)
      {
        "user_id" => "credential-ui-user",
        "customer_id" => "credential-ui-customer",
        "pin" => "credential-ui-pin"
      }.fetch(field)
    end
end
